"""Replay teammate-outline lifecycle failures against the actual visual module."""
import argparse
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
p = argparse.ArgumentParser()
p.add_argument('--luau', required=True)
p.add_argument('--baseline-git-ref')
a = p.parse_args()
base = (root/'tests/harness.luau').read_text()
helpers = base[:base.index('local Config = assert(loadstring(CONFIG))()')]
helpers += base[base.index('local vectorMT = {}'):base.index('local F = fixture()')]
helpers = helpers.replace('"WindowFocused", "WindowFocusReleased", "AnimationPlayed"',
    '"WindowFocused", "WindowFocusReleased", "AnimationPlayed", "ChildRemoved"')
# Match the real engine's locked Parent after Destroy. Without this, a fixture
# could accidentally accept reparenting a destroyed Highlight or folder.
helpers = helpers.replace('local old = self.values[key]\n            if key == "Parent"',
    'if key == "Parent" and value ~= nil and self.values._destroyed then error("Parent is locked after Destroy") end\n            local old = self.values[key]\n            if key == "Parent"')
helpers = helpers.replace('function methods:Destroy()\n    self.Destroying:Fire()',
    'function methods:Destroy()\n    if self.values._destroyed then return end\n    self.values._destroyed = true\n    self.Destroying:Fire()')
visuals = (root/'src/visuals.luau').read_text()
if a.baseline_git_ref:
    visuals = subprocess.check_output(['git','show',a.baseline_git_ref+':roblox-tools/violence-district-hub/src/visuals.luau'],cwd=root.parents[1],text=True)
values = {'CONFIG':(root/'src/config.luau').read_text(),'RULES':(root/'src/rules.luau').read_text(),
    'SCOPE':(root/'src/scope.luau').read_text(),'VISUALS':visuals,'SOURCE':''}
program = '\n'.join('local '+k+'=[====['+v+']====]' for k,v in values.items())
program += '\n'+helpers+'\n'+(root/'tests/rc43_teammate_aura.luau').read_text()
with tempfile.TemporaryDirectory(prefix='vd-rc43-aura-') as temp:
    path = Path(temp)/'suite.luau'
    path.write_text(program)
    result = subprocess.run([a.luau,str(path)],text=True,capture_output=True,timeout=90)
    print(result.stdout,end='')
    if result.returncode:
        print(result.stderr,end='')
        raise SystemExit(result.returncode)

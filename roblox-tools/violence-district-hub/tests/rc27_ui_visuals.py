"""Run current UI, config and ESP modules against the repository Roblox fixture.

This validates runtime object construction and state transitions, not Roblox
pixel rendering or server-side mechanics. No game connection is required.
"""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile

root=Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser()
p.add_argument('--luau', required=True)
p.add_argument('--export-dir',type=Path,help='Export mounted fixture trees instead of running assertions')
a=p.parse_args()
base=(root/'tests/harness.luau').read_text()
helpers=base[:base.index('local Config = assert(loadstring(CONFIG))()')]
helpers+=base[base.index('local vectorMT = {}'):base.index('local F = fixture()')]
# Add only engine surfaces needed by the rc27 UI; use the same fixture physics,
# signals, instances and scheduling as the existing repository regressions.
helpers=helpers.replace('"WindowFocused", "WindowFocusReleased", "AnimationPlayed"',
    '"WindowFocused", "WindowFocusReleased", "AnimationPlayed", "MouseEnter", "MouseLeave", "ChildRemoved"')
helpers=helpers.replace('F.env = env', '''env.Vector2.zero = vec(0,0,0,"Vector2")
    env.ColorSequence = {new=function(value) return value end}
    env.ColorSequenceKeypoint = {new=function(t,value) return {Time=t,Value=value} end}
    F.env = env''')
values={'CONFIG':(root/'src/config.luau').read_text(),'UI':(root/'src/ui.luau').read_text(),
    'VISUALS':(root/'src/visuals.luau').read_text(),'RULES':(root/'src/rules.luau').read_text(),
    'SCOPE':(root/'src/scope.luau').read_text(),'SOURCE':''}
program='\n'.join('local '+k+'=[====['+v+']====]' for k,v in values.items())
program+='\n'+helpers+'\n'+(root/'tests'/('rc27_ui_visuals_export.luau' if a.export_dir else 'rc27_ui_visuals.luau')).read_text()
with tempfile.TemporaryDirectory(prefix='vd-rc27-ui-') as temp:
    path=Path(temp)/'suite.luau'
    path.write_text(program)
    result=subprocess.run([a.luau,str(path)],text=True,capture_output=True,timeout=90)
    if a.export_dir and result.returncode==0:
        a.export_dir.mkdir(parents=True,exist_ok=True)
        for line in result.stdout.splitlines():
            if line.startswith('VD_UI_EXPORT='):
                payload=json.loads(line.split('=',1)[1])
                target=a.export_dir/(payload['name']+'.json')
                target.write_text(json.dumps(payload,indent=2))
                print('Exported',target)
            else:
                print(line)
    else:
        print(result.stdout,end='')
    if result.returncode:
        print(result.stderr,end='')
        raise SystemExit(result.returncode)

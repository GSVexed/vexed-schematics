"""Run actual evidence and crouch lifecycle functions with Roblox event fixtures."""
import argparse
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument('--luau', required=True)
args = parser.parse_args()
base = (root/'tests/harness.luau').read_text()
helpers = base[:base.index('local Config = assert(loadstring(CONFIG))()')]
helpers += base[base.index('local vectorMT = {}'):base.index('local F = fixture()')]
helpers = helpers.replace('"WindowFocused", "WindowFocusReleased", "AnimationPlayed"',
                          '"WindowFocused", "WindowFocusReleased", "AnimationPlayed", "HealthChanged"')
values = {name.upper(): (root/'src'/f'{name}.luau').read_text()
          for name in ('scope', 'inputs', 'evidence', 'autocrouch')}
delimiter = '=' * 16
program = '\n'.join(f'local {key}=[{delimiter}[{value}]{delimiter}]' for key, value in values.items())
program += '\n'+helpers+'\n'+(root/'tests/rc27_lifecycle.luau').read_text()
with tempfile.TemporaryDirectory(prefix='vd-rc27-lifecycle-') as temp:
    path = Path(temp)/'test.luau'
    path.write_text(program)
    subprocess.run([args.luau, str(path)], check=True, timeout=30)

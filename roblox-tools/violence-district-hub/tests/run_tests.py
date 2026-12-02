"""Run the real bundle against deterministic Roblox/API fixtures."""
import argparse
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument('--luau', required=True)
args = parser.parse_args()
values = {'SOURCE': (root.parent/'violence-district-hub.lua').read_text()}
for name in ('config', 'scope', 'rules', 'pallet', 'recorder', 'bootstrap'):
    values[name.upper()] = (root/'src'/f'{name}.luau').read_text()
program = '\n'.join(f'local {name} = [====[{text}]====]' for name, text in values.items())
program += '\n' + (root/'tests/harness.luau').read_text()
with tempfile.TemporaryDirectory(prefix='vd-hub-test-') as directory:
    path = Path(directory)/'test.luau'
    path.write_text(program)
    result = subprocess.run([args.luau, str(path)], capture_output=True, text=True, timeout=90)
    print(result.stdout)
    if result.returncode:
        print(result.stderr)
        raise SystemExit(result.returncode)

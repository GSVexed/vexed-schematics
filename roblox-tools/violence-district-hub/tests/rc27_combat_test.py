"""Run actual rc27 combat modules with deterministic engine boundaries."""
import argparse
from pathlib import Path
import subprocess
import tempfile

parser=argparse.ArgumentParser()
parser.add_argument('--luau',required=True)
parser.add_argument('--compile')
args=parser.parse_args()
root=Path(__file__).resolve().parents[1]
parts=[]
for name in ('assist','pallet','parry','scope'):
    path=root/'src'/f'{name}.luau'
    if args.compile:
        subprocess.run([args.compile,str(path)],stdout=subprocess.DEVNULL,check=True)
    parts.append(f'local {name.upper()} = [======[{path.read_text()}]======]')
parts.append((root/'tests'/'rc27_combat.luau').read_text())
with tempfile.TemporaryDirectory(prefix='vd-rc27-combat-') as directory:
    path=Path(directory)/'suite.luau'
    path.write_text('\n'.join(parts))
    subprocess.run([args.luau,str(path)],check=True,timeout=60)

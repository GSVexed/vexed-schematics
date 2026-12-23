"""Execute rc50 parry classification/timing regressions with official Luau."""
import argparse
from pathlib import Path
import subprocess,tempfile
ROOT=Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser();p.add_argument('--luau',required=True);a=p.parse_args()
source=(ROOT/'src/parry.luau').read_text()
suite=(ROOT/'tests/rc50_parry.luau').read_text()
program='local PARRY=[================['+source+']================]\n'+suite
with tempfile.TemporaryDirectory(prefix='vd-rc50-parry-') as temp:
    path=Path(temp)/'suite.luau';path.write_text(program)
    r=subprocess.run([a.luau,str(path)],capture_output=True,text=True,timeout=30)
    print(r.stdout,end='');print(r.stderr,end='')
    raise SystemExit(r.returncode)

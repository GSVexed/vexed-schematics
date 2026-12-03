"""Run pure hold-Q route and ownership regressions in official Luau."""
import argparse
from pathlib import Path
import subprocess,tempfile,sys
root=Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser();p.add_argument('--luau',required=True);a=p.parse_args()
evade=(root/'src/evade.luau').read_text()
code='local function check(ok,message) if not ok then error(message,2) end end\\n'
code+='local EVADE=[================['+evade+']================]\\n'
code+=(root/'tests/rc28_evade.luau').read_text()
with tempfile.TemporaryDirectory(prefix='vd-rc28-evade-') as folder:
    path=Path(folder)/'test.luau';path.write_text(code)
    r=subprocess.run([a.luau,str(path)],text=True,capture_output=True,timeout=60)
    print(r.stdout,end=''); print(r.stderr,end='',file=sys.stderr)
    if r.returncode:raise SystemExit(r.returncode)

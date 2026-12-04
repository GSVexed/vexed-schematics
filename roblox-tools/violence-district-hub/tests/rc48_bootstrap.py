"""Run the real checksum-pinned bootstrap against queued-old-loader scenarios."""
import argparse,hashlib
from pathlib import Path
import subprocess,tempfile
ROOT=Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser();p.add_argument('--luau',required=True);a=p.parse_args()
source=(ROOT/'src/bootstrap.luau').read_text().split('[====[\n',1)[1].split(']====]',1)[0]
new=(ROOT.parent/'violence-district-hub-v2.0.0-rc.48.lua').read_text()
old=(ROOT.parent/'violence-district-hub-v2.0.0-rc.44.lua').read_text()
source=source.replace('@COMMIT@','a'*40).replace('@HASH@',hashlib.sha256(new.encode()).hexdigest())
values={'BOOT':source,'NEW':new,'OLD':old}
program='\n'.join(f'local {k}=[====================[{v}]====================]' for k,v in values.items())+'\n'+(ROOT/'tests/rc48_bootstrap.luau').read_text()
with tempfile.TemporaryDirectory(prefix='vd-rc48-bootstrap-') as temp:
    path=Path(temp)/'suite.luau';path.write_text(program)
    r=subprocess.run([a.luau,str(path)],capture_output=True,text=True,timeout=120)
    print(r.stdout,end='');print(r.stderr,end='')
    raise SystemExit(r.returncode)

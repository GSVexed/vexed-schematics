"""Execute rc50 zombie visibility regressions with official Luau fixtures."""
import argparse
from pathlib import Path
import subprocess,tempfile
ROOT=Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser();p.add_argument('--luau',required=True);p.add_argument('--compile');a=p.parse_args()
base=(ROOT/'tests/harness.luau').read_text()
fixture=base[:base.index('local Config = assert(loadstring(CONFIG))()')]+base[base.index('local vectorMT = {}'):base.index('local F = fixture()')]
fixture=fixture.replace('"WindowFocused", "WindowFocusReleased", "AnimationPlayed"',
    '"WindowFocused", "WindowFocusReleased", "AnimationPlayed", "ChildRemoved"')
values={k:(ROOT/'src'/f'{k.lower()}.luau').read_text() for k in ('CONFIG','SCOPE','RULES','VISUALS')}
values['SOURCE']=''
fixture='\n'.join(f'local {k}=[================[{v}]================]' for k,v in values.items())+'\n'+fixture
prefix=(ROOT/'tests/rc43_teammate_aura.luau').read_text().split('test("camera-only',1)[0]
program=fixture+'\n'+prefix+'\n'+(ROOT/'tests/rc50_zombies.luau').read_text()
with tempfile.TemporaryDirectory(prefix='vd-rc50-zombies-') as temp:
    path=Path(temp)/'suite.luau';path.write_text(program)
    if a.compile: subprocess.run([a.compile,str(path)],check=True,stdout=subprocess.DEVNULL)
    r=subprocess.run([a.luau,str(path)],capture_output=True,text=True,timeout=60)
    print(r.stdout,end='');print(r.stderr,end='')
    raise SystemExit(r.returncode)

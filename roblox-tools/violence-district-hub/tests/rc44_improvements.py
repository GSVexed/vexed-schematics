"""Run production shield/flashlight code with explicit native phase ordering.

An optional rc43 comparison must fail behavior, not compilation or setup.
No fixture establishes live physics or an authoritative blind/stun outcome.
"""
from pathlib import Path
import argparse
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[1]
REPO=ROOT.parents[1]

def main():
    p=argparse.ArgumentParser()
    p.add_argument('--luau',required=True)
    p.add_argument('--compile')
    p.add_argument('--baseline-git-ref')
    a=p.parse_args()

    def source(name,ref):
        path=ROOT/'src'/f'{name}.luau'
        return subprocess.check_output(['git','show',f'{ref}:{path.relative_to(REPO)}'],cwd=REPO,text=True) if ref else path.read_text()

    def program(family,ref=None):
        if family=='shield':
            fixture=(ROOT/'tests/rc27_shield_harness.luau').read_text().split('check(ShieldMotion.stopReason',1)[0]
            fixture=fixture.replace('-- @MODULES@', 'local CFrame={lookAt=function(origin,target) return {Position=origin,LookVector=(target-origin).Unit} end}\nvectorMeta.__div=function(v,n) return v*(1/n) end\n'+'\n'.join(
                f'local {symbol}=(function()\n{source(name,ref)}\nend)()' for name,symbol in (
                    ('rules','Rules'),('shieldmotion','ShieldMotion'),('shieldsteer','ShieldSteer'),('shieldhoming','ShieldHoming'))))
            fixture+=(ROOT/'tests/rc34_shield_reliability.luau').read_text().split('scenario("preexisting coast',1)[0]
        elif family=='startup':
            fixture=(ROOT/'tests/rc35_timing_contract.luau').read_text().split('case("native initialization copies timings',1)[0]
            fixture=fixture.replace('-- @SHIELDMOTION@',f'local ShieldMotion=(function()\n{source("shieldmotion",ref)}\nend)()')
        elif family=='flashlight':
            fixture='\n'.join(f'local {name.upper()}=[================[{source(name,ref)}]================]' for name in ('assist','pallet','parry','scope'))
            fixture+='\n'+(ROOT/'tests/rc27_combat.luau').read_text().split('check(assist:pulse',1)[0]
        else:
            fixture='\n'.join(f'local {name.upper()}=[================[{source(name,ref)}]================]' for name in ('shieldguide','scope'))
            fixture+='\n'+(ROOT/'tests/rc27_shieldguide.luau').read_text().split('guide:step(1)',1)[0]
        return fixture+'\n'+(ROOT/f'tests/rc44_{family}.luau').read_text()

    with tempfile.TemporaryDirectory(prefix='vd-rc44-improvements-') as temp:
        for family in ('shield','startup','flashlight','guide'):
            def run(ref=None):
                path=Path(temp)/(family+('-baseline' if ref else '')+'.luau')
                path.write_text(program(family,ref))
                if a.compile:
                    subprocess.run([a.compile,str(path)],check=True,stdout=subprocess.DEVNULL)
                return subprocess.run([a.luau,str(path)],capture_output=True,text=True,timeout=60)
            if a.baseline_git_ref:
                r=run(a.baseline_git_ref)
                if r.returncode==0 or f'VD_RC44_{family.upper()}=FAIL' not in r.stdout:
                    raise SystemExit('Baseline must fail named '+family+' regressions: '+r.stdout+r.stderr)
                print('VD_RC44_'+family.upper()+'_RC43_COMPARISON=EXPECTED_BEHAVIORAL_FAILURE')
            r=run()
            print(r.stdout,end='')
            if r.returncode:
                print(r.stderr,end='')
                raise SystemExit(r.returncode)
    print('VD_RC44_IMPROVEMENTS=PASS')

if __name__=='__main__':
    main()

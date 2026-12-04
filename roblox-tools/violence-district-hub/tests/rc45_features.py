"""Production regressions for vaults, shield controls, pickup cues and zombies."""
from pathlib import Path
import argparse,subprocess,tempfile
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
        if ref:
            r=subprocess.run(['git','show',f'{ref}:{path.relative_to(REPO)}'],cwd=REPO,text=True,capture_output=True)
            if r.returncode and name=='shieldpickup':return 'return {} -- module absent in rc44'
            if r.returncode:raise RuntimeError(r.stderr)
            return r.stdout
        return path.read_text()
    def program(family,ref):
        if family=='turn':
            fixture=(ROOT/'tests/rc27_shield_harness.luau').read_text().split('check(ShieldMotion.stopReason',1)[0]
            fixture=fixture.replace('-- @MODULES@','\n'.join(f'local {symbol}=(function()\n{source(name,ref)}\nend)()' for name,symbol in (
                ('rules','Rules'),('shieldmotion','ShieldMotion'),('shieldsteer','ShieldSteer'),('shieldhoming','ShieldHoming'))))
            fixture+=(ROOT/'tests/rc34_shield_reliability.luau').read_text().split('scenario("preexisting coast',1)[0]
        elif family=='vault':
            fixture='\n'.join(f'local {name.upper()}=[================[{source(name,ref)}]================]' for name in ('assist','pallet','parry','scope'))
            fixture+='\n'+(ROOT/'tests/rc27_combat.luau').read_text().split('check(assist:pulse',1)[0]
        else:
            base=(ROOT/'tests/harness.luau').read_text()
            fixture=base[:base.index('local Config = assert(loadstring(CONFIG))()')]+base[base.index('local vectorMT = {}'):base.index('local F = fixture()')]
            fixture=fixture.replace('"WindowFocused", "WindowFocusReleased", "AnimationPlayed"',
                '"WindowFocused", "WindowFocusReleased", "AnimationPlayed", "ChildRemoved"')
            values={'CONFIG':source('config',ref),'SCOPE':source('scope',ref),'RULES':source('rules',ref),'SOURCE':''}
            if family=='zombies':values['VISUALS']=source('visuals',ref)
            else:values['PICKUP']=source('shieldpickup',ref)
            fixture='\n'.join(f'local {k}=[================[{v}]================]' for k,v in values.items())+'\n'+fixture
            if family=='zombies':fixture+='\n'+(ROOT/'tests/rc43_teammate_aura.luau').read_text().split('test("camera-only',1)[0]
        return fixture+'\n'+(ROOT/f'tests/rc45_{family}.luau').read_text()
    with tempfile.TemporaryDirectory(prefix='vd-rc45-features-') as temp:
        for family in ('vault','turn','pickup','zombies'):
            def run(ref=None):
                path=Path(temp)/(family+('-baseline' if ref else '')+'.luau')
                path.write_text(program(family,ref))
                if a.compile:subprocess.run([a.compile,str(path)],check=True,stdout=subprocess.DEVNULL)
                return subprocess.run([a.luau,str(path)],capture_output=True,text=True,timeout=90)
            if a.baseline_git_ref:
                r=run(a.baseline_git_ref)
                if r.returncode==0 or f'VD_RC45_{family.upper()}=FAIL' not in r.stdout:
                    raise SystemExit('Baseline did not fail named '+family+' behaviors: '+r.stdout+r.stderr)
                print('VD_RC45_'+family.upper()+'_RC44_COMPARISON=EXPECTED_BEHAVIORAL_FAILURE')
            r=run();print(r.stdout,end='')
            if r.returncode:print(r.stderr,end='');raise SystemExit(r.returncode)
    print('VD_RC45_FEATURES=PASS')
if __name__=='__main__':main()

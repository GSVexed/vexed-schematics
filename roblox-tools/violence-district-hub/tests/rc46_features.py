"""Real-source regressions for aura conflicts, packet motion and pickup counterplay."""
import argparse
from pathlib import Path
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
        if ref:
            return subprocess.check_output(['git','show',f'{ref}:{path.relative_to(REPO)}'],cwd=REPO,text=True)
        return path.read_text()
    def program(family,ref):
        if family=='pallet':
            fixture=(ROOT/'tests/rc27_combat.luau').read_text().split('local Assist,Pallet,Parry,Scope=')[0]
            fixture+='\nlocal Pallet,Scope=load(PALLET),load(SCOPE)\n'
            fixture+=(ROOT/'tests/rc34_pallet_reliability.luau').read_text().split('case("recorded rc33 trade')[0]
            values={'PALLET':source('pallet',ref),'SCOPE':source('scope',ref)}
        elif family=='shield':
            fixture=(ROOT/'tests/rc27_shieldguide.luau').read_text().split('local kind,anchor=Guide.bodyState')[0]
            fixture+='\nlocal carriers={{character=killerChar,root=killerRoot},{character=otherChar,root=otherRoot}}\n'
            fixture+='local animator=node("Animator","Animator",killerHum)\nlocal track={IsPlaying=true,Speed=1,Animation={AnimationId="rbxassetid://123"}}\nanimator.tracks={track}\nkillerChar.attributes.killercarry=123\n'
            values={'SHIELDGUIDE':source('shieldguide',ref),'SCOPE':source('scope',ref)}
        else:
            base=(ROOT/'tests/harness.luau').read_text()
            fixture=base[:base.index('local Config = assert(loadstring(CONFIG))()')]+base[base.index('local vectorMT = {}'):base.index('local F = fixture()')]
            fixture=fixture.replace('"WindowFocused", "WindowFocusReleased", "AnimationPlayed"','"WindowFocused", "WindowFocusReleased", "AnimationPlayed", "ChildRemoved"')
            values={'CONFIG':source('config',ref),'SCOPE':source('scope',ref),'RULES':source('rules',ref),'SOURCE':''}
            if family=='aura':
                values['VISUALS']=source('visuals',ref)
                fixture+='\n'+(ROOT/'tests/rc43_teammate_aura.luau').read_text().split('test("camera-only')[0]
            else:
                values['PICKUP']=source('shieldpickup',ref)
                fixture+='\n'+(ROOT/'tests/rc45_pickup.luau').read_text().split('test("matching pickup')[0]
        return '\n'.join(f'local {k}=[================[{v}]================]' for k,v in values.items())+'\n'+fixture+'\n'+(ROOT/f'tests/rc46_{family}.luau').read_text()
    with tempfile.TemporaryDirectory(prefix='vd-rc46-features-') as temp:
        for family in ('pallet','aura','shield','pickup'):
            def run(ref=None):
                path=Path(temp)/(family+('-baseline' if ref else '')+'.luau')
                path.write_text(program(family,ref))
                if a.compile:subprocess.run([a.compile,str(path)],check=True,stdout=subprocess.DEVNULL)
                return subprocess.run([a.luau,str(path)],capture_output=True,text=True,timeout=90)
            if a.baseline_git_ref:
                r=run(a.baseline_git_ref)
                if r.returncode==0 or f'VD_RC46_{family.upper()}=FAIL' not in r.stdout:
                    raise SystemExit('Baseline did not fail named '+family+' behaviors: '+r.stdout+r.stderr)
                print('VD_RC46_'+family.upper()+'_RC45_COMPARISON=EXPECTED_BEHAVIORAL_FAILURE')
            r=run();print(r.stdout,end='')
            if r.returncode:print(r.stderr,end='');raise SystemExit(r.returncode)
    print('VD_RC46_FEATURES=PASS')
if __name__=='__main__':main()

"""Execute actual crouch module with replicated animation and input fixtures."""
import argparse
from pathlib import Path
import subprocess,tempfile
ROOT=Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser();p.add_argument('--luau',required=True);p.add_argument('--baseline-git-ref');a=p.parse_args()
base=(ROOT/'tests/harness.luau').read_text()
helpers=base[:base.index('local Config = assert(loadstring(CONFIG))()')]+base[base.index('local vectorMT = {}'):base.index('local F = fixture()')]
helpers=helpers.replace('"WindowFocused", "WindowFocusReleased", "AnimationPlayed"','"WindowFocused", "WindowFocusReleased", "AnimationPlayed", "HealthChanged", "Stopped"')
helpers=helpers.replace('function methods:SetAttribute(name, value) self.attributes[name] = value self.AttributeChanged:Fire(name) end', '''function methods:SetAttribute(name,value)
    self.attributes[name]=value self.AttributeChanged:Fire(name)
    if self.attributeSignals and self.attributeSignals[name] then self.attributeSignals[name]:Fire() end
end
function methods:GetAttributeChangedSignal(name)
    self.attributeSignals=self.attributeSignals or {}
    self.attributeSignals[name]=self.attributeSignals[name] or signal()
    return self.attributeSignals[name]
end''')
values={name.upper():(ROOT/'src'/f'{name}.luau').read_text() for name in ('scope','inputs','autocrouch')}
if a.baseline_git_ref:
    values['AUTOCROUCH']=subprocess.check_output(['git','show',a.baseline_git_ref+':roblox-tools/violence-district-hub/src/autocrouch.luau'],cwd=ROOT,text=True)
parts='\n'.join(f'local {key}=[================[{value}]================]' for key,value in values.items())+'\n'+helpers
parts+='\n'+(ROOT/'tests/rc47_crouch.luau').read_text()
with tempfile.TemporaryDirectory(prefix='vd-rc47-crouch-') as temp:
    path=Path(temp)/'suite.luau';path.write_text(parts)
    r=subprocess.run([a.luau,str(path)],capture_output=True,text=True,timeout=60)
    print(r.stdout,end='');print(r.stderr,end='')
    raise SystemExit(r.returncode)

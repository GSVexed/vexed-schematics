"""Exercise the entire generated rc44 bundle in deterministic Roblox fixtures."""
import argparse
import hashlib
from pathlib import Path
import subprocess
import tempfile

root=Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser()
p.add_argument('--luau',required=True)
a=p.parse_args()
base=(root/'tests/harness.luau').read_text()
helpers=base[:base.index('local Config = assert(loadstring(CONFIG))()')]
helpers+=base[base.index('local vectorMT = {}'):base.index('local F = fixture()')]
helpers=helpers.replace('"WindowFocused", "WindowFocusReleased", "AnimationPlayed"',
    '"WindowFocused", "WindowFocusReleased", "AnimationPlayed", "MouseEnter", "MouseLeave", "ChildRemoved", "HealthChanged"')
helpers=helpers.replace('S.RunService.Heartbeat = signal()', 'S.RunService.PreSimulation = signal() S.RunService.Heartbeat = signal()')
helpers=helpers.replace('for _,name in ipairs(ordered) do S.RunService.render[name](dt or .25) end', '''for _,name in ipairs(ordered) do S.RunService.render[name](dt or .25) end
        S.RunService.PreSimulation:Fire(dt or .25)''')
helpers=helpers.replace('F.env = env', '''env.Vector2.zero = vec(0,0,0,"Vector2")
    env.Vector3.zero = vec(0,0,0)
    env.ColorSequence = {new=function(value) return value end}
    env.ColorSequenceKeypoint = {new=function(t,value) return {Time=t,Value=value} end}
    env.getgc=false
    function S.UserInputService:GetMouseLocation() return vec(640,360,0,"Vector2") end
    function S.VirtualInputManager:SendMouseButtonEvent(_,_,button,down)
        F.keyEvents[#F.keyEvents+1]={pressed=down,key="MouseButton"..(button+1)}
        F.downKeys["MouseButton"..(button+1)]=down
    end
    function S.Workspace:Blockcast(frame,size,direction,params)
        F.lastBlockSize=size
        return self:Raycast(frame.Position,direction,params)
    end
    env.VEXED_VD_RELEASE={ref=string.rep('a',40),sha256=SOURCE_HASH,version='2.0.0-rc.44'}
    F.env = env''')
helpers=helpers.replace('function methods:SetAttribute(name, value) self.attributes[name] = value self.AttributeChanged:Fire(name) end', '''function methods:SetAttribute(name,value)
    local changed=self.attributes[name]~=value
    self.attributes[name]=value
    if changed then
        self.AttributeChanged:Fire(name)
        if self.attributeSignals and self.attributeSignals[name] then self.attributeSignals[name]:Fire() end
    end
end
function methods:GetAttributeChangedSignal(name)
    self.attributeSignals=self.attributeSignals or {}
    self.attributeSignals[name]=self.attributeSignals[name] or signal()
    return self.attributeSignals[name]
end''')
source=(root.parent/'violence-district-hub-v2.0.0-rc.44.lua').read_text()
values={'SOURCE':source,'SOURCE_HASH':hashlib.sha256(source.encode()).hexdigest(),
    'BOOTSTRAP':(root/'src/bootstrap.luau').read_text()}
delimiter='='*16
program='\n'.join(f'local {k}=[{delimiter}[{v}]{delimiter}]' for k,v in values.items())
program+='\n'+helpers+'\n'+(root/'tests/rc33_integration.luau').read_text().replace('2.0.0-rc.33','2.0.0-rc.44').replace('VD_RC33_FULL_BUNDLE','VD_RC44_FULL_BUNDLE')
with tempfile.TemporaryDirectory(prefix='vd-rc44-integration-') as temp:
    path=Path(temp)/'suite.luau'
    path.write_text(program)
    result=subprocess.run([a.luau,str(path)],capture_output=True,text=True,timeout=120)
    print(result.stdout,end='')
    if result.returncode:
        print(result.stderr,end='')
        raise SystemExit(result.returncode)

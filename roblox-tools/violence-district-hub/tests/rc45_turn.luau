Enum.KeyCode.W,Enum.KeyCode.A,Enum.KeyCode.S,Enum.KeyCode.D="W","A","S","D"
scenario("shield-relative directions are invariant under camera reversal",function()
    for _,heading in ipairs({Vector3.new(0,0,-1),Vector3.new(1,0,0),Vector3.new(0,0,1)}) do
        local right=Vector3.new(-heading.Z,0,heading.X)
        check(ShieldSteer.relativeIntent(heading,1,0):Dot(right)>.999,"D is not shield-right")
        check(ShieldSteer.relativeIntent(heading,-1,0):Dot(right)<-.999,"A is not shield-left")
        check(ShieldSteer.relativeIntent(heading,0,1):Dot(heading)>.999,"W reverses the rush heading")
        check(ShieldSteer.relativeIntent(heading,1,1).Magnitude<=1.00001,"Diagonal input increases movement magnitude")
    end
    check(ShieldSteer.relativeIntent(Vector3.new(0,0,0),1,0)==nil,"Zero heading created a movement request")
end)
local function inputRush()
    local hub,char,root,velocity,data,render,u=rush()
    hub.shieldSteer:step(clock) clock+=.03
    local hum=char.children.Humanoid
    hum.moves={}
    function hum:Move(direction,cameraRelative)
        check(cameraRelative==false,"Native Move interpreted remapped input relative to camera again")
        self.MoveDirection=direction self.moves[#self.moves+1]=direction
    end
    hub.S.Input.keys={}
    function hub.S.Input:IsKeyDown(key) return self.keys[key]==true end
    return hub,char,root,velocity,data,render,u,hum
end
scenario("looking behind cannot invert the input consumed by the native renderer",function()
    local hub,char,root,velocity,data,render,u,hum=inputRush()
    hub.S.Input.keys.D=true
    for _,look in ipairs({Vector3.new(0,0,-1),Vector3.new(0,0,1),Vector3.new(-1,0,0)}) do
        hub.S.Workspace.CurrentCamera={CFrame={LookVector=look}}
        hum.MoveDirection=Vector3.new(-1,0,0)
        hub.shieldSteer:captureIntent(clock)
        check(hum.MoveDirection.X>.99 and hub.shieldSteer.intent.X>.99,"Camera inverted native D steering")
    end
    hub.S.Input.keys.D=nil hum.MoveDirection=Vector3.new(-1,0,0)
    hub.shieldSteer:captureIntent(clock+.01)
    check(hum.MoveDirection.Magnitude==0,"Released key retained camera-inverted steering")
    hub.scope:destroy()
end)
scenario("manual turning is stronger while remaining bounded and native-facing synchronized",function()
    check(ShieldSteer.manualTurnRate(false,math.rad(90))>32,"Normal shield turn was not strengthened")
    check(ShieldSteer.manualTurnRate(true,math.rad(90))>36,"Charged shield turn was not strengthened")
    check(ShieldSteer.manualTurnRate(true,math.pi)<=72,"Unbounded charged turn rate")
    local hub,char,root,velocity,data,render,u,hum=inputRush()
    hub.S.Input.keys.D=true hum.MoveDirection=Vector3.new(1,0,0)
    hub.shieldSteer:captureIntent(clock) hub.shieldSteer:step(clock)
    check(u[17].X>0 and root.CFrame.LookVector.X==0,"Turn bypassed native body rendering")
    check(velocity.VectorVelocity.Unit:Dot(root.CFrame.LookVector)>.99999,"Velocity turned ahead of native collision/facing")
    hub.scope:destroy()
end)
for _,mode in ipairs({"stop","focus","menu","text","round","pause","disabled"}) do
    scenario("relative input stops for "..mode,function()
        local hub,char,root,velocity,data,render,u,hum=inputRush()
        hub.S.Input.keys.D=true
        if mode=="stop" then hub.shieldCharge:onStop("wall",char,hub.shieldCharge.rush.sequence,clock)
        elseif mode=="focus" then function hub:isFocused() return false end
        elseif mode=="menu" then hub.cfg.menuVisible=true
        elseif mode=="text" then hub.S.Input.GetFocusedTextBox=function() return {} end
        elseif mode=="round" then hub.round=false
        elseif mode=="pause" then u[4]=clock
        elseif mode=="disabled" then hub.cfg.assist.shieldSteer=false end
        hub.shieldSteer:captureIntent(clock)
        check(#hum.moves==0,"Unavailable native rush received remapped input: "..mode)
        hub.scope:destroy()
    end)
end
print("VD_RC45_TURN="..(failed==0 and "PASS" or "FAIL").." groups="..groups.." failed="..failed.." assertions="..cases)
if failed>0 then error("rc45 turn regressions",0) end

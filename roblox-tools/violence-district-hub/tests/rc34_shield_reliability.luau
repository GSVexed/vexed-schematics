-- Behavioral regressions use the real shield modules, a separate native
-- heading/renderer, and explicit input/render/heartbeat ordering.
local groups,failed=0,0
local function scenario(label,fn)
    groups+=1
    local ok,err=pcall(fn)
    if not ok then
        failed+=1
        print("FAIL "..label..": "..tostring(err))
    end
end
local nextClock=1000
local function rush(options)
    options=options or {}
    nextClock+=100 clock=nextClock
    local hub,character,root=makeHub()
    hub.cfg.assist.shieldCharge=false
    hub.cfg.assist.shieldMotion=false
    hub.cfg.assist.shieldFastRamp=false
    hub.shieldCharge:patch(clock)
    character.children.Humanoid.WalkSpeed=17
    character.children.Humanoid.AutoRotate=true
    hub.shieldCharge:onOutgoing("rush",{character,1})
    clock+=.05
    hub.shieldCharge:onResult(true,50,character,1,clock)
    local velocity,data=constraint(root,17)
    local render,upvalues
    if options.renderer~=false then render,upvalues=nativeRenderer(hub,character,root,velocity,1,17) end
    clock+=.03
    return hub,character,root,velocity,data,render,upvalues
end
local function killer(hub,position,velocity)
    local character=folder()
    character.Parent={} character.attrs={IsCarrying=false}
    function character:GetAttribute(name) return self.attrs[name] end
    function character:FindFirstChildOfClass(name) return name=="Humanoid" and self.children.Humanoid or nil end
    local root=folder()
    root.Parent=character root.Position=position or Vector3.new(25,0,-30)
    root.AssemblyLinearVelocity=velocity or Vector3.new(0,0,0)
    character.children.HumanoidRootPart=root character.children.Humanoid={Health=100}
    local player={Character=character,Name="FixtureKiller",Team={Name="Killer"},attrs={}}
    function player:GetAttribute(name) return self.attrs[name] end
    hub.S.Players.GetPlayers=function() return {hub.player,player} end
    return player,character,root
end
local function holdAlt(hub)
    hub.S.Input.testKey=true
    hub.S.Input.InputBegan:Fire({KeyCode="LeftAlt"},false)
end
local function tick(hub,render,dt)
    clock+=dt or .025
    if hub.shieldSteer.captureIntent then hub.shieldSteer:captureIntent(clock) end
    -- The real renderer consumes movement before Heartbeat.
    local hum=hub.player.Character.children.Humanoid
    local input=hum.MoveDirection
    hum.MoveDirection=Vector3.new(0,0,0)
    if render then render() end
    hub.shieldSteer:step(clock)
    hum.MoveDirection=input
end

scenario("preexisting coast cannot become a new accepted rush",function()
    clock+=10
    local hub,character,root=makeHub()
    local old,data=constraint(root,22)
    hub.shieldCharge:onOutgoing("rush",{character,1})
    clock+=.05 hub.shieldCharge:onResult(true,50,character,1,clock)
    clock+=.03 hub.shieldSteer:step(clock)
    check(data.writes==0 and hub.shieldCharge.rush.constraint==nil,
        "preexisting same-name controller remains unowned until native replacement")
    old:Destroy()
    local new,newData=constraint(root,10)
    clock+=.07 hub.shieldSteer:step(clock)
    check(hub.shieldCharge.rush.constraint==new and newData.writes>0,
        "newly created native controller is still acquired promptly")
    hub.scope:destroy()
end)

scenario("default timer settings still discover the native controller",function()
    local hub,character,root,velocity,data,render,u=rush()
    check(hub.shieldCharge.rush.nativeController~=nil,
        "native heading discovery works with both experimental timing settings OFF")
    check(u[8]==4 and u[12]==3 and not introspection[render].writes,
        "read-only discovery leaves native timers untouched")
    hub.scope:destroy()
end)

scenario("Q turns persist across the real native renderer",function()
    local hub,character,root,velocity,data,render,u=rush()
    local _,_,enemyRoot=killer(hub)
    holdAlt(hub)
    for _=1,32 do
        clock+=.025 render() hub.shieldSteer:step(clock)
        check(math.abs(velocity.VectorVelocity.Magnitude-18.19)<.001,
            "native speed reset never compounds the seven-percent normal request")
    end
    render()
    local delta=enemyRoot.Position-root.Position
    local target=Vector3.new(delta.X,0,delta.Z)
    check(root.CFrame.LookVector:Dot(target.Unit)>.995,
        "native facing converges on Q target instead of losing every turn on the next render")
    check(velocity.VectorVelocity.Unit:Dot(root.CFrame.LookVector)>.9999,
        "native facing and movement stay aligned after pursuit turns")
    hub.scope:destroy()
end)

scenario("charged boost is separate from normal ram and never compounds native renderer resets",function()
    -- Construct a charged native controller once, avoiding a stale normal
    -- renderer competing for ownership of the same exact RushVelocity.
    local hub,character,root,velocity,data=rush({renderer=false})
    -- The captured native charged phase has a real 22-stud/s speed, not
    -- an arbitrary speed value from a previous local constraint write.
    local base=22
    -- Charged native controller reasserts its own speed on each frame.
    -- Create a charged-native renderer by replacing the normal mock's speed
    -- captured at construction. This mock follows native module semantics.
    local chargeRender=nativeRenderer(hub,character,root,velocity,1,base)
    for _=1,20 do
        clock+=.025
        chargeRender()
        hub.shieldSteer:step(clock)
        check(math.abs(velocity.VectorVelocity.Magnitude-23.1)<.001,
            "22-stud/s charged baseline must request a capped +5% without compounding")
        check(hub.shieldSteer.stats.lastBaseSpeed==base,
            "native charged base speed must not be contaminated by previous request")
    end
    check(velocity.VectorVelocity.Magnitude<23.4,
        "separate charged cap exceeded")
    local writes=data.writes
    clock+=.01
    hub.shieldCharge:onStop("charged",character,1,clock)
    clock+=.03
    hub.shieldSteer:step(clock)
    check(data.writes==writes,"client burst speed continued after matched native charged stop")
    hub.scope:destroy()
end)

scenario("Left Alt lead speed uses the exact independent normal and charged request",function()
    check(math.abs(ShieldSteer.requestedSpeed(17,false,true,false,.4)-18.19)<.0001,
        "Normal ram request differs from the Q prediction speed")
    check(math.abs(ShieldSteer.requestedSpeed(22,true,true,false,.4)-23.1)<.0001,
        "Charged Q prediction still uses the old stock speed")
    check(ShieldSteer.requestedSpeed(22,true,false,false,.4)==22,
        "Disabled speed assistance cannot bias Q lead")
    check(math.abs(ShieldSteer.requestedSpeed(12,false,true,true,2,3)-(10+7*2/3)*1.07)<.0001,
        "Normal motion ramp is not accounted for in Q lead")
end)

scenario("Left Alt handoff to WASD is smooth, bounded and cannot retain target homing",function()
    local hub,character,root,velocity,data,render,u=rush()
    killer(hub,Vector3.new(25,0,-30))
    holdAlt(hub)
    tick(hub,render)
    check(hub.shieldHoming:status().tracking,"Q fixture must acquire real killer")
    local before=u[17]
    hub.S.Input.testKey=false
    hub.S.Input.InputEnded:Fire({KeyCode="LeftAlt"})
    check(not hub.shieldHoming:status().tracking,"Released Q retained a target lock")
    character.children.Humanoid.MoveDirection=Vector3.new(-1,0,0)
    tick(hub,render)
    local first=u[17]
    local angle=math.acos(math.clamp(before:Dot(first),-1,1))
    check(angle>math.rad(1.4) and angle<math.rad(3.6),
        "Manual handoff must turn appreciably but never instantly snap")
    check(hub.shieldSteer.stats.turnCorrections>0,
        "Manual WASD did not regain native heading ownership")
    hub.shieldCharge:onStop("wall",character,1,clock)
    check(hub.shieldHoming.lastManualHandoffAt==nil,
        "Native wall stop did not revoke any pending manual handoff")
    local writes=data.writes
    clock+=.025 hub.shieldSteer:step(clock)
    check(data.writes==writes,"Q handoff wrote velocity after a native wall stop")
    hub.scope:destroy()
end)

scenario("heading is never applied to velocity ahead of native facing",function()
    local hub,character,root,velocity,data,render,u=rush()
    killer(hub) holdAlt(hub)
    local frame=root.CFrame
    hub.shieldSteer:step(clock)
    check(root.CFrame==frame and root.Position.Magnitude==0,
        "assist never directly rotates or relocates the root")
    check(velocity.VectorVelocity.Unit:Dot(root.CFrame.LookVector)>.99999,
        "no sideways velocity write precedes the native facing update")
    check(u[17].X>0,"bounded Q turn reaches the native heading variable")
    hub.scope:destroy()
end)

scenario("native-consumed WASD remains authoritative over the camera",function()
    local hub,character,root,velocity,data,render,u=rush()
    character.children.Humanoid.MoveDirection=Vector3.new(1,0,0)
    hub.S.Workspace.CurrentCamera={CameraType="custom",CFrame={LookVector=Vector3.new(-1,0,0)}}
    tick(hub,render)
    check(u[17].X>0,"pre-native right input survives Humanoid:Move(zero) without camera countersteer")
    character.children.Humanoid.MoveDirection=Vector3.new(0,0,0)
    local heading=u[17]
    tick(hub,render)
    check((u[17]-heading).Magnitude<.00001,"moving the camera with zero input preserves native course")
    hub.scope:destroy()
end)

scenario("unavailable native heading never degrades to sideways Q motion",function()
    local hub,character,root,velocity,data=rush({renderer=false})
    killer(hub) holdAlt(hub)
    hub.shieldSteer:step(clock)
    check(velocity.VectorVelocity.X==0 and not hub.shieldHoming:status().tracking,
        "missing exact renderer keeps native direction and reports waiting instead of false tracking")
    check(velocity.VectorVelocity.Magnitude>17,"existing conservative speed assist remains available")
    hub.scope:destroy()
end)

scenario("malformed input discards the previous fresh manual intent",function()
    local hub,character,root,velocity,data,render,u=rush()
    if hub.shieldSteer.captureIntent then
        character.children.Humanoid.MoveDirection=Vector3.new(1,0,0)
        hub.shieldSteer:captureIntent(clock)
        character.children.Humanoid.MoveDirection=Vector3.new(0/0,0,0)
        hub.shieldSteer:captureIntent(clock+.01)
    end
    character.children.Humanoid.MoveDirection=Vector3.new(0,0,0)
    hub.shieldSteer:step(clock)
    check(u[17].X==0,"malformed sample cannot keep an earlier steering request alive")
    hub.scope:destroy()
end)

for _,change in ipairs({"dead","role","floor","range","respawn"}) do
    scenario("Q immediately releases a target after "..change,function()
        local hub,character,root,velocity,data,render,u=rush()
        local enemy,enemyChar,enemyRoot=killer(hub)
        holdAlt(hub) hub.shieldSteer:step(clock)
        check(hub.shieldHoming:status().tracking,"fixture begins with a valid visible killer")
        if change=="dead" then enemy.attrs.IsDead=true
        elseif change=="role" then enemy.Team={Name="Survivors"}
        elseif change=="floor" then enemyRoot.Position=Vector3.new(25,12,-30)
        elseif change=="range" then enemyRoot.Position=Vector3.new(400,0,-30)
        else enemy.Character=folder() end
        clock+=.01
        local direction=hub.shieldHoming:direction(root,clock,17)
        check(direction==nil and not hub.shieldHoming:status().tracking,
            "invalid target revokes direction before the next 75ms candidate scan")
        hub.scope:destroy()
    end)
end

scenario("Q releases line of sight inside the acquisition interval",function()
    local hub,character,root=rush()
    killer(hub) holdAlt(hub) hub.shieldSteer:step(clock)
    hub.S.Workspace.Raycast=function() return {Distance=2} end
    clock+=.01
    check(hub.shieldHoming:direction(root,clock,17)==nil
        and hub.shieldHoming:status().state=="LINE OF SIGHT BLOCKED",
        "a new wall blocks the next correction instead of waiting for a target rescan")
    hub.scope:destroy()
end)

scenario("predicted lead cannot steer through a blocked corner",function()
    local hub,character,root=rush()
    local _,_,enemyRoot=killer(hub,Vector3.new(10,0,-30),Vector3.new(24,0,0))
    hub.S.Workspace.Raycast=function(_,_,direction)
        return direction.X>11 and {Distance=5} or nil
    end
    holdAlt(hub) hub.shieldSteer:step(clock)
    clock+=.01
    local aim=hub.shieldHoming:direction(root,clock,17)
    check(aim and aim:Dot(enemyRoot.Position.Unit)>.9999,
        "blocked prediction falls back to the visible current target position")
    check(hub.shieldHoming.leadTime==0,"HUD never claims lead beyond blocked geometry")
    hub.scope:destroy()
end)

scenario("nonfinite target motion cannot enter a physics correction",function()
    local aim=ShieldHoming.predict(Vector3.new(0,0,0),Vector3.new(10,0,-30),
        Vector3.new(0/0,0,0),17,nil,0)
    check(aim==nil,"NaN target velocity is rejected")
    aim=ShieldHoming.predict(Vector3.new(0,0,0),Vector3.new(math.huge,0,-30),
        Vector3.new(1,0,0),17,nil,0)
    check(aim==nil,"infinite target position is rejected")
end)

for _,change in ipairs({"impact-pause","inactive","sequence","root","constraint","humanoid"}) do
    scenario("native controller revocation is immediate: "..change,function()
        local hub,character,root,velocity,data,render,u=rush()
        killer(hub) holdAlt(hub)
        if change=="impact-pause" then u[4]=clock
        elseif change=="inactive" then u[1]=false
        elseif change=="sequence" then u[30]=2
        elseif change=="root" then u[2]={}
        elseif change=="constraint" then u[5]={}
        elseif change=="humanoid" then u[16]={} end
        local before=data.writes local heading=u[17]
        hub.shieldSteer:step(clock)
        check(data.writes==before and (u[17]-heading).Magnitude==0,
            "changed or paused native controller receives no heading or velocity correction")
        hub.scope:destroy()
    end)
end

scenario("server stop revokes every heading and speed write",function()
    local hub,character,root,velocity,data,render,u=rush()
    killer(hub) holdAlt(hub) hub.shieldSteer:step(clock)
    local heading=u[17] local writes=data.writes
    local nativeWrites=#(introspection[render].writes or {})
    clock+=.01 hub.shieldCharge:onStop("wall",character,1,clock)
    clock+=.03 hub.shieldSteer:step(clock)
    check(data.writes==writes and #(introspection[render].writes or {})==nativeWrites,
        "matching server stop performs zero correction or restoration writes")
    check((u[17]-heading).Magnitude==0 and not hub.shieldHoming:status().tracking,
        "stopped Q lock cannot re-enter an active-looking stale renderer")
    velocity:Destroy()
    local coast,coastData=constraint(root,22)
    clock+=.7 hub.shieldCharge:cleanupStopped(clock)
    check(coast.Parent==root and coastData.writes==0,"new native coast survives prior-attempt cleanup")
    hub.scope:destroy()
end)

scenario("native pause also revokes restoration on menu and unload",function()
    local hub,character,root,velocity,data,render,u=rush()
    hub.shieldSteer:step(clock)
    local writes=data.writes
    u[4]=clock
    hub.cfg.menuVisible=true
    clock+=.03 hub.shieldSteer:step(clock)
    hub.scope:destroy()
    check(data.writes==writes,"restoring an old speed boost cannot revive a native impact pause")
end)

scenario("native cleanup remains available with all timing experiments OFF",function()
    local hub,character,root,velocity,data,render,u=rush()
    local calls=0
    local stop=function() calls+=1 velocity:Destroy() end
    introspection[stop]={source="RiotShieldClient",constants=stopConstants,
        upvalues={[2]=character,[6]=true,[21]=root}}
    u[3]=stop
    hub.shieldCharge.scanRequested=true hub.shieldCharge.scanHeap=nil
    hub.shieldCharge.nextGc=0 hub.shieldCharge.nextSlice=0
    hub.shieldCharge:patchNativeClosures(clock)
    hub.shieldCharge:onStop("wall",character,1,clock)
    clock+=.30 hub.shieldCharge:cleanupStopped(clock)
    check(calls==1 and velocity.Parent==nil,
        "verified native stop retry releases its exact old controller before destructive fallback")
    check(u[8]==4 and u[12]==3,"cleanup discovery never turns experiments on")
    hub.scope:destroy()
end)

scenario("heading write failures retain native direction",function()
    local hub,character,root,velocity,data,render,u=rush()
    killer(hub) holdAlt(hub)
    local original=debug.setupvalue
    debug.setupvalue=function(fn,index,value)
        if index==17 then error("fixture write unavailable") end
        return original(fn,index,value)
    end
    local before=data.writes local heading=u[17]
    local ok,err=pcall(hub.shieldSteer.step,hub.shieldSteer,clock)
    debug.setupvalue=original
    check(ok,"native heading write failure is contained: "..tostring(err))
    check(data.writes==before and (u[17]-heading).Magnitude==0,
        "failed native heading readback never falls through to velocity-only turning")
    hub.scope:destroy()
end)

local function stopped()
    local hub,character,root,velocity=rush()
    hub.shieldCharge:onStop("killerstun",character,1,clock)
    velocity:Destroy()
    local ended=clock
    character.children.Humanoid.WalkSpeed=0
    root.AssemblyLinearVelocity=Vector3.new(0,0,0)
    return hub,character,root,ended
end
scenario("normal movement breaks a post-stop slow interval",function()
    local hub,character,root,ended=stopped()
    clock=ended+.9 hub.shieldCharge:observePostStopSlow(clock)
    root.AssemblyLinearVelocity=Vector3.new(0,0,-17)
    clock=ended+1.0 hub.shieldCharge:observePostStopSlow(clock)
    root.AssemblyLinearVelocity=Vector3.new(0,0,0)
    clock=ended+7.36 hub.shieldCharge:observePostStopSlow(clock)
    check(hub.shieldCharge.postStopSlowReports==0,
        "unrelated later slowdown cannot reuse a stale slow-start timestamp")
    hub.scope:destroy()
end)

for _,action in ipairs({"isDroppingPallet","isVaulting"}) do
    scenario("verified match replay excludes native action "..action,function()
        local hub,character,root,ended=stopped()
        local actions={attrs={[action]=true}}
        function actions:GetAttribute(name) return self.attrs[name] end
        character.children.CheckInterractable=actions
        character.children.Humanoid.AutoRotate=false
        for i=0,7 do clock=ended+1+i*.1 hub.shieldCharge:observePostStopSlow(clock) end
        check(hub.shieldCharge.postStopSlowReports==0,
            "normal native action movement lock is not blamed on shield recovery")
        check(character.children.Humanoid.WalkSpeed==0 and character.children.Humanoid.AutoRotate==false,
            "observation never overrides native action speed or rotation")
        hub.scope:destroy()
    end)
end

scenario("sustained unexplained slow movement still produces useful evidence",function()
    local hub,character,root,ended=stopped()
    for i=0,7 do clock=ended+1+i*.1 hub.shieldCharge:observePostStopSlow(clock) end
    check(hub.shieldCharge.postStopSlowReports==1,"continuous unblocked slowdown is recorded once")
    local report
    for _,event in ipairs(hub.events) do if event.kind=="shield.poststop-slow" then report=event.data end end
    check(report and type(report.continuousSlowSeconds)=="number"
        and report.continuousSlowSeconds>=.5 and report.nativeActionExcluded,
        "slow report includes observed duration and action exclusion")
    check(character.children.Humanoid.WalkSpeed==0,"report leaves gameplay properties untouched")
    hub.scope:destroy()
end)

scenario("sampling gaps cannot prove a continuous freeze",function()
    local hub,character,root,ended=stopped()
    clock=ended+1 hub.shieldCharge:observePostStopSlow(clock)
    clock=ended+2 hub.shieldCharge:observePostStopSlow(clock)
    check(hub.shieldCharge.postStopSlowReports==0,"a one-second missing interval resets freeze attribution")
    hub.scope:destroy()
end)

print("VD_RC34_SHIELD_RELIABILITY="..(failed==0 and "PASS" or "FAIL")
    .."_GROUPS_"..groups.."_CHECKS_"..cases.."_FAILED_"..failed)
assert(failed==0,tostring(failed).." shield reliability scenarios failed")

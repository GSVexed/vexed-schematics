scenario("native render overwrite is corrected before physics without compounding",function()
    local hub,char,root,velocity,data,render=rush()
    tick(hub,render)
    for _=1,20 do
        render()
        check(math.abs(velocity.VectorVelocity.Magnitude-17)<.001,"Native overwrite fixture did not run")
        hub.shieldSteer:physicsStep(clock+.001)
        check(math.abs(velocity.VectorVelocity.Magnitude-18.19)<.001,"Pre-physics native overwrite lost the bounded speed request")
        check(velocity.VectorVelocity.Unit:Dot(root.CFrame.LookVector)>.99999,"Pre-physics write ran ahead of rendered facing")
    end
    check(hub.shieldSteer.stats.physicsCorrections==20,"Physics corrections not observable")
    velocity.VectorVelocity=Vector3.new(0,4,-22)
    hub.shieldSteer:physicsStep(clock+.002)
    check(math.abs(velocity.VectorVelocity.Z+23.1)<.001 and velocity.VectorVelocity.Y==4,
        "Fresh native charged phase or vertical movement was lost")
    hub.scope:destroy()
end)
for _,mode in ipairs({"stop","ended","menu","focus","text","stale","replacement","dead","round","pause","profile"}) do
    scenario("pre-physics lease revoked by "..mode,function()
        local hub,char,root,velocity,data,render,u=rush()
        tick(hub,render) render()
        local a=hub.shieldCharge.rush
        if mode=="stop" then hub.shieldCharge:onStop("wall",char,a.sequence,clock)
        elseif mode=="ended" then a.ended=true
        elseif mode=="menu" then hub.cfg.menuVisible=true
        elseif mode=="focus" then function hub:isFocused() return false end
        elseif mode=="text" then hub.S.Input.GetFocusedTextBox=function() return {} end
        elseif mode=="stale" then clock+=.2
        elseif mode=="replacement" then constraint(root,22)
        elseif mode=="dead" then char.children.Humanoid.Health=0
        elseif mode=="round" then hub.round=false
        elseif mode=="pause" then u[4]=clock
        elseif mode=="profile" then hub.shieldCharge.profileVerified=false end
        local before=data.writes
        hub.shieldSteer:physicsStep(clock+.001)
        check(data.writes==before,"Rejected physics lease wrote native velocity: "..mode)
        hub.scope:destroy()
    end)
end
scenario("pursuit uses observed movement instead of an unrealized speed request",function()
    local hub,char,root,velocity,data,render=rush()
    killer(hub,Vector3.new(0,0,-40),Vector3.new(12,0,0))
    root.AssemblyLinearVelocity=Vector3.new(0,0,-12)
    holdAlt(hub) tick(hub,render)
    check(math.abs(hub.shieldHoming.predictionSpeed-12)<.001,"Pursuit assumed requested 18.19 while physical speed was 12")
    check(math.abs(velocity.VectorVelocity.Magnitude-18.19)<.001,"Physical prediction unnecessarily disabled speed assistance")
    hub.scope:destroy()
end)
scenario("stale replication and position jumps cannot produce a long lead",function()
    local origin=Vector3.new(0,0,0)
    local pos=Vector3.new(0,0,-40)
    local velocity=Vector3.new(12,0,0)
    local sample=ShieldHoming.sampleMotion(nil,pos,velocity,1)
    local age
    sample,age=ShieldHoming.sampleMotion(sample,pos,velocity,1.25)
    check(age>=.249,"Repeated evaluation refreshed stale replication")
    local aim,horizon=ShieldHoming.predict(origin,pos,sample.motion,16,nil,age)
    check(horizon<=.065 and (aim-pos).Magnitude<.8,"Stale target retained a long lead")
    sample=ShieldHoming.sampleMotion(sample,Vector3.new(100,0,-40),velocity,1.27)
    check(sample.motion.Magnitude==0,"Position jump became a predicted running velocity")
    local normal,straight=ShieldHoming.predict(origin,pos,velocity,16,nil,0,Vector3.new(0,0,-1),160)
    local turned,behind=ShieldHoming.predict(origin,pos,velocity,16,nil,0,Vector3.new(0,0,1),160)
    check(behind<straight,"Turn delay did not reduce target lead")
    local slow=ShieldHoming.sampleMotion(nil,pos,Vector3.new(.5,0,0),2)
    for index=1,20 do slow,age=ShieldHoming.sampleMotion(slow,pos+Vector3.new(index*.01,0,0),Vector3.new(.5,0,0),2+index*.02) end
    check(age<.16,"Meaningful accumulated slow movement was marked stale")
end)
scenario("shield-width corridor adjustment preserves speed beside a wall",function()
    local hub,char,root,velocity,data,render=rush()
    killer(hub,Vector3.new(0,0,-30))
    hub.shieldCharge.hitbox.COLLISION_SIZE=Vector3.new(4,4,2)
    local casts=0
    function hub.S.Workspace:Blockcast(frame,size,direction)
        casts+=1 check(size.X==4,"Native shield width not used for path estimate")
        if math.abs(direction.X)<.05 then return {Distance=.7} end
        return nil
    end
    holdAlt(hub) tick(hub,render)
    check(hub.shieldHoming.routeState=="CORRIDOR ADJUSTMENT","Centre ray missed shield-width grazing wall")
    check(hub.shieldCharge.rush.nativeController~=nil,"Route helper discarded native controller")
    check(math.abs(velocity.VectorVelocity.Magnitude-18.19)<.001,"A nearby wall disabled the speed request")
    local before=casts tick(hub,render,.025)
    check(casts==before,"Corridor sweep exceeded its bounded query rate")
    hub.scope:destroy()
end)
scenario("no clear corridor returns manual control while preserving speed",function()
    local hub,char,root,velocity,data,render=rush()
    killer(hub,Vector3.new(0,0,-30))
    hub.shieldCharge.hitbox.COLLISION_SIZE=Vector3.new(4,4,2)
    function hub.S.Workspace:Blockcast() return {Distance=.2} end
    holdAlt(hub) tick(hub,render)
    check(hub.shieldHoming.routeState=="NO CLEAR WIDTH","Blocked shield width was treated as a clear route")
    check(math.abs(velocity.VectorVelocity.Magnitude-18.19)<.001,"Blocked path stopped native/manual motion")
    hub.scope:destroy()
end)
print("VD_RC44_SHIELD="..(failed==0 and "PASS" or "FAIL").." groups="..groups.." failed="..failed.." assertions="..cases)
if failed>0 then error("rc44 shield regressions",0) end

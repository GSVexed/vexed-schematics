local passed,failed=0,0
local function case(name,fn)
    local ok,err=xpcall(fn,function(message) return tostring(message) end)
    if ok then passed+=1 print("PASS "..name)
    else failed+=1 print("FAIL "..name..": "..err) end
end
local function state(extra)
    local s={available=true,height=0,maxHeight=3.5,x=0,z=0,hx=2,hz=2,vx=0,vz=0,delay=.155,
        confidence=.95,history=.3,steadyFor=.2,reversed=false,insideFor=.1,speed=0,
        attacking=false,facing=true,distance=4,relativeClosing=0}
    for key,value in pairs(extra or {}) do s[key]=value end return s
end
local function fixture(distance)
    now=10
    local F={requests={},records={},startCalls=0,down=false,startBehavior="normal",requestCounter=0}
    local world=node("Workspace","Workspace") local players=node("Players","Players")
    local player=node("Player","Local",players) player.role="survivors"
    local killer=node("Player","Killer",players) killer.role="killer"
    local own=node("Model","Survivor",world) local enemy=node("Model","Killer",world)
    local root=node("Part","HumanoidRootPart",own) local eroot=node("Part","HumanoidRootPart",enemy)
    local hum=node("Humanoid","Humanoid",own) node("Humanoid","Humanoid",enemy)
    local script=node("LocalScript","CheckInterractable",own)
    hum.MoveDirection=vec()
    player.Character,killer.Character=own,enemy
    function players:GetPlayers() return {player,killer} end
    function player:GetNetworkPing() return .02 end
    function world:Raycast() return self.rayHit end
    local replicated=node("ReplicatedStorage","ReplicatedStorage")
    local remotes=node("Folder","Remotes",replicated) local folder=node("Folder","Pallet",remotes)
    local reject=node("RemoteEvent","PalletDropEvent",folder)
    local ack=node("RemoteEvent","PalletDropAnim",folder)
    local model=node("Model","Pallet",world) model:SetAttribute("PalletState","Upright")
    local intact=node("Model","Intact",model)
    local point=node("Part","PalletPoint",intact) point.Position=vec(distance or 1,0,0) point.CFrame=cf(point.Position)
    local box=node("Part","hitbox",model) box.Position=vec(0,0,-3) box.CFrame=cf(box.Position) box.Size=vec(6,6,6)
    eroot.Position=vec(0,0,-3) eroot.CFrame=cf(eroot.Position) eroot.CFrame.LookVector=vec(0,0,1)
    local input=node("Input","Input")
    function input:GetFocusedTextBox() return self.text end
    function input:IsMouseButtonPressed(button) return button=="MouseButton1" and F.down or button=="MouseButton2" and F.rmb==true end
    local config={TRAVERSAL_DETECTION_RADIUS=5,PALLET_DROP_LEAD=.15,PALLET_DROP_START_RADIUS=2,PALLET_STUN_ARM=.1}
    local proximity={new=function(ctx)
        return {findBestPalletDropPoint=function(_,radius,preferred)
            local candidate=F.nativePoint or point
            if F.noPoint or model:GetAttribute("PalletState")~="Upright" then return nil end
            local d=(candidate.Position-ctx.humanoidRootPart.Position).Magnitude
            if d<=(radius or 5) then return candidate end
            -- Recovered native code permits a supplied preferred point within
            -- radius+4 even when its initial candidate-radius scan is empty.
            if F.preferredFallback and preferred==candidate and d<=(radius or 5)+4 then return candidate end
            return nil
        end}
    end}
    local actions={startPalletDrop=function(ctx,candidate)
        F.startCalls+=1
        if F.onStart then F.onStart(ctx,candidate) end
        if F.startBehavior=="nothing" then return end
        if F.startBehavior=="error-before" then error("native pre-request failure") end
        if ctx.script:GetAttribute("isDroppingPallet") then return end
        candidate=ctx.proximity:findBestPalletDropPoint(nil,candidate)
        if not candidate then return end
        ctx.script:SetAttribute("isDroppingPallet",true)
        F.requestCounter+=1
        local id="native-"..F.requestCounter
        ctx.script:SetAttribute("PalletDropRequestId",id)
        F.requests[#F.requests+1]={point=candidate,position=ctx.humanoidRootPart.Position,
            movement=ctx.humanoid.MoveDirection,id=id,character=ctx.character}
        if F.startBehavior=="error-after" then error("native animation failure after send") end
        if F.startBehavior=="sync-reject" or F.startBehavior=="sync-reject-clear" then
            reject.OnClientEvent:Fire(id,own)
            if F.startBehavior=="sync-reject-clear" then ctx.script:SetAttribute("PalletDropRequestId",nil) end
        end
    end}
    local hub={S={Players=players,Replicated=replicated,Workspace=world,Input=input},scope=Scope.new(),
        player=player,active=true,cfg={menuVisible=false,assist={pallet=true}},inputBlocked=false}
    function hub:roundActive() return self.round~=false end
    function hub:isFocused() return self.focus~=false end
    function hub:module(name)
        if name=="Survivors.SurvivorActions" then return actions end
        if name=="Survivors.SurvivorProximity" then return proximity end
        if name=="Survivors.SurvivorConfig" then return config end
    end
    function hub:record(kind,data) F.records[#F.records+1]={kind=kind,data=data} end
    function hub:cover() end
    hub.assist={validCharacter=function() return hum.Health>0 and not own:GetAttribute("Dying") and own or nil end}
    hub.assist.controller={character=own,normalWalkSpeed=10.2,runSpeed=17.34,_getSpeedBoost=function() return 1 end}
    -- This models the independent native listener, which clears action state
    -- on a matching refusal. The hub merely observes that result.
    reject.OnClientEvent:Connect(function(id,character)
        if (not character or character==own) and (not id or script:GetAttribute("PalletDropRequestId")==id) then
            script:SetAttribute("isDroppingPallet",false)
        end
    end)
    local pallet=Pallet.mount(hub) hub.pallet=pallet pallet:mountModules()
    F.hub,F.pallet,F.player,F.own,F.enemy,F.root,F.eroot,F.hum,F.script=hub,pallet,player,own,enemy,root,eroot,hum,script
    F.point,F.box,F.model,F.reject,F.ack,F.input,F.world=point,box,model,reject,ack,input,world
    function F:hold(processed)
        self.down=true self.input.InputBegan:Fire({UserInputType="MouseButton1"},processed==true)
    end
    function F:release()
        self.down=false self.input.InputEnded:Fire({UserInputType="MouseButton1"})
    end
    function F:step(dt) now+=dt self.pallet:step(now) end
    function F:moveOwn(position) self.root.Position=position self.root.CFrame=cf(position) end
    function F:moveEnemy(position,velocity)
        self.eroot.Position=position self.eroot.CFrame=cf(position) self.eroot.CFrame.LookVector=vec(0,0,1)
        self.eroot.AssemblyLinearVelocity=velocity or vec()
    end
    function F:close() self.hub.scope:destroy() end
    return F
end

case("recorded rc33 trade still qualifies without a visible attack cue",function()
    local s=state({x=5.087890625,z=.1708984375,vx=-20.559757232666016,vz=-2.2526819705963135,
        hx=2.320035934448242,hz=3.2644855976104736,confidence=.8380007403347036,history=.5,
        speed=20.68280029296875,distance=9.46705150604248,relativeClosing=20.6971435546875,
        delay=.15493300020694734,insideFor=0,attacking=false})
    check(Pallet.decide(s),"Recorded close commitment was lost")
    -- This is a synthetic constant-motion lookback from the recorded state.
    -- It proves a timing-policy change, not what happened in missing frames.
    s.x-=s.vx*.05 s.z-=s.vz*.05 s.distance+=s.relativeClosing*.05
    local drop,reason=Pallet.decide(s)
    check(drop and reason=="committed-closing-early-prearm","Close commitment still waits through the 50-ms lookback")
    s.reversed=true check(not Pallet.decide(s),"Early lead ignored a reversal") s.reversed=false
    s.relativeClosing=-2 check(not Pallet.decide(s),"Early lead accepted retreat") s.relativeClosing=20.697
    s.confidence=.6 check(not Pallet.decide(s),"Early lead ignored uncertainty") s.confidence=.838
    s.steadyFor=.02 check(not Pallet.decide(s),"A fresh unstable heading got early lead")
    s.steadyFor=0/0 check(not Pallet.decide(s),"NaN heading history was treated as absent")
end)

case("recorded distant no-stun rc33 projection waits for commitment",function()
    local s=state({x=6.564453125,z=1.3212890625,vx=-26.7397403717041,vz=-2.124842882156372,
        hx=2.320035934448242,hz=3.2644855976104736,confidence=.9157475154272684,history=.5,
        speed=26.824031829833984,distance=12.766633987426758,relativeClosing=30.569669723510742,
        delay=.176926423964255,insideFor=0,attacking=false})
    local drop,reason=Pallet.decide(s)
    check(not drop and reason=="waiting-for-committed-contact","Distant non-attacking projection still consumes pallet")
    s.attacking=true s.hitTime=.2
    check(Pallet.decide(s),"Observed committed attack was suppressed with distant motion-only prediction")
end)

case("long native windup retains necessary high-latency entry",function()
    check(Pallet.decide(state({x=7,z=-2.1,hx=2.3200359,hz=3.2644856,vx=-17.62695,vz=2.76831,
        delay=.287,confidence=.868,history=.5,speed=17.843,insideFor=0,distance=12})),"Long windup no longer has an entry window")
end)

case("deep close swing can recommit while reversal latch is live",function()
    local s=state({x=0,z=0,hx=2.32,hz=3.26,vx=0,vz=16,confidence=.96,history=.4,steadyFor=.08,
        reversed=true,insideFor=.05,speed=16,attacking=true,distance=4.5,relativeClosing=16,hitTime=0})
    local drop,reason=Pallet.decide(s)
    check(drop and reason=="recommitted-close-attack","A real deep close swing is still suppressed for full reversal latch")
    s.x=2.2 check(not Pallet.decide(s),"Shallow re-entry bypassed feint guard") s.x=0
    s.attacking=false check(not Pallet.decide(s),"Motion alone bypassed reversal guard") s.attacking=true
    s.relativeClosing=-1 check(not Pallet.decide(s),"Retreating close swing bypassed reversal guard")
end)

case("native velocity survives 20-Hz position delivery at 60-Hz decisions",function()
    local F=fixture() local context=F.pallet:context(F.own)
    F:moveEnemy(vec(0,0,-15),vec(0,0,17))
    F.pallet:nearest(context,now)
    local enemy
    for frame=1,18 do
        now+=1/60
        if frame%3==0 then F:moveEnemy(vec(0,0,-15+17*frame/60),vec(0,0,17)) end
        enemy=F.pallet:nearest(context,now)
        if frame>=9 then
            check(near(enemy.velocity.Magnitude,17),"Batched position update fabricated native speed")
            check(enemy.confidence>=.85 and not enemy.reversed,"Batched position update fabricated a brake or feint")
        end
    end
    F:moveEnemy(F.eroot.Position,vec(0,0,-17)) now+=1/60
    enemy=F.pallet:nearest(context,now)
    check(enemy.reversed,"A real native reversal waited for the displacement window")
    F:close()
end)

case("stale positions cannot keep a confident speculative approach",function()
    local F=fixture() local context=F.pallet:context(F.own)
    F:moveEnemy(vec(0,0,-15),vec(0,0,17)) F.pallet:nearest(context,now)
    now+=.08 F:moveEnemy(vec(0,0,-13.64),vec(0,0,17)) F.pallet:nearest(context,now)
    local enemy
    for _=1,12 do now+=1/60 enemy=F.pallet:nearest(context,now) end
    check(enemy.confidence<.72,"Unchanging replicated position retained speculative confidence")
    F:close()
end)

case("position discontinuity resets stale native approach history",function()
    local F=fixture() local context=F.pallet:context(F.own)
    F:moveEnemy(vec(0,0,-15),vec(0,0,17)) F.pallet:nearest(context,now)
    now+=.1 F:moveEnemy(vec(0,0,-13.3),vec(0,0,17)) F.pallet:nearest(context,now)
    now+=1/60 F:moveEnemy(vec(0,0,-3),vec(0,0,17))
    local enemy=F.pallet:nearest(context,now)
    check(enemy.reversed and enemy.confidence<.72 and enemy.history==0,"Position correction inherited a confident old trajectory")
    local estimate=F.pallet:estimate(context,F.point,enemy,now)
    check(estimate and not estimate.drop,"A teleport into the footprint was treated as a committed crossing")
    F:close()
end)

case("processed input and native item locks remain authoritative",function()
    local F=fixture()
    F:hold(true) F:step(.05) check(#F.requests==0,"Processed click armed pallet") F:release()
    F:hold() F.script:SetAttribute("isRepairing",true) F:step(.05) check(#F.requests==0,"Pallet interrupted repair")
    F.script:SetAttribute("isRepairing",false) F.own:SetAttribute("Aiming",true) F:step(.05)
    check(#F.requests==0,"Pallet interrupted aiming") F.own:SetAttribute("Aiming",false)
    F.hub.cfg.menuVisible=true F:step(.05) check(#F.requests==0,"Pallet ran behind menu")
    F.hub.cfg.menuVisible=false F:step(.05) check(#F.requests==1,"Eligible held input never recovered")
    local request=F.requests[1]
    check(request.position==F.root.Position and request.character==F.own and request.movement==F.hum.MoveDirection,"Native request changed real inputs")
    F:close()
end)

case("held camera RMB preserves an eligible LMB pallet action",function()
    local F=fixture()
    F.rmb=true
    F:hold() F:step(.04)
    check(#F.requests==1,"Camera RMB alone incorrectly suppressed the native pallet request")
    F:close()
end)

case("native item override-look still blocks pallet until released",function()
    local F=fixture()
    F.rmb=true
    F.own:SetAttribute("overridelookscript",true)
    F:hold() F:step(.04)
    check(#F.requests==0,"Native item aim was interrupted by auto pallet")
    F.own:SetAttribute("overridelookscript",false)
    F:step(.04)
    check(#F.requests==1,"Native item release did not restore held pallet action")
    F:close()
end)

case("native action completion frees the owner while outcome remains open",function()
    local F=fixture() F:hold() F:step(.04)
    local pending=F.pallet.pending check(pending and F.hub.actionOwner,"No native pallet request")
    F.model:SetAttribute("PalletState","Dropped") F:step(.1)
    F.script:SetAttribute("isDroppingPallet",false) F:step(.4)
    check(F.pallet.pending==pending,"Outcome observation ended with native animation")
    check(F.hub.actionOwner==nil,"Completed native pallet still excludes other actions")
    F.enemy:SetAttribute("IsStunned",true) F:step(.04)
    check(pending.stun and F.pallet.stats.accepted==1,"Independent outcome observation stopped after owner release")
    F:close()
end)

case("outcome completion cannot clear a newer owner token",function()
    local F=fixture() F:hold() F:step(.04)
    F.model:SetAttribute("PalletState","Dropped") F:step(.1)
    local newer={kind="pallet",untilAt=now+5} F.hub.actionOwner=newer
    F.pallet:finishAttempt("observation-complete")
    check(F.hub.actionOwner==newer,"Old outcome cleared a newer owner with the same kind")
    F:close()
end)

case("failed native start cannot clear an unrelated acquired owner",function()
    local F=fixture() F.startBehavior="nothing"
    local newer={kind="parry",untilAt=now+5}
    F.onStart=function() F.hub.actionOwner=newer end
    F:hold() F:step(.04)
    check(F.hub.actionOwner==newer,"Failed pallet start cleared a different action owner")
    F:close()
end)

case("non-started native call recovers once while the button remains held",function()
    local F=fixture() F.startBehavior="nothing" F:hold() F:step(.04)
    check(F.startCalls==1 and #F.requests==0 and not F.pallet.pending,"Failed native action was treated as a request")
    F:step(.1) check(F.startCalls==1,"Transient local failure retried without backoff")
    F.startBehavior="normal" F:step(.3)
    check(F.startCalls==2 and #F.requests==1,"A transient native failure latched off until release")
    F:step(.5) check(#F.requests==1,"Outstanding successful request repeated")
    F:close()
end)

case("repeated native non-start is bounded to two attempts per press",function()
    local F=fixture() F.startBehavior="nothing" F:hold() F:step(.04) F:step(.4) F:step(.4) F:step(3)
    check(F.startCalls==2 and #F.requests==0,"Local failure retry bound was not exactly one recovery attempt")
    F:release() F.startBehavior="normal" F:hold() F:step(.04)
    check(#F.requests==1,"New deliberate press could not retry after bounded local failures")
    F:close()
end)

case("server refusal retries only after corrected geometry in ordinary reach",function()
    local F=fixture() F:hold() F:step(.04)
    local id=F.pallet.pending.id F.reject.OnClientEvent:Fire(id,F.own)
    F:step(1.1) check(#F.requests==1,"Unchanged geometry automatically repeated a rejected request")
    F:moveOwn(vec(.8,0,0)) F:step(.04)
    check(#F.requests==2,"Corrected ordinary-reach geometry stayed latched until release")
    F.reject.OnClientEvent:Fire(F.pallet.pending.id,F.own)
    F:moveOwn(vec(-.8,0,0)) F:step(1.1)
    check(#F.requests==2,"Second rejection started an unbounded geometry retry loop")
    F:close()
end)

case("extended candidate keeps provenance across native preferred-side fallback",function()
    local F=fixture(5.5) F.preferredFallback=true F:hold() F:step(.04)
    check(#F.requests==1 and F.pallet.pending.extraReach,"Native preferred fallback erased extension provenance")
    F.reject.OnClientEvent:Fire(F.pallet.pending.id,F.own)
    check(F.pallet.extensionRejected[F.model],"Rejected extended pallet was not quarantined")
    F:step(1.1) check(#F.requests==1,"Rejected extension repeated while held")
    F:release() F:hold() F:step(.1) check(#F.requests==1,"New press bypassed rejected extension")
    F:moveOwn(vec(1,0,0)) F:step(.1)
    check(#F.requests==2 and not F.pallet.pending.extraReach,"Returning to ordinary reach did not restore native eligibility")
    F:close()
end)

case("one press recovers a rejected extension after returning to normal reach",function()
    local F=fixture(5.5) F:hold() F:step(.04)
    F.reject.OnClientEvent:Fire(F.pallet.pending.id,F.own)
    F:moveOwn(vec(1,0,0)) F:step(1.1)
    check(#F.requests==2 and not F.pallet.pending.extraReach,"Normal-reach recovery still requires an artificial release")
    F:close()
end)

case("post-send native animation error remains one observed request",function()
    local F=fixture() F.startBehavior="error-after" F:hold() F:step(.04)
    check(#F.requests==1 and F.pallet.pending and F.pallet.stats.requests==1,"An already sent native request was discarded on animation error")
    F:step(.5) check(#F.requests==1,"Post-send error retried an outstanding request")
    F.model:SetAttribute("PalletState","Dropped") F:step(.1)
    check(F.pallet.stats.accepted==1,"Post-send server acceptance went unobserved")
    F:close()
end)

case("stale or missing request IDs cannot reject another attempt",function()
    local F=fixture() F:hold() F:step(.04)
    local pending=F.pallet.pending
    F.reject.OnClientEvent:Fire("older-request",F.own)
    F.reject.OnClientEvent:Fire(pending.id,{})
    F.ack.OnClientEvent:Fire(cf(),false,"older-request",F.own)
    check(F.pallet.pending==pending and not pending.animationAck,"Mismatched acknowledgement changed live attempt")
    pending.id=nil F.script:SetAttribute("PalletDropRequestId",nil)
    F.reject.OnClientEvent:Fire(nil,F.own)
    check(F.pallet.pending==pending,"Nil identifiers correlated an unrelated refusal")
    F:close()
end)

case("synchronous matching native refusal is correlated once",function()
    local F=fixture() F.startBehavior="sync-reject" F:hold() F:step(.04)
    check(#F.requests==1 and F.pallet.stats.requests==1 and F.pallet.stats.rejected==1 and not F.pallet.pending,
        "Refusal delivered during native action lost its request identity")
    F:step(1.1) check(#F.requests==1,"Synchronous refusal repeated unchanged geometry")
    F:close()
end)

case("high ping changes bounded timing input instead of clipping at 250ms",function()
    check(math.abs(Pallet.effectivePing(.42,.06)-.48)<.00001,
        "High local latency was silently clipped to the old 250ms budget")
    check(Pallet.effectivePing(.62,.5)==.55,"Unbounded lag jitter requested excessive lead")
    check(Pallet.effectivePing(-1,0)==nil and Pallet.effectivePing(0/0,.1)==nil,
        "Malformed ping input changed timing prediction")
end)

case("observed close swing can prearm despite batched movement at high ping",function()
    local s=state({attacking=true,facing=true,highPing=true,ping=.38,
        x=0,z=-2.6,hx=2,hz=2,vx=0,vz=14,
        pointDistance=2.4,distance=8,confidence=.34,history=.20,
        delay=.52,relativeClosing=12,insideFor=0})
    local drop,reason=Pallet.decide(s)
    check(drop and reason=="latency-swing-prearm",
        "Observed incoming swing was rejected just because velocity was noisy")
    s.attacking=false check(not Pallet.decide(s),"Unobserved motion wasted high-ping pallet")
    s.attacking=true s.facing=false check(not Pallet.decide(s),"Facing away consumed pallet")
    s.facing=true s.distance=15 check(not Pallet.decide(s),"Distant killer consumed pallet")
    s.distance=8 s.pointDistance=8 check(not Pallet.decide(s),"Unreachable point consumed pallet")
    s.pointDistance=2.4 s.reversed=true check(not Pallet.decide(s),"Outside reversal ignored")
    s.reversed=false s.height=5 check(not Pallet.decide(s),"Different floor consumed pallet")
    s.height=0 s.available=false check(not Pallet.decide(s),"Native interaction unavailable")
end)

case("native cleanup after synchronous refusal preserves observed request ID",function()
    local F=fixture() F.startBehavior="sync-reject-clear" F:hold() F:step(.04)
    check(#F.requests==1 and F.pallet.stats.requests==1 and F.pallet.stats.rejected==1 and not F.pallet.pending,
        "Post-refusal attribute cleanup erased a request learned from the matching observer")
    check(F.hub.actionOwner==nil,"Synchronous refusal resurrected its completed owner")
    F:close()
end)

case("solid obstruction and floor difference still veto an opportunity",function()
    local F=fixture() F.world.rayHit={} F:hold() F:step(.04)
    check(#F.requests==0,"Wall obstruction no longer vetoes pallet")
    F.world.rayHit=nil F.point.Position=vec(1,8,0) F.point.CFrame=cf(F.point.Position) F:step(.04)
    check(#F.requests==0,"Different-floor point initiated a native request")
    F:close()
end)

case("rc34 recorded armed 3-stud hit bypasses stale feint veto safely",function()
    local s=state({reversed=true,x=6.2,z=1.5,hx=2,hz=2,
        distance=3,pointDistance=2.2,confidence=.997,history=.3,
        delay=.15,facing=true,attacking=false,relativeClosing=0})
    local drop,reason=Pallet.decide(s)
    check(drop and reason=="close-threat-defensive-block",
        "Recorded close threat still withholds the native defensive drop")
    s.pointDistance=5 check(not Pallet.decide(s),"Distant native side consumed pallet")
    s.pointDistance=2.2 s.distance=5.5 check(not Pallet.decide(s),"Distant killer consumed pallet")
    s.distance=3 s.x=10 check(not Pallet.decide(s),"Nonlocal pallet lane consumed pallet")
    s.x=6.2 s.facing=false check(not Pallet.decide(s),"Nonfacing nonattacker consumed pallet")
    s.facing=true s.confidence=.3 check(not Pallet.decide(s),"Uncertain motion consumed pallet")
    s.confidence=.997 s.delay=.7 check(not Pallet.decide(s),"Slow native windup consumed pallet")
end)

print(string.format("rc34 pallet reliability: %d cases passed, %d failed; %d assertions",passed,failed,count))
if failed>0 then error("Pallet reliability regression failures: "..failed) end

local function chargedFixture()
    local F=fixture() F:begin() F:scan()
    F:advanceTo(F.state.rushStarted.value+1.5)
    check(F.guard() and #F.sent==1,"Actual manual native Charge must occur once")
    return F,F.state.chargeStarted.value
end

case("Charge rechecks the actual timer instead of a latched patch flag",function()
    local F=fixture() F:begin() F:scan()
    local a=F.motion.rush
    check(a.burstPatched==true,"Fixture must first observe a successful native patch")
    debug.setupvalue(F.renderer,12,3)
    F:advanceTo(F.state.rushStarted.value+1.5) check(F.guard(),"Original manual input must still pass")
    check(not a.burstPatchWasReady,"A stale successful patch flag concealed current duration3")
    check(a.burstAtChargeReadback and a.burstAtChargeReadback.burstSeconds==3,
        "Charge must capture the actual current duration")
    check(#F.sent==1,"Readback must not delay or duplicate native Charge") F:close()
end)

case("current desired timer readback does not require a claimed write",function()
    local F=fixture() F:begin() F:scan() local a=F.motion.rush
    a.burstPatched=false a.burstPatchAt=nil
    F:advanceTo(F.state.rushStarted.value+1.5) check(F.guard(),"Original manual input must pass")
    check(a.burstPatchWasReady and a.burstAtChargeReadback.gateClockMatched,
        "Already-desired owned values should be identified by actual readback") F:close()
end)

case("owned renderer stop forwards every argument return and native error",function()
    local F=fixture() F:begin()
    local received,throwError
    local sentinel={native=true}
    local original=nativeClosure(stopConstants,{[2]=F.character,[6]=F.state.active,[21]=F.root},function(_, ...)
        received=table.pack(...)
        if throwError then error(sentinel,0) end
        return "native",nil,sentinel,4
    end)
    debug.setupvalue(F.renderer,3,original) F:scan()
    local wrapper=debug.getupvalue(F.renderer,3)
    check(wrapper~=original,"Owned renderer stop observer was not installed")
    local returned=table.pack(wrapper("charged",true,"extra",nil,5))
    check(received.n==5 and received[1]=="charged" and received[2]==true
        and received[3]=="extra" and received[4]==nil and received[5]==5,"Observer changed native varargs")
    check(returned.n==4 and returned[1]=="native" and returned[2]==nil
        and returned[3]==sentinel and returned[4]==4,"Observer changed native return slots")
    throwError=true
    local ok,err=pcall(wrapper,"wall",false)
    check(not ok and err==sentinel,"Observer swallowed or changed the native error object")
    F:close() check(debug.getupvalue(F.renderer,3)==original,"Unload did not restore own stop observer")
end)

case("install readback failure retains ownership until safe rollback",function()
    local F=fixture() F:begin()
    local original=debug.getupvalue(F.renderer,3)
    local get,set=debug.getupvalue,debug.setupvalue
    local fail=false
    debug.setupvalue=function(fn,index,value)
        set(fn,index,value)
        if fn==F.renderer and index==3 and value~=original then fail=true end
    end
    debug.getupvalue=function(fn,index)
        if fail and fn==F.renderer and index==3 then error("temporary observer readback failure") end
        return get(fn,index)
    end
    local ok,err=pcall(function()
        F:scan()
        check(get(F.renderer,3)~=original,"Fixture did not install before failing readback")
        check(F.motion.rush.stopObserver~=nil,"Failed readback lost wrapper ownership")
        F.motion:onStop("wall",F.character,F.state.sequence.value,clock)
        check(F.motion.rush.stopObserver~=nil,"Failed rollback dropped retry ownership")
        fail=false
        F:close()
        check(get(F.renderer,3)==original,"Owned wrapper survived recovered readback on unload")
    end)
    debug.getupvalue,debug.setupvalue=get,set
    if not ok then F:close() error(err,0) end
end)

case("restore failure is retryable and foreign replacements survive",function()
    local F=fixture() F:begin() F:scan()
    local a=F.motion.rush local original=a.nativeStop.fn
    check(a.stopObserver~=nil,"Owned observer was not installed for restoration testing")
    local get=debug.getupvalue local fail=true
    debug.getupvalue=function(fn,index)
        if fail and fn==F.renderer and index==3 then error("temporary restore failure") end
        return get(fn,index)
    end
    local ok,err=pcall(function()
        F.motion:onStop("wall",F.character,F.state.sequence.value,clock)
        check(a.stopObserver~=nil,"A failed restore lost ownership")
        fail=false F:close()
        check(get(F.renderer,3)==original,"Later unload did not retry the owned wrapper")
    end)
    debug.getupvalue=get
    if not ok then F:close() error(err,0) end
    local G=fixture() G:begin() G:scan()
    local foreign=function() return "foreign" end
    debug.setupvalue(G.renderer,3,foreign) G:close()
    check(debug.getupvalue(G.renderer,3)==foreign,"Unload overwrote a later foreign replacement")
end)

case("an old renderer observer cannot borrow replacement clock readbacks",function()
    local F,charged=chargedFixture() local a=F.motion.rush
    local wrapper=debug.getupvalue(F.renderer,3)
    check(a.stopObserver~=nil,"Owned observer must exist before controller replacement")
    local bindings={}
    for key,value in pairs(introspection[F.renderer].bindings) do bindings[key]=value end
    bindings[11]=cell(charged+.5)
    local replacement=nativeClosure(rendererConstants,bindings,function() end)
    a.stopObserver.restorePending=true
    a.nativeController.fn=replacement
    F:advanceTo(charged+4)
    wrapper("charged",true)
    check(a.localChargedExpiryAt==nil,"Old stop borrowed replacement renderer duration or clock")
    check(not F.state.active.value and #F.stops==1,"Ownership rejection blocked the original native stop") F:close()
end)

case("native local expiry is recorded before an inbound receipt",function()
    local F,charged=chargedFixture()
    F:advanceTo(charged+4) F.renderer(.016)
    local a=F.motion.rush
    check(a.localChargedExpiryAt==clock and near(a.localChargedExpiryAge,4),
        "Native local expiry was not observed before forwarding its stop")
    check(not F.state.active.value and F.velocity.Parent==nil,"Observer prevented original native cleanup")
    F:advanceTo(clock+.08) F:serverStop("charged")
    local status=F.motion:status()
    check(status.stopOrigin=="observed-local-expiry-before-inbound",
        "Inbound receipt lost the earlier local expiry witness")
    check(status.burstEvidence=="local-four-second-phase-expiry-observed",
        "Four-second phase expiry should be distinct from active speed evidence") F:close()
end)

case("late stock three-second expiry never proves a four-second phase",function()
    local F=fixture() F.hub.cfg.assist.shieldMotion=false F.motion.nextModule=0 F.motion:patch(clock)
    F:begin() F:scan() F:advanceTo(F.state.rushStarted.value+1.5)
    check(F.guard(),"Native manual Charge must pass") local charged=F.state.chargeStarted.value
    check(debug.getupvalue(F.renderer,12)==3,"Control renderer must retain its stock3s duration")
    F:advanceTo(charged+4.05) F.renderer(.016) F:serverStop("charged")
    local status=F.motion:status()
    check(status.burstEvidence~="local-four-second-phase-expiry-observed"
        and status.burstEvidence~="local-four-second-expiry-observed",
        "Delayed rendering promoted a native3s deadline into four-second evidence")
    check(status.activeBurstObservedSeconds==nil,"A late callback fabricated physical movement samples") F:close()
end)

case("a late receipt alone is not observed active burst duration",function()
    local F,charged=chargedFixture()
    F:advanceTo(charged+4.1) F:serverStop("charged")
    local status=F.motion:status()
    check(status.extendedBurstCandidates==0 and status.burstEvidence=="receipt-interval-only",
        "Receive latency was promoted into active charged movement")
    check(status.stopOrigin=="inbound-without-observed-local-expiry",
        "Absence of a local witness was promoted into independent server-timer proof") F:close()
end)

case("actual native movement beyond three seconds is bounded evidence",function()
    local F,charged=chargedFixture()
    for i=1,10 do
        F:advanceTo(charged+3+i*.09) F.renderer(.09) F.motion:step(clock)
    end
    local a=F.motion.rush
    check(type(a.activeBurstObservedSeconds)=="number" and a.activeBurstObservedSeconds>=3.8 and a.activeBurstSamplesPast3<=14,
        "Actual native speed22 samples were missing or unbounded")
    F:advanceTo(charged+4) F.renderer(.016) F:serverStop("charged")
    check(F.motion:status().extendedBurstCandidates==1
        and F.motion:status().burstEvidence=="active-burst-near-four-observed",
        "Physical movement evidence was not distinguished from the receipt interval") F:close()
end)

case("replacement constraints and paused frames cannot count as active burst",function()
    local F,charged=chargedFixture()
    F:advanceTo(charged+3.1) F.state.pause.value=clock
    F.root.AssemblyLinearVelocity=Vector3.new(0,0,-22) F.motion:step(clock)
    check(F.motion.rush.activeBurstObservedSeconds==nil,"A native wall pause counted as active burst")
    F.state.pause.value=nil F.velocity:Destroy()
    object("LinearVelocity","RushVelocity",F.root)
    F:advanceTo(charged+3.3) F.motion:step(clock)
    check(F.motion.rush.activeBurstObservedSeconds==nil,"A replacement controller inherited original burst evidence")
    check(not F.motion:status().nativeConstraintAttached,"Cached pointer was mistaken for actual attachment") F:close()
end)

case("a new stop never inherits the previous charged receipt interval",function()
    local F,charged=chargedFixture()
    F:advanceTo(charged+3.075) F:serverStop("charged")
    check(near(F.motion:status().observedBurstSeconds,3.075),"First matched charge interval was lost")
    F:advanceTo(clock+.1) F:begin() F:scan()
    check(F.motion:status().observedBurstSeconds==nil,"New attempt inherited a previous charged interval")
    F:advanceTo(clock+2.5) F:serverStop("killerstun")
    local status=F.motion:status()
    check(status.lastStopReason=="killerstun" and status.observedBurstSeconds==nil
        and status.burstServerObservedSeconds==nil and status.burstEvidence=="unverified",
        "Current killerstun was paired with an earlier charged-stop interval") F:close()
end)

case("settings changed mid-rush apply only after the owned attempt",function()
    local F=fixture() F:begin() F:scan()
    F.hub.cfg.assist.shieldChargeSeconds=2 F.hub.cfg.assist.shieldMotion=false
    F.motion.nextModule=0 F.motion:patch(clock) F:scan()
    check(F.nativeValues.STUN_READY_TIME==3 and F.nativeValues.CHARGE_TIME==4
        and debug.getupvalue(F.guard,5)==1.5 and debug.getupvalue(F.renderer,12)==4,
        "Mid-rush settings rewrote this attempt's selected native timing")
    F:serverStop("wall") F.motion.nextModule=0 F.motion:patch(clock) F:scan()
    check(F.nativeValues.STUN_READY_TIME==3 and debug.getupvalue(F.factory,32)==3,
        "New settings did not apply to the next native factory capture") F:close()
end)

case("active guard without an accepted owned clock rejects prewarm",function()
    local F=fixture()
    F.state.active.value=true F.state.rushStarted.value=clock
    F.hub.heap={F.guard} F:scan()
    check(debug.getupvalue(F.guard,5)==3,"Active unowned guard accepted idle prewarming")
    F:advanceTo(clock+1.5)
    check(not F.guard() and #F.sent==0,"Unowned guard prematurely changed native input behavior") F:close()
end)

case("exact loaded native start prepares config and preserves call contract",function()
    local F=fixture()
    local riot=F.hub.S.Replicated:FindFirstChild("Modules"):FindFirstChild("Items"):FindFirstChild("RiotShield")
    local remotes=F.hub.S.Replicated:FindFirstChild("Remotes"):FindFirstChild("Items"):FindFirstChild("Riot Shield")
    local client=object("ModuleScript","RiotShieldClient",riot)
    local received,throwError local sentinel={nativeStart=true}
    local constants={"STUN_READY_TIME","RAMP_TIME","CHARGE_TIME","CHARGE_EASE_TIME","CharacterAdded",
        "Silenced","Trapped","GetPropertyChangedSignal","Riot Shield"}
    local original=nativeClosure(constants,{[2]=F.hub.S.Players,[3]=F.nativeValues,[10]=F.hub.S.Tween,[13]=F.hub.S.Run,
        [14]=remotes:FindFirstChild("WallContact"),[15]=remotes:FindFirstChild("Charge")},function(_, ...)
        received=table.pack(...)
        check(F.nativeValues.STUN_READY_TIME==3 and F.nativeValues.RAMP_TIME==2,
            "Native constructor must see fast ramp but immutable stock three-second stun indicator")
        if throwError then error(sentinel,0) end
        return "start",nil,sentinel,4
    end)
    local stored={start=original}
    local failRestore=false
    client.nativeValues=setmetatable({}, {
        __index=stored,
        __newindex=function(_,key,value)
            if failRestore and key=="start" and value==original then error("temporary native start restore failure") end
            stored[key]=value
        end,
    })
    local oldApi=F.hub.api
    function F.hub:api(name)
        if name=="getloadedmodules" then return function() return {client} end end
        return oldApi(self,name)
    end
    F.motion.nextStartProbe=0 F.motion.nextModule=0 F.motion:patch(clock)
    check(client.nativeValues.start~=original,"Exact loaded native start preparation was not installed")
    F.hub.cfg.assist.shieldChargeSeconds=2
    local result=table.pack(client.nativeValues.start("arg",nil,3))
    check(received.n==3 and received[1]=="arg" and received[2]==nil and received[3]==3,
        "Start preparation changed original arguments")
    check(result.n==4 and result[1]=="start" and result[2]==nil and result[3]==sentinel and result[4]==4,
        "Start preparation changed original return slots")
    throwError=true local ok,err=pcall(client.nativeValues.start)
    check(not ok and err==sentinel,"Start preparation swallowed a native constructor error")
    failRestore=true F:close()
    check(client.nativeValues.start~=original and F.motion.startPreparation~=nil,
        "Failed start restoration discarded ownership bookkeeping")
    failRestore=false F.motion:restore()
    check(client.nativeValues.start==original and F.motion.startPreparation==nil,
        "Recovered start restoration did not restore the original and release ownership")
end)

print("VD_RC35_SHIELD_TIMING="..(failed==0 and "PASS" or "FAIL")
    .." cases_passed="..passed.." cases_failed="..failed.." assertions="..assertions)
if failed>0 then error("shield timing ownership/evidence regressions",0) end

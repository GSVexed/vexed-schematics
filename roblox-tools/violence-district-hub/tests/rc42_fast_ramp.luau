-- Independent rc42 native startup-ramp and early-boost evidence tests.
-- Executes the real shieldmotion.luau inside the native RiotShieldClient fixture.
case("quick startup changes the actual native factory and renderer, not just a UI number",function()
    local F=fixture()
    F.hub.cfg.assist.shieldMotion=false
    F.motion.nextModule=0 F.motion:patch(clock)
    check(F.nativeValues.RAMP_TIME==2 and F.nativeValues.CHARGE_TIME==3,
        "Independent two-second ramp incorrectly changed charged duration")
    F:scan()
    check(near(debug.getupvalue(F.factory,10),2),
        "The native factory still captures the original four-second ramp")
    local a=F:begin()
    F:scan()
    check(near(debug.getupvalue(F.renderer,8),2),
        "The new renderer did not inherit the native factory's two-second acceleration")
    local began=F.state.rushStarted.value
    F:advanceTo(began+.5) F.renderer(.05) F.motion:step(clock)
    check(near(F.root.AssemblyLinearVelocity.Magnitude,11.75),
        "Physical native 0.5s acceleration does not match two-second ramp")
    F:advanceTo(began+1) F.renderer(.05) F.motion:step(clock)
    check(near(F.root.AssemblyLinearVelocity.Magnitude,13.5),
        "Physical native 1.0s acceleration was not faster than prior ramp")
    F:advanceTo(began+2) F.renderer(.05) F.motion:step(clock)
    check(near(F.root.AssemblyLinearVelocity.Magnitude,17),
        "Native ramp did not reach its normal full speed by two seconds")
    check((a.rampSamples or 0)>=2,"Bounded ramp physical observer missed active acceleration")
    check(a.lastRampReadback==2,"Native ramp readback did not track the factory value")
    local seen=false
    for _,event in ipairs(F.events) do
        if event.kind=="shield.ramp-speed-sample" then
            seen=true
            check(event.data.serverSpeedAcceptance=="unknown",
                "Client speed was misclassified as independently server accepted")
        end
    end
    check(seen,"No native physical speed evidence recorded")
    F:close()
end)

case("custom 1.6-second ramp is independent from the early Charge and burst duration",function()
    local F=fixture()
    F.hub.cfg.assist.shieldRampSeconds=1.6
    F.hub.cfg.assist.shieldMotion=false
    F.motion.nextModule=0 F.motion:patch(clock) F:scan()
    check(near(F.nativeValues.RAMP_TIME,1.6)
        and F.nativeValues.STUN_READY_TIME==3 and F.nativeValues.CHARGE_TIME==3,
        "Separately configured acceleration changed other timing fields")
    local a=F:begin() F:scan()
    check(near(debug.getupvalue(F.renderer,8),1.6),"Custom 1.6s factory copy was lost")
    F:advanceTo(F.state.rushStarted.value+1.6)
    F.renderer(.03)
    check(near(F.root.AssemblyLinearVelocity.Magnitude,17),
        "Custom 1.6s local ramp failed to reach native full speed")
    F:close()
end)

case("disabling startup acceleration does not disable the separate charged timer",function()
    local F=fixture()
    F.hub.cfg.assist.shieldFastRamp=false
    F.hub.cfg.assist.shieldMotion=true
    F.motion.nextModule=0 F.motion:patch(clock) F:scan()
    check(F.nativeValues.RAMP_TIME==4 and F.nativeValues.CHARGE_TIME==4,
        "Fast ramp OFF unexpectedly turned the charged duration OFF or retained ramp")
    F:begin() F:scan()
    check(debug.getupvalue(F.renderer,8)==4
        and debug.getupvalue(F.renderer,12)==4,
        "Native independent ramp/charged factory values were coupled")
    F:close()
end)

case("early manual boost changes client physics but cannot fabricate a server stun",function()
    local F=fixture({strictServer=true})
    F.hub.cfg.assist.shieldBoostAfterRamp=true
    F.hub.cfg.assist.shieldMotion=false
    F.motion.nextModule=0 F.motion:patch(clock) F:scan()
    local a=F:begin() F:scan()
    local began=F.state.rushStarted.value
    F:advanceTo(began+2)
    F.renderer(.05) F.motion:step(clock)
    check(F.root.AssemblyLinearVelocity.Magnitude>16.9,
        "The native normal rush is not near full speed when boost becomes available")
    check(F.guard() and #F.sent==1,
        "Manual native boost cannot be triggered when native two-second ramp completes")
    check(F.nativeValues.STUN_READY_TIME==3,"Manual boost changed native stun cue")
    check(F.serverChargeStarted==nil and F.serverStuns==0,
        "A server-rejected early Charge was wrongly labelled accepted")
    F:advanceTo(began+2.65) F.renderer(.05) F.motion:step(clock)
    check(F.root.AssemblyLinearVelocity.Magnitude>=21.9,
        "Native physical charged phase did not start after manual Charge")
    check((a.boostSamples or 0)>=1,"No bounded boost onset physical evidence was recorded")
    check(not F:strictContact() and F.serverStuns==0,
        "A faster local ramp bypassed the independent three-second stun gate")
    F:advanceTo(began+3.01) F.renderer(.05)
    check(F:strictContact() and F.serverStuns==1,
        "The model server must retain the original three-second requirement")
    F:close()
end)

case("verified native startup animations speed up subtly then restore at wall stop",function()
    local F=fixture() F:scan()
    local a=F:begin() F:scan()
    F:advanceTo(F.state.rushStarted.value+.15) F.renderer(.02) F.motion:step(clock)
    check(a.nativeStartupTracks==F.nativeTracks,"Native exact factory animation table not bound")
    check(near(F.nativeTracks.startup.Speed,1.12)
        and near(F.nativeTracks.transition.Speed,1.12),
        "Startup/transition track playback was not subtly accelerated")
    check((a.startupTrackEditCount or 0)==2 and F.nativeValues.STUN_READY_TIME==3,
        "Animation speed and stock 3s stun readiness became conflated")
    F:serverStop("wall")
    check(near(F.nativeTracks.startup.Speed,1) and near(F.nativeTracks.transition.Speed,1),
        "Matched server stop did not restore the exact original playback speeds")
    F:close()
end)

case("outgoing rush is never accelerated after a native wall stop",function()
    local F=fixture()
    F:scan() local a=F:begin() F:scan()
    F:advanceTo(F.state.rushStarted.value+.5) F.renderer(.02) F.motion:step(clock)
    local before=(a.rampSamples or 0)
    F:serverStop("wall")
    F:advanceTo(clock+.7) F.motion:step(clock)
    check((a.rampSamples or 0)==before,"Wall-stopped attempt recorded new acceleration")
    local rollup=false
    for _,ev in ipairs(F.events) do
        if ev.kind=="shield.ramp-outcome" then
            check(ev.data.serverStopReason=="wall" and ev.data.serverStunReceipt==false,
                "Wall stop was misclassified as a successful killer stun")
            rollup=true
        end
    end
    check(rollup,"Native wall stop did not receive its bounded acceleration outcome")
    F:close()
end)

print(string.format("VD_RC42_FAST_RAMP=%s cases_passed=%d cases_failed=%d assertions=%d",
    failed==0 and "PASS" or "FAIL",passed,failed,assertions))
if failed>0 then error("Native fast-start shield ramp regressions: "..failed) end

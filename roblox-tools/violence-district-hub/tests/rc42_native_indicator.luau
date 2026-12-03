-- Standalone rc.42 native-indicator launch and bounded visual evidence.
-- @INDICATOR_FIXTURE@
case("native stun-ready indicator stays three seconds even when boost input is early",function()
    local F=fixture()
    F:scan()
    local wrapped=debug.getupvalue(F.factory,9)
    check(wrapped~=F.indicator,"Exact factory did not prepare native indicator before launch")
    local a=F:begin()
    check(a.indicatorLaunchMatched and a.indicatorOriginal==F.indicator,
        "Exact native stock stun indicator callback was not launched")
    check(near(a.indicatorLaunchSeconds,3),
        "Stock native UIGradient duration was shortened to boost timing")
    local began=F.state.rushStarted.value
    F:advanceTo(began+2.99)
    for _,c in ipairs(F.cues) do
        check(c.kind~="indicator","Native UIGradient completed early")
    end
    F:advanceTo(began+3)
    local count=0
    for _,c in ipairs(F.cues) do if c.kind=="indicator" then count+=1 end end
    check(count==1,"Native original stun indicator did not complete at stock three seconds")
    check(#F.sent==0 and F.serverStuns==0,"Native indicator fabricated a Charge or server stun")
    F:close()
end)

case("native indicator launches before RushResult and preserves its exact request",function()
    local F=fixture()
    F:scan()
    F.state.sequence.value+=1
    local sequence=F.state.sequence.value
    F.motion:onOutgoing("rush",{F.character,sequence})
    local a=F.motion.rush
    check(a and a.requestAt and not a.ackAt,"Pre-ack request was not owned")
    F.startAnims()
    F.factory() -- actual RiotShieldClient calls indicator before result ack
    check(a.indicatorLaunchPreAck and a.indicatorLaunchMatched,
        "Pre-ack native indicator launch was silently discarded")
    check(near(a.indicatorLaunchSeconds,3),"Pre-ack stun cue was not stock three seconds")
    F.motion:onResult(true,50,F.character,sequence,clock)
    check(F.motion.rush==a and a.ackAt and a.indicatorLaunchMatched
        and a.indicatorLaunchPreAck,"Acknowledgement lost exact native indicator evidence")
    local count=0
    for _,event in ipairs(F.events) do
        if event.kind=="shield.native-indicator-launched" then
            count+=1
            check(event.data.attempt==a.id and event.data.beforeServerAck
                and event.data.attemptOwned,"Pre-ack native launch was attributed to wrong rush")
        end
    end
    check(count==1,"Same native callback was counted more than once")
    F:close()
end)

case("custom boost input at 2.2s cannot shorten native three-second stun cue",function()
    local F=fixture()
    F.hub.cfg.assist.shieldChargeSeconds=2.2
    F.motion.nextModule=0 F.motion:patch(clock)
    F:scan()
    local a=F:begin()
    F:scan() -- guard binds to the actual newly accepted native rush clock
    check(a.indicatorLaunchMatched and near(a.indicatorLaunchSeconds,3),
        "Custom boost timing was allowed to shorten native stun indicator")
    local began=F.state.rushStarted.value
    F:advanceTo(began+2.19)
    check(not F.guard(),"Manual boost became ready before custom 2.2-second gate")
    F:advanceTo(began+2.21) -- avoid binary-float underflow at 2.2 boundary
    check(F.guard(),"Manual native boost did not become ready within 0.01s of custom 2.2s gate")
    local ready=false for _,c in ipairs(F.cues) do ready=ready or c.kind=="indicator" end
    check(not ready,"Native stun cue incorrectly followed the earlier boost input")
    F:advanceTo(began+3.0)
    for _,c in ipairs(F.cues) do ready=ready or c.kind=="indicator" end
    check(ready,"Real native stun cue did not complete at three seconds")
    F:close()
end)

case("native cue observation is bounded and cannot assert a drawn gradient or server stun",function()
    local F=fixture() F:scan() local a=F:begin()
    F.motion:observeNativeIndicator(clock)
    check(F.motion.nativeIndicatorSamples==1,"First native cue evidence sample missing")
    for _=1,100 do
        clock+=.08 F.motion:observeNativeIndicator(clock)
    end
    check(F.motion.nativeIndicatorSamples<=22,"Indicator polling is an unbounded recorder flood")
    check(F.motion.nativeIndicatorGradientSamples==0,
        "Missing actual UIGradient was guessed as a verified pixel")
    local saw=false
    for _,ev in ipairs(F.events) do
        if ev.kind=="shield.native-indicator-visual-sample" then
            saw=true
            check(ev.data.note:find("server stun unverified",1,true)~=nil,
                "Client UI sample was mislabelled as a server stun")
        end
    end
    check(saw and F.motion.serverStunCount==0,"Indicator observation fabricated stun outcome")
    F:close()
end)

case("a foreign factory identity is never silently instrumented or marked synchronized",function()
    local F=fixture()
    debug.setupvalue(F.factory,25,{})
    F:scan()
    check(debug.getupvalue(F.factory,9)==F.indicator,
        "Foreign factory unexpectedly had its indicator callback replaced")
    local a=F:begin()
    check(not a.indicatorLaunchMatched and F.motion.nativeIndicatorInvocations==0,
        "Foreign identity fabricated a native indicator match")
    F:close()
end)

case("unload restores native indicator factory and original duration exactly",function()
    local F=fixture()
    F:scan()
    check(debug.getupvalue(F.factory,9)~=F.indicator,"Fixture factory was not prepared")
    F:begin()
    F:close()
    check(debug.getupvalue(F.factory,9)==F.indicator,
        "Native factory indicator callback not restored")
    check(near(debug.getupvalue(F.indicator,5),3),
        "Original native cue duration remained overridden after unload")
end)

case("strict independent server still rejects early contact despite synchronized native HUD",function()
    local F=fixture({strictServer=true})
    F:scan()
    local a=F:begin()
    check(a.indicatorLaunchMatched,"Native visual is not locally synchronized")
    F:advanceTo(F.state.rushStarted.value+1.5)
    check(F.guard(),"Local native early Charge remains manual and available")
    check(F.serverChargeStarted==nil and F.serverStuns==0,
        "Client indicator falsely changed independent server acceptance")
    check(not F:strictContact(),"Indicator fabricated server hit authority")
    F:close()
end)

print(string.format("VD_RC42_NATIVE_INDICATOR=%s cases_passed=%d cases_failed=%d assertions=%d",
    failed==0 and "PASS" or "FAIL",passed,failed,assertions))
if failed>0 then error("Native indicator regressions: "..failed) end

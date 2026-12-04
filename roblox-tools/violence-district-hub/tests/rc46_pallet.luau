case("recorded low-confidence occupied footprint requests before the recorded late trade",function()
    local s=state({x=1.60693359375,z=-.736572265625,hx=2.320035934448242,hz=3.2644855976104736,
        vx=-26.77596,vz=1.21456,delay=.1500076383,confidence=.1,history=.5,steadyFor=0,
        reversed=false,insideFor=.0548761,speed=26.80349,attacking=false,facing=true,
        distance=6.5323767,pointDistance=1.8380868,relativeClosing=31.754356,height=.89999})
    local drop,reason=Pallet.decide(s)
    check(drop and reason=="observed-close-occupancy-block","Observed occupancy still waits for an artificial zero-velocity frame")
    s.insideFor=.01 check(not Pallet.decide(s),"One uncertain packet consumed pallet")
    s.insideFor=.06 s.pointDistance=6 check(not Pallet.decide(s),"Unreachable side bypassed occupancy guard")
    s.pointDistance=2 s.height=5 check(not Pallet.decide(s),"Other floor bypassed occupancy guard")
    s.height=1 s.obstructed=true check(not Pallet.decide(s),"Wall bypassed occupancy guard")
end)
case("bounded close defensive block survives stale reversal without a visible swing",function()
    local s=state({x=4.5,z=1,hx=2.32,hz=3.26,vx=0,vz=0,delay=.197,confidence=.4,
        history=.5,steadyFor=0,reversed=true,insideFor=0,speed=0,attacking=false,facing=true,
        distance=5.23,pointDistance=2,relativeClosing=-12})
    check(Pallet.decide(s),"Close native defensive drop still suppressed by stale feint")
    s.distance=8 check(not Pallet.decide(s),"Distant bait used close fallback")
    s.distance=5.23 s.x=8 check(not Pallet.decide(s),"Outside pallet neighborhood used close fallback")
    s.x=4.5 s.facing=false check(not Pallet.decide(s),"Facing-away bait consumed pallet")
end)
case("zero native velocity retains replicated walking between packets",function()
    check(type(Pallet.motion)=="function","Position-sample tracker missing")
    local old
    for frame=0,60 do
        local t=10+frame/60
        local z=math.floor(frame/3)*3/60*18
        old=Pallet.motion(old,vec(0,0,z),vec(),t)
        if frame>=18 then
            check(old.velocity.Magnitude>=12 and old.velocity.Magnitude<=28,"Packet gap fabricated stationary or impossible motion")
            check(old.confidence>=.72 and not old.reversed,"Steady replicated approach lost confidence")
        end
    end
end)
case("contradictory constant native direction yields to observed travel",function()
    check(type(Pallet.motion)=="function","Position-sample tracker missing")
    local old
    for frame=0,60 do
        old=Pallet.motion(old,vec(0,0,math.floor(frame/3)*.9),vec(-20,0,-.27),20+frame/60)
        if frame>=24 then
            check(old.velocity.Z>10 and math.abs(old.velocity.X)<.1,"Stale native vector won over real position")
            check(not old.reversed and old.confidence>=.72,"Stale unchanged vector manufactured repeated feints")
        end
    end
end)
case("stopped replicated actor loses projected motion despite stale native speed",function()
    check(type(Pallet.motion)=="function","Position-sample tracker missing")
    local old
    for frame=0,60 do old=Pallet.motion(old,vec(0,0,math.min(frame,30)*.3),vec(0,0,18),30+frame/60) end
    check(old.velocity.Magnitude<.1,"Stationary actor kept stale native approach")
end)
case("true position reversal and discontinuity revoke speculative confidence",function()
    check(type(Pallet.motion)=="function","Position-sample tracker missing")
    local old
    for frame=0,30 do old=Pallet.motion(old,vec(0,0,frame*.3),vec(),40+frame/60) end
    local reversed=false
    for frame=31,43 do
        old=Pallet.motion(old,vec(0,0,9-(frame-30)*.3),vec(),40+frame/60)
        reversed=reversed or old.reversed
    end
    check(reversed,"Real backstep did not revoke trajectory")
    old=Pallet.motion(old,vec(60,0,60),vec(0,0,18),40+44/60)
    check(old.history==0 and old.confidence==.1 and old.reversed,"Teleport reused previous chase history")
end)
case("mounted predictor dispatches once and preserves native request ownership",function()
    local F=fixture() F:hold()
    for i=1,12 do F:step(1/60) end
    check(#F.requests==1 and F.startCalls==1,"Native contract issued missing/duplicate request")
    local a=F.pallet.pending
    check(a and a.id==F.requests[1].id and F.hub.actionOwner==a.owner,"Native request identity/owner lost")
    F:close()
end)
print(string.format("VD_RC46_PALLET=%s cases_passed=%d cases_failed=%d",failed==0 and "PASS" or "FAIL",passed,failed))
if failed>0 then error("rc46 pallet regressions",0) end

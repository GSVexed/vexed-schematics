local groups,failed=0,0
local function scenario(label,fn)
    groups+=1 local ok,err=pcall(fn)
    if not ok then failed+=1 print("FAIL "..label..": "..tostring(err)) end
end
scenario("arrival includes remaining acceleration and measured speed",function()
    local fresh=Guide.arrival(30,0,0,2,nil,1,160)
    local mature=Guide.arrival(30,0,3,2,17,1,160)
    local measured=Guide.arrival(30,0,3,2,16.4,1,160)
    check(fresh and mature and measured and fresh>mature and measured>mature,
        "Arrival assumed requested speed before acceleration or ignored physical shortfall")
    local turning=Guide.arrival(30,0,3,2,17,-1,160)
    check(turning>mature,"Facing away did not account for a bounded turn")
    check(Guide.arrival(30,8,3,2,17,1,160)>mature,"Moving-away target did not delay contact")
    check(Guide.arrival(100,24,3,2,16.4,1,160)==nil,"Uncatchable target received an exact arrival time")
    check(Guide.arrival(0/0,0,0,2,nil,1,160)==nil,"NaN route received ETA")
end)
scenario("native pickup track remaining time uses actual playback rate",function()
    killerChar.attributes.killercarry=123 track.IsPlaying=true track.Speed=2
    track.Animation.AnimationId="rbxassetid://123" track.Length=3 track.TimePosition=1
    local seen,left=Guide.pickup(killerChar)
    check(seen and math.abs(left-1)<.001,"Pickup window did not use (Length-TimePosition)/Speed")
    track.Length=0 seen,left=Guide.pickup(killerChar)
    check(seen and left==nil,"Unloaded track invented a pickup duration")
    track.Length=3 track.TimePosition=4 seen,left=Guide.pickup(killerChar)
    check(seen and left==nil,"Invalid playback position invented a pickup countdown")
    track.Speed=0 check(not Guide.pickup(killerChar),"Paused pickup counted down")
end)
scenario("live guidance follows measured normal rush and separates pickup window",function()
    vector.__index=function(v,k)
        if k=="Magnitude" then return math.sqrt(v.X*v.X+v.Y*v.Y+v.Z*v.Z) end
        if k=="Unit" then return v/v.Magnitude end
        if k=="Dot" then return function(a,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end end
    end
    node("Model","Riot Shield",character)
    root.CFrame={LookVector=vec(1,0,0)} root.AssemblyLinearVelocity=vec(16.4,0,0)
    body.attributes.IsCarried=true killerChar.attributes.IsCarrying=true
    track.IsPlaying=true track.Speed=1 track.Length=3 track.TimePosition=2
    guide:mountModule()
    hub.shieldCharge.rush={character=character,ackAt=1,ended=false,target=1.5}
    function hub.shieldCharge:readNativeTiming() return {rushAge=2.5} end
    guide:step(2.5)
    check(guide.eta and guide.arrivalBasis=="observed-speed-and-native-ramp","Live guide did not integrate measured active rush")
    check(guide.pickupRemaining==1 and guide:status().serverConfirmed==false,"Pickup estimate became server stun/save proof")
    check(guide.gui.Adornee==killerRoot,"Pickup guidance lost actual carrier attachment")
end)
print("VD_RC44_GUIDE="..(failed==0 and "PASS" or "FAIL").." groups="..groups.." failed="..failed.." assertions="..count)
if failed>0 then error("rc44 guide regressions",0) end

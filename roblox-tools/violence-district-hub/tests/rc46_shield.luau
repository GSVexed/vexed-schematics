local passed,failed=0,0
local function test(name,fn)
 local ok,err=pcall(fn)
 if ok then passed+=1 print("PASS "..name) else failed+=1 print("FAIL "..name..": "..tostring(err)) end
end
test("pickup shorter than three seconds requires earlier precharge",function()
 check(type(Guide.pickupWindow)=="function","Pickup counterplay clock missing")
 local state,deficit,ready=Guide.pickupWindow(2.5,nil,nil,.015)
 check(state=="PRECHARGE NEEDED" and math.abs(deficit-.635)<.001 and ready==3,"Late pickup cue pretends to beat native readiness")
end)
test("precharged rush can fit observed pickup but contact remains necessary",function()
 local state,slack,ready=Guide.pickupWindow(1.4,2,.6,.015)
 check(state=="CONTACT WINDOW ESTIMATE" and slack>.2 and ready==1,"Precharged feasible approach misclassified")
 state=Guide.pickupWindow(1.4,2,2,.015)
 check(state=="PRECHARGE NEEDED","Distant contact got false ready window")
end)
test("unknown and invalid animation clocks never invent a save timer",function()
 for _,v in ipairs({0/0,-1,20}) do check(Guide.pickupWindow(v,4,0,.02)=="UNKNOWN","Invalid pickup length accepted") end
 check(Guide.pickupWindow(nil,4,0,.02)=="UNKNOWN","Unloaded animation got precise countdown")
end)
test("real pickup can be linked before carrying weld and ambiguous bodies stay excluded",function()
 local target={character=body,root=bodyRoot,kind="BODY"}
 body.attributes.IsCarried=nil bodyRoot.joints={} killerRoot.Position=vec(12,0,0)
 otherRoot.Position=vec(80,0,0) track.IsPlaying=true track.Speed=1 track.Length=2.5 track.TimePosition=.5
 local found,left=Guide.nearbyPickup(target,carriers,{target})
 check(found==carriers[1] and left==2,"Native pickup requires a late carry flag or weld")
 local second={character=body2,root=bodyRoot2,kind="BODY"} bodyRoot2.Position=vec(14,0,0)
 check(Guide.nearbyPickup(target,carriers,{target,second})==nil,"Ambiguous nearby bodies guessed")
 bodyRoot2.Position=vec(40,0,0)
 track.IsPlaying=false check(Guide.nearbyPickup(target,carriers,{target})==nil,"Unobserved proximity became actual pickup")
end)
print(string.format("VD_RC46_SHIELD=%s cases_passed=%d cases_failed=%d",failed==0 and "PASS" or "FAIL",passed,failed))
if failed>0 then error("rc46 shield regressions",0) end

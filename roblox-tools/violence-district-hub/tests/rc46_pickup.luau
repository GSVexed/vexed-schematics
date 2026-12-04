test("pickup HUD distinguishes too-late start from precharged opportunity",function()
    local F,h,cue,animator,step,track=setup()
    h.shieldGuide={pickupWindow=function() return "PRECHARGE NEEDED",.8,3,0 end}
    local t=track() animator.tracks={t} animator.AnimationPlayed:Fire(t) step()
    expect(cue.label.Text:find("PICKUP MAY FINISH FIRST",1,true),"Pickup cue still encourages a too-late start")
    h.shieldGuide.pickupWindow=function() return "READY WINDOW ESTIMATE",.3,0,3 end
    step() expect(cue.label.Text:find("contact still required",1,true),"Ready cue falsely guarantees a save")
    h.scope:destroy()
end)
test("carry and immediate drop transitions are observed without claiming a save",function()
    local F,h,cue,animator,step,track=setup()
    local t=track() animator.tracks={t} animator.AnimationPlayed:Fire(t) step()
    F.enemy:SetAttribute("IsCarrying",true) step()
    t.IsPlaying=false t.Stopped:Fire()
    F.enemy:SetAttribute("IsCarrying",false) step()
    local count=0
    for _,e in ipairs(h.events) do
        if e.kind=="shield.pickup-carry-transition" then
            count+=1 expect(e.data.saveConfirmed==false and e.data.secondsSincePickupObserved>=0,"Carry transition fabricated personal save attribution")
        end
    end
    expect(count==2,"Pickup/drop counterplay transitions were lost")
    h.scope:destroy()
end)
print(string.format("VD_RC46_PICKUP=%s cases_passed=%d cases_failed=%d assertions=%d",failed==0 and "PASS" or "FAIL",passed,failed,assertions))
if failed>0 then error("rc46 pickup regressions",0) end

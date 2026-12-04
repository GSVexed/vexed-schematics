local Config=assert(loadstring(CONFIG))()
local Scope=assert(loadstring(SCOPE))()
local passed,failed,assertions=0,0,0
local function expect(value,why) assertions+=1 assert(value,why) end
local function test(label,fn)
    local ok,err=pcall(fn)
    if ok then passed+=1 print("PASS "..label) else failed+=1 print("FAIL "..label..": "..tostring(err)) end
end
local function setup()
    local F=fixture()
    F.env.Rules=assert(F.env.loadstring(RULES))()
    local Pickup=assert(F.env.loadstring(PICKUP))()
    local hub={active=true,isRound=true,focused=true,player=F.player,scope=Scope.new(),cfg=Config.defaults(),
        S={Players=F.services.Players,Workspace=F.services.Workspace},events={}}
    function hub:roundActive() return self.isRound end
    function hub:isFocused() return self.focused end
    function hub:record(kind,data) self.events[#self.events+1]={kind=kind,data=data} end
    local shield=F.create("Model","Riot Shield",F.character)
    local animator=F.create("Animator","Animator",F.enemy:FindFirstChildOfClass("Humanoid"))
    animator.tracks={}
    function animator:GetPlayingAnimationTracks() return self.tracks end
    F.enemy:SetAttribute("killercarry",123)
    local cue=Pickup.mount(hub)
    local function step(dt) F.time+=dt or .11 cue:step(F.time) end
    local function track(extra)
        local t={IsPlaying=true,Looped=false,Speed=1,TimePosition=0,Length=2.8,
            Animation={AnimationId="rbxassetid://123"},Stopped=signal()}
        for k,v in pairs(extra or {}) do t[k]=v end return t
    end
    step()
    return F,hub,cue,animator,step,track,shield
end
test("matching pickup warns before IsCarrying and without a body link",function()
    local F,h,cue,animator,step,track=setup()
    F.enemy:SetAttribute("IsCarrying",false)
    local t=track() animator.tracks={t} animator.AnimationPlayed:Fire(t)
    expect(cue.count==1,"AnimationPlayed did not observe pickup immediately")
    step(.01)
    expect(cue.state=="PICKUP OBSERVED" and cue.gui.Enabled,"Pickup cue waited for IsCarrying/body attachment")
    expect(cue.label.Text:find("KILLER PICKING UP",1,true)~=nil,"Pickup alert text missing")
    expect(math.abs(cue.remaining-2.8)<.001,"Actual pickup length was not used")
    h.scope:destroy()
end)
test("backfill catches late observation without repeating an ongoing pickup",function()
    local F,h,cue,animator,step,track=setup()
    local t=track({TimePosition=1,Speed=2}) animator.tracks={t}
    step() expect(cue.count==1 and math.abs(cue.remaining-.9)<.001,"Late pickup/backfill timing is wrong")
    for _=1,20 do step() end
    expect(cue.count==1,"An ongoing pickup generated duplicate start alerts")
    h.scope:destroy()
end)
test("wrong, looping, paused and non-killer tracks do not trigger the cue",function()
    local F,h,cue,animator,step,track=setup()
    for _,t in ipairs({track({Animation={AnimationId="rbxassetid://999"}}),track({Looped=true}),track({Speed=0}),track({IsPlaying=false})}) do
        animator.tracks={t} animator.AnimationPlayed:Fire(t) step()
        expect(cue.count==0,"Unrelated/looping/paused track triggered pickup alert")
    end
    F.killer.attributes.RankedRole="Survivor" F.killer.Team={Name="Survivors"}
    local t=track() animator.tracks={t} animator.AnimationPlayed:Fire(t) step(.3)
    expect(cue.count==0,"Survivor animation was interpreted as killer pickup")
    h.scope:destroy()
end)
test("native stop dismisses immediately and a fresh replay can alert again",function()
    local F,h,cue,animator,step,track=setup()
    local t=track() animator.tracks={t} animator.AnimationPlayed:Fire(t) step()
    t.IsPlaying=false t.Stopped:Fire()
    expect(not cue.gui.Enabled and not cue.selected,"Stopped pickup left a stale warning")
    t.IsPlaying=true t.TimePosition=0 animator.AnimationPlayed:Fire(t) step()
    expect(cue.count==2 and cue.gui.Enabled,"A real replay of the same AnimationTrack was suppressed")
    h.scope:destroy()
end)
test("unknown length shows observation without an invented countdown",function()
    local F,h,cue,animator,step,track=setup()
    local t=track({Length=0}) animator.tracks={t} animator.AnimationPlayed:Fire(t) step()
    expect(cue.remaining==nil and cue.label.Text:find("Pickup animation observed",1,true),"Unloaded track invented a countdown")
    expect(cue:status().serverSaveConfirmed==false,"Client pickup observation became server save proof")
    h.scope:destroy()
end)
test("timeout does not repeatedly resurrect a stale still-playing track",function()
    local F,h,cue,animator,step,track=setup()
    local t=track() animator.tracks={t} animator.AnimationPlayed:Fire(t) step()
    step(8.1) expect(not cue.selected,"Stale pickup never expired")
    for _=1,4 do step() end expect(cue.count==1 and not cue.selected,"Stale backfill resurrected a timed-out pickup")
    h.scope:destroy()
end)
for _,mode in ipairs({"disabled","dead","round","shield","character","range"}) do
    test("cue clears on "..mode,function()
        local F,h,cue,animator,step,track,shield=setup()
        local t=track() animator.tracks={t} animator.AnimationPlayed:Fire(t) step()
        if mode=="disabled" then h.cfg.assist.shieldGuide=false
        elseif mode=="dead" then F.enemy:FindFirstChildOfClass("Humanoid").Health=0
        elseif mode=="round" then h.isRound=false
        elseif mode=="shield" then shield:Destroy()
        elseif mode=="character" then F.killer.Character=nil
        elseif mode=="range" then F.enemy.PrimaryPart.CFrame=cf(1000,0,0) end
        step(.3) expect(not cue.selected and not cue.gui.Enabled,"Unavailable pickup retained warning: "..mode)
        h.scope:destroy()
    end)
end
test("unload removes the HUD and disables every animation callback",function()
    local F,h,cue,animator,step,track=setup()
    local t=track() animator.tracks={t} animator.AnimationPlayed:Fire(t) step()
    local gui=cue.gui local count=cue.count h.scope:destroy()
    animator.AnimationPlayed:Fire(track()) t.Stopped:Fire()
    expect(gui.Parent==nil and cue.count==count,"Pickup GUI or callback survived unload")
end)
print("VD_RC45_PICKUP="..(failed==0 and "PASS" or "FAIL").." cases_passed="..passed.." cases_failed="..failed.." assertions="..assertions)
if failed>0 then error("rc45 pickup regressions",0) end

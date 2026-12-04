local groups,failed=0,0
local function scenario(label,fn)
    groups+=1 local ok,err=pcall(fn)
    if not ok then failed+=1 print("FAIL "..label..": "..tostring(err)) end
end
local function snapshot(degrees)
    return {sprinting=true,blocked=false,allowedSpeed=17,axis=vec(0,0,-1),
        intent=vec(0,0,-1),facing=vec(math.sin(math.rad(degrees or 0)),0,-math.cos(math.rad(degrees or 0)))}
end
scenario("diagonal short approach requests native fast tier without a 45-degree gate",function()
    check(Assist.vaultEligible(snapshot(65),true),"A valid 65-degree approach still fails old alignment gate")
    check(not Assist.vaultEligible(snapshot(75),true),"Beyond supported approach angle forced fast tier")
    local s=snapshot() s.intent=vec(0,0,1)
    check(not Assist.vaultEligible(s,true),"Backward movement at a window forced a fast vault")
    s.intent=vec(1,0,0) check(not Assist.vaultEligible(s,true),"Parallel sidestep forced a fast vault")
end)
scenario("Shift up, native locks and real slowdown remain authoritative",function()
    check(not Assist.vaultEligible(snapshot(),false),"Shift-up slow vault was forced fast")
    local s=snapshot() s.blocked=true check(not Assist.vaultEligible(s,true),"Native blocked state bypassed")
    s.blocked=false s.allowedSpeed=12 check(not Assist.vaultEligible(s,true),"Real movement slowdown was bypassed")
    s.allowedSpeed=0/0 check(not Assist.vaultEligible(s,true),"NaN snapshot accepted")
end)
scenario("native evaluator wrapper respects focus, menu, text and native fallback",function()
    local nativeCalls=0
    local vault={evaluate=function() nativeCalls+=1 return false,"native-slow",7 end}
    local animations={_onVaultAnimation=function() return true end}
    function hub:module(name)
        if name=="Survivors.SurvivorVault" then return vault end
        if name=="Survivors.SurvivorAnimationsController" then return animations end
    end
    assist:mountModules() input.shift=true
    local yes,reason,tier=vault.evaluate({},snapshot(65))
    check(yes and reason=="ready" and tier==4,"Eligible diagonal did not reach native fast request")
    for _,mode in ipairs({"focus","menu","text","shift"}) do
        hub.focus=true hub.cfg.menuVisible=false input.text=nil input.shift=true
        if mode=="focus" then hub.focus=false
        elseif mode=="menu" then hub.cfg.menuVisible=true
        elseif mode=="text" then input.text={}
        elseif mode=="shift" then input.shift=false end
        yes,reason,tier=vault.evaluate({},snapshot())
        check(not yes and reason=="native-slow" and tier==7,"Fallback contract changed for "..mode)
    end
    check(nativeCalls==4,"Native evaluator invoked unexpectedly or skipped when input unavailable")
end)
print("VD_RC45_VAULT="..(failed==0 and "PASS" or "FAIL").." groups="..groups.." failed="..failed.." assertions="..count)
if failed>0 then error("rc45 vault regressions",0) end

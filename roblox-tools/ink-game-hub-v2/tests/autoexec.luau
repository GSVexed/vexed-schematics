local function run(universe,failures)
    local calls,delays=0,0
    local env={}
    local game={GameId=universe,JobId="job-a",IsLoaded=function() return true end}
    function game:HttpGet(url)
        calls+=1
        assert(url=="https://raw.githubusercontent.com/GSVexed/vexed-schematics/main/roblox-tools/ink-game-hub.lua")
        if calls<=(failures or 0) then error("Transient network failure") end
        return '-- 7008097940 GSVexed/vexed-schematics\nreturn {running=true,version="2.0.0"}'
    end
    env.game=game env.getgenv=function() return env end env.warn=function() end
    env.task={wait=function() delays+=1 end}
    env.loadstring=function(source) local f=assert(loadstring(source)) setfenv(f,env) return f end
    setmetatable(env,{__index=getfenv()})
    local f=env.loadstring(AUTOEXEC)
    local result=f()
    if universe~=7008097940 then assert(calls==0 and result==nil and not env.VEXED_INK_BOOT) return end
    assert(result and result.running and calls==(failures or 0)+1)
    assert(f()==result and calls==(failures or 0)+1,"Duplicate autoexec fetched another copy")
    result.running=false
    f()
    assert(calls==(failures or 0)+1,"Automatic invocation restarted an unloaded hub")
    game.JobId="job-b"
    local nextHub=f()
    assert(nextHub and nextHub.running and calls==(failures or 0)+2,"New client did not refresh the stable release")
    assert(delays==(failures or 0))
end
run(1) run(6739698191) run(7008097940) run(7008097940,2)
print("PASS: Ink-only autoexec, zero VD/other-game requests, duplicate/unload suppression, network retries and stable refresh on a new client.")

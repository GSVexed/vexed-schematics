local function run(universe,failures,stale)
    local calls,delays=0,0
    local env={}
    local game={GameId=universe,JobId="job-a",IsLoaded=function() return true end}
    function game:HttpGet(url)
        calls+=1
        if calls<=(failures or 0) then error("Transient network failure") end
        if url:find("ink-game-hub.lua?",1,true) then
            assert(url:find("v=3.1.2&t=",1,true),"Stable request was not cache-busted")
            local declared=stale and "3.0.1" or "3.1.2"
            return '-- 7008097940 GSVexed/vexed-schematics\n'..
                'return loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/main/roblox-tools/ink-game-hub-v'..declared..'.lua"))()'
        end
        assert(url:find('ink-game-hub-v3.1.2.lua',1,true),"A stale alias was executed before the current fallback")
        return '-- 7008097940 GSVexed/vexed-schematics\nreturn {running=true,version="3.1.2"}'
    end
    env.game=game env.getgenv=function() return env end env.warn=function() end env.print=function() end
    env.task={wait=function() delays+=1 end}
    env.loadstring=function(source) local f=assert(loadstring(source)) setfenv(f,env) return f end
    setmetatable(env,{__index=getfenv()})
    local f=env.loadstring(AUTOEXEC)
    local result=f()
    if universe~=7008097940 then assert(calls==0 and result==nil and not env.VEXED_INK_BOOT) return end
    assert(result and result.running and result.version=="3.1.2" and calls==(failures or 0)+2)
    assert(f()==result and calls==(failures or 0)+2,"Duplicate autoexec fetched another copy")
    result.running=false f()
    assert(calls==(failures or 0)+2,"Automatic invocation restarted an unloaded hub")
    game.JobId="job-b"
    local nextHub=f()
    assert(nextHub and nextHub.running and calls==(failures or 0)+4,"New client did not refresh the stable release")
    assert(delays==(failures or 0))
end
run(1) run(6739698191) run(7008097940) run(7008097940,2) run(7008097940,0,true)
print("PASS: Ink-only autoexec, fresh stable URL, stale-alias rejection/minimum-version fallback, retries, duplicate/unload suppression and refresh on a new client.")

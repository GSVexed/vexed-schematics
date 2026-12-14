-- Vexed Walls Hub stable autoexec (dynamic, version-independent).
-- Run in Potassium autoexec; only acts in Walls universe 10771328092.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 10771328092 then return end

local env=type(getgenv)=="function" and getgenv() or _G
local function healthy(h)
    if type(h)~="table" or h.active~=true then return false end
    if type(h.healthCheck)=="function" then
        local ok,result=pcall(h.healthCheck,h)
        return ok and result==true
    end
    return true
end

-- Keep autoexec deduplication separate from the stable loader's boot report.
-- The stable loader replaces VEXED_WALLS_BOOT while it starts.
local previous=env.VEXED_WALLS_AUTOEXEC_BOOT
if healthy(env.VEXED_WALLS_HUB) then return env.VEXED_WALLS_HUB end
if type(previous)=="table" and previous.job==game.JobId then
    if previous.dynamicBoot==true and healthy(previous.hub) then
        return previous.hub
    end
    if previous.loading and type(previous.startedAt)=="number"
        and os.clock()-previous.startedAt<7 then return end
end

local url="https://raw.githubusercontent.com/GSVexed/vexed-schematics/main/roblox-tools/walls-hub.lua"
    .."?wallsloader="..tostring(os.time()).."-"..tostring(math.floor(os.clock()*1000))
local state={job=game.JobId,dynamicBoot=true,startedAt=os.clock(),
    loading=true,release=nil,hub=nil,lastError=nil}
env.VEXED_WALLS_AUTOEXEC_BOOT=state

local body,err
for attempt=1,3 do
    local ok,result=pcall(function() return game:HttpGet(url) end)
    if ok and type(result)=="string" and #result>=5000 and #result<80000
        and result:find("local releases={",1,true)
        and result:find("10771328092",1,true) then
        body=result
        break
    end
    err=tostring(result)
    if attempt<3 then task.wait(attempt*0.2) end
end
if not body then
    state.loading=false
    state.lastError="stable loader unavailable: "..tostring(err)
    warn("[Walls Hub Autoexec] "..state.lastError)
    return nil
end

local chunk,compileErr=loadstring(body)
if not chunk then
    state.loading=false
    state.lastError="stable loader compile: "..tostring(compileErr)
    warn("[Walls Hub Autoexec] "..state.lastError)
    return nil
end
local ran,result=pcall(chunk)
state.loading=false
if ran and healthy(result) then
    state.hub=result
    state.release=tostring(result.version)
    state.loadedAt=os.clock()
    env.VEXED_WALLS_HUB=result
    print("[Walls Hub Autoexec] Loaded "..state.release.." via stable loader")
    return result
end
state.lastError="stable loader runtime: "..tostring(result)
warn("[Walls Hub Autoexec] "..state.lastError)
return nil

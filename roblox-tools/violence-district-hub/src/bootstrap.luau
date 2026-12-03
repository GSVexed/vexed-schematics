local Bootstrap = {}
Bootstrap.source = [==[
-- Vexed Violence District bootstrap v2 (owned autoexec file).
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 6739698191 then return end
local env = type(getgenv) == "function" and getgenv() or _G
local state = env.VEXED_VD_BOOT
if type(state) == "table" and state.job == game.JobId then
    if state.loading or state.unloaded or (state.hub and state.hub.active) then return end
end
state = {job = game.JobId,loading = true,unloaded = false}
env.VEXED_VD_BOOT = state
for attempt=1,3 do
    if state.unloaded then break end
    local ok,body = pcall(function()
        return game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/vd-rc26-premium-ui-overhaul-20261203/roblox-tools/violence-district-hub-v2.0.0-rc.26.lua")
    end)
    if ok and type(body) == "string" and body:sub(1,57):find("Violence District Hub 2.0.0-rc.26",1,true) then
        local chunk,err = loadstring(body)
        if chunk then
            local ran,result = pcall(chunk)
            if ran and type(result) == "table" and result.active then state.hub = result break end
            warn("[VD HUB] Startup failed; no automatic re-execution in this client.")
            break
        else warn("[VD HUB] Download could not compile: "..tostring(err)) break end
    end
    if attempt < 3 then task.wait(attempt) end
end
state.loading = false
]==]
return Bootstrap

-- Vexed Walls Hub v4.1.0 autoexec (owned Walls-only bootstrap).
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 10771328092 then return end

local env = type(getgenv) == "function" and getgenv() or _G
local state = env.VEXED_WALLS_BOOT
if type(state) == "table" and state.job == game.JobId and (state.loading or (state.hub and state.hub.active)) then
    return
end
state = {job = game.JobId, loading = true}
env.VEXED_WALLS_BOOT = state

local LOADER_COMMIT = "d2ad7145b5f68c43625c87dd154b497b06d691ef"
local URL = "https://raw.githubusercontent.com/GSVexed/vexed-schematics/" .. LOADER_COMMIT .. "/roblox-tools/walls-hub-v4.1.0.lua"
local ok, body
for attempt = 1, 3 do
    ok, body = pcall(function() return game:HttpGet(URL) end)
    if ok and type(body) == "string" and body:find("Vexed Walls Hub 4.1.0 versioned loader", 1, true) then break end
    if attempt < 3 then task.wait(0.35 * attempt) end
end
if ok and type(body) == "string" and body:find("Vexed Walls Hub 4.1.0 versioned loader", 1, true) then
    local chunk, err = loadstring(body)
    if chunk then
        local ran, result = pcall(chunk)
        if ran and type(result) == "table" and result.active then
            state.hub = result
        elseif not ran then
            warn("[Walls Hub] Startup failed: " .. tostring(result))
        end
    else
        warn("[Walls Hub] Loader compile failed: " .. tostring(err))
    end
else
    warn("[Walls Hub] Could not retrieve verified v4.1.0 loader")
end
state.loading = false

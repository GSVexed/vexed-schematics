-- Vexed Walls Hub stable loader (v4.1.0).
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 10771328092 then return end

local LOADER_COMMIT = "d2ad7145b5f68c43625c87dd154b497b06d691ef"
local URL = "https://raw.githubusercontent.com/GSVexed/vexed-schematics/" .. LOADER_COMMIT .. "/roblox-tools/walls-hub-v4.1.0.lua"
local ok, body
for attempt = 1, 3 do
    ok, body = pcall(function() return game:HttpGet(URL) end)
    if ok and type(body) == "string" and body:find("Vexed Walls Hub 4.1.0 versioned loader", 1, true) then break end
    if attempt < 3 then task.wait(0.35 * attempt) end
end
if not ok or type(body) ~= "string" or not body:find("Vexed Walls Hub 4.1.0 versioned loader", 1, true) then
    error("[Walls Hub] Stable loader identity check failed")
end
local chunk, err = loadstring(body)
if not chunk then error("[Walls Hub] Stable loader compile failed: " .. tostring(err)) end
return chunk()

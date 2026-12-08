-- Vexed Birmingham Vehicle Simulator stable loader (development branch RC6)
if not game:IsLoaded() then game.Loaded:Wait() end
if game.PlaceId ~= 136884392693398 or game.GameId ~= 10780119387 then return end
local url = "https://raw.githubusercontent.com/GSVexed/vexed-schematics/feat/birmingham-hub-v1-20261205/roblox-tools/bvs-hub-v1.0.0-rc6.lua"
local ok, payload = pcall(function() return game:HttpGet(url) end)
if not ok or type(payload) ~= "string" or #payload < 1000 then
    warn("[VEXED BVS] RC6 loader could not retrieve the release.")
    return
end
local executable = loadstring(payload)
if type(executable) ~= "function" then warn("[VEXED BVS] Invalid release payload."); return end
return executable()


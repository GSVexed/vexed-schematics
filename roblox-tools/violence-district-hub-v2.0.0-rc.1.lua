-- Violence District Hub 2.0.0-rc.1
-- Retired lobby-incompatible candidate; forward to the reviewed replacement.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 6739698191 then return end
local env=type(getgenv)=="function" and getgenv() or _G
local hub=env.VEXED_VD_HUB
if hub and hub.active and hub.version == "2.0.0-rc.3" then return hub end
return assert(loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/94cfcf95cfc86bc0670ac1caf2eb953c564d5004/roblox-tools/violence-district-hub-v2.0.0-rc.3.lua")))()

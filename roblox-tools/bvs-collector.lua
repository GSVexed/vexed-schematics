-- Stable collector for NEW Birmingham Vehicle Simulator only.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId~=10780119387 then return end
return loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/main/roblox-tools/bvs-collector-v1.0.0.lua"))()

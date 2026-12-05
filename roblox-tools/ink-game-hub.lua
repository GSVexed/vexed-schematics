-- Stable Ink-only release channel. Existing autoexec follows this on each new client.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId~=7008097940 then return end
return loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/main/roblox-tools/ink-game-hub-v3.1.2.lua"))()

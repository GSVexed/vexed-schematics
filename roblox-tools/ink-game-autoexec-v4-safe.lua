-- Vexed Ink v4 SAFE autoexec (owned Ink-only bootstrap; not installed).
-- Starts the tiny SAFE kernel only. Active features require explicit in-game activation.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId~=7008097940 then return end
local env=type(getgenv)=="function" and getgenv() or _G
if type(env.VEXED_INK_V4)=="table" and env.VEXED_INK_V4.alive and env.VEXED_INK_V4.version=="4.0.0" and env.VEXED_INK_V4.job==game.JobId then return env.VEXED_INK_V4 end
local ok,text=pcall(function()return game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/a78205a73d8f4808bc04df8f0e04634148859580/roblox-tools/ink-game-hub-v4.0.0.lua")end)
if not ok or type(text)~="string" or #text<7000 or #text>25000 then
 warn("[VEXED INK V4] SAFE loader unavailable") return
end
local chunk=loadstring(text)
if type(chunk)=="function" then
 local ran,hub=pcall(chunk)
 if ran and type(hub)=="table" and hub.version=="4.0.0" and hub.alive then return hub end
end
warn("[VEXED INK V4] SAFE loader could not start")

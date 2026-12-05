-- Vexed Ink Game bootstrap v1 (owned autoexec file).
-- Ink v3.2.1 isolated freeze trial; no automation or overlays enabled.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 7008097940 then return end
local env = type(getgenv)=="function" and getgenv() or _G
env.VEXED_INK_ISOLATE = true
local old = env.VEXED_INK_HUB
if type(old)=="table" and old.running and old.version=="3.2.1" and old.isolation then
    return old
end
local source = "https://raw.githubusercontent.com/GSVexed/vexed-schematics/7f12e079145cab184fed3f3b19bf433d50fa3011/roblox-tools/ink-game-hub-v3.2.1.lua"
local ok, body = pcall(function() return game:HttpGet(source) end)
if not ok or type(body)~="string" or #body<100000 or #body>200000
    or not body:find("-- Vexed Ink hub v3.2.1",1,true) then
    warn("[VEXED INK] Isolated build was unavailable or invalid.")
    return
end
local chunk, issue = loadstring(body)
if type(chunk)~="function" then
    warn("[VEXED INK] Isolated build did not compile: "..tostring(issue))
    return
end
local ran, result = pcall(chunk)
if not ran or type(result)~="table" or result.version~="3.2.1"
    or result.running~=true or result.isolation~=true then
    warn("[VEXED INK] Isolated build did not confirm activation.")
    return
end
return result

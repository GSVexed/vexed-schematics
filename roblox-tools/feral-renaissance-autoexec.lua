-- Vexed FERAL Renaissance 16.5.1-rc1 / Potassium game-specific autoexec.
-- Historical source is pinned to a reviewed, immutable Git commit.
-- Never execute FERAL code in Walls, Jailbreak, Violence District or other places.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.PlaceId ~= 108901361810209 then return end

local env=type(getgenv)=="function" and getgenv() or _G
local existing=env and env.FERAL_RENAISSANCE_ACTIVE
if type(existing)=="table" and existing.active==true and existing.closed~=true then
    return
end
local url="https://raw.githubusercontent.com/GSVexed/vexed-schematics/d255a37cfbcda97f1d18daa5fd31187c116aae31/roblox-tools/feral-renaissance-v16.5.1-rc1-loader.lua"
local ok,source=pcall(function() return game:HttpGet(url) end)
if not ok or type(source)~="string" or #source~=2094
    or not source:find('local version="16.5.1-rc1"',1,true) then
    warn("[FERAL autoexec] Pinned 16.5.1-rc1 loader unavailable or changed")
    return
end
local fn,why=loadstring(source,"=FERAL_Renaissance_16_5_1_RC1")
if type(fn)~="function" then
    warn("[FERAL autoexec] Loader compilation failed: "..tostring(why))
    return
end
local success,result=pcall(fn)
if not success then
    warn("[FERAL autoexec] Loader failed: "..tostring(result))
end

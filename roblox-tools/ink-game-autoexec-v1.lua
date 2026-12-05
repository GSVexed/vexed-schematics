-- Vexed Ink Game bootstrap v1 (owned autoexec file).
-- Protocol 1.3: fresh stable channel, minimum-version check and known-release fallback.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 7008097940 then return end
local env=type(getgenv)=="function" and getgenv() or _G
local PROTOCOL="1.3.0"
local MINIMUM="3.2.0"
local function version(value)
    if type(value)~="string" then return -1 end
    local a,b,c=value:match("^(%d+)%.(%d+)%.(%d+)")
    return a and tonumber(a)*1000000+tonumber(b)*1000+tonumber(c) or -1
end
local old=env.VEXED_INK_BOOT
if type(old)=="table" and old.job==game.JobId and old.protocol==PROTOCOL and (old.loading or old.attempted) then return old.hub end
local boot={job=game.JobId,protocol=PROTOCOL,loading=true,attempted=true}
env.VEXED_INK_BOOT=boot
local base="https://raw.githubusercontent.com/GSVexed/vexed-schematics/main/roblox-tools/"
local stable=base.."ink-game-hub.lua?v="..MINIMUM.."&t="..tostring(os.time())
local fallback=base.."ink-game-hub-v"..MINIMUM..".lua"
print('[VEXED INK FLIGHT] {"schema":"VEXED_INK_FLIGHT_V1","universe":7008097940,"version":"3.2.0","kind":"boot","phase":"loader_request"}')
for attempt=1,3 do
    local ok,body=pcall(function() return game:HttpGet(stable) end)
    if ok and type(body)=="string" and #body<65536 then
        local declared=body:match("ink%-game%-hub%-v(%d+%.%d+%.%d+)%.lua")
        if version(declared)<version(MINIMUM) or not body:find("7008097940",1,true) then
            -- Do not execute a stale cached alias first: fetch the known minimum release.
            ok,body=pcall(function() return game:HttpGet(fallback) end)
        end
        if ok and type(body)=="string" and #body<524288 and body:find("7008097940",1,true)
            and body:find("GSVexed/vexed-schematics",1,true) then
            local chunk=loadstring(body)
            if chunk then
                local ran,result=pcall(chunk)
                if ran and type(result)=="table" and result.running and version(result.version)>=version(MINIMUM) then
                    boot.hub=result boot.version=result.version break
                end
            end
        end
    end
    if attempt<3 then task.wait(attempt) end
end
boot.loading=false
if not boot.hub then
    boot.failed=true warn("[INK] Automatic startup could not confirm v"..MINIMUM.." or later. Re-execute the hub loader to retry.")
else print("[VEXED INK BOOT] verified="..tostring(boot.version)) end
return boot.hub

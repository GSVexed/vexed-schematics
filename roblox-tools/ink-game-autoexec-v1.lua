-- Vexed Ink Game bootstrap v1 (owned autoexec file).
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 7008097940 then return end
local env=type(getgenv)=="function" and getgenv() or _G
local old=env.VEXED_INK_BOOT
if type(old)=="table" and old.job==game.JobId and (old.loading or old.attempted) then return old.hub end
local boot={job=game.JobId,loading=true,attempted=true}
env.VEXED_INK_BOOT=boot
local url="https://raw.githubusercontent.com/GSVexed/vexed-schematics/main/roblox-tools/ink-game-hub.lua"
for attempt=1,3 do
    local ok,body=pcall(function() return game:HttpGet(url) end)
    if ok and type(body)=="string" and #body<65536 and body:find("7008097940",1,true)
        and body:find("GSVexed/vexed-schematics",1,true) then
        local chunk=loadstring(body)
        if chunk then
            local ran,result=pcall(chunk)
            if ran and type(result)=="table" and result.running then boot.hub=result boot.version=result.version break end
            warn("[INK] Automatic startup failed. Re-execute the hub loader to retry.")
            break
        end
    end
    if attempt<3 then task.wait(attempt) end
end
boot.loading=false
if not boot.hub then boot.failed=true end
return boot.hub

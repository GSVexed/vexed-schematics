-- Vexed Walls Hub autoexec (dynamic main plus immutable RC45 stale-cache recovery).
-- Run in Potassium autoexec; only acts in Walls universe 10771328092.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 10771328092 then return end

local env=type(getgenv)=="function" and getgenv() or _G
local function healthy(h)
    if type(h)~="table" or h.active~=true then return false end
    if type(h.healthCheck)=="function" then
        local ok,result=pcall(h.healthCheck,h)
        return ok and result==true
    end
    return true
end

-- Keep autoexec deduplication separate from the stable loader's boot report.
-- The stable loader replaces VEXED_WALLS_BOOT while it starts.
local previous=env.VEXED_WALLS_AUTOEXEC_BOOT
if healthy(env.VEXED_WALLS_HUB) then return env.VEXED_WALLS_HUB end
if type(previous)=="table" and previous.job==game.JobId then
    if previous.dynamicBoot==true and healthy(previous.hub) then
        return previous.hub
    end
    if previous.loading and type(previous.startedAt)=="number"
        and os.clock()-previous.startedAt<7 then return end
end

local url="https://raw.githubusercontent.com/GSVexed/vexed-schematics/main/roblox-tools/walls-hub.lua"
    .."?wallsloader="..tostring(os.time()).."-"..tostring(math.floor(os.clock()*1000))
local state={job=game.JobId,dynamicBoot=true,startedAt=os.clock(),
    loading=true,release=nil,hub=nil,lastError=nil}
env.VEXED_WALLS_AUTOEXEC_BOOT=state

-- raw.githubusercontent.com/main has previously served old releases for
-- minutes after GitHub's repository API had advanced. Cache busting alone
-- cannot fix that: reject any loader older than the pinned verified RC45.
-- Future valid main releases remain preferred whenever they propagate.
local pinnedUrl="https://raw.githubusercontent.com/GSVexed/vexed-schematics/"
    .."b8977973cbcf8c0225354e390d12ef887120e769/roblox-tools/walls-hub.lua"
local function versionRank(version)
    if type(version)~="string" then return -1 end
    local a,b,c,d=version:match("^(%d+)%.(%d+)%.(%d+)%-rc(%d+)$")
    if not a then return -1 end
    return (((tonumber(a)*1000+tonumber(b))*1000+tonumber(c))*1000+tonumber(d))
end
local minimumRank=versionRank("5.0.44-rc45")
local function goodLoader(candidate)
    if type(candidate)~="string" or #candidate<5000 or #candidate>=80000
        or not candidate:find("local releases={",1,true)
        or not candidate:find("10771328092",1,true) then return false,nil end
    local first=candidate:match('local releases=%{%s*%{version="([^"]+)"')
    return versionRank(first)>=minimumRank,first
end
local body,err,loaderSource
for index,item in ipairs({{url,"main"},{pinnedUrl,"pinned-rc45"}}) do
    for attempt=1,(index==1 and 2 or 3) do
        local ok,result=pcall(function() return game:HttpGet(item[1]) end)
        local valid,foundVersion=false,nil
        if ok then valid,foundVersion=goodLoader(result) end
        if valid then
            body=result
            loaderSource=item[2]
            break
        end
        err=ok and ("outdated/invalid "..tostring(foundVersion)) or tostring(result)
        if attempt<(index==1 and 2 or 3) then task.wait(attempt*0.2) end
    end
    if body then break end
end
state.loaderSource=loaderSource
if loaderSource=="pinned-rc45" then
    warn("[Walls Hub Autoexec] Stale main loader bypassed; using verified RC45")
end
if not body then
    state.loading=false
    state.lastError="stable loader unavailable: "..tostring(err)
    warn("[Walls Hub Autoexec] "..state.lastError)
    return nil
end

local chunk,compileErr=loadstring(body)
if not chunk then
    state.loading=false
    state.lastError="stable loader compile: "..tostring(compileErr)
    warn("[Walls Hub Autoexec] "..state.lastError)
    return nil
end
local ran,result=pcall(chunk)
state.loading=false
if ran and healthy(result) then
    -- RC45 hotfix: only show our aiming indicators during an active
    -- ballistic bow/spear aim. Never keep a floating aim circle with axes,
    -- consumables, firearms, or when RMB is released.
    -- This modifies only the hub's UI; it does not touch combat or input.
    local function installProjectileOverlayGuard(h)
        local ok,reason=pcall(function()
            local rs=game:GetService("RunService")
            local input=game:GetService("UserInputService")
            local players=game:GetService("Players")
            local binding="VexedWallsProjectileOverlayPolicy"
            pcall(function() rs:UnbindFromRenderStep(binding) end)
            rs:BindToRenderStep(binding,Enum.RenderPriority.Last.Value+20,function()
                if h.active~=true then
                    pcall(function() rs:UnbindFromRenderStep(binding) end)
                    return
                end
                local gui=h.aimGui
                if not gui or not gui.Parent then return end
                local hud=h.aimHud or gui:FindFirstChild("AimStatusHUD")
                local point=gui:FindFirstChild("PredictedAimPoint")
                local d=h.aimDiagnostics or {}
                local kind=tostring(d.weaponKind or ""):lower()
                local weapon=tostring(d.weapon or ""):lower()
                local projectile=d.projectile==true
                    and not d.firearm
                    and (kind:find("bow",1,true) or kind:find("spear",1,true)
                        or kind:find("crossbow",1,true) or kind:find("javelin",1,true))
                local char=players.LocalPlayer and players.LocalPlayer.Character
                local tool=char and char:FindFirstChildOfClass("Tool")
                local toolName=tool and tool.Name:lower() or ""
                local melee=toolName:find("axe",1,true)
                    or toolName:find("hammer",1,true)
                    or toolName:find("pickaxe",1,true)
                    or toolName:find("sword",1,true)
                    or toolName:find("hatchet",1,true)
                local valid=projectile and not melee
                    and not weapon:find("axe",1,true)
                    and input:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
                if not valid then
                    if hud then hud.Visible=false end
                    if point then point.Visible=false end
                end
            end)
        end)
        if not ok then warn("[Walls Overlay] UI visibility guard: "..tostring(reason)) end
    end
    installProjectileOverlayGuard(result)
    state.hub=result
    state.release=tostring(result.version)
    state.loadedAt=os.clock()
    env.VEXED_WALLS_HUB=result
    print("[Walls Hub Autoexec] Loaded "..state.release.." via stable loader")
    return result
end
state.lastError="stable loader runtime: "..tostring(result)
warn("[Walls Hub Autoexec] "..state.lastError)
return nil

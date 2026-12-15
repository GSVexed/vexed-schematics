-- Vexed Walls Hub autoexec (verified RC46 preferred, RC45 safe rollback, immutable cache recovery).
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
if healthy(env.VEXED_WALLS_HUB) and tostring(env.VEXED_WALLS_HUB.version)=="5.0.45-rc46" then return env.VEXED_WALLS_HUB end
if type(previous)=="table" and previous.job==game.JobId then
    if previous.dynamicBoot==true and healthy(previous.hub)
        and tostring(previous.hub.version)=="5.0.45-rc46" then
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
-- cannot fix that: reject any loader older than the pinned verified RC46.
-- Future valid main releases remain preferred whenever they propagate.
local pinnedUrl="https://raw.githubusercontent.com/GSVexed/vexed-schematics/"
    .."3150e41d1612fe0cdf831962a3d3934e9393b2a2/roblox-tools/walls-hub.lua"
local function versionRank(version)
    if type(version)~="string" then return -1 end
    local a,b,c,d=version:match("^(%d+)%.(%d+)%.(%d+)%-rc(%d+)$")
    if not a then return -1 end
    return (((tonumber(a)*1000+tonumber(b))*1000+tonumber(c))*1000+tonumber(d))
end
local minimumRank=versionRank("5.0.45-rc46")
local function goodLoader(candidate)
    if type(candidate)~="string" or #candidate<5000 or #candidate>=80000
        or not candidate:find("local releases={",1,true)
        or not candidate:find("10771328092",1,true) then return false,nil end
    local first=candidate:match('local releases=%{%s*%{version="([^"]+)"')
    return versionRank(first)>=minimumRank,first
end
local body,err,loaderSource
for index,item in ipairs({{url,"main"},{pinnedUrl,"pinned-rc46"}}) do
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
if loaderSource=="pinned-rc46" then
    warn("[Walls Hub Autoexec] Stale main loader bypassed; using verified RC46")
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
    -- RC46 retained hotfix: only show our aiming indicators during an active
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

    -- RC46 retained freecam handoff guard: Roblox owns ordinary avatar visibility,
    -- but an entry-time transparency snapshot can briefly override its
    -- current first-person/third-person state when freecam exits.
    -- Reconcile only the local head and near-head accessories after exit;
    -- never alter the camera CFrame, tool state, aiming or character physics.
    local function installFreecamAvatarRecovery(h)
        local rs=game:GetService("RunService")
        local player=game:GetService("Players").LocalPlayer
        local world=game:GetService("Workspace")
        local binding="VexedWallsFreecamAvatarRecovery"
        local wasFreecam=h.cfg and h.cfg.camera and h.cfg.camera.freeView==true
        local active=false
        local returnedAt=0
        local farSince=nil
        local character=nil
        local stats={exits=0,nearFixes=0,farFixes=0,guarded=false}
        h.runtime.freecamAvatarRecovery=stats
        local ok,reason=pcall(function()
            pcall(function() rs:UnbindFromRenderStep(binding) end)
            rs:BindToRenderStep(binding,Enum.RenderPriority.Last.Value+140,function()
                if h.active~=true then
                    pcall(function() rs:UnbindFromRenderStep(binding) end)
                    return
                end
                local camSettings=h.cfg and h.cfg.camera
                local freecam=camSettings and camSettings.freeView==true
                if freecam then
                    wasFreecam=true
                    active=false
                    stats.guarded=false
                    return
                end
                if wasFreecam then
                    wasFreecam=false
                    active=true
                    stats.guarded=true
                    stats.exits+=1
                    returnedAt=os.clock()
                    farSince=nil
                    character=player.Character
                end
                if not active then return end
                if player.Character~=character then
                    active=false
                    stats.guarded=false
                    return
                end
                local camera=world.CurrentCamera
                local head=character and character:FindFirstChild("Head")
                if not camera or not head or not head:IsA("BasePart") then return end
                local distance=(camera.CFrame.Position-head.Position).Magnitude
                local elapsed=os.clock()-returnedAt
                local targetVisibility=nil
                -- Nearby camera: hide internal face/hair geometry.
                -- Far camera: undo stale first-person invisibility after handoff.
                if distance<=2.1 then
                    targetVisibility=1
                    farSince=nil
                elseif distance>=3.5 then
                    if elapsed<=2.0 then targetVisibility=0 end
                    if not farSince then farSince=os.clock() end
                else
                    farSince=nil
                end
                if targetVisibility~=nil then
                    local changes=0
                    local function reconcile(part)
                        if part and part:IsA("BasePart")
                            and part.LocalTransparencyModifier~=targetVisibility then
                            part.LocalTransparencyModifier=targetVisibility
                            changes+=1
                        end
                    end
                    reconcile(head)
                    for _,accessory in ipairs(character:GetChildren()) do
                        if accessory:IsA("Accessory") then
                            local handle=accessory:FindFirstChild("Handle")
                            if handle and handle:IsA("BasePart")
                                and (handle.Position-head.Position).Magnitude<=3.5 then
                                reconcile(handle)
                            end
                        end
                    end
                    if targetVisibility==1 then stats.nearFixes+=changes
                    else stats.farFixes+=changes end
                end
                if (farSince and os.clock()-farSince>=1.1)
                    or (elapsed>8 and distance>2.1) then
                    active=false
                    stats.guarded=false
                end
            end)
        end)
        if not ok then
            warn("[Walls Freecam] Recovery guard unavailable: "..tostring(reason))
        end
    end
    installFreecamAvatarRecovery(result)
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

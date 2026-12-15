-- ---------- camera helpers ----------
local originalZoomMin,originalZoomMax=LocalPlayer.CameraMinZoomDistance,LocalPlayer.CameraMaxZoomDistance
local originalFov=Camera and Camera.FieldOfView or 70
hub._trackedCamera=Camera
hub._cameraNativeFov=originalFov

-- Real detached freecam. The character stays in place; the camera becomes Scriptable.
local freecamPosition=nil
local freecamYaw=0
local freecamPitch=0
local freecamRestore={}
local freecamHandoffGeneration=0
local freecamPartTransparency=setmetatable({}, {__mode="k"})
local FREECAM_ACTION="VexedWallsFreecamSink"
local CAMERA_RENDER_ACTION="VexedWallsCameraAssist"

local function captureBodyVisibility()
    local char=LocalPlayer.Character
    if not char then return end
    for _,d in ipairs(char:GetDescendants()) do
        if d:IsA("BasePart") then
            if freecamPartTransparency[d]==nil then freecamPartTransparency[d]=d.LocalTransparencyModifier end
            d.LocalTransparencyModifier=0
        end
    end
end

local function restoreBodyVisibility()
    for part,value in pairs(freecamPartTransparency) do
        if part and part.Parent then pcall(function() part.LocalTransparencyModifier=value end) end
    end
    table.clear(freecamPartTransparency)
end

local function sinkCharacterMovement()
    return Enum.ContextActionResult.Sink
end

local function rotationFromAngles()
    return CFrame.fromOrientation(freecamPitch,freecamYaw,0)
end

local function setFreecam(value)
    value=value==true
    if value==freecamActive then
        cfg.camera.freeView=value
        return
    end
    Camera=Workspace.CurrentCamera or Camera
    if value then
        if not Camera then return end
        freecamHandoffGeneration+=1
        freecamActive=true
        cfg.camera.freeView=true

        -- Snapshot the native POV before touching body visibility or camera ownership.
        -- This snapshot must remain immutable for the whole freecam session.
        local entryCharacter=LocalPlayer.Character
        local entryHead=entryCharacter and entryCharacter:FindFirstChild("Head")
        freecamRestore.cameraType=Camera.CameraType
        freecamRestore.cameraSubject=Camera.CameraSubject
        freecamRestore.cameraCFrame=Camera.CFrame
        freecamRestore.cameraFocus=Camera.Focus
        freecamRestore.character=entryCharacter
        freecamRestore.wasFirstPerson=LocalPlayer.CameraMode==Enum.CameraMode.LockFirstPerson
            or (entryHead and (Camera.CFrame.Position-entryHead.Position).Magnitude<=1.35) or false
        freecamRestore.mouseBehavior=UserInputService.MouseBehavior
        freecamRestore.mouseIcon=UserInputService.MouseIconEnabled
        captureBodyVisibility()

        freecamPosition=Camera.CFrame.Position
        local look=Camera.CFrame.LookVector
        freecamPitch=math.asin(math.clamp(look.Y,-1,1))
        freecamYaw=math.atan2(-look.X,-look.Z)

        Camera.CameraType=Enum.CameraType.Scriptable
        ContextActionService:BindActionAtPriority(
            FREECAM_ACTION,
            sinkCharacterMovement,
            false,
            Enum.ContextActionPriority.High.Value+1000,
            Enum.KeyCode.W,Enum.KeyCode.A,Enum.KeyCode.S,Enum.KeyCode.D,
            Enum.KeyCode.Space,Enum.KeyCode.LeftControl,Enum.KeyCode.LeftShift
        )
        if not cfg.menuVisible then
            UserInputService.MouseIconEnabled=false
            UserInputService.MouseBehavior=Enum.MouseBehavior.LockCenter
        end
    else
        -- Copy the immutable entry snapshot before clearing session state.
        local restoreType=freecamRestore.cameraType
        local restoreSubject=freecamRestore.cameraSubject
        local restoreCFrame=freecamRestore.cameraCFrame
        local restoreFocus=freecamRestore.cameraFocus
        local restoreCharacter=freecamRestore.character
        local wasFirstPerson=freecamRestore.wasFirstPerson==true
        local restoreMouseBehavior=freecamRestore.mouseBehavior
        local restoreMouseIcon=freecamRestore.mouseIcon

        freecamHandoffGeneration+=1
        freecamActive=false
        cfg.camera.freeView=false
        ContextActionService:UnbindAction(FREECAM_ACTION)
        Camera=Workspace.CurrentCamera or Camera
        if Camera then
            -- Hand ownership back in the order Roblox's camera controller expects:
            -- subject/type first, then the saved POV. The previous order could leave
            -- a Scriptable CFrame inside the avatar while the head became visible.
            if restoreSubject and restoreSubject.Parent
                and restoreCharacter==LocalPlayer.Character then
                Camera.CameraSubject=restoreSubject
            else
                local hum=LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
                if hum then Camera.CameraSubject=hum end
            end
            Camera.CameraType=restoreType or Enum.CameraType.Custom
            if restoreFocus then Camera.Focus=restoreFocus end
            if restoreCFrame then Camera.CFrame=restoreCFrame end
        end
        restoreBodyVisibility()

        if not cfg.menuVisible then
            -- Freecam can snapshot LockCenter during ADS. If RMB has since
            -- released, that stale state must not trap a visible cursor.
            local stillAiming=UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
            local firstPerson=LocalPlayer.CameraMode==Enum.CameraMode.LockFirstPerson or wasFirstPerson
            UserInputService.MouseIconEnabled=false
            if stillAiming or firstPerson then
                UserInputService.MouseBehavior=restoreMouseBehavior or Enum.MouseBehavior.LockCenter
            else
                UserInputService.MouseBehavior=Enum.MouseBehavior.Default
            end
        end

        -- Give Roblox two render steps to fully reclaim Custom camera control. When
        -- returning to first person, keep only the head/accessories locally hidden
        -- during this short handoff so no face/hair geometry flashes into the POV.
        local handoffGeneration=freecamHandoffGeneration
        task.spawn(function()
            local handoffParts=setmetatable({}, {__mode="k"})
            local function hideForHandoff(part)
                if part and part:IsA("BasePart") then
                    if handoffParts[part]==nil then handoffParts[part]=part.LocalTransparencyModifier end
                    part.LocalTransparencyModifier=1
                end
            end
            -- Every exit path restores owned head/accessory visibility, even after
            -- re-entry, respawn or unload interrupts the Roblox camera handoff.
            for _=1,3 do
                RunService.RenderStepped:Wait()
                if not hub.active or freecamActive
                    or handoffGeneration~=freecamHandoffGeneration
                    or LocalPlayer.Character~=restoreCharacter then break end
                if wasFirstPerson then
                    local char=LocalPlayer.Character
                    hideForHandoff(char and char:FindFirstChild("Head"))
                    if char then
                        for _,child in ipairs(char:GetChildren()) do
                            if child:IsA("Accessory") then hideForHandoff(child:FindFirstChild("Handle")) end
                        end
                    end
                end
            end
            -- Native camera transparency owns first-person visibility again.
            for part,value in pairs(handoffParts) do
                if part and part.Parent then
                    pcall(function()
                        local cam=Workspace.CurrentCamera
                        local char=LocalPlayer.Character
                        local head=char and char:FindFirstChild("Head")
                        local nearHead=cam and head and
                            (cam.CFrame.Position-head.Position).Magnitude<=2.1
                        part.LocalTransparencyModifier=nearHead and 1 or value
                    end)
                end
            end
            table.clear(handoffParts)
        end)

        freecamPosition=nil
        table.clear(freecamRestore)
    end
end
hub.setFreecam=setFreecam

-- Plain Left Alt tap toggles freecam, but Alt+click and inventory interactions
-- always belong to Walls. A UI-owned Alt gesture must never become freecam.
function U.shouldToggleFreecamAlt(armed,cancelled,heldSeconds,menu,overUI)
    return armed==true and cancelled~=true
        and (tonumber(heldSeconds) or math.huge)<=0.75
        and (tonumber(heldSeconds) or -1)>=0
        and menu~=true and overUI~=true
end
connect(UserInputService.InputBegan,function(input,gp)
    if input.KeyCode==Enum.KeyCode.LeftAlt then
        if UserInputService:GetFocusedTextBox()
            or cfg.menuVisible or mouseOwnedByGameUi() or gp then
            hub.runtime.altTap.armed=false
            return
        end
        hub.runtime.altTap.armed=true
        hub.runtime.altTap.cancelled=false
        hub.runtime.altTap.started=now()
        return
    end
    if hub.runtime.altTap.armed and (input.UserInputType==Enum.UserInputType.MouseButton1
        or input.UserInputType==Enum.UserInputType.MouseButton2) then
        hub.runtime.altTap.cancelled=true
    end
end)
connect(UserInputService.InputEnded,function(input)
    if input.KeyCode==Enum.KeyCode.LeftAlt and hub.runtime.altTap.armed then
        local shouldToggle=U.shouldToggleFreecamAlt(
            hub.runtime.altTap.armed,hub.runtime.altTap.cancelled,
            now()-hub.runtime.altTap.started,cfg.menuVisible,
            UserInputService:GetFocusedTextBox()~=nil or mouseOwnedByGameUi())
        hub.runtime.altTap.armed=false
        hub.runtime.altTap.cancelled=false
        if shouldToggle then
            setFreecam(not freecamActive)
            saveSettings()
        end
    end
end)

connect(UserInputService.WindowFocusReleased,function()
    hub.runtime.altTap.armed=false
    hub.runtime.altTap.cancelled=true
end)

local function clearCharacterAimCaches()
    hub.runtime.lastVerifiedRangedWeapon=nil
    hub.runtime.scopedSniperHold=nil
    hub.runtime.mountedAimContext=nil
    hub.runtime.spearGuideCache=nil
    hub.runtime.equippedObjectCache={object=nil,character=nil,camera=nil,expires=0}
    table.clear(motionCache)
end
connect(LocalPlayer.CharacterAdded,function()
    if freecamActive then setFreecam(false) end
    hub.resetAimSession("RESPAWN",true)
    clearCharacterAimCaches()
end)
connect(LocalPlayer.CharacterRemoving,function()
    if freecamActive then setFreecam(false) end
    hub.resetAimSession("CHARACTER REMOVED",true)
    clearCharacterAimCaches()
end)

-- Run late so the helper measures the camera position Walls actually rendered,
-- then supplies relative mouse-look correction for the next native camera update.
RunService:BindToRenderStep(CAMERA_RENDER_ACTION,Enum.RenderPriority.Last.Value+100,function(dt)
    if not hub.active then return end
    local perf=hub.performance
    local frameMs=math.clamp((tonumber(dt) or 0.0167)*1000,1,500)
    perf.frames+=1
    perf.avgFrameMs=perf.avgFrameMs*0.975+frameMs*0.025
    perf.maxFrameMs=math.max(perf.maxFrameMs,frameMs)
    if frameMs>=50 then perf.spikes+=1 end
    local currentCamera=Workspace.CurrentCamera
    if currentCamera and currentCamera~=hub._trackedCamera then
        hub._trackedCamera=currentCamera
        hub._cameraNativeFov=currentCamera.FieldOfView
        Camera=currentCamera
        disableAimCameraGuard()
        if freecamActive then
            -- Never overwrite the original entry snapshot when Walls/Roblox swaps
            -- CurrentCamera during freecam. Doing so made exit restore an arbitrary
            -- replacement-camera POV and caused intermittent inside-the-head views.
            currentCamera.CameraType=Enum.CameraType.Scriptable
            if freecamPosition then currentCamera.CFrame=CFrame.new(freecamPosition)*rotationFromAngles() end
        end
    else
        Camera=currentCamera or Camera
    end

    if freecamActive and Camera then
        Camera.CameraType=Enum.CameraType.Scriptable
        if not cfg.menuVisible then
            local mouseDelta=UserInputService:GetMouseDelta()
            freecamYaw-=mouseDelta.X*0.0025
            freecamPitch=math.clamp(freecamPitch-mouseDelta.Y*0.0025,-1.52,1.52)

            local rotation=rotationFromAngles()
            local right=(UserInputService:IsKeyDown(Enum.KeyCode.D) and 1 or 0)-(UserInputService:IsKeyDown(Enum.KeyCode.A) and 1 or 0)
            local forward=(UserInputService:IsKeyDown(Enum.KeyCode.W) and 1 or 0)-(UserInputService:IsKeyDown(Enum.KeyCode.S) and 1 or 0)
            local vertical=(UserInputService:IsKeyDown(Enum.KeyCode.Space) and 1 or 0)-(UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) and 1 or 0)
            local speed=cfg.camera.freecamSpeed
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then speed*=3 end

            local move=rotation.RightVector*right + rotation.LookVector*forward + Vector3.new(0,vertical,0)
            if move.Magnitude>1 then move=move.Unit end
            freecamPosition+=move*speed*dt
            UserInputService.MouseIconEnabled=false
            UserInputService.MouseBehavior=Enum.MouseBehavior.LockCenter
        end
        Camera.CFrame=CFrame.new(freecamPosition)*rotationFromAngles()
    else
        if cfg.camera.zoom then
            LocalPlayer.CameraMaxZoomDistance=cfg.camera.zoomDistance
            LocalPlayer.CameraMinZoomDistance=0.5
        end
        if Camera then
            if cfg.camera.fov then
                -- Let Walls own a narrow weapon optic. Otherwise the custom FOV
                -- slider can overwrite sniper scope zoom on every render step.
                -- The custom setting resumes once the scope releases.
                local nativeFov=Camera.FieldOfView
                -- A sniper may start at a higher zoom-transition FOV. Never
                -- overwrite the game's optic while the sniper RMB is held.
                local heldWeapon=aimRmbHeld and equippedAimObject()
                local isSniperHeld=heldWeapon and (
                    itemIdentity(heldWeapon):find("sniper",1,true)~=nil
                    or descendantMatchesTokens(heldWeapon,{"sniper"}))
                local mounted=U.mountedAimContext()
                local scopedWeapon=aimRmbHeld and (isSniperHeld
                    or (nativeFov<43 and nativeFov<cfg.camera.fovValue-7))
                -- Respect Walls' native over-the-shoulder mount FOV too.
                if not scopedWeapon and not mounted.active then
                    Camera.FieldOfView=cfg.camera.fovValue
                end
            else
                hub._cameraNativeFov=Camera.FieldOfView
            end
        end
    end

    local aimStartedAt=now()
    -- A bad streaming actor or input state must not poison RenderStep and
    -- silently remove control for the rest of the match. Pause assistance
    -- briefly on exceptional failure; ordinary mouse aiming remains native.
    local paused=now()<(hub.runtime.aimExceptionPauseUntil or 0)
    local aiming,weapon=false,nil
    if not paused then
        local ok,active,equipped=U.safeSubsystemCall("aimContext",activeAimContext)
        if ok then
            aiming=active==true
            weapon=equipped
        else
            hub.runtime.aimExceptionPauseUntil=now()+0.75
            hub.aimDiagnostics.reason="AIM CONTEXT ERROR"
        end
    end
    local diagMode=hub.aimDiagnostics
    local okMode,mode=U.safeSubsystemCall("interactionMode",U.resolveInteractionMode,
        cfg.menuVisible,freecamActive,aimUiBlocked,
        diagMode and diagMode.reason=="ITEM USE",
        aiming,diagMode and diagMode.weaponKind)
    if okMode then
        U.safeSubsystemCall("recordInteractionMode",hub.recordInteractionMode,
            mode,diagMode and diagMode.reason)
    end
    if aiming then
        local gotTarget,target=U.safeSubsystemCall("selectTarget",selectTarget,false,weapon)
        if not gotTarget then
            hub.runtime.aimExceptionPauseUntil=now()+0.75
            hub.aimState="INPUT WARNING"
            hub.aimDiagnostics.reason="TARGET SELECTION ERROR"
            hideAimGuide()
            resetAimInputServo(false)
        elseif target then
            local applied=U.safeSubsystemCall("applyAimHelper",applyAimHelper,target,dt)
            if not applied then
                hub.runtime.aimExceptionPauseUntil=now()+0.75
                hub.aimState="INPUT WARNING"
                hub.aimDiagnostics.reason="AIM INPUT ERROR"
                hideAimGuide()
                resetAimInputServo(false)
            end
        else
            disableAimCameraGuard()
            hideAimGuide()
            local holdingOccluded=hub.aimDiagnostics and hub.aimDiagnostics.reason=="HOLD" and aimRuntime.lockedModel~=nil
            if holdingOccluded then
                aimMissSince=0
                hub.aimState="HOLD"
                hub.aimPart="occluded"
                hub.aimTargetName=U.creatureDisplayName(aimRuntime.lockedModel)
                aimInputServo.lastSent=Vector2.zero
                aimInputServo.prevError=nil
            else
                if aimMissSince==0 then aimMissSince=now() end
                if now()-aimMissSince>0.18 then hub.lastTarget=nil end
                hub.aimState="SEARCH"
                hub.aimPart="none"
                hub.aimTargetName="none"
                resetAimInputServo(false)
            end
        end
    else
        disableAimCameraGuard()
        hideAimGuide()
        resetAimInputServo(false)
        if not aimUiBlocked then lastAimWeapon=nil end
        aimMissSince=0
        aimRuntime.lockedModel=nil
        aimRuntime.lockedCategory=nil
        aimRuntime.lockedPlayer=nil
        aimRuntime.lastPoint=nil
        aimRuntime.lastAppliedLook=nil
        hub.lastTarget=nil
        hub.lastAimPoint=nil
        hub.aimState="IDLE"
        hub.aimPart="none"
        hub.aimTargetName="none"
        hub.aimTargetDistance=nil
    end

    -- Small bounded history for inspecting why a scoped hold stops. It is
    -- passive, never changes inputs, and can be read later by the PC runner.
    local stamp=now()
    local sniperSeen=hub.runtime.scopedSniperHold~=nil
        or tostring(hub.aimDiagnostics.weapon or ""):find("SNIPER",1,true)~=nil
    if sniperSeen then hub.runtime.sniperTraceActiveUntil=stamp+2 end
    if (hub.runtime.sniperTraceActiveUntil or 0)>stamp then
        local reason=tostring(hub.aimDiagnostics.reason or "UNKNOWN")
        if stamp-(hub.runtime.sniperTraceLastAt or 0)>0.18
            or hub.runtime.sniperTraceLastReason~=reason then
            local trace=hub.runtime.sniperTrace or {}
            trace[#trace+1]={
                t=math.floor(stamp*100)/100,
                state=hub.aimState,reason=reason,weapon=hub.aimDiagnostics.weapon,
                rmb=aimRmbHeld,physicalRmb=UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2),
                weaponRetained=hub.aimDiagnostics.scopedEquipmentRetained==true,
                target=hub.aimTargetName,lockedModel=aimRuntime.lockedModel and aimRuntime.lockedModel.Name or "none",
                fov=Camera and math.floor(Camera.FieldOfView*10)/10 or -1,
                error=hub.aimDiagnostics.screenError,
                recovery=hub.aimDiagnostics.scopedRecovery==true,
                route=hub.aimInputRoute,
                cursor=UserInputService.MouseIconEnabled,
                mouseBehavior=tostring(UserInputService.MouseBehavior)
            }
            if #trace>72 then table.remove(trace,1) end
            hub.runtime.sniperTrace=trace
            hub.runtime.sniperTraceLastAt=stamp
            hub.runtime.sniperTraceLastReason=reason
        end
    end
    U.profileWork("aim",aimStartedAt)
end)

-- Passive weapon-matrix check. Never sends aim input or modifies a shot.
-- Useful for proving whether ranged equipment, not food/repair gear, is held.
function hub:debugWeaponReadiness()
    local utility=heldNonRangedUseObject()
    local equipped=not utility and equippedAimObject() or nil
    local profile=equipped and weaponProfile(equipped) or nil
    local mounted=U.mountedAimContext()
    local camera=Workspace.CurrentCamera
    return {
        version=VERSION,aimEnabled=cfg.combat.aimAssist,
        reason=self.aimDiagnostics and self.aimDiagnostics.reason,
        state=self.aimState,
        utility=utility and utility.Name or nil,
        equipped=equipped and equipped.Name or nil,
        kind=profile and profile.kind or "none",
        firearm=profile and profile.firearm==true or false,
        projectile=profile and profile.projectile==true or false,
        source=profile and profile.source or nil,
        enabledInput=self.capability and self.capability.aimInput==true or false,
        mountActive=mounted.active==true,
        mountCameraDistance=mounted.separation,
        cameraType=camera and tostring(camera.CameraType) or nil,
        scopeFov=camera and camera.FieldOfView or nil,
        blockedByMenu=cfg.menuVisible==true,
        blockedByFreecam=freecamActive==true
    }
end
function hub:debugSniperSession()
    return {
        version=VERSION,
        samples=deepCopy(self.runtime.sniperTrace or {}),
        latestReason=self.aimDiagnostics and self.aimDiagnostics.reason,
        latestTarget=self.aimTargetName,
        lastScopedWeapon=self.runtime.scopedSniperHold and
            self.runtime.scopedSniperHold.object and self.runtime.scopedSniperHold.object.Name
    }
end

-- Combat aim never writes Camera.CFrame. Guns aim directly at the resolved head
-- through the same native look input that Walls uses to calculate actual shot direction.


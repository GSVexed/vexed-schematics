-- ---------- combat compatibility ----------
-- v4.1.8: network silent aim is retired. Keep a harmless compatibility stub
-- so older external calls cannot install a __namecall/Shoot hook.
function hub.installSilentAimHook()
    cfg.combat.silentAim=false
    return false
end

-- ---------- visible RMB camera aim helper ----------
local freecamActive=false

-- Preserve Roblox's native character collision; no collision overrides.

local AIM_PRIME_ACTION="VexedWallsAimPrime"
hub._aimShotObserverAction="VexedWallsProjectileShotObserver"
hub.aimState="IDLE"
hub.aimPart="none"
hub.aimTargetName="none"
local aimMissSince=0
local aimGuide=nil
local aimRmbHeld=false
local aimReleaseHoldUntil=0
local lastAimWeapon=nil
local aimHudFrame=nil
local aimHudText=nil
local aimHudDot=nil
local aimUiBlocked=false
-- An RMB press that BEGINS over inventory, repair, or a menu must never
-- become combat aim just because the pointer later leaves that interface.
local aimGestureBlocked=false
local aimGestureReleaseBlockedUntil=0
function U.keepRmbGestureBlocked(previous,overUi,held)
    return held==true and (previous==true or overUi==true)
end

local uiNameTokens={"inventory","backpack","storage","container","chest","loot","craft","crafting","trade","shop","vendor","build","construction","repair","upgrade"}
local function namedGameplayUi(node,pg)
    for _=1,7 do
        if not node or node==pg then break end
        local low=node.Name:lower()
        for _,token in ipairs(uiNameTokens) do
            if low:find(token,1,true) then return true end
        end
        node=node.Parent
    end
    return false
end
local function mouseOwnedByGameUi()
    if UserInputService:GetFocusedTextBox() then return true end
    local okMenu,menuOpen=pcall(function() return GuiService.MenuIsOpen end)
    if okMenu and menuOpen then return true end

    -- A visible/default cursor by itself is NOT enough to claim the mouse. Walls
    -- has normal HUD elements under the pointer during gameplay, so only block RMB
    -- when the pointer is actually over a recognised inventory/container context.
    if not UserInputService.MouseIconEnabled
        or UserInputService.MouseBehavior~=Enum.MouseBehavior.Default then
        return false
    end

    local pg=LocalPlayer:FindFirstChildOfClass("PlayerGui")
    if not pg then return false end
    local pos=UserInputService:GetMouseLocation()
    local t=now()
    local pointer=hub.runtime.uiPointerCache
    local samePointer=math.abs(pos.X-pointer.x)<2 and math.abs(pos.Y-pointer.y)<2
        and pointer.icon==UserInputService.MouseIconEnabled
        and pointer.behavior==UserInputService.MouseBehavior
    if samePointer and t<pointer.nextAt then return pointer.result end
    local okObjects,objects=pcall(function()
        return pg:GetGuiObjectsAtPosition(pos.X,pos.Y)
    end)
    local claimed=false
    if not okObjects or type(objects)~="table" then
        hub.runtime.uiPointerCache={nextAt=t+0.04,result=false,x=pos.X,y=pos.Y,icon=UserInputService.MouseIconEnabled,behavior=UserInputService.MouseBehavior}
        return false
    end
    for _,obj in ipairs(objects) do
        if obj.Visible and namedGameplayUi(obj,pg) then claimed=true break end
    end
    hub.runtime.uiPointerCache={nextAt=t+0.04,result=claimed,x=pos.X,y=pos.Y,icon=UserInputService.MouseIconEnabled,behavior=UserInputService.MouseBehavior}
    return claimed
end
hub.mouseOwnedByGameUi=mouseOwnedByGameUi

-- Executor globals can be inherited through an environment metatable, so rawget
-- alone misses them on some Potassium builds. Resolve the common relative-input
-- spellings through every available environment without making input mandatory.
local function resolveExecutorFunction(names)
    local environments={ENV,_G}
    if type(getfenv)=="function" then
        local ok,value=pcall(getfenv,0)
        if ok and type(value)=="table" then environments[#environments+1]=value end
    end
    for _,name in ipairs(names) do
        for _,environment in ipairs(environments) do
            local ok,value=pcall(function() return environment[name] end)
            if ok and type(value)=="function" then return value,name end
        end
    end
    for _,containerName in ipairs({"syn","input","Input"}) do
        local ok,container=pcall(function() return ENV[containerName] end)
        if ok and type(container)=="table" then
            for _,name in ipairs(names) do
                local value=container[name]
                if type(value)=="function" then return value,containerName.."."..name end
            end
        end
    end
    return nil,"none"
end
local aimMouseMove,aimMouseRoute=resolveExecutorFunction({"mousemoverel","mouse_move_rel","moveMouseRelative","mouseMoveRelative"})
local aimMouseAbs,aimMouseAbsRoute=resolveExecutorFunction({"mousemoveabs","mouse_move_abs","moveMouseAbsolute","mouseMoveAbsolute"})
local isRbxActive=resolveExecutorFunction({"isrbxactive","isRbxActive","is_roblox_active"})
hub.capability.aimInput=aimMouseMove~=nil or aimMouseAbs~=nil
hub.health.aimInput=hub.capability.aimInput
hub.aimInputRoute=aimMouseMove and aimMouseRoute or (aimMouseAbs and aimMouseAbsRoute or "none")

local function sendAimMouseDelta(dx,dy)
    if dx==0 and dy==0 then return true,"idle" end
    if isRbxActive then
        local ok,focused=pcall(isRbxActive)
        if ok then
            hub.aimDiagnostics.robloxFocused=focused
            if focused==false then return false,"not focused" end
        end
    end

    -- v4.1.45: Potassium's relative route has been measured against Walls' real
    -- camera and does move the game's own look controller. Never abandon that
    -- route merely because an absolute/virtual API returns success: those APIs can
    -- succeed without producing any camera delta.
    if aimMouseMove then
        local ok=pcall(aimMouseMove,dx,dy)
        if ok then return true,aimMouseRoute end
    end

    -- Only use fallbacks when a relative-input function is genuinely unavailable
    -- or errors. They remain useful on another executor, but are not treated as a
    -- stronger route than measured relative input.
    if aimMouseAbs then
        local current=UserInputService:GetMouseLocation()
        local ok=pcall(aimMouseAbs,current.X+dx,current.Y+dy)
        if ok then return true,aimMouseAbsRoute end
    end
    local ok,vim=pcall(function() return game:GetService("VirtualInputManager") end)
    if ok and vim then
        local current=UserInputService:GetMouseLocation()
        local sent=pcall(function() vim:SendMouseMoveEvent(current.X+dx,current.Y+dy,game) end)
        if sent then return true,"VirtualInputManager" end
    end
    return false,"no route"
end

-- Combat aiming deliberately never owns Camera.CFrame. Every weapon uses Walls'
-- normal look-input path so the visible aim and actual shot direction stay aligned.
-- Keep this no-op helper so the lifecycle can clear shared aim state uniformly.
local function disableAimCameraGuard()
end

local function setAimRmbHeld(value)
    aimRmbHeld=value==true
    if aimRmbHeld then
        aimReleaseHoldUntil=0
        hub.aimReleaseHoldUntil=0
    end
    hub.aimRmbHeld=aimRmbHeld
end

function hub.armBallisticLearning(observedAt,preferredWeapon,preferredProfile)
    if not hub.active or cfg.menuVisible or freecamActive or mouseOwnedByGameUi() then return false end
    if heldNonRangedUseObject() then return false end
    local learnWeapon=preferredWeapon or equippedAimObject() or lastAimWeapon
    if U.isBuildRepairObject(learnWeapon) then return false end
    local learnProfile=preferredProfile or weaponProfile(learnWeapon)
    if not learnWeapon or not learnProfile or learnProfile.projectile~=true then return false end

    local armedAt=tonumber(observedAt) or now()
    local cam=Workspace.CurrentCamera
    local launchOrigin=projectileLaunchOrigin(learnWeapon)
    ballisticLearnWindow.sequence+=1
    ballisticLearnWindow.releasedAt=armedAt
    ballisticLearnWindow.untilAt=armedAt+0.65
    local mounted=U.mountedAimContext()
    ballisticLearnWindow.origin=launchOrigin or (mounted.active and mounted.origin)
        or (cam and cam.CFrame.Position) or currentOrigin()
    ballisticLearnWindow.look=cam and cam.CFrame.LookVector or Vector3.new(0,0,-1)
    ballisticLearnWindow.kind=learnProfile.kind or "projectile"
    ballisticLearnWindow.key=ballisticKey(learnWeapon,ballisticLearnWindow.kind)
    hub.aimDiagnostics.ballisticObserver="ARMED"

    -- DescendantAdded alone misses projectiles that Walls recycles from an
    -- existing pool. During the short shot window, inspect only fast nearby parts.
    -- The strict speed/origin/direction checks in inspectLaunchedPart remain the
    -- final acceptance gate.
    local scanSequence=ballisticLearnWindow.sequence
    local scanOrigin=ballisticLearnWindow.origin
    task.spawn(function()
        local params=OverlapParams.new()
        params.FilterType=Enum.RaycastFilterType.Exclude
        local ignore={}
        if LocalPlayer.Character then ignore[#ignore+1]=LocalPlayer.Character end
        if Workspace.CurrentCamera then ignore[#ignore+1]=Workspace.CurrentCamera end
        params.FilterDescendantsInstances=ignore
        params.MaxParts=140
        while hub.active and ballisticLearnWindow.sequence==scanSequence
            and now()<ballisticLearnWindow.untilAt do
            local ok,parts=pcall(function()
                return Workspace:GetPartBoundsInRadius(scanOrigin,30,params)
            end)
            if ok and type(parts)=="table" then
                for _,part in ipairs(parts) do
                    if part:IsA("BasePart") then
                        local speed=part.AssemblyLinearVelocity.Magnitude
                        local low=(part.Name.." "..(part.Parent and part.Parent.Name or "")):lower()
                        if speed>=55 or U.containsAny(low,{"arrow","bolt","projectile","dart","shot","spear","javelin"}) then
                            inspectLaunchedPart(part)
                        end
                    end
                end
            end
            task.wait(0.04)
        end
    end)
    return true
end

local function beginAimReleaseCommit()
    if not hub.active then return end
    if cfg.menuVisible or freecamActive or mouseOwnedByGameUi() then
        aimReleaseHoldUntil=0
        hub.aimReleaseHoldUntil=0
        hub.aimReleaseCommit=false
        return
    end
    if heldNonRangedUseObject() then
        aimReleaseHoldUntil=0
        hub.aimReleaseHoldUntil=0
        hub.aimReleaseCommit=false
        lastAimWeapon=nil
        hub._lastWeaponSeenAt=0
        return
    end
    local releasedAt=now()
    if releasedAt-(hub.runtime.lastAimReleaseCommitAt or 0)<0.04 then return end
    hub.runtime.lastAimReleaseCommitAt=releasedAt
    local learnWeapon=equippedAimObject() or lastAimWeapon
    local learnProfile=weaponProfile(learnWeapon)
    local projectile=learnProfile and learnProfile.projectile==true

    if projectile then hub.armBallisticLearning(releasedAt,learnWeapon,learnProfile) end

    local releaseDelay=projectile and math.clamp(tonumber(learnProfile.releaseDelay) or 0.085,0,0.30) or 0
    local grace=projectile and math.clamp(releaseDelay+0.15,0.20,0.34) or 0.08
    aimReleaseHoldUntil=math.max(aimReleaseHoldUntil,releasedAt+grace)
    hub.aimReleaseHoldUntil=aimReleaseHoldUntil
end

-- Read-only input mode ledger. Unlike adding another ContextAction binding,
-- this observes the actual combat gate and never captures clicks or changes
-- which controls Walls receives.
function U.resolveInteractionMode(menu,freecam,gameUi,utility,aimActive,kind)
    if menu then return "MENU" end
    if freecam then return "FREECAM" end
    if gameUi then return "GAME_UI" end
    if utility then return "UTILITY" end
    if aimActive then return kind=="firearm" and "FIREARM"
        or (kind=="bow" or kind=="crossbow" or kind=="longbow") and "BOW"
        or kind=="spear" and "SPEAR" or "RANGED" end
    return "IDLE"
end
function hub.recordInteractionMode(mode,reason)
    local record=hub.interaction
    if record.mode==mode then return end
    local t=now()
    record.mode=mode
    record.since=t
    record.changes+=1
    record.historyCursor=(record.historyCursor%64)+1
    record.history[record.historyCursor]={
        time=math.floor(t*100)/100,
        mode=mode,
        reason=tostring(reason or ""):sub(1,36),
    }
end
function hub:debugInteractionMode()
    return {version=VERSION,mode=self.interaction.mode,
        since=self.interaction.since,changes=self.interaction.changes,
        reason=self.aimDiagnostics and self.aimDiagnostics.reason,
        weapon=self.aimDiagnostics and self.aimDiagnostics.weapon,
        weaponKind=self.aimDiagnostics and self.aimDiagnostics.weaponKind,
        profileCorrections=self.weaponProfileCorrections,
        history=deepCopy(self.interaction.history)}
end
local function activeAimContext()
    local diag=hub.aimDiagnostics
    if not cfg.combat.aimAssist then
        aimReleaseHoldUntil=0
        hub.aimReleaseCommit=false
        diag.reason="OFF"
        return false,nil
    end
    if cfg.menuVisible then
        hub.runtime.scopedSniperHold=nil
        aimReleaseHoldUntil=0
        hub.aimReleaseCommit=false
        diag.reason="MENU"
        return false,nil
    end
    if freecamActive then
        hub.runtime.scopedSniperHold=nil
        aimReleaseHoldUntil=0
        hub.aimReleaseCommit=false
        diag.reason="FREECAM"
        return false,nil
    end
    local physicalRmb=UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
    local overGameUi=mouseOwnedByGameUi()
    aimGestureBlocked=U.keepRmbGestureBlocked(
        aimGestureBlocked,overGameUi,aimRmbHeld or physicalRmb)
    if overGameUi or aimGestureBlocked then
        aimUiBlocked=true
        aimReleaseHoldUntil=0
        hub.aimReleaseCommit=false
        diag.reason=aimGestureBlocked and "UI GESTURE" or "UI"
        return false,nil
    end
    aimUiBlocked=false
    if not aimRmbHeld and not physicalRmb then hub.runtime.scopedSniperHold=nil end
    local mounted=U.mountedAimContext()
    diag.mountedThirdPerson=mounted.active
    diag.mountedCameraDistance=mounted.separation
    diag.mountedModel=mounted.model and mounted.model.Name or nil
    hub.aimDiagnostics.physicalRmb=physicalRmb
    local releaseCommit=not aimRmbHeld and not physicalRmb and now()<aimReleaseHoldUntil
    hub.aimReleaseCommit=releaseCommit
    diag.releaseCommit=releaseCommit
    if not aimRmbHeld and not physicalRmb and not releaseCommit then
        diag.projectile=false
        diag.firearm=false
        diag.calibrationSamples=0
        diag.gravitySamples=0
        diag.gravityMeasured=false
        diag.predictionBounded=false
        diag.reason="READY"
        return false,nil
    end

    -- Smart activation: RMB only becomes combat aim while a verified ranged weapon
    -- is equipped. Food/consumables/utilities keep their native RMB behaviour.
    local blockingItem=heldNonRangedUseObject()
    if blockingItem then
        hub.runtime.scopedSniperHold=nil
        hub.runtime.lastVerifiedRangedWeapon=nil
        lastAimWeapon=nil
        hub._lastWeaponSeenAt=0
        aimReleaseHoldUntil=0
        hub.aimReleaseCommit=false
        diag.weapon=tostring(blockingItem.Name or "UTILITY"):upper()
        diag.weaponKind="utility"
        diag.firearm=false
        diag.projectile=false
        diag.calibrationSamples=0
        diag.gravitySamples=0
        diag.gravityMeasured=false
        diag.predictionBounded=false
        diag.reason="ITEM USE"
        return false,blockingItem
    end

    local equipped=equippedAimObject()
    if equipped then
        local profile=weaponProfile(equipped)
        if not (profile.firearm or profile.projectile or isRangedWeaponObject(equipped)) then
            equipped=nil
        else
            lastAimWeapon=equipped
            hub._lastWeaponSeenAt=now()
            hub.runtime.lastVerifiedRangedWeapon={
                object=equipped,character=LocalPlayer.Character,seenAt=now()
            }
            -- A scoped viewmodel can briefly disappear/reparent during the zoom
            -- transition. Retain only a previously verified sniper while RMB
            -- stays physically held and the same character remains equipped.
            if profile.firearm and equipped.Parent
                and (itemIdentity(equipped):find("sniper",1,true)
                    or descendantMatchesTokens(equipped,{"sniper"})) then
                hub.runtime.scopedSniperHold={
                    object=equipped,character=LocalPlayer.Character,seenAt=now()
                }
            end
        end
    elseif lastAimWeapon and lastAimWeapon.Parent
        and now()-(hub._lastWeaponSeenAt or 0)<=0.55 then
        -- Keep only a previously verified ranged weapon through short ADS/reload
        -- reparenting gaps; never use this retention for food or utilities.
        local retained=weaponProfile(lastAimWeapon)
        if retained.firearm or retained.projectile or isRangedWeaponObject(lastAimWeapon) then
            equipped=lastAimWeapon
        end
    elseif releaseCommit and lastAimWeapon then
        -- Projectile release commit may outlive the bow wrapper for a fraction of a
        -- second, but only a verified projectile profile is allowed to use it.
        local retained=weaponProfile(lastAimWeapon)
        if retained.projectile then equipped=lastAimWeapon end
    end

    -- Walls may hide or reparent the weapon viewmodel when Ctrl pulls the
    -- mount camera behind the wolf. Reuse only a recently VERIFIED ranged
    -- object while RMB is held, for the same living character. Never infer a
    -- weapon from a backpack slot or activate while food is in use.
    diag.mountedWeaponRetained=false
    if not equipped and mounted.active and (aimRmbHeld or physicalRmb) then
        local last=hub.runtime.lastVerifiedRangedWeapon
        if last and last.object and last.character==LocalPlayer.Character
            and now()-(last.seenAt or 0)<=24.0 then
            local retainedProfile=weaponProfile(last.object)
            if retainedProfile.firearm or retainedProfile.projectile then
                equipped=last.object
                lastAimWeapon=equipped
                diag.mountedWeaponRetained=true
                if equipped.Parent then last.seenAt=now() end
            end
        end
    end

    -- Never drop a verified sniper merely because its render/viewmodel wrapper
    -- changes during ADS. A narrow optic or a brief (0.9 s) transition is
    -- required; inventory, food, menu and freecam have already been excluded.
    diag.scopedEquipmentRetained=false
    if not equipped and (aimRmbHeld or physicalRmb) then
        local hold=hub.runtime.scopedSniperHold
        if hold and hold.object and hold.character==LocalPlayer.Character
            and ((Camera and Camera.FieldOfView<50)
                or now()-(hold.seenAt or 0)<=0.9) then
            equipped=hold.object
            lastAimWeapon=equipped
            diag.scopedEquipmentRetained=true
        end
    end

    if not equipped then
        diag.weapon="NO RANGED WEAPON"
        diag.weaponKind="none"
        diag.firearm=false
        diag.projectile=false
        diag.calibrationSamples=0
        diag.gravitySamples=0
        diag.gravityMeasured=false
        diag.predictionBounded=false
        diag.reason=mounted.active and "MOUNT WEAPON NOT FOUND" or "NO RANGED WEAPON"
        aimReleaseHoldUntil=0
        hub.aimReleaseCommit=false
        return false,nil
    end

    local equippedProfile=weaponProfile(equipped)
    diag.weapon=weaponDisplayName(equipped,equippedProfile)
    diag.weaponKind=equippedProfile.kind
    diag.firearm=equippedProfile.firearm==true
    -- Scoped firearms can contain a part named Hammer/Blade. A correctly
    -- identified firearm must not be discarded as melee on that basis.
    if not equippedProfile.firearm and isObviousMelee(equipped) then
        diag.reason="MELEE"
        diag.weaponKind="melee"
        diag.projectile=false
        diag.firearm=false
        hub.runtime.lastVerifiedRangedWeapon=nil
        lastAimWeapon=nil
        return false,nil
    end
    return true,equipped
end

-- The extra predicted-point overlay is exclusively for throwable arcs.
-- Gun identity wins even if a generic shared viewmodel incorrectly advertises
-- projectile data, so pistols/rifles/snipers get ONLY Walls' native crosshair.
function U.isGunVisualContext(profile)
    if type(profile)~="table" then return false end
    if profile.firearm==true then return true end
    local kind=tostring(profile.kind or ""):lower()
    if kind=="firearm" or kind=="gun" or kind=="pistol"
        or kind=="rifle" or kind=="sniper" or kind=="shotgun"
        or kind=="revolver" or kind=="musket" then return true end
    local name=type(profile.name)=="string" and profile.name:lower() or ""
    local obj=profile.object
    if typeof(obj)=="Instance" then name=name.." "..itemIdentity(obj) end
    if U.containsAny(name,CONST.bowWeaponTokens)
        or U.containsAny(name,CONST.throwableSpearTokens) then return false end
    return U.containsAny(name,CONST.gunWeaponTokens)
end
local function hideAimGuide()
    if aimGuide then aimGuide.Visible=false end
end

-- Native-input servo: mousemoverel units are not screen pixels and vary
-- with Roblox/ADS sensitivity, so learn the actual on-screen response instead of
-- feeding raw screen error back as mouse counts.
local aimInputServo={
    target=nil,
    prevError=nil,
    prevWorldPoint=nil,
    prevCameraPosition=nil,
    lastSent=Vector2.zero,
    -- Live Potassium probing measured Walls well below the old 0.75 px/count
    -- floor. Start conservatively, then learn the real response per weapon/FOV.
    pxPerCountX=0.60,
    pxPerCountY=0.60,
    samplesX=0,
    samplesY=0,
    signFlipX=0,
    signFlipY=0,
    stalledFrames=0,
    responseBoost=1,
    contextKey=nil,
    calibrationCache={},
    calibrationOrder={},
}
local function resetAimInputServo(clearCalibration)
    aimInputServo.target=nil
    aimInputServo.prevError=nil
    aimInputServo.prevWorldPoint=nil
    aimInputServo.prevCameraPosition=nil
    aimInputServo.lastSent=Vector2.zero
    aimInputServo.signFlipX=0
    aimInputServo.signFlipY=0
    aimInputServo.stalledFrames=0
    aimInputServo.responseBoost=1
    if clearCalibration then
        aimInputServo.pxPerCountX=0.60
        aimInputServo.pxPerCountY=0.60
        aimInputServo.samplesX=0
        aimInputServo.samplesY=0
        aimInputServo.contextKey=nil
        table.clear(aimInputServo.calibrationCache)
        table.clear(aimInputServo.calibrationOrder)
    end
end
function hub.resetAimSession(reason,clearCalibration)
    setAimRmbHeld(false)
    aimGestureBlocked=false
    aimGestureReleaseBlockedUntil=0
    aimUiBlocked=false
    aimReleaseHoldUntil=0
    hub.aimReleaseHoldUntil=0
    hub.aimReleaseCommit=false
    lastAimWeapon=nil
    hub._lastWeaponSeenAt=0
    ballisticLearnWindow.untilAt=0
    ballisticLearnWindow.releasedAt=0
    ballisticLearnWindow.origin=nil
    ballisticLearnWindow.look=nil
    ballisticLearnWindow.key=nil
    ballisticLearnWindow.kind=nil
    disableAimCameraGuard()
    hideAimGuide()
    resetAimInputServo(clearCalibration==true)
    aimRuntime.lockedModel=nil
    aimRuntime.lockedCategory=nil
    aimRuntime.lockedPlayer=nil
    aimRuntime.lastVisibleAt=0
    aimRuntime.lockStartedAt=0
    aimRuntime.lastPoint=nil
    aimRuntime.lastPredictionOffset=nil
    aimRuntime.lastAppliedLook=nil
    hub.lastTarget=nil
    hub.lastTargetAt=0
    hub.lastAimPoint=nil
    hub.aimState="IDLE"
    hub.aimPart="none"
    hub.aimTargetName="none"
    hub.aimTargetDistance=nil
    if hub.aimDiagnostics then
        hub.aimDiagnostics.reason=reason or "IDLE"
        hub.aimDiagnostics.releaseCommit=false
    end
end
local function learnAxis(previous,current,sent,oldPpc,samples,scoped)
    if previous==nil or current==nil or math.abs(sent)<0.5 then return oldPpc,samples end
    -- Positive sent should reduce a positive screen error. Walls/Potassium can be
    -- far below 0.75 px/count (the live nudge probe showed that old floor was
    -- invalid), so accept genuinely small measured responses.
    local response=(previous-current)/sent
    local minimum=scoped and 0.004 or 0.02
    local lowerBound=scoped and 0.006 or 0.04
    if response<=minimum or response>45 then return oldPpc,samples end
    if samples>=4 then
        local ratio=response/math.max(oldPpc,lowerBound)
        if ratio<0.40 or ratio>2.50 then return oldPpc,samples end
    end
    -- Mature calibration should be stable. Earlier builds kept blending every
    -- accepted frame at 18%, so one noisy frame could visibly change aim strength.
    local blend=samples<2 and 0.58 or (samples<6 and 0.32 or (samples<20 and 0.14 or 0.06))
    return math.clamp(oldPpc+(response-oldPpc)*blend,lowerBound,40),math.min(samples+1,160)
end
local function servoAxis(error,previous,responseCurrent,sent,ppc,samples,responseBoost,scoped)
    ppc,samples=learnAxis(previous,responseCurrent,sent,ppc,samples,scoped)
    local absError=math.abs(error)
    -- A 1.5-pixel deadzone is visibly large inside a magnified sniper optic.
    local deadzone=scoped and math.max(0.48,math.min(ppc*0.45,1.0)) or math.max(1.5,math.min(ppc*0.55,4.0))
    if absError<=deadzone then return 0,ppc,samples,false end

    local calibrated=samples>=2
    responseBoost=math.clamp(tonumber(responseBoost) or 1,1,2.4)
    if scoped then
        -- Scoped sniper: one predictable proportional controller. No response
        -- boosting, sign-flip pauses, or discontinuous gain stages.
        -- Track strafing players without oversized jumps inside a sniper optic.
        -- The extra gain is capped and still relies on measured native input.
        local trackingGain=math.clamp(responseBoost,1,1.24)
        local pxBudget=calibrated and 17*trackingGain or 2.5
        local counts=math.clamp(
            (math.clamp(error*0.42*trackingGain,-pxBudget,pxBudget))/math.max(ppc,0.006),
            calibrated and -135 or -6,
            calibrated and 135 or 6
        )
        return math.round(counts),ppc,samples,false
    end

    -- Control in predicted SCREEN PIXELS, not raw mouse counts. This is the key
    -- difference from the old strength system: low ADS sensitivity simply needs
    -- more counts to achieve the same safe on-screen movement.
    -- Scoped lock needs continual fine corrections to follow animated heads;
    -- use a measured, capped proportional response instead of the broad rifle
    -- deadzone / large-step tracking behaviour.
    local gain
    local maxPixels
    if scoped then
        gain=calibrated and (absError>40 and 0.38 or (absError>8 and 0.30 or 0.24)) or 0.19
        maxPixels=calibrated and (absError>100 and 12 or (absError>25 and 7 or 3.8)) or 2.1
    else
        gain=calibrated and (absError>260 and 0.34 or (absError>110 and 0.28 or (absError>40 and 0.22 or 0.15))) or 0.12
        maxPixels=calibrated and (absError>300 and 34 or (absError>120 and 24 or (absError>45 and 14 or 7))) or 2.5
    end
    local desiredPixels=math.clamp(error*gain*responseBoost,-maxPixels,maxPixels)

    -- Before calibration, keep the physical nudge tiny so an unexpectedly high
    -- sensitivity can never fling the camera. Once measured, translate the safe
    -- pixel budget into however many relative-input counts this context needs.
    local command=desiredPixels/math.max(ppc,scoped and 0.006 or 0.04)
    -- Scoped sensitivity can be much lower; allow a bounded initial probe to
    -- measure response, then retain conservative screen-pixel movement limits.
    local maxCounts=calibrated and (absError>300 and 120 or (absError>120 and 90 or (absError>45 and 60 or 36))) or (scoped and 7 or 3)
    command=math.clamp(command,-maxCounts,maxCounts)

    local flipProbe=responseCurrent or error
    local flipped=previous~=nil and flipProbe~=nil and previous*flipProbe<0 and math.abs(previous)>deadzone
    if flipped then
        -- A target's head can naturally cross the reticle every frame. Do not
        -- freeze scoped correction on each crossing; scale down the correction
        -- to avoid hunting while still following the head.
        command=scoped and command*0.30 or 0
        ppc=math.min(ppc*(scoped and 1.02 or 1.08),40)
    elseif math.abs(command)<1 then
        command=command>=0 and 1 or -1
    end
    return math.round(command),ppc,samples,flipped
end


-- Follow the native dashed trajectory generated by Walls while a spear
-- is readied. This supplies a real, dynamically updated arc rather than a
-- guessed spear speed/gravity. If the native preview is absent, gracefully
-- fall back to bounded ballistic prediction. Beam discovery is cached.
function U.nativeSpearGuideClosest(worldPoint,launchOrigin)
    local camera=Workspace.CurrentCamera
    if not camera or typeof(worldPoint)~="Vector3" then return nil,0,0 end
    local t=now()
    local cached=hub.runtime.spearGuideCache
    if not cached or cached.camera~=camera or t>(cached.expires or 0) then
        local beams={}
        local scanned=0
        for _,d in ipairs(camera:GetDescendants()) do
            scanned+=1
            if d:IsA("Beam") and d.Name:match("^D%d+$") then
                beams[#beams+1]=d
                if #beams>=48 then break end
            end
            if scanned>=3200 then break end
        end
        cached={camera=camera,beams=beams,expires=t+0.48}
        hub.runtime.spearGuideCache=cached
    end
    local closest=nil
    local nearest=math.huge
    local active=0
    local nearLaunch=math.huge
    for _,beam in ipairs(cached.beams) do
        if beam.Parent and beam.Enabled and beam.Attachment0 and beam.Attachment1 then
            local p0=beam.Attachment0.WorldPosition
            local p1=beam.Attachment1.WorldPosition
            if launchOrigin then
                nearLaunch=math.min(nearLaunch,(p0-launchOrigin).Magnitude,
                    (p1-launchOrigin).Magnitude)
            end
            local delta=p1-p0
            local span=delta:Dot(delta)
            if span>1e-4 and span<3600 then
                active+=1
                local u=math.clamp((worldPoint-p0):Dot(delta)/span,0,1)
                local candidate=p0+delta*u
                local separation=(worldPoint-candidate).Magnitude
                if separation<nearest then
                    nearest=separation
                    closest=candidate
                end
            end
        end
    end
    -- The native trajectory preview is identified by multiple active numbered
    -- dashes. Ignore stale/distant beams; never confuse a cosmetic line with
    -- the local weapon's predicted path.
    local distance=(worldPoint-(launchOrigin or camera.CFrame.Position)).Magnitude
    local maxGap=math.clamp(distance*0.75,18,78)
    -- Camera effects can retain old dashed beams from another weapon. A
    -- native arc must also begin near the current projectile launch point.
    if active<3 or not closest or nearest>maxGap
        or (launchOrigin and nearLaunch>30) then
        return nil,nearest,active
    end
    return closest,nearest,active
end

-- Screen-space feed-forward for fast strafing players. This never modifies
-- weapon remotes or Camera.CFrame. It adds only a small correction inside the
-- apparent head width; the normal calibrated mouse servo still owns tracking.
function U.strafeFollowPixelStep(dx,dy,prevDx,prevDy,elapsed,headRadius,scoped)
    dx=tonumber(dx) or 0
    dy=tonumber(dy) or 0
    prevDx=tonumber(prevDx) or 0
    prevDy=tonumber(prevDy) or 0
    elapsed=tonumber(elapsed) or 0
    headRadius=math.clamp(tonumber(headRadius) or 1.5,0.5,25)
    if elapsed<0.005 or elapsed>0.15 or math.abs(dx)>65 or math.abs(dy)>48 then
        return 0,0,false
    end
    local reversal=math.abs(prevDx)>0.9 and math.abs(dx)>0.9
        and dx*prevDx<0
    -- Keep an honest zero sample; never drift after the target stops moving.
    local followX=dx
    if not reversal and dx*prevDx>0 then
        followX=dx*0.78+prevDx*0.22
    end
    -- A one-frame lag is enough for a fast strafe to walk off a distant head.
    -- Feed forward a fraction of observed screen motion, bounded by the real
    -- head width, and immediately reverse direction on a measured dodge.
    -- Never apply a multi-frame projectile intercept to unverified hitscan guns.
    local margin=math.clamp(headRadius*0.62,0.58,6.0)
    local gain=scoped and 0.74 or 0.84
    return math.clamp(followX*gain,-margin,margin),
        math.clamp(dy*gain*0.30,-margin*0.45,margin*0.45),reversal
end

do
    local strafe={model=nil,part=nil,position=nil,time=0,lastX=0,lastY=0}
    function U.playerStrafeFollow(target,camera,elapsed,fov)
        if not target or target.category~="EnemyPlayer" or not camera
            or not target.profile or target.profile.firearm~=true then
            return Vector2.zero,false,0
        end
        local root=target.model and U.getRoot(target.model)
        if not root then return Vector2.zero,false,0 end
        local t=now()
        local position=root.Position
        local lastPos=strafe.position
        local deltaX,deltaY,reverse,frameMotion=0,0,false,0
        if strafe.model==target.model and strafe.part==root and lastPos then
            local a=camera:WorldToViewportPoint(lastPos)
            local b=camera:WorldToViewportPoint(position)
            if a.Z>0 and b.Z>0 then
                local range=math.max((target.basePoint-camera.CFrame.Position).Magnitude,1)
                local head=target.aimPart
                local headWidth=head and head:IsA("BasePart")
                    and math.clamp(head.Size.X,0.65,2.5) or 1.4
                local halfFov=math.rad(math.clamp(tonumber(fov) or 70,5,120)*0.5)
                local radius=headWidth*camera.ViewportSize.Y
                    /math.max(4*math.tan(halfFov)*range,0.1)
                local span=t-strafe.time
                local rawX,rawY=b.X-a.X,b.Y-a.Y
                deltaX,deltaY,reverse=U.strafeFollowPixelStep(
                    rawX,rawY,strafe.lastX,strafe.lastY,span,radius,fov<43)
                if span>=0.005 and span<=0.15 and math.abs(rawX)<=65
                    and math.abs(rawY)<=48 then
                    frameMotion=math.sqrt(rawX*rawX+rawY*rawY)
                    strafe.lastX=rawX
                    strafe.lastY=rawY
                else
                    strafe.lastX=0
                    strafe.lastY=0
                end
            else
                strafe.lastX=0
                strafe.lastY=0
            end
        else
            strafe.lastX=0
            strafe.lastY=0
        end
        strafe.model=target.model
        strafe.part=root
        strafe.position=position
        strafe.time=t
        return Vector2.new(deltaX,deltaY),reverse,frameMotion
    end
end

-- Pure criterion for temporarily releasing a demonstrably unresponsive
-- native input route. Kept separate so the exact combat threshold is testable.
function U.shouldBackoffAimInput(frames,sentMagnitude,priorError,responseError)
    return (tonumber(frames) or 0)>=17
        and (tonumber(sentMagnitude) or 0)>=2
        and (tonumber(priorError) or 0)>=12
        and (tonumber(responseError) or 0)>=12
end

local function applyAimHelper(target,dt)
    Camera=Workspace.CurrentCamera or Camera
    if target and target.model and not U.alive(target.model) then
        hub.aimDiagnostics.reason="DEAD"
        hideAimGuide()
        return false
    end
    if not target or not Camera or freecamActive or cfg.menuVisible then
        disableAimCameraGuard()
        hideAimGuide()
        return false
    end

    -- If Potassium says a mouse move succeeded but the camera repeatedly
    -- fails to respond, briefly RELEASE the helper rather than force larger
    -- aim jumps during a fight. Continue normal player mouse control.
    if now()<(hub.runtime.aimInputCooldownUntil or 0) then
        hub.aimDiagnostics.reason="INPUT UNRESPONSIVE"
        hub.aimDiagnostics.inputSuspended=true
        hub.aimState="INPUT WARNING"
        hideAimGuide()
        return false
    end
    hub.aimDiagnostics.inputSuspended=false
    -- Every combat weapon uses Walls' normal mouse-look path. The rendered camera
    -- and the game's own weapon/trajectory state therefore receive the same input,
    -- avoiding a visual-only lock where the shot still travels somewhere else.
    -- A covered player can be PRE-AIMED, but cannot be treated as a clear hit.
    local covered=target.category=="EnemyPlayer" and target.visible~=true
    hub.aimDiagnostics.coverTarget=covered
    hub.aimDiagnostics.coverShotBlocked=covered
    hub.aimDiagnostics.partialExposureBody=target.partialExposureBody==true
    disableAimCameraGuard()
    dt=math.clamp(tonumber(dt) or 1/60,1/240,1/20)

    local nativeGuidePoint=nil
    local nativeProjectileGuide=false
    local spearNativeGuide=false
    local bowNativeGuide=false
    local guideDesired=nil
    hub.aimDiagnostics.spearNativeGuide=false
    hub.aimDiagnostics.bowNativeGuide=false
    local projectileKind=target.profile and target.profile.kind
    -- Use Walls' live, native trajectory when present; otherwise preserve
    -- the learned/estimated ballistic prediction instead of inventing an arc.
    if target.profile and (projectileKind=="spear"
        or U.isBowProjectileKind(projectileKind))
        and typeof(target.basePoint)=="Vector3" then
        local launch=target.launchOrigin or Camera.CFrame.Position
        local velocity,_,turning=smoothedVelocity(target.motionPart)
        local flight=(target.basePoint-launch).Magnitude
            /math.max(tonumber(target.profile.speed) or 145,65)
        local leadGain=projectileKind=="spear" and 0.72 or 0.88
        if turning then leadGain*=0.58 end
        guideDesired=target.basePoint + velocity*math.clamp(flight,0,0.95)*leadGain
        local gap,count
        nativeGuidePoint,gap,count=U.nativeSpearGuideClosest(guideDesired,launch)
        hub.aimDiagnostics.nativeArcSegments=count
        hub.aimDiagnostics.nativeArcGap=gap
        if nativeGuidePoint then
            nativeProjectileGuide=true
            spearNativeGuide=projectileKind=="spear"
            bowNativeGuide=U.isBowProjectileKind(projectileKind)
        end
        hub.aimDiagnostics.spearGuideSegments=spearNativeGuide and count or 0
        hub.aimDiagnostics.spearGuideDistance=spearNativeGuide and gap or nil
        hub.aimDiagnostics.bowNativeGuide=bowNativeGuide
    end

    local point=target.point
    if nativeProjectileGuide then
        point=guideDesired
        aimRuntime.lastPredictionOffset=nil
    elseif target.profile and target.profile.firearm then
        point=target.basePoint
        aimRuntime.lastPredictionOffset=nil
    elseif target.profile and target.profile.projectile and typeof(target.basePoint)=="Vector3" then
        -- Follow the live head immediately. Only the additional lead/drop offset is
        -- smoothed; smoothing the whole world point made moving targets lag behind.
        local rawOffset=target.point-target.basePoint
        if aimRuntime.lastPredictionOffset and aimRuntime.lockedModel==target.model then
            local change=(rawOffset-aimRuntime.lastPredictionOffset).Magnitude
            local previous=aimRuntime.lastPredictionOffset
            local turned=U.motionReversal2D(previous.X,previous.Z,rawOffset.X,rawOffset.Z)
            -- Reversals must replace old horizontal lead immediately; the prior
            -- smoothing lag could aim behind a player who just changed direction.
            local response=turned and 95 or (change>7 and 38 or (change>2 and 30 or 24))
            local blend=1-math.exp(-response*dt)
            aimRuntime.lastPredictionOffset=aimRuntime.lastPredictionOffset:Lerp(rawOffset,blend)
            if turned then
                aimRuntime.lastPredictionOffset=Vector3.new(
                    rawOffset.X,aimRuntime.lastPredictionOffset.Y,rawOffset.Z)
            end
            hub.aimDiagnostics.projectileReversal=turned
        else
            aimRuntime.lastPredictionOffset=rawOffset
        end
        point=target.basePoint+aimRuntime.lastPredictionOffset
    else
        aimRuntime.lastPredictionOffset=nil
    end
    local screen,onScreen=Camera:WorldToViewportPoint(point)
    local screenBounded=false
    if not nativeProjectileGuide and target.profile and target.profile.projectile
        and typeof(target.basePoint)=="Vector3" then
        local baseScreen=Camera:WorldToViewportPoint(target.basePoint)
        if screen.Z>0 and baseScreen.Z>0 then
            local abovePixels=baseScreen.Y-screen.Y
            local measured=target.profile.calibrated==true and target.profile.gravityMeasured==true
            -- The previous provisional 6%-screen ceiling clipped most
            -- estimated drop, making bow arrows land below the head. Bow
            -- models get a larger but still bounded screen allowance; all
            -- other projectile classes keep their existing safety cap.
            local bowKind=U.isBowProjectileKind(target.profile.kind)
            local maxAbove=measured
                and math.clamp(Camera.ViewportSize.Y*0.34,120,360)
                or (bowKind and math.clamp(Camera.ViewportSize.Y*0.14,70,155)
                    or math.clamp(Camera.ViewportSize.Y*0.06,30,70))
            if abovePixels>maxAbove then
                local alpha=math.clamp(maxAbove/abovePixels,0,1)
                point=target.basePoint:Lerp(point,alpha)
                screen,onScreen=Camera:WorldToViewportPoint(point)
                screenBounded=true
            end
        end
    end
    aimRuntime.lastPoint=point
    hub.aimDiagnostics.predictionBounded=target.predictionBounded==true or screenBounded
    hub.aimDiagnostics.scopedRecovery=target.scopedRecovery==true
    hub.aimDiagnostics.calibrationSamples=target.profile and target.profile.calibrationSamples or 0
    hub.aimDiagnostics.gravitySamples=target.profile and target.profile.gravitySamples or 0
    hub.aimDiagnostics.gravityMeasured=target.profile and target.profile.gravityMeasured==true or false
    hub.aimDiagnostics.bowGravityFraction=target.profile
        and U.isBowProjectileKind(target.profile.kind)
        and U.projectileGravityFraction(target.profile,target.distance) or nil
    hub.aimDiagnostics.bowLaunchOffsetRejected=
        hub.aimDiagnostics.projectileMuzzleRejected==true
    if screen.Z<=0 then
        hub.aimDiagnostics.reason="BEHIND"
        hideAimGuide()
        return false
    end
    if not onScreen and not target.closeRange and not target.scopedRecovery then
        hub.aimDiagnostics.reason="OFF SCREEN"
        hideAimGuide()
        return false
    end

    local centre=U.aimReticleCentre(U.mountedAimContext())
    local error=Vector2.new(screen.X,screen.Y)-centre
    -- Preserve the raw head/trajectory screen error for lock confidence and
    -- mouse-response calibration, even when using subtle tracking feed-forward.
    local rawHeadError=error
    if nativeProjectileGuide and nativeGuidePoint then
        local guideScreen=Camera:WorldToViewportPoint(nativeGuidePoint)
        if guideScreen.Z>0 then
            -- Compare the game's OWN arc at target distance to the intended
            -- moving-target head. Avoid double-applying guessed drop.
            error=Vector2.new(screen.X-guideScreen.X,screen.Y-guideScreen.Y)
            hub.aimDiagnostics.spearNativeGuide=spearNativeGuide
            hub.aimDiagnostics.bowNativeGuide=bowNativeGuide
        else
            nativeProjectileGuide=false
            spearNativeGuide=false
            bowNativeGuide=false
            hub.aimDiagnostics.bowNativeGuide=false
        end
    end
    local screenError=error.Magnitude

    if not hub.capability.aimInput then
        hub.aimDiagnostics.reason="INPUT UNAVAILABLE"
        hub.aimDiagnostics.output="NO INPUT ROUTE"
        hub.aimDiagnostics.inputRoute="none"
        hideAimGuide()
        return false
    end

    local profile=target.profile or {}
    -- Scoped optics change both projection and input sensitivity. Keep a finer
    -- independent calibration bucket below ordinary ADS FOV, and invalidate
    -- transient response measurements when the optic state changes.
    local effectiveFov=math.clamp(tonumber(Camera.FieldOfView) or 70,1,120)
    local sniperIdentity=tostring(profile.name or ""):lower()
    local sniperWeapon=profile.firearm==true and (
        sniperIdentity:find("sniper",1,true)~=nil
        or (profile.object and descendantMatchesTokens(profile.object,{"sniper"})))
    local mounted=U.mountedAimContext()
    -- Mounted orbit input is NOT a sniper scope. Give its controller its own
    -- sensitivity history instead of reusing the proven first-person optic.
    local scopedOptic=not mounted.active and profile.firearm==true
        and (sniperWeapon or effectiveFov<43)
    local follow,reversal,frameMotion=U.playerStrafeFollow(
        target,Camera,dt,effectiveFov)
    -- Only firearms vs enemy players receive this tiny head-sized bias. Bow,
    -- spear, wildlife and all native trajectory paths keep their proven math.
    if follow.Magnitude>0 then
        error+=follow
    end
    local playerTrackingBoost=math.clamp(1+frameMotion*0.048,1,1.38)
    hub.aimDiagnostics.dodgeFollowPixels=follow.Magnitude
    hub.aimDiagnostics.dodgeFramePixels=frameMotion
    hub.aimDiagnostics.dodgeReversal=reversal
    hub.aimDiagnostics.dodgeTrackingBoost=playerTrackingBoost
    hub.aimDiagnostics.sniperWeapon=sniperWeapon==true
    -- A zoom animation crosses multiple 2-degree buckets per second. Repeated
    -- calibration resets are particularly destructive on the sniper's low
    -- sensitivity. Use one continuous scoped calibration per weapon instead.
    local fovBucket=math.floor((effectiveFov/5)+0.5)*5
    local weaponContext=profile.object and ballisticKey(profile.object,profile.kind or "unknown")
        or tostring(profile.kind or (profile.firearm and "firearm" or "unknown"))
    local mountedBucket=mounted.active and
        (hub.aimDiagnostics.mountedAimPointer and ":MOUNT:POINTER" or ":MOUNT:CAMERA")
    local contextKey=weaponContext..(nativeProjectileGuide
        and (bowNativeGuide and ":BOW_NATIVE_GUIDE" or ":SPEAR_NATIVE_GUIDE")
        or (mountedBucket or (scopedOptic and ":SCOPE" or (":ADS:"..tostring(fovBucket)))))
    hub.aimDiagnostics.scopedOptic=scopedOptic
    hub.aimDiagnostics.effectiveFov=effectiveFov
    if aimInputServo.contextKey~=contextKey then
        local saved=aimInputServo.calibrationCache[contextKey]
        aimInputServo.contextKey=contextKey
        aimInputServo.pxPerCountX=saved and saved.x or (scopedOptic and 0.16 or 0.60)
        aimInputServo.pxPerCountY=saved and saved.y or (scopedOptic and 0.16 or 0.60)
        aimInputServo.samplesX=saved and saved.sx or 0
        aimInputServo.samplesY=saved and saved.sy or 0
        aimInputServo.prevError=nil
        aimInputServo.prevWorldPoint=nil
        aimInputServo.prevCameraPosition=nil
        aimInputServo.prevFov=nil
        aimInputServo.lastSent=Vector2.zero
        aimInputServo.stalledFrames=0
        aimInputServo.responseBoost=1
    end
    if aimInputServo.target~=target.model then
        aimInputServo.target=target.model
        aimInputServo.prevError=nil
        aimInputServo.prevWorldPoint=nil
        aimInputServo.prevCameraPosition=nil
        aimInputServo.lastSent=Vector2.zero
        aimInputServo.signFlipX=0
        aimInputServo.signFlipY=0
        aimInputServo.stalledFrames=0
        aimInputServo.responseBoost=1
    end

    -- Reproject the PREVIOUS world aim point through the CURRENT camera. This
    -- isolates the camera/input response from target movement: a running deer can
    -- no longer look like failed mouse input and poison sensitivity calibration.
    local responseError=nil
    if not nativeProjectileGuide and aimInputServo.prevWorldPoint and aimInputServo.prevError
        and aimInputServo.lastSent.Magnitude>=0.75
        and math.abs(effectiveFov-(aimInputServo.prevFov or effectiveFov))<0.75 then
        local cameraTravel=aimInputServo.prevCameraPosition
            and (Camera.CFrame.Position-aimInputServo.prevCameraPosition).Magnitude or 0
        if cameraTravel<=0.18 then
            local previousScreen=Camera:WorldToViewportPoint(aimInputServo.prevWorldPoint)
            if previousScreen.Z>0 then
                responseError=Vector2.new(previousScreen.X,previousScreen.Y)-centre
            end
        end
    end

    if aimInputServo.prevError and responseError and rawHeadError.Magnitude>8 then
        local previousMagnitude=aimInputServo.prevError.Magnitude
        local improvement=previousMagnitude-responseError.Magnitude
        local expected=math.max(0.65,previousMagnitude*0.0025)
        if improvement<expected then
            aimInputServo.stalledFrames=math.min(aimInputServo.stalledFrames+1,24)
        else
            aimInputServo.stalledFrames=math.max(aimInputServo.stalledFrames-2,0)
        end
        aimInputServo.responseBoost=math.clamp(1+math.max(aimInputServo.stalledFrames-3,0)*0.12,1,1.95)
    else
        aimInputServo.stalledFrames=math.max(aimInputServo.stalledFrames-1,0)
        aimInputServo.responseBoost=math.clamp(1+math.max(aimInputServo.stalledFrames-3,0)*0.12,1,1.95)
    end

    -- Measured non-response must not become increasingly aggressive input.
    -- A probe is only meaningful when both the attempted mouse movement and
    -- the previous aim error were substantial, with fixed-camera reprojection.
    local stalled=U.shouldBackoffAimInput(
        aimInputServo.stalledFrames,aimInputServo.lastSent.Magnitude,
        aimInputServo.prevError and aimInputServo.prevError.Magnitude,
        responseError and responseError.Magnitude)
    if stalled then
        hub.runtime.aimInputCooldownUntil=now()+0.55
        hub.aimDiagnostics.inputUnresponsiveEvents=
            (hub.aimDiagnostics.inputUnresponsiveEvents or 0)+1
        hub.aimDiagnostics.inputSuspended=true
        hub.aimDiagnostics.reason="INPUT UNRESPONSIVE"
        hub.aimState="INPUT WARNING"
        resetAimInputServo(false)
        hideAimGuide()
        return false
    end
    local moveX,moveY,flipX,flipY
    if nativeProjectileGuide then
        -- Use a bounded, stable controller for the native guide. This branch
        -- does not learn screen-per-count from an unrelated head projection.
        local gain=0.36
        local ppcX=math.max(aimInputServo.pxPerCountX,0.23)
        local ppcY=math.max(aimInputServo.pxPerCountY,0.23)
        moveX=math.abs(error.X)<=3 and 0
            or math.round(math.clamp(error.X*gain/ppcX,-32,32))
        moveY=math.abs(error.Y)<=3 and 0
            or math.round(math.clamp(error.Y*gain/ppcY,-32,32))
        flipX=false
        flipY=false
    else
        moveX,aimInputServo.pxPerCountX,aimInputServo.samplesX,flipX=servoAxis(
            error.X,
            aimInputServo.prevError and aimInputServo.prevError.X or nil,
            responseError and responseError.X or nil,
            aimInputServo.lastSent.X,
            aimInputServo.pxPerCountX,
            aimInputServo.samplesX,
            aimInputServo.responseBoost*playerTrackingBoost,
            scopedOptic
        )
        moveY,aimInputServo.pxPerCountY,aimInputServo.samplesY,flipY=servoAxis(
            error.Y,
            aimInputServo.prevError and aimInputServo.prevError.Y or nil,
            responseError and responseError.Y or nil,
            aimInputServo.lastSent.Y,
            aimInputServo.pxPerCountY,
            aimInputServo.samplesY,
            aimInputServo.responseBoost*playerTrackingBoost,
            scopedOptic
        )
    end
    if aimInputServo.calibrationCache[contextKey]==nil then
        -- Bound memory across weapon swaps, optics and very long sessions.
        if #aimInputServo.calibrationOrder>=64 then
            local oldest=table.remove(aimInputServo.calibrationOrder,1)
            aimInputServo.calibrationCache[oldest]=nil
        end
        aimInputServo.calibrationOrder[#aimInputServo.calibrationOrder+1]=contextKey
    end
    aimInputServo.calibrationCache[contextKey]={
        x=aimInputServo.pxPerCountX,y=aimInputServo.pxPerCountY,
        sx=aimInputServo.samplesX,sy=aimInputServo.samplesY
    }

    -- Response is fully automatic. Measured mouse response and current error
    -- choose the correction; saved/manual aim-strength values are ignored.
    if moveX~=0 or moveY~=0 then
        local moved,route=sendAimMouseDelta(moveX,moveY)
        hub.aimInputRoute=route or hub.aimInputRoute
        if not moved then
            hub.aimDiagnostics.reason=route=="not focused" and "ROBLOX NOT FOCUSED" or "INPUT FAILED"
            hub.aimDiagnostics.output=route=="not focused" and "FOCUS ROBLOX" or "INPUT FAILED"
            hub.aimDiagnostics.inputRoute=route
            hideAimGuide()
            resetAimInputServo(false)
            return false
        end
    end
    aimInputServo.prevError=rawHeadError
    aimInputServo.prevWorldPoint=nativeProjectileGuide and nil or point
    aimInputServo.prevCameraPosition=Camera.CFrame.Position
    aimInputServo.prevFov=effectiveFov
    aimInputServo.lastSent=Vector2.new(moveX,moveY)
    if flipX then aimInputServo.signFlipX+=1 end
    if flipY then aimInputServo.signFlipY+=1 end

    hub.aimDiagnostics.output="AUTO INPUT LOCK"
    hub.aimDiagnostics.inputRoute=hub.aimInputRoute
    hub.aimDiagnostics.responseBoost=aimInputServo.responseBoost
    hub.aimDiagnostics.stalledFrames=aimInputServo.stalledFrames
    hub.aimDiagnostics.failoverActive=aimMouseMove==nil
    hub.aimDiagnostics.routeHealthy=aimMouseMove~=nil and aimInputServo.stalledFrames<18
    hub.aimDiagnostics.inputContext=aimInputServo.contextKey
    hub.aimDiagnostics.cameraPersisted=true
    hub.aimDiagnostics.cameraWrite=nil
    hub.aimDiagnostics.pxPerCountX=aimInputServo.pxPerCountX
    hub.aimDiagnostics.pxPerCountY=aimInputServo.pxPerCountY
    hub.aimDiagnostics.servoSamples=math.min(aimInputServo.samplesX,aimInputServo.samplesY)

    -- The visual lead marker is useful only for projectile weapons.  Guns lock
    -- straight to the head, so drawing another marker on top of it adds clutter.
    local firearmVisual=U.isGunVisualContext(target.profile)
    local projectileVisual=projectileKind=="spear"
        or U.isBowProjectileKind(projectileKind)
    local showGuide=target.profile and target.profile.projectile==true
        and projectileVisual and not firearmVisual
        and not nativeProjectileGuide and onScreen
    hub.aimDiagnostics.gunVisualSuppressed=firearmVisual==true
    hub.aimDiagnostics.projectilePointVisible=showGuide==true
    if aimGuide then
        aimGuide.Position=UDim2.fromOffset(
            math.clamp(screen.X,8,math.max(Camera.ViewportSize.X-8,8)),
            math.clamp(screen.Y,8,math.max(Camera.ViewportSize.Y-8,8))
        )
        aimGuide.Visible=showGuide
    end

    local lockTolerance=nativeProjectileGuide and 4.0 or (scopedOptic and 1.25
        or math.max(2.5,math.min(math.max(aimInputServo.pxPerCountX,aimInputServo.pxPerCountY)*0.55,4.5)))
    local locked=screenError<=lockTolerance
    hub.aimDiagnostics.lockTolerance=lockTolerance
    -- A successful reticle alignment behind cover is NOT an unobstructed
    -- shot. Keep a distinct state for prefire preparation and live diagnostics.
    hub.aimState=covered and (locked and "PREFIRE" or "COVER")
        or (locked and "LOCK" or "PULL")
    hub.aimDiagnostics.reason=hub.aimState
    hub.aimDiagnostics.bowArcUnverified=U.isBowProjectileKind(projectileKind)
        and not bowNativeGuide and target.profile.gravityMeasured~=true
    hub.aimDiagnostics.angularError=nil
    hub.aimDiagnostics.screenError=screenError
    hub.aimDiagnostics.servoErrorPixels=error.Magnitude
    hub.aimPart=tostring(target.aimLabel or (target.aimPart and target.aimPart.Name) or "head")
    hub.aimTargetName=U.creatureDisplayName(target.model)
    hub.aimTargetDistance=target.distance
    hub.lastAimPoint=point
    aimRuntime.lastAppliedLook=nil
    aimMissSince=0
    return true
end

-- Read-only weapon-specific aiming audit. Real server-confirmed hits require
-- game results and must never be inferred merely from a camera/input lock.
function hub:debugAimReliability()
    local d=self.aimDiagnostics or {}
    local last=self.runtime.lastShotAimSnapshot or {}
    local kind=tostring(d.weaponKind or "unknown")
    return {version=VERSION,inputAvailable=self.capability.aimInput==true,
        inputRoute=self.aimInputRoute,weapon=tostring(d.weapon or "unknown"),
        weaponKind=kind,firearm=d.firearm==true,projectile=d.projectile==true,
        nativeGuide=d.spearNativeGuide==true or d.bowNativeGuide==true,
        gunVisualSuppressed=d.gunVisualSuppressed==true,
        gunHudSuppressed=d.gunHudSuppressed==true,
        projectilePointVisible=d.projectilePointVisible==true,
        state=tostring(self.aimState or "IDLE"),reason=tostring(d.reason or "UNKNOWN"),
        screenErrorPixels=tonumber(d.screenError),
        servoErrorPixels=tonumber(d.servoErrorPixels),
        servoSamples=tonumber(d.servoSamples) or 0,
        calibrationSamples=tonumber(d.calibrationSamples) or 0,
        gravitySamples=tonumber(d.gravitySamples) or 0,
        gravityMeasured=d.gravityMeasured==true,
        predictionBounded=d.predictionBounded==true,
        mountedThirdPerson=d.mountedThirdPerson==true,
        coverTarget=d.coverTarget==true,
        coverShotBlocked=d.coverShotBlocked==true,
        coverIntent=d.coverIntent==true,
        partialExposureBody=d.partialExposureBody==true,
        inputSuspended=d.inputSuspended==true,
        inputUnresponsiveEvents=tonumber(d.inputUnresponsiveEvents) or 0,
        inputCooldownSeconds=math.max(0,(self.runtime.aimInputCooldownUntil or 0)-now()),
        routeResponsive=d.routeHealthy==true,
        scopedPlayerOverride=d.scopedPlayerOverride==true,
        strafeFollowPixels=tonumber(d.dodgeFollowPixels) or 0,
        strafeFramePixels=tonumber(d.dodgeFramePixels) or 0,
        strafeReversal=d.dodgeReversal==true,
        lastShot=deepCopy(last),serverConfirmedHits=nil,
        hitValidation="NOT OBSERVED - INPUT LOCK IS NOT A CONFIRMED HIT"}
end

-- Track RMB independently of gameProcessedEvent. Walls consumes RMB in its own
-- controller, but the helper still needs an authoritative held/released state.
connect(UserInputService.InputBegan,function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton2 then
        if cfg.menuVisible or freecamActive or mouseOwnedByGameUi() then
            aimGestureBlocked=true
            aimUiBlocked=true
            setAimRmbHeld(false)
            aimReleaseHoldUntil=0
            hub.aimReleaseCommit=false
            hub.aimDiagnostics.reason="UI"
            return
        end
        aimUiBlocked=false
        setAimRmbHeld(true)
    end
end)
connect(UserInputService.InputEnded,function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton2 then
        setAimRmbHeld(false)
        local blocked=aimGestureBlocked or aimUiBlocked
            or now()<aimGestureReleaseBlockedUntil or mouseOwnedByGameUi()
        aimGestureBlocked=false
        if blocked then
            aimGestureReleaseBlockedUntil=now()+0.20
            aimUiBlocked=false
            aimReleaseHoldUntil=0
            hub.aimReleaseCommit=false
            return
        end
        beginAimReleaseCommit()
    end
end)

-- Prime on RMB begin; the late RenderStep below supplies continuous native look input.
ContextActionService:BindActionAtPriority(
    AIM_PRIME_ACTION,
    function(_,inputState,inputObject)
        if inputObject.UserInputType==Enum.UserInputType.MouseButton2 then
            if inputState==Enum.UserInputState.Begin then
                if cfg.menuVisible or freecamActive or mouseOwnedByGameUi() then
                    aimGestureBlocked=true
                    aimUiBlocked=true
                    setAimRmbHeld(false)
                    aimReleaseHoldUntil=0
                    hub.aimReleaseCommit=false
                    hub.aimDiagnostics.reason="UI"
                    return Enum.ContextActionResult.Pass
                end
                aimUiBlocked=false
                setAimRmbHeld(true)
                local active,weapon=activeAimContext()
                if active then
                    local target=selectTarget(true,weapon)
                    if target then applyAimHelper(target,1/60) end
                end
            elseif inputState==Enum.UserInputState.End or inputState==Enum.UserInputState.Cancel then
                setAimRmbHeld(false)
                local blocked=aimGestureBlocked or aimUiBlocked
                    or now()<aimGestureReleaseBlockedUntil or mouseOwnedByGameUi()
                aimGestureBlocked=false
                if blocked then
                    aimGestureReleaseBlockedUntil=now()+0.20
                    aimUiBlocked=false
                    aimReleaseHoldUntil=0
                    hub.aimReleaseCommit=false
                else
                    beginAimReleaseCommit()
                end
            end
        end
        return Enum.ContextActionResult.Pass
    end,
    false,
    Enum.ContextActionPriority.High.Value+1500,
    Enum.UserInputType.MouseButton2
)

-- Observe the actual fire control as well as RMB. Some Walls bows keep RMB held
-- for ADS while MouseButton1 performs the draw/release; the old RMB-only learner
-- therefore never saw those arrows and remained on a provisional gravity guess.
-- Arm on both edges: Begin covers instant crossbows, End covers charged bows.
ContextActionService:BindActionAtPriority(
    hub._aimShotObserverAction,
    function(_,inputState,inputObject)
        if inputObject.UserInputType==Enum.UserInputType.MouseButton1
            and (inputState==Enum.UserInputState.Begin or inputState==Enum.UserInputState.End) then
            local aiming=aimRmbHeld
                or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
                or now()<aimReleaseHoldUntil
            if aiming and not aimUiBlocked then
                if inputState==Enum.UserInputState.Begin then
                    local d=hub.aimDiagnostics
                    hub.runtime.lastShotAimSnapshot={
                        at=math.floor(now()*1000+0.5)/1000,
                        state=tostring(hub.aimState),
                        target=tostring(hub.aimTargetName or "none"):sub(1,65),
                        weapon=tostring(d.weapon or "unknown"):sub(1,70),
                        errorPixels=tonumber(d.screenError),
                        controllerError=tonumber(d.servoErrorPixels),
                        targetMotionPixels=tonumber(d.dodgeFramePixels),
                        strafeFollowPixels=tonumber(d.dodgeFollowPixels),
                        reversal=d.dodgeReversal==true,
                        coveredAtFire=d.coverShotBlocked==true,
                        partialExposureBody=d.partialExposureBody==true,
                        inputSuspended=d.inputSuspended==true,
                        coverIntent=d.coverIntent==true,
                        trackingBoost=tonumber(d.dodgeTrackingBoost),
                        inputRoute=tostring(hub.aimInputRoute),
                    }
                end
                hub.armBallisticLearning(now())
            end
        end
        return Enum.ContextActionResult.Pass
    end,
    false,
    Enum.ContextActionPriority.High.Value+1490,
    Enum.UserInputType.MouseButton1
)


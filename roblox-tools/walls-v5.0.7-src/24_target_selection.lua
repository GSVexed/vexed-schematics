local function selectTarget(fresh,preferredWeapon)
    Camera=Workspace.CurrentCamera or Camera
    if not Camera then return nil end
    local mounted=U.mountedAimContext()
    local origin=(mounted.active and mounted.origin) or currentOrigin()
    if not origin then return nil end
    local centre=U.aimReticleCentre(mounted)
    local weaponObject=preferredWeapon or equippedAimObject()
    if not weaponObject and lastAimWeapon and lastAimWeapon.Parent then weaponObject=lastAimWeapon end
    local profile=weaponProfile(weaponObject)
    -- A confirmed sniper lock must survive the narrow-FOV transition.
    -- This applies only to retention of the SAME previously acquired model.
    local scopedSniper=profile.firearm and weaponObject and (
        itemIdentity(weaponObject):find("sniper",1,true)~=nil
        or descendantMatchesTokens(weaponObject,{"sniper"}))
    local muzzle,muzzleObject=projectileLaunchOrigin(weaponObject)
    -- A stale bow viewmodel sometimes exposes a decorative muzzle attachment
    -- nowhere near the actual camera/hand. Solving drop from that location
    -- produces a trajectory that visibly disagrees with the reticle.
    local muzzleRejected=false
    if profile.projectile and muzzle and (muzzle-origin).Magnitude>
        (mounted.active and 18 or 9) then
        muzzle=nil
        muzzleObject=nil
        muzzleRejected=true
    end
    -- In native third person the camera is behind the rider. Spear/bow drop
    -- should be solved from the weapon or rider, not from behind the wolf.
    local launchOrigin=muzzle or (mounted.active and mounted.origin) or origin
    hub.aimDiagnostics.projectileMuzzleRejected=muzzleRejected
    hub.aimLaunchPoint=muzzleObject and muzzleObject:GetFullName()
        or (mounted.active and "Rider head (estimated)" or "Camera")
    local tNow=now()
    local diag=hub.aimDiagnostics

    local function buildCandidate(model,category,player,retention)
        if not model or not model.Parent then return nil,"gone" end
        if not U.alive(model) then return nil,"dead" end
        if not U.modeAllows(category) then return nil,"invalid" end
        if category~="EnemyPlayer" and U.playerCharacterAncestor(model) then return nil,"invalid" end
        if player and isFriendly(player) then return nil,"invalid" end
        if mounted.active and mounted.model and
            (model==mounted.model or model:IsDescendantOf(mounted.model)) then
            return nil,"invalid"
        end
        local root=U.getRoot(model)
        if not root then return nil,"invalid" end
        local distance=(root.Position-origin).Magnitude
        local maxDistance=cfg.combat.maxDistance*(retention and 1.12 or 1)
        if distance>maxDistance then return nil,"range" end
        local pointBlank=distance<=18
        local closeRange=distance<=40
        local headPoint,headPart,headLabel,headNamed
        if cfg.combat.headPriority then headPoint,headPart,headLabel,headNamed=U.resolveHeadAim(model) end
        local fallback=root.Position + root.CFrame.UpVector*math.clamp(root.Size.Y*0.35,0.25,1.4)
        local aimPoint=headPoint or fallback
        -- Named anatomy is already a real hit part. Aim through its centre instead
        -- of carrying the resolver's small visual lift into firearm/projectile math.
        -- Inferred anatomy keeps the lift because its part may sit below the skull.
        if headNamed and headPart then aimPoint=headPart.Position end
        local aimPart=headPart or root
        headLabel=headLabel or (cfg.combat.headPriority and "Body fallback" or "Upper body")
        local acquireScreen,onScreen=Camera:WorldToViewportPoint(aimPoint)

        -- When standing almost on top of a target, its head can leave the viewport
        -- even though the creature is directly in front of us. Use the upper body as
        -- a temporary pull point until the head re-enters view instead of dropping it.
        if closeRange and (acquireScreen.Z<=0 or not onScreen) then
            local fallbackScreen,fallbackOnScreen=Camera:WorldToViewportPoint(fallback)
            if fallbackScreen.Z>0 then
                local headError=(Vector2.new(acquireScreen.X,acquireScreen.Y)-centre).Magnitude
                local bodyError=(Vector2.new(fallbackScreen.X,fallbackScreen.Y)-centre).Magnitude
                if acquireScreen.Z<=0 or fallbackOnScreen or bodyError<headError then
                    aimPoint=fallback
                    aimPart=root
                    headLabel="Close pull"
                    acquireScreen,onScreen=fallbackScreen,fallbackOnScreen
                end
            end
        end
        if acquireScreen.Z<=0 then return nil,"screen" end
        local screenDist=(Vector2.new(acquireScreen.X,acquireScreen.Y)-centre).Magnitude
        local scopedRecovery=false
        if retention and scopedSniper and aimRuntime.lockedModel==model then
            -- A scope FOV change can push the head outside the viewport even
            -- while it remains directly ahead. Keep this single locked target
            -- within a bounded forward cone until the crosshair catches up.
            local offset=aimPoint-Camera.CFrame.Position
            if offset.Magnitude>0.01 and Camera.CFrame.LookVector:Dot(offset.Unit)>0.72 then
                scopedRecovery=true
            end
        end
        local radius=cfg.combat.radius*(retention and 1.38 or 1)
        -- The helper is automatic, so a target visibly on-screen should never be
        -- silently rejected just because a historical pixel-radius setting is small.
        radius=math.max(radius,Camera.ViewportSize.Magnitude*0.54)
        if closeRange then radius=math.max(radius,Camera.ViewportSize.Magnitude*0.92) end
        if not pointBlank and (not onScreen and not closeRange) and not scopedRecovery then
            return nil,"screen"
        end
        if not pointBlank and screenDist>radius and not scopedRecovery then
            return nil,"fov"
        end
        local visible=U.pointVisible(origin,aimPoint,model)
        if not visible and closeRange and U.pointVisible(origin,fallback,model) then
            -- At close range do not drop a whole creature merely because the exact
            -- head point is hidden by its own animation/rig for a frame. Pull using
            -- the visible upper body, then return to the head as soon as it clears.
            aimPoint=fallback
            aimPart=root
            headLabel="Close body pull"
            visible=true
        elseif not visible and not cfg.combat.headPriority then
            if U.pointVisible(origin,fallback,model) then
                aimPoint=fallback
                aimPart=root
                headLabel="Upper body"
                visible=true
            end
        end
        -- Guns/hitscan should sit directly on the resolved head point. Projectile
        -- weapons retain the lead/drop point because that is the useful launch solution.
        local predicted,reachable,predictionBounded
        local predictionPart=profile.projectile and root or aimPart
        if profile.firearm then
            predicted,reachable=aimPoint,true
        else
            predicted,reachable=predictedAimPoint(aimPoint,predictionPart,launchOrigin,profile)
            predicted,predictionBounded=sanitizeProjectilePrediction(aimPoint,predicted,launchOrigin,profile,predictionPart)
        end
        -- A spear with a live native trajectory guide may be reachable even
        -- when our uncalibrated ballistic guess says otherwise.
        if profile.projectile and not reachable and not closeRange
            and profile.kind~="spear" then return nil,"arc" end
        local candidate={
            model=model,player=player,category=category,origin=origin,distance=distance,
            screenDistance=screenDist,profile=profile,basePoint=aimPoint,motionPart=predictionPart,
            aimPart=aimPart,aimLabel=headLabel,visible=visible,launchOrigin=launchOrigin,
            point=predicted,ballisticReachable=reachable,predictionBounded=predictionBounded==true,
            closeRange=closeRange,pointBlank=pointBlank,
            scopedRecovery=scopedRecovery
        }
        return candidate,visible and "visible" or "occluded"
    end

    -- A held RMB session owns one target. Do not continuously re-shop for a marginally
    -- better target; release only for death/range/FOV or sustained real occlusion.
    if (cfg.combat.stickiness or scopedSniper) and aimRuntime.lockedModel then
        local player=aimRuntime.lockedPlayer
        local category=aimRuntime.lockedCategory
        if player and player.Character~=aimRuntime.lockedModel then
            aimRuntime.lockedModel=nil
        else
            local candidate,state=buildCandidate(aimRuntime.lockedModel,category,player,true)
            if candidate and state=="visible" then
                aimRuntime.lastVisibleAt=tNow
                if not profile.projectile and not U.pointVisible(origin,candidate.point,candidate.model) then
                    candidate.point=candidate.basePoint
                end
                hub.lastTarget=candidate.model
                hub.lastTargetAt=tNow
                return candidate
            end
            if candidate and state=="occluded" and tNow-aimRuntime.lastVisibleAt<=0.34 then
                diag.reason="HOLD"
                hub.lastTarget=candidate.model
                hub.lastTargetAt=tNow
                return nil
            end
            if state=="dead" or state=="gone" then
                diag.reason="DEAD"
                hub.lastTarget=nil
                hub.lastTargetAt=0
            end
            aimRuntime.lockedModel=nil
            aimRuntime.lockedCategory=nil
            aimRuntime.lockedPlayer=nil
            aimRuntime.lastPoint=nil
            aimRuntime.lastPredictionOffset=nil
        end
    elseif aimRuntime.lockedModel then
        aimRuntime.lockedModel=nil
        aimRuntime.lockedCategory=nil
        aimRuntime.lockedPlayer=nil
        aimRuntime.lastPoint=nil
        aimRuntime.lastPredictionOffset=nil
    end

    local best,bestScore
    local targetList=collectTargets(fresh==true)
    diag.weaponKind=profile.kind
    diag.projectile=profile.projectile==true
    diag.candidates=#targetList
    diag.visible=0
    diag.blocked=0
    diag.range=0
    diag.fov=0
    diag.arc=0
    diag.invalid=0
    diag.dead=0
    diag.gone=0
    diag.behind=0
    diag.screen=0
    for _,entry in ipairs(targetList) do
        local candidate,state=buildCandidate(entry.model,entry.category,entry.player,false)
        if candidate and state=="visible" then
            diag.visible+=1
            -- Crosshair proximity dominates, but point-blank/close targets should
            -- never lose merely because their head is near an edge of the screen.
            local screenWeight=candidate.pointBlank and 0.24 or (candidate.closeRange and 0.58 or 1)
            local score=candidate.screenDistance*screenWeight + candidate.distance*0.006 + U.categoryPriority(entry.category)*0.08
            if not bestScore or score<bestScore then
                bestScore=score
                best=candidate
            end
        elseif state=="occluded" then
            diag.blocked+=1
        elseif state=="range" then
            diag.range+=1
        elseif state=="arc" then
            diag.arc+=1
        elseif state=="fov" then
            diag.fov+=1
        elseif state=="screen" then
            diag.screen+=1
        elseif state=="dead" then
            diag.dead+=1
        elseif state=="gone" then
            diag.gone+=1
        elseif state=="invalid" then
            diag.invalid+=1
        end
    end
    if best then
        diag.reason="LEAD"
        aimRuntime.lockedModel=best.model
        aimRuntime.lockedCategory=best.category
        aimRuntime.lockedPlayer=best.player
        aimRuntime.lastVisibleAt=tNow
        aimRuntime.lockStartedAt=tNow
        aimRuntime.lastPoint=nil
        if not profile.projectile and not U.pointVisible(origin,best.point,best.model) then best.point=best.basePoint end
        hub.lastTarget=best.model
        hub.lastTargetAt=tNow
    else
        if diag.arc>0 then diag.reason="OUT OF ARC"
        elseif diag.blocked>0 then diag.reason="BLOCKED"
        elseif diag.screen>0 then diag.reason="OFF SCREEN"
        elseif diag.fov>0 then diag.reason="OUTSIDE FOV"
        elseif diag.range>0 then diag.reason="OUT OF RANGE"
        elseif diag.dead>0 and diag.dead>=diag.candidates then diag.reason="DEAD"
        elseif diag.invalid>0 or diag.gone>0 then diag.reason="NO VALID TARGET"
        elseif diag.candidates>0 then diag.reason="NO VISIBLE TARGET"
        else diag.reason="NO TARGET" end
        if fresh then hub.lastTarget=nil end
    end
    return best
end
hub.selectTarget=selectTarget

function hub:debugAimSnapshot()
    local list=collectTargets(true)
    local ownRoot=LocalPlayer.Character and U.getRoot(LocalPlayer.Character)
    local nearby={}
    for _,entry in ipairs(list) do
        local root=U.getRoot(entry.model)
        local head,_,headLabel=U.resolveHeadAim(entry.model)
        local dist=(root and ownRoot) and (root.Position-ownRoot.Position).Magnitude or math.huge
        nearby[#nearby+1]={
            name=U.creatureDisplayName(entry.model),
            model=entry.model:GetFullName(),
            category=entry.category,
            distance=math.floor(dist+0.5),
            root=root and root.Name or "none",
            head=headLabel or "none",
            hasHead=head~=nil,
            alive=U.alive(entry.model),
        }
    end
    table.sort(nearby,function(a,b) return a.distance<b.distance end)
    while #nearby>12 do table.remove(nearby) end
    return {
        version=VERSION,
        aimState=hub.aimState,
        aimTarget=hub.aimTargetName,
        inputRoute=hub.aimInputRoute,
        inputAvailable=hub.capability.aimInput,
        diagnostics=deepCopy(hub.aimDiagnostics),
        candidateCount=#list,
        nearby=nearby,
    }
end


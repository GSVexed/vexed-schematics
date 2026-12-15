-- Compact read-only health snapshot for debugging long matches without
-- changing any game assets, player data, or input.
function hub:debugRuntimeHealth()
    local function count(t)
        local n=0
        for _ in pairs(t or {}) do n+=1 end
        return n
    end
    local pendingWorld=0
    for _ in pairs(U.pendingWorldModels) do pendingWorld+=1 end
    local pendingCombat=0
    for _ in pairs(U.pendingCombatModels) do pendingCombat+=1 end
    return {
        version=VERSION,
        active=self.active,
        listeners={global=#self.connections,death=self.runtime.deathWatchCount,
            players=count(self.runtime.playerLifecycleConnections)},
        visuals={highlights=count(self.highlights),tags=count(self.tags),
            world=count(self.trackedWorld),combat=count(self.combatTargets),
            created=self.highlightStats.created,evicted=self.highlightStats.evicted,
            denied=self.highlightStats.denied,repairs=self.highlightStats.repairs,
            reconcilePasses=self.espReconcile.passes,
            reconcileMissing=self.espReconcile.missing,
            reconcileRepaired=self.espReconcile.repaired,
            reconcileAttempts=self.espReconcile.attempts,
            outlineLimit=U.MAX_HUB_OUTLINES,worldOutlineLimit=U.MAX_WORLD_OUTLINES,
            oreOutlineLimit=U.MAX_ORE_OUTLINES,atBudget=self.highlightStats.atBudget,
            peak=self.highlightStats.peak,
            nativeHighlights=self.highlightStats.nativeCount or 0,
            nativeHighlightScanComplete=self.highlightStats.nativeScanComplete==true,
            effectiveOutlineLimit=self.highlightStats.effectiveLimit or 150,
            quotaPrunes=self.highlightStats.nativeQuotaPrunes or 0,
            deniedByCategory=deepCopy(self.highlightStats.deniedByCategory)},
        streaming={pendingWorld=pendingWorld,pendingCombat=pendingCombat,
            rescuePasses=U.threatRescueStats.passes,rescueNearby=U.threatRescueStats.nearby,
            rescueViews=U.threatRescueStats.views,nearParts=U.threatRescueStats.nearParts,
            outerParts=U.threatRescueStats.outerParts,
            nearSaturated=U.threatRescueStats.nearSaturated,
            outerSaturated=U.threatRescueStats.outerSaturated,
            actorValueChanges=self.streamingGuard.actorValueEvents or 0},
        performance=deepCopy(self.performance),
        playerRange=self:debugPlayerRangeCoverage(),
        espReliability=self:debugEspReliability(),
        -- Independent physical model audit, not merely existing tracked entries.
        nearbyThreatCoverage={source="PASSIVE_CACHED",
            scannedParts=self.urgentThreatStats and self.urgentThreatStats.nearParts or 0,
            missingMarkers=self.urgentThreatStats and self.urgentThreatStats.missingMarkers or 0,
            lastAt=self.urgentThreatStats and self.urgentThreatStats.lastAt or 0,
            note="Call debugNearbyThreatGaps(radius) only when a full physics audit is needed."},
        closeThreat=deepCopy(self.urgentThreatStats),
        recentThreatGaps=deepCopy(self.urgentGapHistory),
        aimReliability=self:debugAimReliability(),
        combatSafety=self:debugCombatSafety(),
        factionRelations=self:debugFactionRelations(),
        espPolicy={mode="ALL_REPLICATED",playersRange=cfg.visuals.playerRange,
            worldRange=cfg.visuals.maxDistance,oreRange=cfg.visuals.oreRange},
        oreFinder=self:debugOreFinder(),
        sectorCompass=self:debugSectorCompass(),
        worldStreaming=self:debugWorldStreaming(),
        aim={state=self.aimState,weapon=self.aimDiagnostics and self.aimDiagnostics.weapon,
            reason=self.aimDiagnostics and self.aimDiagnostics.reason,
            candidateCount=self.aimDiagnostics and self.aimDiagnostics.discoveryCandidates,
            dodgeFollowPixels=self.aimDiagnostics and self.aimDiagnostics.dodgeFollowPixels,
            dodgeFramePixels=self.aimDiagnostics and self.aimDiagnostics.dodgeFramePixels,
            dodgeReversal=self.aimDiagnostics and self.aimDiagnostics.dodgeReversal,
            projectileReversal=self.aimDiagnostics and self.aimDiagnostics.projectileReversal,
            lastShot=deepCopy(self.runtime.lastShotAimSnapshot)},
        weaponReadiness=self:debugWeaponReadiness(),
        death=self:debugDeathState(),
        corpseTargetAudit=self:debugCorpseTargetAudit(),
        saveState=self.saveState,
        settingsBackup=self.settingsBackupState,
        settingsRecoveryError=self.settingsLoadFailure,
        startupRollbackAvailable=type(self.earlyUnload)=="function",
    }
end

-- Read-only coverage report: distinguishes an unreplicated character from
-- an outline that should have rendered. Never changes character transparency.
-- Current player coverage is distinct from world-object range. It separates
-- fully replicated characters beyond the former 900/2500 caps from characters
-- with missing streamed roots. It never invents an unseen player's location.
function hub:debugPlayerRangeCoverage()
    local observer,observerKind=U.espObserverPosition()
    local report={version=VERSION,range=0,rangeMode="ALL_REPLICATED",
        observer=observerKind,freecam=cfg.camera.freeView==true,
        visualWorldRange=cfg.visuals.maxDistance,
        playersTotal=0,eligible=0,outlined=0,tagged=0,
        characterNotReplicated=0,rootNotReplicated=0,
        deadOrRetired=0,outsideConfiguredRange=0,missingOutline=0,
        farBeyondLegacyRange=0,examples={}}
    for _,player in ipairs(Players:GetPlayers()) do
        if player~=LocalPlayer then
            report.playersTotal+=1
            local model=player.Character
            if model and model.Parent and U.alive(model) then
                local root=U.getRoot(model)
                if not root or not observer then
                    report.rootNotReplicated+=1
                else
                    local distance=(root.Position-observer).Magnitude
                    if not U.playerEspWithinRange(distance,cfg.visuals.playerRange) then
                        report.outsideConfiguredRange+=1
                    else
                        report.eligible+=1
                        if distance>2500 then report.farBeyondLegacyRange+=1 end
                        local h=hub.highlights[model]
                        if h and h.Parent and h.Adornee==model and h.Enabled then
                            report.outlined+=1
                        else
                            report.missingOutline+=1
                            if #report.examples<8 then
                                report.examples[#report.examples+1]={
                                    name=player.Name,distance=math.floor(distance+0.5),
                                }
                            end
                        end
                        local tag=hub.tags[model]
                        if tag and tag.Parent and tag.Adornee then report.tagged+=1 end
                    end
                end
            else
                if not model or not model.Parent then
                    report.characterNotReplicated+=1
                else
                    report.deadOrRetired+=1
                end
            end
        end
    end
    return report
end

function hub:debugEspCoverage(maxDistance)
    local requested=tonumber(maxDistance) or 0
    local range=requested<=0 and 0 or math.clamp(requested,50,120000)
    local observer=U.espObserverPosition()
    local report={
        version=VERSION,range=range,
        players={inRange=0,outlined=0,backup=0,missingOutline=0,missingBoth=0,unreplicated=0},
        hostiles={tracked=0,outlined=0,backup=0,missingOutline=0,missingBoth=0},
        examples={},highlightBudget=200,
        highlightsCreated=self.highlightStats.created,
        highlightsEvicted=self.highlightStats.evicted,
        highlightsDenied=self.highlightStats.denied,
        nearQuerySaturated=U.threatRescueStats.nearSaturated,
        outerQuerySaturated=U.threatRescueStats.outerSaturated,
    }
    local function outlined(model)
        local h=self.highlights[model]
        return h~=nil and h.Parent~=nil and h.Enabled==true
            and h.Adornee==model and h.OutlineTransparency<1
    end
    local function backed(model)
        local b=self.emergencyMarkers[model]
        return b~=nil and b.Parent~=nil and b.Enabled==true and b.Adornee~=nil
    end
    local function example(kind,model,distance)
        if #report.examples>=10 then return end
        report.examples[#report.examples+1]={
            type=kind,name=model.Name,
            distance=math.floor(distance+0.5)
        }
    end
    for _,player in ipairs(Players:GetPlayers()) do
        if player~=LocalPlayer and player.Character then
            local model=player.Character
            if U.alive(model) then
                local root=U.getRoot(model)
                if not root then
                    report.players.unreplicated+=1
                elseif observer then
                    local distance=(root.Position-observer).Magnitude
                    if range==0 or distance<=range then
                        report.players.inRange+=1
                        local ring=backed(model)
                        if ring then report.players.backup+=1 end
                        if outlined(model) then
                            report.players.outlined+=1
                        else
                            report.players.missingOutline+=1
                            if not ring then
                                report.players.missingBoth+=1
                                example("PLAYER",model,distance)
                            end
                        end
                    end
                end
            end
        end
    end
    for model,category in pairs(self.trackedWorld) do
        if (category=="Boss" or category=="Elite" or category=="Mob")
            and model and model.Parent and U.alive(model) and observer then
            local root=U.getRoot(model)
            if root then
                local distance=(root.Position-observer).Magnitude
                if range==0 or distance<=range then
                    report.hostiles.tracked+=1
                    local ring=backed(model)
                    if ring then report.hostiles.backup+=1 end
                    if outlined(model) then
                        report.hostiles.outlined+=1
                    else
                        report.hostiles.missingOutline+=1
                        if not ring then
                            report.hostiles.missingBoth+=1
                            example("MOB",model,distance)
                        end
                    end
                end
            end
        end
    end
    return report
end

-- On-demand evidence, NOT a promise of successful server hit registration.
-- Structural boot health, executor mouse feedback and render/ESP coverage
-- must be reported independently so a green boot is not called a green fight.
function hub:debugCombatSafety()
    local d=self.aimDiagnostics or {}
    local highlights=self.highlightStats or {}
    local cooldown=math.max(0,(self.runtime.aimInputCooldownUntil or 0)-now())
    return {version=VERSION,
        aimEnabled=cfg.combat.aimAssist==true,
        inputRouteAvailable=self.capability.aimInput==true,
        inputRoute=tostring(self.aimInputRoute or "none"),
        inputRouteResponsive=d.routeHealthy==true,
        inputSuspended=cooldown>0 or d.inputSuspended==true,
        cooldownSeconds=math.floor(cooldown*100+0.5)/100,
        unresponsiveEvents=tonumber(d.inputUnresponsiveEvents) or 0,
        servoSamples=tonumber(d.servoSamples) or 0,
        aimState=tostring(self.aimState or "IDLE"),
        coveredPlayer=d.coverShotBlocked==true,
        exposedBodyFallback=d.partialExposureBody==true,
        lastTarget=self.lastTarget and tostring(self.lastTarget.Name) or nil,
        nativeHighlights=highlights.nativeCount or 0,
        nativeScanComplete=highlights.nativeScanComplete==true,
        effectiveHubHighlightLimit=highlights.effectiveLimit or 150,
        quotaPrunes=highlights.nativeQuotaPrunes or 0,
        recentThreatMarkerGaps=self.urgentThreatStats
            and self.urgentThreatStats.missingMarkers or 0,
        hitsConfirmedByServer=nil,
        hitRegistrationValidated=false,
        note="A reticle LOCK is not a confirmed server hit."}
end

-- Compact, read-only systemwide health. A green boot is not proof of a
-- registered shot, and a non-replicated entity cannot be reported as visible.
function hub:debugSystemAudit()
    local errors=self.runtime.subsystemErrors or {total=0,byName={},recent={}}
    local world=self.runtime.worldVisualScheduler or {}
    local close=self.urgentThreatStats or {}
    local o=self.highlightStats or {}
    local aim=self.aimDiagnostics or {}
    local saved=self.saveState
    local function count(map)
        local n=0
        for _ in pairs(map or {}) do n+=1 end
        return n
    end
    local cooldown=math.max(0,(self.runtime.aimInputCooldownUntil or 0)-now())
    local exceptionPause=math.max(0,(self.runtime.aimExceptionPauseUntil or 0)-now())
    return {
        version=VERSION,build=BUILD,active=self.active==true,
        scope="client-replicated actors and local input only",
        release={bootHealthy=self.health.gui==true
                and self.health.input==true and self.health.camera==true,
            loadedVersion=VERSION,serverHitEvidence=false,
            gameStreamingComplete=self.streamingGuard.fullScanCompleted==true},
        inputs={menuBound=self.runtime.menuBindOk==true,
            physicalMenuKey=cfg.input.menuKeyCode,
            aimRoute=tostring(self.aimInputRoute or "none"),
            aimRouteAvailable=self.capability.aimInput==true,
            aimUnresponsiveEvents=tonumber(aim.inputUnresponsiveEvents) or 0,
            aimSuspensionSeconds=math.floor(cooldown*100)/100,
            aimExceptionSeconds=math.floor(exceptionPause*100)/100,
            uiGestureBlocked=aim.gestureBlocked==true},
        targetSelection={mode=cfg.combat.targetMode,
            current=tostring(self.aimTargetName or "none"),
            aimState=tostring(self.aimState or "IDLE"),
            visibleCount=tonumber(aim.visible) or 0,
            broadRejected=tonumber(aim.broadPhaseRejected) or 0,
            detailedChecks=tonumber(aim.precisionChecks) or 0,
            detailedDeferred=tonumber(aim.precisionSkipped) or 0,
            coverPrefire=aim.coverTarget==true,
            partialBody=aim.partialExposureBody==true,
            hitConfirmedByServer=nil},
        esp={players=count(Players:GetPlayers())-1,
            outlines=count(self.highlights),emergencyRings=count(self.emergencyMarkers),
            worldTracked=count(self.trackedWorld),
            nativeHighlights=o.nativeCount or 0,quota=o.effectiveLimit or 150,
            quotaPrunes=o.nativeQuotaPrunes or 0,
            deferredWorld=world.deferred or 0,
            worldProcessed=world.processed or 0,
            worldErrors=world.failures or 0,
            worldDue=world.due or 0,
            worldLastSelected=world.lastSelected or 0,
            worldNearDue=world.nearDue or 0,
            worldDistantDue=world.distantDue or 0,
            worldCursor=self.runtime.worldVisualCursor or 1,
            outlineOrBackup=type(U.visualCoverageSufficient)=="function",
            combatProcessed=world.combatRefresh or 0,
            closeThreatPasses=close.nearPasses or 0,
            closeThreatPartCount=close.nearParts or 0,
            recentThreatGapCount=#(self.urgentGapHistory or {})},
        persistence={saveState=saved,backup=self.settingsBackupState,
            source=self.settingsLoadSource,lastError=self.lastSaveError,
            oreEnabled=cfg.visuals.ores,oreDeposits=cfg.visuals.oreDeposits,
            oreNodes=cfg.visuals.oreNodes,oreLabels=cfg.visuals.oreLabels},
        freecam={active=cfg.camera.freeView==true,
            zoomEnabled=cfg.camera.zoom==true,
            lastSectorMode=self.streamingGuard.mode},
        faction={explicitAllySupport=type(U.explicitFactionAlly)=="function",
            guiWatchers=count(self.runtime.factionGuiTextWatchers),
            changes=self.runtime.factionIdentityChanges or 0},
        performance={avgFrameMs=self.performance.avgFrameMs,
            frameSpikes=self.performance.spikes,
            discoveryAvgMs=self.performance.discoveryAvgMs,
            broadScansDeferred=self.streamingGuard.broadScansDeferred,
            visualAvgMs=self.performance.subsystems.worldVisual.avgMs,
            visualLastMs=self.performance.subsystems.worldVisual.lastMs or 0,
            visualPeakMs=self.performance.subsystems.worldVisual.maxMs,
            urgentAvgMs=self.performance.subsystems.urgentCombat.avgMs,
            closeThreatAvgMs=self.performance.subsystems.closeThreatLane.avgMs,
            threatRescueAvgMs=self.performance.subsystems.threatRescue.avgMs},
        errors={total=errors.total or 0,byName=deepCopy(errors.byName),
            recent=deepCopy(errors.recent)},
        limits="Cannot guarantee server hit registration or detect entities not replicated by Walls."
    }
end

function hub:healthCheck()
    self.health.rc43VisualCoverageOr=type(U.visualCoverageSufficient)=="function"
    self.health.rc43FairVisualPlanner=type(U.planWorldVisualJobs)=="function"
    self.health.rc42SystemAudit=type(self.debugSystemAudit)=="function"
    self.health.rc42ExceptionIsolation=type(U.safeSubsystemCall)=="function"
    self.health.rc42CooperativeWorkBudget=type(U.worldVisualBatchBudget)=="function"
    self.health.rc42FactionIdentity=type(U.sameKnownFactionId)=="function"
    self.health.runtimeSafe=true
    self.health.rc41CombatSafetyTelemetry=type(self.debugCombatSafety)=="function"
    self.health.rc41DynamicHighlightBudget=type(U.effectiveHubHighlightLimit)=="function"
    self.health.rc41NarrowAimAcquisition=type(U.combatAcquisitionRadius)=="function"
    self.health.aimInput=self.capability and self.capability.aimInput==true or false
    self.health.uiRmbGuard=type(mouseOwnedByGameUi)=="function"
    self.health.uiRmbGuardStrict=true
    self.health.rangedOnlyAim=true
    self.health.shotSynchronized=true
    self.health.nativeAimSync=true
    self.health.lifecycleSafe=true
    self.health.longSessionPolish=true
    self.health.bowHeadAnchor=true
    self.health.bowProvisionalGravityRamp=true
    self.health.bowSampleKindIsolation=true
    self.health.bowCalibrationSchema2=true
    self.health.nativeBowArcAim=true
    self.health.nativeBowGuideOriginGate=true
    self.health.separateBowNativeInputCalibration=true
    self.health.menuMissedKeyReleaseRecovery=true
    self.health.oreCanonicalCleanupBounded=true
    self.health.originalDepositNamePreserved=true
    self.health.depositGenericIdRejected=true
    self.health.depositMaterialMetadataRecovery=true
    self.health.depositLateMaterialRefresh=true
    self.health.persistentPhysicalMenuBind=true
    self.health.menuRawKeyDiagnostics=true
    self.health.serializedTaggedOreScan=true
    self.health.sectorTeleportSettings=true
    self.health.settingsFalsePreserved=true
    self.health.bowScreenDropAllowance=true
    self.health.bowLaunchOriginSanity=true
    self.health.boundedProjectileLead=true
    self.health.projectileShotObserver=true
    self.health.potassiumRegisterSafe=true
    self.health.namespaceRegisterReduction=true
    self.health.freecamSnapshotSafe=true
    self.health.freecamHandoffSafe=true
    self.health.discoveryCache=true
    self.health.espRootReuse=true
    self.health.freecamVisibilityRelease=true
    self.health.freecamHandoffCleanup=true
    self.health.sniperRecognition=true
    self.health.scopeFovPreservation=true
    self.health.scopedAimCalibration=true
    self.health.scopedCalibrationPersistence=true
    self.health.scopedLowSensitivityProbe=true
    self.health.readOnlyEspCoverage=true
    self.health.adaptiveViewScanCadence=true
    self.health.adaptiveOuterScanCadence=true
    self.health.runtimeFrameProfiling=true
    self.health.compactLiveDiagnostics=true
    self.health.optInDiagnosticsCopy=true
    self.health.explicitInputModeLedger=true
    self.health.weaponProfileInvariants=true
    self.health.noExtraInputBindings=true
    self.health.registryEspReconciliation=true
    self.health.streamingActorAttributeRecovery=true
    self.health.forwardDeclaredActorWatch=true
    self.health.closeUncappedThreatQuery=true
    self.health.urgentCombatQueue=type(self.urgentThreatStats)=="table"
    self.health.rc37UrgentQueueScopeFixed=true
    self.health.rc37NearCoverageAudit=type(self.debugNearbyThreatGaps)=="function"
    self.health.rc37AimReliabilityAudit=type(self.debugAimReliability)=="function"
    self.health.rc37FactionRefresh=type(self.debugFactionRelations)=="function"
    self.health.rc37CloseLaneProfile=type(self.performance.subsystems.closeThreatLane)=="table"
    self.health.rc37UrgentQueueProfile=type(self.performance.subsystems.urgentCombat)=="table"
    self.health.rc37LateNpcValueWatcher=type(U.actorValueConnections)=="table"
    self.health.rc37SettingsBackup=self.settingsBackupState~="NONE"
    self.health.immediateMobVisualRepair=true
    self.health.spawnMetadataImmediateRefresh=true
    self.health.closeThreatPerformanceBackoff=true
    self.health.deepNestedThreatFairness=true
    self.health.continuousReplicatedActorSurvey=true
    self.health.playerRootTransientGrace=true
    self.health.playerSafetyHollowRing=true
    self.health.mobFallbackHollowRing=true
    self.health.highlightGeometryRefresh=true
    self.health.playerLifeInitialFalseGuard=true
    self.health.cosmeticSafePlayerBodyBfs=true
    self.health.nearestFirstEspRepair=true
    self.health.emergencyThreatMarker=true
    self.health.independentLongRangePlayerESP=true
    self.health.playerNameFullRange=true
    self.health.playerStreamingTransparency=true
    self.health.cameraRelativeFreecamESP=true
    self.health.extendedSectorPlayerRange=true
    self.health.unlimitedReplicatedPlayerESP=true
    self.health.unlimitedReplicatedWorldESP=true
    self.health.unlimitedReplicatedOreESP=true
    self.health.unlimitedWorldAndHostileLabels=false -- outlines unlimited by range, ordinary labels bounded
    self.health.allEspRangesZero=true
    self.health.roundRobinViewFolderCoverage=true
    self.health.localThreatPhysicsBounded=true
    self.health.oreDisableCleanupSafe=true
    self.health.unlimitedPlayerNameTags=true
    self.health.gearSafeCustomPlayerRoot=true
    self.health.nestedPlayerBodyRecovery=true
    self.health.independentOreFinder=true
    self.health.oreNodeDepositFilters=true
    self.health.oreEHotkey=true
    self.health.oreEInteractionPriority=true
    self.health.oreEReleaseOnlyToggle=true
    self.health.oreEProximityPromptGuard=true
    self.health.oreECustomUiGuard=true
    self.health.oreEHoldGuard=true
    self.health.ukBackquoteTildeMenu=true
    self.health.ukWorldKeyMenuRecovery=true
    self.health.oreSectionPriorityDiscovery=true
    self.health.oreSectionStatusHonesty=true
    self.health.oreTaggedScanBounded=true
    self.health.priorityMenuInputBinding=true
    self.health.backquoteMenuOnly=false
    self.health.rightCtrlUnbound=false
    self.health.oreReadOnlyScan=true
    self.health.terrainStreamingLoadGuard=true
    self.health.incrementalWorldScan=true
    self.health.noStreamingRadiusOverrides=true
    self.health.pressureAwareWideScan=true
    self.health.terrainReadOnlyDiagnostics=true
    self.health.rmbGestureCaptureIsolation=true
    self.health.transparentHeadCacheRecovery=true
    self.health.taggedThreatSweepFairness=true
    self.health.unifiedEntityRegistry=true
    self.health.canonicalAimDiscovery=true
    self.health.registryDeathReconciliation=true
    self.health.registryCoverageAudit=true
    self.health.twoTierThreatDiscovery=true
    self.health.closeThreatRefreshPriority=true
    self.health.scanSaturationDiagnostics=true
    self.health.transientZombieStreamRecovery=true
    self.health.nestedZombieViewRecovery=true
    self.health.cachedZombieOutlineRepair=true
    self.health.nearbyThreatESPRecovery=true
    self.health.taggedZombieRescan=true
    self.health.roundRobinZombieDiscovery=true
    self.health.hammerRepairInputIsolation=true
    self.health.noHammerBallisticLearning=true
    self.health.playerPriorityHighlightBudget=true
    self.health.highlightVisualRecovery=true
    self.health.coalescedWorldStreaming=true
    self.health.ownerValueTypeSafe=true
    self.health.boundedDeathListeners=true
    self.health.playerLifecycleDisconnect=true
    self.health.negativeEntityIdCache=true
    self.health.boundedHealthLookup=true
    self.health.ownedMountLookupCache=true
    self.health.sniperMeleeGuard=true
    self.health.lastFrameDeathGuard=true
    self.health.deadTargetEviction=true
    self.health.playerDeathPostPositiveTerminal=true
    self.health.playerHumanoidStateDeathWatch=true
    self.health.detachedPlayerCorpseRejection=true
    self.health.enemyPlayerCoverPrefire=true
    self.health.corpseAimGuard=true
    self.health.reversalResponsiveBallistics=true
    self.health.headBoundedStrafeFollow=true
    self.health.lastShotAimTelemetry=true
    self.health.worldLootBodyIsolated=true
    self.health.sectorHudRetired=true
    self.health.retiredPlayerCorpseIsolation=true
    self.health.nativeCharacterCollisions=true
    self.health.eventDrivenDeathWatch=true
    self.health.sniperFirearmPriority=true
    self.health.directRangedIdentityPriority=true
    self.health.firearmLeadMarkerOff=true
    self.health.playerNativeHeadPriority=true
    self.health.armorCacheInvalidation=true
    self.health.tagAnchorRecovery=true
    self.health.playerGuiLabelHost=true
    self.health.readOnlyAppearanceAudit=true
    self.health.batchedWorldRefresh=true
    self.health.boundedAimMemory=true
    self.health.respawnAimCacheReset=true
    self.health.playerAppearanceIsolation=true
    self.health.armorSafeWorldScan=true
    self.health.clientVisualContainer=true
    self.health.wolfNativeOnly=true
    self.health.noExtraWolfRemoteCalls=true
    self.health.scopedHeadMicroTracking=true
    self.health.sniperSingleLoop=true
    self.health.sniperOffscreenRetention=true
    self.health.sniperAdsWeaponRetention=true
    self.health.sniperHoldTrace=true
    self.health.cursorLifecycleRecovery=true
    self.health.throwingSpearProfile=true
    self.health.spearBallisticLearning=true
    self.health.explicitFactionAllies=true
    self.health.selectiveTargetInvalidation=true
    self.health.lowerDiscoveryScanRate=true
    self.health.persistedProjectileCalibration=true
    self.health.mountedThirdPersonDetection=true
    self.health.mountedRiderOcclusion=true
    self.health.mountedWeaponHandoff=true
    self.health.mountedInputCalibrationIsolation=true
    self.health.mountedWeaponIdentityFix=true
    self.health.mountedCtrlTransitionSafe=true
    self.health.mountedPointerReticle=true
    self.health.mountedRiderOrigin=true
    self.health.nativeSpearGuideAim=true
    self.health.sniperFovTransitionSafe=true
    self.health.menuStateSnapshot=true
    self.health.uiScaleConnectionSafe=true
    self.health.factionUiThrottled=true
    self.health.aimMotionSafeCalibration=true
    self.health.weaponSpecificAimCalibration=true
    self.health.predictionOffsetSmoothing=true
    self.health.projectilePoolActiveScan=true
    self.health.matureAimCalibration=true
    self.health.motionSafeOvershoot=true
    self.health.namedHeadCentre=true
    self.health.transparentNamedHeadSafe=true
    self.health.helperOcclusionSafe=true
    self.health.uniqueProjectileCalibration=true
    self.health.projectilePoolSafe=true
    self.health.weaponSpecificBallistics=true
    self.health.gravityConsensus=true
    self.health.menuReleaseSafe=true
    self.health.nativeCursorRestore=true
    self.health.boundedWildlifeRefresh=true
    self.health.ukUnknownMenuKeyRecovery=true
    self.health.physicalMenuPolling=true
    self.health.menuReleaseFallback=true
    self.health.mineableOffDefaultAndMigration=true
    self.health.dualMenuBackquoteRightCtrl=true
    self.health.menuPerKeyDeduplication=true
    self.health.boundedWorldLabels=true
    self.health.unlimitedPlayerAndDepositLabelsPreserved=true
    self.health.oreFilterRefreshNoBroadScan=true
    self.health.oreHiddenNodeReducedChurn=true
    self.health.worldObserverReuse=true
    self.health.provisionalUnloadInstalled=type(self.earlyUnload)=="function"
    self.health.strictSettingsSchema=true
    self.health.malformedSettingsRecovery=true
    self.health.subsystemPerformanceProfile=true
    self.health.outlineCapacityDiagnostics=true
    self.health.displayNameCacheExpires=true
    self.health.weaponReadinessReport=type(self.debugWeaponReadiness)=="function"
    self.health.verifiableRuntimeStartup=true
    self.health.liveSectorNeighbourCompass=type(self.debugSectorCompass)=="function"
    self.health.sectorCompassSourceReadOnly=true
    self.health.sectorCompassLayoutRefresh=true
    self.health.rc46ModelScopedAnimalDeaths=type(U.wildlifeDeathTargetsModel)=="function"
        and type(self.debugWildlifeEventLifecycle)=="function"
    self.health.rc46AnimalInitialFalseSafe=type(U.wildlifeEventTerminal)=="function"
    self.health.rc46SceneryThreatFilter=true
    self.health.rc46ProjectileHudOnly=true
    self.health.rc46FreecamNativeHandoff=true
    self.health.rc47HostilesIndependentOfWorld=type(U.worldVisualCategoryEnabled)=="function"
        and U.worldVisualCategoryEnabled("Mob",false,true)==true
        and U.worldVisualCategoryEnabled("LootBody",false,true)==false
        and U.worldVisualCategoryEnabled("Mob",true,false)==false
    self.health.rc48LocalRiddenWolfExclusion=type(U.confirmOwnMountEvidence)=="function"
        and type(U.knownOwnMount)=="function" and type(self.runtime.localMountEvidence)=="table"
    self.health.version=VERSION
    return self.active==true
        and type(self.health)=="table"
        and self.health.gui==true
        and self.health.input==true
        and self.health.camera==true
        and typeof(self.gui)=="Instance"
        and self.gui.Parent~=nil
        and typeof(self.visualContainer)=="Instance"
        and self.visualContainer.Parent~=nil
        and self.runtime.menuBindOk==true
        and type(self._menuHotkeyAction)=="string"
        and self.health.provisionalUnloadInstalled==true
        and type(self.unload)=="function"
        and type(self.performance.subsystems)=="table"
        and self.health.rc37UrgentQueueProfile==true
        and self.health.rc37CloseLaneProfile==true
        and self.health.rc37NearCoverageAudit==true
        and self.health.rc37AimReliabilityAudit==true
        and self.health.rc37FactionRefresh==true
        and self.health.rc37LateNpcValueWatcher==true
        and self.health.rc41CombatSafetyTelemetry==true
        and self.health.rc41DynamicHighlightBudget==true
        and self.health.rc41NarrowAimAcquisition==true
        and self.health.rc42SystemAudit==true
        and self.health.rc42ExceptionIsolation==true
        and self.health.rc42CooperativeWorkBudget==true
        and self.health.rc42FactionIdentity==true
        and self.health.rc43VisualCoverageOr==true
        and self.health.rc43FairVisualPlanner==true
        and self.health.rc46ModelScopedAnimalDeaths==true
        and self.health.rc46AnimalInitialFalseSafe==true
        and self.health.rc47HostilesIndependentOfWorld==true
        and self.health.rc48LocalRiddenWolfExclusion==true
end

function hub:unload(reason)
    if not self.active then return end
    self.unloadReason=tostring(reason or "manual unload"):sub(1,160)
    pcall(U.saveBallistics)
    -- Mob/character watchers are NOT part of hub.connections, to keep their
    -- lifetime bounded. Disconnect them explicitly before tearing down UI.
    for model,_ in pairs(self.runtime.deathWatchConnections) do U.releaseDeathWatch(model) end
    for model,c in pairs(U.actorAttributeConnections) do
        pcall(function() c:Disconnect() end)
        U.actorAttributeConnections[model]=nil
    end
    for obj,c in pairs(U.actorValueConnections) do
        pcall(function() c:Disconnect() end)
        U.actorValueConnections[obj]=nil
    end
    for player,_ in pairs(self.runtime.playerLifecycleConnections) do releasePlayerLifecycle(player) end
    for player,watchers in pairs(self.runtime.factionAttrConnections or {}) do
        for _,connection in ipairs(watchers) do
            pcall(function() connection:Disconnect() end)
        end
        self.runtime.factionAttrConnections[player]=nil
    end
    for model,c in pairs(self.runtime.characterChildConnections) do
        pcall(function() c:Disconnect() end)
        self.runtime.characterChildConnections[model]=nil
    end
    for node,c in pairs(self.runtime.factionGuiTextWatchers or {}) do
        pcall(function() c:Disconnect() end)
        self.runtime.factionGuiTextWatchers[node]=nil
    end
    self.active=false
    self.resetAimSession("UNLOADED",true)
    if self.health then self.health.gui=false self.health.input=false self.health.camera=false end
    saveSettings()
    pcall(function()
        if self._menuHotkeyAction then
            ContextActionService:UnbindAction(self._menuHotkeyAction)
            self._menuHotkeyAction=nil
        end
    end)
    pcall(function() ContextActionService:UnbindAction(AIM_PRIME_ACTION) end)
    pcall(function() ContextActionService:UnbindAction(self._aimShotObserverAction) end)
    pcall(function() RunService:UnbindFromRenderStep(CAMERA_RENDER_ACTION) end)
    if self._scaleCameraConnection then
        pcall(function() self._scaleCameraConnection:Disconnect() end)
        self._scaleCameraConnection=nil
    end
    if freecamActive then pcall(setFreecam,false) end
    for _,c in ipairs(self.connections) do pcall(function() c:Disconnect() end) end
    table.clear(self.connections)
    for model,_ in pairs(self.highlights) do U.clearVisual(model) end
    for model,_ in pairs(self.tags) do U.clearVisual(model) end
    for model,_ in pairs(self.emergencyMarkers) do U.removeEmergencyMarker(model) end
    if self.gui then destroyObject(self.gui) end
    if self.aimGui then destroyObject(self.aimGui) end
    if self.visualContainer then destroyObject(self.visualContainer) self.visualContainer=nil end
    pcall(function() LocalPlayer.CameraMinZoomDistance=originalZoomMin end)
    pcall(function() LocalPlayer.CameraMaxZoomDistance=originalZoomMax end)
    pcall(function()
        local cam=Workspace.CurrentCamera
        if cam then cam.FieldOfView=self._cameraNativeFov or originalFov end
    end)
    pcall(function()
        local stillAiming=UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
        local firstPerson=LocalPlayer.CameraMode==Enum.CameraMode.LockFirstPerson
        UserInputService.MouseIconEnabled=not stillAiming and not firstPerson and self._priorMouseIcon==true
        UserInputService.MouseBehavior=(stillAiming or firstPerson)
            and (self._priorMouseBehavior or Enum.MouseBehavior.LockCenter)
            or Enum.MouseBehavior.Default
    end)
    pcall(function()
        local hum=LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if hum and self._autoRotate~=nil then hum.AutoRotate=self._autoRotate end
    end)
    if ENV.VEXED_WALLS_HUB==self then ENV.VEXED_WALLS_HUB=nil end
end

return hub


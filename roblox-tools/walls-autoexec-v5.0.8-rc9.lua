-- Vexed Walls Hub v5.0.8-rc9 autoexec (E interaction priority, UK backquote/Tilde menu).
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 10771328092 then return end

local env=type(getgenv)=="function" and getgenv() or _G
local PRIMARY_VERSION="5.0.8-rc9"
local PRIMARY_COMMIT="afcfeb69eee375fc3dd5b919b7afa019565ce7cd"

local function healthy(hub)
    if type(hub)~="table" or hub.active~=true then return false end
    if type(hub.healthCheck)=="function" then
        local ok,result=pcall(hub.healthCheck,hub)
        return ok and result==true
    end
    return true
end

local previous=env.VEXED_WALLS_BOOT
if type(previous)=="table" and previous.job==game.JobId then
    local v=tostring(previous.release or (type(previous.hub)=="table" and previous.hub.version) or "")
    if healthy(previous.hub) and v==PRIMARY_VERSION and tostring(previous.sourceCommit or "")==PRIMARY_COMMIT then return end
    if healthy(previous.hub) and type(previous.hub.unload)=="function" then
        pcall(previous.hub.unload,previous.hub,"upgrade")
    elseif previous.loading and type(previous.startedAt)=="number" and os.clock()-previous.startedAt<8 then
        return
    end
end

local state={job=game.JobId,loading=true,startedAt=os.clock(),hub=nil,release=nil,sourceCommit=nil,lastError=nil}
env.VEXED_WALLS_BOOT=state

local RELEASES={
    {version="5.0.8-rc9",commit="afcfeb69eee375fc3dd5b919b7afa019565ce7cd",path="roblox-tools/walls-hub-v5.0.8-rc9.lua",bytes=362696,markers={"local VERSION = \"5.0.8-rc9\"","Vexed Walls Hub 5.0.8-rc9","self.health.oreEInteractionPriority=true","self.health.oreEReleaseOnlyToggle=true","self.health.oreEProximityPromptGuard=true","self.health.oreECustomUiGuard=true","self.health.oreEHoldGuard=true","self.health.ukBackquoteTildeMenu=true","self.health.priorityMenuInputBinding=true","function U.wallsIsMenuKey(keyCode)","function U.oreInteractionActive()","keyCode==Enum.KeyCode.Tilde","ContextActionService:BindActionAtPriority(","ContextActionService:UnbindAction(self._menuHotkeyAction)","self.health.bowCalibrationSchema2=true","self.health.unlimitedReplicatedWorldESP=true","self.health.unlimitedReplicatedOreESP=true","self.health.noStreamingRadiusOverrides=true","self.health.oreEHotkey=true","do\n-- ---------- Opt-in ore and drill-deposit finder ----------","cfg.settingsRevision=24"}},
    {version="5.0.7-rc8",commit="28595803794a443add80f241b7b686ba081ea06e",path="roblox-tools/walls-hub-v5.0.7-rc8.lua",bytes=356107,markers={"local VERSION = \"5.0.7-rc8\"","Vexed Walls Hub 5.0.7-rc8","self.health.bowProvisionalGravityRamp=true","self.health.bowSampleKindIsolation=true","self.health.bowCalibrationSchema2=true","self.health.bowScreenDropAllowance=true","self.health.bowLaunchOriginSanity=true","self.health.unlimitedReplicatedPlayerESP=true","self.health.unlimitedReplicatedWorldESP=true","self.health.unlimitedReplicatedOreESP=true","self.health.roundRobinViewFolderCoverage=true","self.health.allEspRangesZero=true","self.health.oreEHotkey=true","self.health.backquoteMenuOnly=true","self.health.noStreamingRadiusOverrides=true","self.health.hammerRepairInputIsolation=true","self.health.deadTargetEviction=true","self.health.noExtraWolfRemoteCalls=true","do\n-- ---------- Opt-in ore and drill-deposit finder ----------","cfg.settingsRevision=24"}},
    {version="5.0.6-rc7",commit="101996f6cf2d2af2fafae667c396321f6e6abe0f",path="roblox-tools/walls-hub-v5.0.6-rc7.lua",bytes=352096,markers={"local VERSION = \"5.0.6-rc7\"","Vexed Walls Hub 5.0.6-rc7","self.health.unlimitedReplicatedPlayerESP=true","self.health.unlimitedReplicatedWorldESP=true","self.health.unlimitedReplicatedOreESP=true","self.health.unlimitedWorldAndHostileLabels=true","self.health.allEspRangesZero=true","self.health.roundRobinViewFolderCoverage=true","self.health.localThreatPhysicsBounded=true","self.health.oreDisableCleanupSafe=true","self.health.oreEHotkey=true","self.health.backquoteMenuOnly=true","self.health.rightCtrlUnbound=true","self.health.noStreamingRadiusOverrides=true","self.health.hammerRepairInputIsolation=true","self.health.deadTargetEviction=true","self.health.noExtraWolfRemoteCalls=true","cfg.settingsRevision=24"}},
    {version="5.0.5-rc6",commit="1f77ea5c09bc1d2d11bb6762914d70ae0b91318a",path="roblox-tools/walls-hub-v5.0.5-rc6.lua",bytes=350971,markers={"local VERSION = \"5.0.5-rc6\"","Vexed Walls Hub 5.0.5-rc6","self.health.oreEHotkey=true","self.health.backquoteMenuOnly=true","self.health.rightCtrlUnbound=true","self.health.independentOreFinder=true","self.health.oreNodeDepositFilters=true","self.health.oreReadOnlyScan=true","self.health.unlimitedReplicatedPlayerESP=true","self.health.unlimitedPlayerNameTags=true","self.health.noStreamingRadiusOverrides=true","self.health.hammerRepairInputIsolation=true","self.health.deadTargetEviction=true","self.health.noExtraWolfRemoteCalls=true","cfg.settingsRevision=23"}},
    {version="5.0.4-rc5",commit="5d6515358033c1411b698637df121f6551755590",path="roblox-tools/walls-hub-v5.0.4-rc5.lua",bytes=342175,markers={"local VERSION = \"5.0.4-rc5\"","Vexed Walls Hub 5.0.4-rc5","self.health.unlimitedReplicatedPlayerESP=true","self.health.unlimitedPlayerNameTags=true","self.health.gearSafeCustomPlayerRoot=true","self.health.independentOreFinder=true","self.health.oreRightControlHotkey=true","self.health.cameraRelativeFreecamESP=true","self.health.hammerRepairInputIsolation=true","self.health.deadTargetEviction=true","self.health.noStreamingRadiusOverrides=true","self.health.noExtraWolfRemoteCalls=true","cfg.settingsRevision=23"}},
    {version="5.0.3-rc4",commit="bff7cff6944577c4d0196c4362a89fedb401b6be",path="roblox-tools/walls-hub-v5.0.3-rc4.lua",bytes=339704,markers={"local VERSION = \"5.0.3-rc4\"","Vexed Walls Hub 5.0.3-rc4","self.health.cameraRelativeFreecamESP=true","self.health.extendedSectorPlayerRange=true","self.health.nestedPlayerBodyRecovery=true","self.health.independentOreFinder=true","self.health.oreNodeDepositFilters=true","self.health.oreRightControlHotkey=true","self.health.oreReadOnlyScan=true","self.health.hammerRepairInputIsolation=true","self.health.deadTargetEviction=true","self.health.noStreamingRadiusOverrides=true","self.health.noExtraWolfRemoteCalls=true","cfg.settingsRevision=22"}},
    {
        version="5.0.2-rc3",
        commit="d5af044f83d89fdbeb696874ae941424223c930a",
        path="roblox-tools/walls-hub-v5.0.2-rc3.lua",
        bytes=319861,
        markers={
            'local VERSION = "5.0.2-rc3"',
            "Vexed Walls Hub 5.0.2-rc3",
            "self.health.rmbGestureCaptureIsolation=true",
            "self.health.transparentHeadCacheRecovery=true",
            "self.health.taggedThreatSweepFairness=true",
            "self.health.terrainStreamingLoadGuard=true",
            "self.health.independentLongRangePlayerESP=true",
            "self.health.hammerRepairInputIsolation=true",
            "self.health.deadTargetEviction=true",
            "self.health.nativeSpearGuideAim=true",
            "self.health.noExtraWolfRemoteCalls=true",
            "cfg.settingsRevision=21"
        }
    },
    {
        version="5.0.1-rc2",
        commit="c1f86e7133d10b4824a016f335cd208adcce1649",
        path="roblox-tools/walls-hub-v5.0.1-rc2.lua",
        bytes=317346,
        markers={
            'local VERSION = "5.0.1-rc2"',
            "Vexed Walls Hub 5.0.1-rc2",
            "self.health.terrainStreamingLoadGuard=true",
            "self.health.incrementalWorldScan=true",
            "self.health.noStreamingRadiusOverrides=true",
            "self.health.pressureAwareWideScan=true",
            "self.health.terrainReadOnlyDiagnostics=true",
            "self.health.independentLongRangePlayerESP=true",
            "self.health.playerNameFullRange=true",
            "self.health.playerStreamingTransparency=true",
            "self.health.unifiedEntityRegistry=true",
            "self.health.registryEspReconciliation=true",
            "self.health.emergencyThreatMarker=true",
            "self.health.weaponProfileInvariants=true",
            "self.health.explicitInputModeLedger=true",
            "self.health.adaptiveViewScanCadence=true",
            "self.health.compactLiveDiagnostics=true",
            "self.health.optInDiagnosticsCopy=true",
            "self.health.hammerRepairInputIsolation=true",
            "self.health.sniperFirearmPriority=true",
            "self.health.deadTargetEviction=true",
            "self.health.nativeSpearGuideAim=true",
            "self.health.noExtraWolfRemoteCalls=true",
            "cfg.settingsRevision=21"
        }
    },
    {
        version="5.0.0-rc1",
        commit="8a3041da2e7ce0c21ebdbb108e6e0ec8fadd168a",
        path="roblox-tools/walls-hub-v5.0.0-rc1.lua",
        bytes=307606,
        markers={
            'local VERSION = "5.0.0-rc1"',
            "Vexed Walls Hub 5.0.0-rc1",
            "self.health.unifiedEntityRegistry=true",
            "self.health.canonicalAimDiscovery=true",
            "self.health.registryDeathReconciliation=true",
            "self.health.registryEspReconciliation=true",
            "self.health.nearestFirstEspRepair=true",
            "self.health.emergencyThreatMarker=true",
            "self.health.weaponProfileInvariants=true",
            "self.health.explicitInputModeLedger=true",
            "self.health.adaptiveViewScanCadence=true",
            "self.health.runtimeFrameProfiling=true",
            "self.health.compactLiveDiagnostics=true",
            "self.health.optInDiagnosticsCopy=true",
            "self.health.playerPriorityHighlightBudget=true",
            "self.health.hammerRepairInputIsolation=true",
            "self.health.sniperFirearmPriority=true",
            "self.health.deadTargetEviction=true",
            "self.health.nativeSpearGuideAim=true",
            "self.health.mountedPointerReticle=true",
            "self.health.noExtraWolfRemoteCalls=true",
            "cfg.settingsRevision=21"
        }
    },
    {
        version="4.1.79",
        commit="ff1720127e7cc08b0de439aaa6ebe05de3fe7786",
        path="roblox-tools/walls-hub-v4.1.79.lua",
        bytes=287894,
        markers={
            'local VERSION = "4.1.79"',
            "Vexed Walls Hub 4.1.79",
            "self.health.twoTierThreatDiscovery=true",
            "self.health.closeThreatRefreshPriority=true",
            "self.health.scanSaturationDiagnostics=true",
            "self.health.readOnlyEspCoverage=true",
            "self.health.nearbyThreatESPRecovery=true",
            "self.health.transientZombieStreamRecovery=true",
            "self.health.taggedZombieRescan=true",
            "self.health.roundRobinZombieDiscovery=true",
            "self.health.playerPriorityHighlightBudget=true",
            "self.health.highlightVisualRecovery=true",
            "self.health.hammerRepairInputIsolation=true",
            "self.health.noHammerBallisticLearning=true",
            "self.health.deadTargetEviction=true",
            "self.health.sniperFirearmPriority=true",
            "self.health.playerAppearanceIsolation=true",
            "self.health.nativeSpearGuideAim=true",
            "self.health.mountedPointerReticle=true",
            "self.health.boundedDeathListeners=true",
            "self.health.noExtraWolfRemoteCalls=true",
            "self.health.cursorLifecycleRecovery=true",
            "cfg.settingsRevision=21"
        }
    },
    {
        version="4.1.78",
        commit="6d7c73bcf41890e8e185fb067d0249e884c23eee",
        path="roblox-tools/walls-hub-v4.1.78.lua",
        bytes=282735,
        markers={
            'local VERSION = "4.1.78"',
            "Vexed Walls Hub 4.1.78",
            "self.health.nearbyThreatESPRecovery=true",
            "self.health.transientZombieStreamRecovery=true",
            "self.health.taggedZombieRescan=true",
            "self.health.roundRobinZombieDiscovery=true",
            "self.health.playerPriorityHighlightBudget=true",
            "self.health.highlightVisualRecovery=true",
            "self.health.hammerRepairInputIsolation=true",
            "self.health.noHammerBallisticLearning=true",
            "self.health.deadTargetEviction=true",
            "self.health.sniperFirearmPriority=true",
            "self.health.playerAppearanceIsolation=true",
            "self.health.nativeSpearGuideAim=true",
            "self.health.mountedPointerReticle=true",
            "self.health.boundedDeathListeners=true",
            "self.health.noExtraWolfRemoteCalls=true",
            "self.health.cursorLifecycleRecovery=true",
            "cfg.settingsRevision=21"
        }
    },
    {
        version="4.1.77",
        commit="d9173e60d666dd76ef575c4f738164e71cc613b8",
        path="roblox-tools/walls-hub-v4.1.77.lua",
        bytes=265551,
        markers={
            'local VERSION = "4.1.77"',
            "Vexed Walls Hub 4.1.77",
            "self.health.coalescedWorldStreaming=true",
            "self.health.ownerValueTypeSafe=true",
            "self.health.boundedDeathListeners=true",
            "self.health.playerLifecycleDisconnect=true",
            "self.health.negativeEntityIdCache=true",
            "self.health.boundedHealthLookup=true",
            "self.health.ownedMountLookupCache=true",
            "self.health.sniperMeleeGuard=true",
            "self.health.lastFrameDeathGuard=true",
            "self.health.deadTargetEviction=true",
            "self.health.sniperFirearmPriority=true",
            "self.health.firearmLeadMarkerOff=true",
            "self.health.playerAppearanceIsolation=true",
            "self.health.nativeSpearGuideAim=true",
            "self.health.mountedPointerReticle=true",
            "self.health.wolfNativeOnly=true",
            "self.health.noExtraWolfRemoteCalls=true",
            "self.health.cursorLifecycleRecovery=true",
            "cfg.settingsRevision=21"
        }
    },
    {
        version="4.1.76",
        commit="43a23499b946508409d4549e5458ffd1755ac1c4",
        path="roblox-tools/walls-hub-v4.1.76.lua",
        bytes=258208,
        markers={
            'local VERSION = "4.1.76"',
            "Vexed Walls Hub 4.1.76",
            "self.health.deadTargetEviction=true",
            "self.health.retiredPlayerCorpseIsolation=true",
            "self.health.eventDrivenDeathWatch=true",
            "self.health.sniperFirearmPriority=true",
            "self.health.directRangedIdentityPriority=true",
            "self.health.firearmLeadMarkerOff=true",
            "self.health.playerAppearanceIsolation=true",
            "self.health.nativeSpearGuideAim=true",
            "self.health.mountedPointerReticle=true",
            "self.health.wolfNativeOnly=true",
            "self.health.noExtraWolfRemoteCalls=true",
            "self.health.cursorLifecycleRecovery=true",
            "cfg.settingsRevision=21"
        }
    },
    {
        version="4.1.75",
        commit="893f7bdeaadc1678e93c917c29fda0944280aa28",
        path="roblox-tools/walls-hub-v4.1.75.lua",
        bytes=250283,
        markers={
            'local VERSION = "4.1.75"',
            "Vexed Walls Hub 4.1.75",
            "self.health.playerNativeHeadPriority=true",
            "self.health.armorCacheInvalidation=true",
            "self.health.tagAnchorRecovery=true",
            "self.health.playerGuiLabelHost=true",
            "self.health.readOnlyAppearanceAudit=true",
            "self.health.batchedWorldRefresh=true",
            "self.health.boundedAimMemory=true",
            "self.health.respawnAimCacheReset=true",
            "self.health.playerAppearanceIsolation=true",
            "self.health.wolfNativeOnly=true",
            "self.health.noExtraWolfRemoteCalls=true",
            "self.health.nativeSpearGuideAim=true",
            "self.health.mountedPointerReticle=true",
            "self.health.cursorLifecycleRecovery=true",
            "cfg.settingsRevision=21"
        }
    },
    {
        version="4.1.74",
        commit="03d6eef477fadf5cdfb54bc511aa41b618d654f8",
        path="roblox-tools/walls-hub-v4.1.74.lua",
        bytes=242910,
        markers={
            'local VERSION = "4.1.74"',
            "Vexed Walls Hub 4.1.74",
            "self.health.playerAppearanceIsolation=true",
            "self.health.armorSafeWorldScan=true",
            "self.health.clientVisualContainer=true",
            "self.health.wolfNativeOnly=true",
            "self.health.noExtraWolfRemoteCalls=true",
            "self.health.nativeSpearGuideAim=true",
            "self.health.mountedPointerReticle=true",
            "self.health.sniperOffscreenRetention=true",
            "self.health.cursorLifecycleRecovery=true",
            "cfg.settingsRevision=21"
        }
    },
    {
        version="4.1.73",
        commit="6489a9f120014219559c9619e2bfebf71b6f4873",
        path="roblox-tools/walls-hub-v4.1.73.lua",
        bytes=241545,
        markers={
            'local VERSION = "4.1.73"',
            "Vexed Walls Hub 4.1.73",
            "self.health.wolfNativeOnly=true",
            "self.health.noExtraWolfRemoteCalls=true",
            "self.health.nativeSpearGuideAim=true",
            "self.health.mountedPointerReticle=true",
            "self.health.mountedWeaponIdentityFix=true",
            "self.health.mountedCtrlTransitionSafe=true",
            "self.health.sniperOffscreenRetention=true",
            "self.health.cursorLifecycleRecovery=true",
            "cfg.settingsRevision=21"
        }
    },
    {
        version="4.1.72",
        commit="9cc69b8a429411886445b70f992fffa710e80ec4",
        path="roblox-tools/walls-hub-v4.1.72.lua",
        bytes=245432,
        markers={
            'local VERSION = "4.1.72"',
            "Vexed Walls Hub 4.1.72",
            "self.health.nativeSpearGuideAim=true",
            "self.health.wolfNativeRequestOnly=true",
            "self.health.mountedPointerReticle=true",
            "self.health.mountedWeaponIdentityFix=true",
            "self.health.mountedCtrlTransitionSafe=true",
            "self.health.sniperOffscreenRetention=true",
            "self.health.cursorLifecycleRecovery=true",
            "self.health.persistedProjectileCalibration=true",
            "cfg.settingsRevision=21"
        }
    },
    {
        version="4.1.71",
        commit="e8877b7bcbabd95e462530f010fd2b4171e54175",
        path="roblox-tools/walls-hub-v4.1.71.lua",
        bytes=241621,
        markers={
            'local VERSION = "4.1.71"',
            "Vexed Walls Hub 4.1.71",
            "self.health.mountedThirdPersonDetection=true",
            "self.health.mountedRiderOcclusion=true",
            "self.health.mountedWeaponHandoff=true",
            "self.health.mountedInputCalibrationIsolation=true",
            "self.health.sniperOffscreenRetention=true",
            "self.health.cursorLifecycleRecovery=true",
            "self.health.persistedProjectileCalibration=true",
            "self.health.explicitFactionAllies=true",
            "cfg.settingsRevision=21"
        }
    },
    {
        version="4.1.70",
        commit="7e07a07e92bd72586ae78539e155f6516be28cca",
        path="roblox-tools/walls-hub-v4.1.70.lua",
        bytes=234906,
        markers={
            'local VERSION = "4.1.70"',
            "Vexed Walls Hub 4.1.70",
            "self.health.selectiveTargetInvalidation=true",
            "self.health.lowerDiscoveryScanRate=true",
            "self.health.persistedProjectileCalibration=true",
            "self.health.throwingSpearProfile=true",
            "self.health.explicitFactionAllies=true",
            "self.health.cursorLifecycleRecovery=true",
            "self.health.sniperOffscreenRetention=true",
            "self.health.sniperAdsWeaponRetention=true",
            "self.health.wolfGroundRecovery=true",
            "cfg.settingsRevision=21"
        }
    },
    {
        version="4.1.69",
        commit="26e271a6e27bcf50b31569def50ac60a8effda5f",
        path="roblox-tools/walls-hub-v4.1.69.lua",
        bytes=230182,
        markers={
            'local VERSION = "4.1.69"',
            "Vexed Walls Hub 4.1.69",
            "self.health.throwingSpearProfile=true",
            "self.health.spearBallisticLearning=true",
            "self.health.explicitFactionAllies=true",
            "self.health.cursorLifecycleRecovery=true",
            "self.health.sniperOffscreenRetention=true",
            "self.health.sniperAdsWeaponRetention=true",
            "self.health.wolfGroundRecovery=true",
            "cfg.settingsRevision=21"
        }
    },
    {
        version="4.1.68",
        commit="cab364d36bd01c9f7d70b7ac445128c8c779cfe6",
        path="roblox-tools/walls-hub-v4.1.68.lua",
        bytes=226746,
        markers={
            'local VERSION = "4.1.68"',
            "Vexed Walls Hub 4.1.68",
            "self.health.cursorLifecycleRecovery=true",
            "self.health.sniperOffscreenRetention=true",
            "self.health.sniperAdsWeaponRetention=true",
            "self.health.sniperHoldTrace=true",
            "cfg.settingsRevision=21"
        }
    },
    {
        version="4.1.67",
        commit="b4c21437ede5c1a0498e9664e8dbbf63681bc8a2",
        path="roblox-tools/walls-hub-v4.1.67.lua",
        bytes=224527,
        markers={
            'local VERSION = "4.1.67"',
            "Vexed Walls Hub 4.1.67",
            "self.health.sniperOffscreenRetention=true",
            "self.health.sniperAdsWeaponRetention=true",
            "self.health.sniperHoldTrace=true",
            "self.health.wolfGroundRecovery=true",
            "cfg.settingsRevision=21"
        }
    },
    {
        version="4.1.66",
        commit="1423a75db5d68870e81e2bf20b7a92a55f3ec166",
        path="roblox-tools/walls-hub-v4.1.66.lua",
        bytes=219371,
        markers={
            'local VERSION = "4.1.66"',
            "Vexed Walls Hub 4.1.66",
            "self.health.sniperSingleLoop=true",
            "self.health.sniperFovTransitionSafe=true",
            "self.health.wolfGroundRecovery=true",
            "cfg.settingsRevision=21"
        }
    },
    {
        version="4.1.65",
        commit="353256e4e1b6c2207e8f877feb41b42f920b2c12",
        path="roblox-tools/walls-hub-v4.1.65.lua",
        bytes=218064,
        markers={
            'local VERSION = "4.1.65"',
            "Vexed Walls Hub 4.1.65",
            "self.health.scopedHeadMicroTracking=true",
            "self.health.wolfGroundAdvisory=true",
            "self.health.wolfGroundRecovery=true",
            "cfg.settingsRevision=21"
        }
    },
    {
        version="4.1.64",
        commit="093c383c90295a3a8b7e2ffa4d608988504d6aa0",
        path="roblox-tools/walls-hub-v4.1.64.lua",
        bytes=217165,
        markers={
            'local VERSION = "4.1.64"',
            "Vexed Walls Hub 4.1.64",
            "self.health.wolfGroundAdvisory=true",
            "self.health.wolfGroundRecovery=true",
            "self.health.scopedCalibrationPersistence=true",
            "cfg.settingsRevision=21"
        }
    },
    {
        version="4.1.63",
        commit="8a4400b69d54c9de9f94a37602c3ba70ae9da724",
        path="roblox-tools/walls-hub-v4.1.63.lua",
        bytes=215858,
        markers={
            'local VERSION = "4.1.63"',
            "Vexed Walls Hub 4.1.63",
            "self.health.scopedCalibrationPersistence=true",
            "self.health.scopedLowSensitivityProbe=true",
            "self.health.wolfGroundPreflight=true",
            "self.health.freecamHandoffCleanup=true",
            "cfg.settingsRevision=21"
        }
    },
    {
        version="4.1.62",
        commit="91b80203cce271e6847c0fc6557d70dd291bf68d",
        path="roblox-tools/walls-hub-v4.1.62.lua",
        bytes=212677,
        markers={
            'local VERSION = "4.1.62"',
            "Vexed Walls Hub 4.1.62",
            "self.health.scopeFovPreservation=true",
            "self.health.scopedAimCalibration=true",
            "self.health.sniperRecognition=true",
            "self.health.freecamHandoffCleanup=true",
            "cfg.settingsRevision=21"
        }
    },
    {
        version="4.1.61",
        commit="9df8d8010565c717d78a4f92c195de53c208992e",
        path="roblox-tools/walls-hub-v4.1.61.lua",
        bytes=211587,
        markers={
            'local VERSION = "4.1.61"',
            "Vexed Walls Hub 4.1.61",
            "self.health.sniperRecognition=true",
            "self.health.freecamHandoffCleanup=true",
            "self.health.nativeAimSync=true",
            "self.health.aimMotionSafeCalibration=true",
            "cfg.settingsRevision=21"
        }
    },
    {
        version="4.1.59",
        commit="df5119f6e0307b161f08cecefa78794a3ea9ced7",
        path="roblox-tools/walls-hub-v4.1.59.lua",
        bytes=211488,
        markers={
            'local VERSION = "4.1.59"',
            "Vexed Walls Hub 4.1.59",
            "self.health.potassiumRegisterSafe=true",
            "self.health.namespaceRegisterReduction=true",
            "self.health.freecamSnapshotSafe=true",
            "self.health.freecamHandoffSafe=true",
            "self.health.discoveryCache=true",
            "self.health.espRootReuse=true",
            "self.health.freecamVisibilityRelease=true",
            "self.health.menuStateSnapshot=true",
            "self.health.uiScaleConnectionSafe=true",
            "self.health.factionUiThrottled=true",
            "self.health.aimMotionSafeCalibration=true",
            "self.health.weaponSpecificAimCalibration=true",
            "self.health.predictionOffsetSmoothing=true",
            "self.health.projectilePoolActiveScan=true",
            "self.health.matureAimCalibration=true",
            "self.health.motionSafeOvershoot=true",
            "self.health.namedHeadCentre=true",
            "self.health.transparentNamedHeadSafe=true",
            "self.health.helperOcclusionSafe=true",
            "prevWorldPoint=nil",
            "responseError=nil",
            "scanSequence=ballisticLearnWindow.sequence",
            "heldNonRangedUseObject",
            "self.health.rangedOnlyAim=true",
            "self.health.nativeAimSync=true",
            "resolveExecutorFunction",
            "cfg.settingsRevision=21"
        }
    },

    {
        version="4.1.58",
        commit="209363760a46e7bc7885497f18fbec8b71e2945b",
        path="roblox-tools/walls-hub-v4.1.58.lua",
        bytes=203494,
        markers={
            'local VERSION = "4.1.58"',
            "Vexed Walls Hub 4.1.58",
            "self.health.potassiumRegisterSafe=true",
            "self.health.namespaceRegisterReduction=true",
            "self.health.freecamSnapshotSafe=true",
            "self.health.freecamHandoffSafe=true",
            "self.health.discoveryCache=true",
            "self.health.espRootReuse=true",
            "self.health.freecamVisibilityRelease=true",
            "self.health.menuStateSnapshot=true",
            "self.health.uiScaleConnectionSafe=true",
            "self.health.factionUiThrottled=true",
            "menuRestore={captured=false",
            "hub._scaleCameraConnection",
            "factionGuiDirty=true",
            "targetDiscoveryCache={expires=0,list=nil}",
            "heldNonRangedUseObject",
            "self.health.rangedOnlyAim=true",
            "self.health.nativeAimSync=true",
            "resolveExecutorFunction",
            "cfg.settingsRevision=21"
        }
    },

    {
        version="4.1.57",
        commit="d1e30a7cf28e6fb578fd17f1564532e6d2d5339a",
        path="roblox-tools/walls-hub-v4.1.57.lua",
        bytes=200720,
        markers={
            'local VERSION = "4.1.57"',
            "Vexed Walls Hub 4.1.57",
            "self.health.potassiumRegisterSafe=true",
            "self.health.namespaceRegisterReduction=true",
            "self.health.freecamSnapshotSafe=true",
            "self.health.freecamHandoffSafe=true",
            "self.health.discoveryCache=true",
            "self.health.espRootReuse=true",
            "targetDiscoveryCache={expires=0,list=nil}",
            "collectTargets(forceFresh)",
            "cache.expires=t+0.055",
            "updatePlayerVisual(player,ownRoot)",
            "updateWorldVisual(obj,category,ownRoot)",
            "heldNonRangedUseObject",
            "self.health.rangedOnlyAim=true",
            "self.health.nativeAimSync=true",
            "self.health.bowHeadAnchor=true",
            "self.health.projectilePoolSafe=true",
            "self.health.weaponSpecificBallistics=true",
            "self.health.gravityConsensus=true",
            "resolveExecutorFunction",
            "cfg.settingsRevision=21"
        }
    },

    {
        version="4.1.56",
        commit="d1c2296873651688e53bb7325c5557f75489b741",
        path="roblox-tools/walls-hub-v4.1.56.lua",
        bytes=200009,
        markers={
            'local VERSION = "4.1.56"',
            "Vexed Walls Hub 4.1.56",
            "self.health.potassiumRegisterSafe=true",
            "self.health.namespaceRegisterReduction=true",
            "self.health.freecamSnapshotSafe=true",
            "self.health.freecamHandoffSafe=true",
            "freecamRestore.wasFirstPerson",
            "freecamRestore.cameraFocus",
            "Never overwrite the original entry snapshot",
            "heldNonRangedUseObject",
            'diag.reason="ITEM USE"',
            'diag.reason="NO RANGED WEAPON"',
            "self.health.rangedOnlyAim=true",
            "self.health.uiRmbGuardStrict=true",
            "self.health.shotSynchronized=true",
            "self.health.nativeAimSync=true",
            "self.health.lifecycleSafe=true",
            "self.health.bowHeadAnchor=true",
            "self.health.boundedProjectileLead=true",
            "self.health.projectileShotObserver=true",
            "self.health.projectilePoolSafe=true",
            "self.health.weaponSpecificBallistics=true",
            "self.health.gravityConsensus=true",
            "self.health.menuReleaseSafe=true",
            "self.health.nativeCursorRestore=true",
            "self.health.boundedWildlifeRefresh=true",
            "armBallisticLearning",
            "HEAD-ANCHORED INTERCEPT",
            "DIRECT HEAD",
            "function hub:debugAimSnapshot()",
            "self.health.runtimeSafe=true",
            "cfg.settingsRevision=21",
            "resolveExecutorFunction"
        }
    },

    {
        version="4.1.55",
        commit="dd36dfb2b68d6790f4d0a0c090a986722c4f9b29",
        path="roblox-tools/walls-hub-v4.1.55.lua",
        bytes=197204,
        markers={
            'local VERSION = "4.1.55"',
            "Vexed Walls Hub 4.1.55",
            "heldNonRangedUseObject",
            'diag.reason="ITEM USE"',
            'diag.reason="NO RANGED WEAPON"',
            "self.health.rangedOnlyAim=true",
            "self.health.uiRmbGuardStrict=true",
            "self.health.shotSynchronized=true",
            "self.health.nativeAimSync=true",
            "self.health.lifecycleSafe=true",
            "self.health.bowHeadAnchor=true",
            "self.health.boundedProjectileLead=true",
            "self.health.projectileShotObserver=true",
            "self.health.potassiumRegisterSafe=true",
            "self.health.namespaceRegisterReduction=true",
            "self.health.uniqueProjectileCalibration=true",
            "self.health.projectilePoolSafe=true",
            "self.health.weaponSpecificBallistics=true",
            "self.health.gravityConsensus=true",
            "self.health.menuReleaseSafe=true",
            "self.health.nativeCursorRestore=true",
            "self.health.boundedWildlifeRefresh=true",
            'hub._aimShotObserverAction="VexedWallsProjectileShotObserver"',
            "observedProjectileRoots[projectileRoot]==sequence",
            'return generic.."|"..id',
            "gravitySamples=gravitySamples",
            "armBallisticLearning",
            "HEAD-ANCHORED INTERCEPT",
            "resetAimSession",
            "DIRECT HEAD",
            "function hub:debugAimSnapshot()",
            "self.health.runtimeSafe=true",
            "cfg.settingsRevision=21",
            "resolveExecutorFunction"
        }
    },

    {
        version="4.1.50",
        commit="091861912488031f97bc2306a76449f67a4a8c8f",
        path="roblox-tools/walls-hub-v4.1.50.lua",
        bytes=181589,
        markers={
            'local VERSION = "4.1.50"',
            "Vexed Walls Hub 4.1.50",
            "heldNonRangedUseObject",
            'diag.reason="ITEM USE"',
            'diag.reason="NO RANGED WEAPON"',
            "self.health.rangedOnlyAim=true",
            "uiRmbGuardStrict=true",
            "self.health.shotSynchronized=true",
            "FLINTLOCK PISTOL",
            "DIRECT HEAD",
            "function hub:debugAimSnapshot()",
            "self.health.runtimeSafe=true",
            "cfg.settingsRevision=19"
        }
    },
    {
        version="4.1.49",
        commit="4dd1432fd6d507b24abda82e8d97102007be13bb",
        path="roblox-tools/walls-hub-v4.1.49.lua",
        bytes=178232,
        markers={
            'local VERSION = "4.1.49"',
            "Vexed Walls Hub 4.1.49",
            "uiRmbGuardStrict=true",
            "namedGameplayUi",
            "mouseOwnedByGameUi",
            "self.health.shotSynchronized=true",
            "Control in predicted SCREEN PIXELS",
            "FLINTLOCK PISTOL",
            "DIRECT HEAD",
            "function hub:debugAimSnapshot()",
            "self.health.runtimeSafe=true",
            "cfg.settingsRevision=19"
        }
    },
    {
        version="4.1.48",
        commit="b53133c4a783ac2fb8200bed7158f2c91e80a443",
        path="roblox-tools/walls-hub-v4.1.48.lua",
        bytes=178033,
        markers={
            'local VERSION = "4.1.48"',
            "Vexed Walls Hub 4.1.48",
            "mouseOwnedByGameUi",
            "self.health.shotSynchronized=true",
            "self.health.uiRmbGuard",
            "Control in predicted SCREEN PIXELS",
            "FLINTLOCK PISTOL",
            "DIRECT HEAD",
            "function hub:debugAimSnapshot()",
            "self.health.runtimeSafe=true",
            "cfg.settingsRevision=19"
        }
    },
    {
        version="4.1.45",
        commit="bd3e3681314b6babf3be071dd73ea397516bf156",
        path="roblox-tools/walls-hub-v4.1.45.lua",
        bytes=174914,
        markers={
            'local VERSION = "4.1.45"',
            "Vexed Walls Hub 4.1.45",
            "Control in predicted SCREEN PIXELS",
            "calibrationCache",
            "response<=0.02",
            "failoverActive=aimMouseMove==nil",
            "hub._lastWeaponSeenAt",
            "hub._viewContainerCache",
            "NO VALID TARGET",
            "function hub:debugAimSnapshot()",
            "self.health.runtimeSafe=true",
            "cfg.settingsRevision=19"
        }
    },
    {
        version="4.1.44",
        commit="08e3d67733cb2dd47d8425b67e8796eede1258f4",
        path="roblox-tools/walls-hub-v4.1.44.lua",
        bytes=173145,
        markers={
            'local VERSION = "4.1.44"',
            "Vexed Walls Hub 4.1.44",
            "hub._lastWeaponSeenAt",
            "hub._viewContainerCache",
            "NO VALID TARGET",
            "failoverActive",
            "self.health.aimInput",
            "VirtualInputManager",
            "function hub:debugAimSnapshot()",
            "self.health.runtimeSafe=true",
            "cfg.settingsRevision=19"
        }
    },
    {
        version="4.1.43",
        commit="05c7b79f81cbfe4e64411a5e202d6d02f3eda5b4",
        path="roblox-tools/walls-hub-v4.1.43.lua",
        bytes=171275,
        markers={
            'local VERSION = "4.1.43"',
            "Vexed Walls Hub 4.1.43",
            "local CONST = {",
            "viewContainers",
            "viewChildren",
            "Workspace:GetPartBoundsInRadius",
            "params.MaxParts=360",
            "VirtualInputManager",
            "function hub:debugAimSnapshot()",
            "self.health.runtimeSafe=true",
            "cfg.settingsRevision=19"
        }
    },
    {
        version="4.1.42",
        commit="1e3657ca5c1e87ffd0e84a0e843b6021a8d53a6d",
        path="roblox-tools/walls-hub-v4.1.42.lua",
        bytes=169321,
        markers={
            'local VERSION = "4.1.42"',
            "Vexed Walls Hub 4.1.42",
            "local CONST = {",
            "Workspace:GetPartBoundsInRadius",
            "VirtualInputManager",
            "function hub:debugAimSnapshot()",
            "self.health.runtimeSafe=true",
            "cfg.settingsRevision=19"
        }
    },
    {
        version="4.1.41",
        commit="2a3e60a18b8315f275f2008a7acab247062e60ab",
        path="roblox-tools/walls-hub-v4.1.41.lua",
        bytes=166131,
        markers={
            'local VERSION = "4.1.41"',
            "Vexed Walls Hub 4.1.41",
            "local CONST = {",
            "VirtualInputManager",
            "function hub:debugAimSnapshot()",
            "self.health.runtimeSafe=true",
            "cfg.settingsRevision=19"
        }
    },
    {
        version="4.1.37",
        commit="38c8b97e6157c30c6b082090a5fa702b05d5f32c",
        path="roblox-tools/walls-hub-v4.1.37.lua",
        bytes=157270,
        markers={
            'local VERSION = "4.1.37"',
            "Vexed Walls Hub 4.1.37",
            "sendAimMouseDelta",
            "responseBoost",
            "cfg.settingsRevision=19"
        }
    }
}

local function fetchRelease(release)
    local url="https://raw.githubusercontent.com/GSVexed/vexed-schematics/"..release.commit.."/"..release.path
    local lastErr="fetch"
    for attempt=1,3 do
        local ok,body=pcall(function() return game:HttpGet(url) end)
        if ok and type(body)=="string" then
            if #body==release.bytes then
                local valid=true
                for _,marker in ipairs(release.markers) do
                    if not body:find(marker,1,true) then
                        valid=false
                        lastErr="marker:"..marker
                        break
                    end
                end
                if valid then return body end
            else
                lastErr="bytes:"..tostring(#body)
            end
        end
        if attempt<3 then task.wait(0.18*attempt) end
    end
    return nil,lastErr
end

local function rejectCandidate(reason)
    local partial=env.VEXED_WALLS_HUB
    if type(partial)=="table" and type(partial.unload)=="function" then
        pcall(partial.unload,partial,reason or "release rejected")
    end
    if env.VEXED_WALLS_HUB==partial then env.VEXED_WALLS_HUB=nil end
end

for _,release in ipairs(RELEASES) do
    local body,fetchErr=fetchRelease(release)
    if body then
        local chunk,compileErr=loadstring(body)
        if chunk then
            local ran,result=pcall(chunk)
            if ran and healthy(result) and tostring(result.version)==release.version then
                state.loading=false
                state.hub=result
                state.release=release.version
                state.sourceCommit=release.commit
                state.loadedAt=os.clock()
                env.VEXED_WALLS_HUB=result
                print("[Walls Hub] Loaded "..release.version)
                return result
            end
            rejectCandidate("runtime/health rejected")
            state.lastError="runtime:"..release.version..":"..tostring(result)
            warn("[Walls Hub] "..release.version.." runtime/health rejected")
        else
            state.lastError="compile:"..release.version..":"..tostring(compileErr)
            warn("[Walls Hub] "..release.version.." compile rejected: "..tostring(compileErr))
        end
    else
        state.lastError="fetch:"..release.version..":"..tostring(fetchErr)
        warn("[Walls Hub] "..release.version.." fetch/identity rejected: "..tostring(fetchErr))
    end
end

state.loading=false
warn("[Walls Hub] No verified release could be loaded")





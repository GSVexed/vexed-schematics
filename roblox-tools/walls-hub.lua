-- Vexed Walls Hub join-safe stable loader (RC48; RC46/RC45 rollback).
-- Auto-exec must never hold up Roblox joining. Heavy fetch/compile/startup runs
-- on a deferred task only after the client, player UI and camera are usable.
local __wallsEnv=type(getgenv)=="function" and getgenv() or _G
if type(__wallsEnv.VEXED_WALLS_HUB)=="table"
    and __wallsEnv.VEXED_WALLS_HUB.active==true then return end
if __wallsEnv.VEXED_WALLS_BOOT_PENDING==true then return end
__wallsEnv.VEXED_WALLS_BOOT_PENDING=true

local function __wallsJoinSafeStart()
 if not game:IsLoaded() then game.Loaded:Wait() end
 if game.GameId ~= 10771328092 then return end

 local __players=game:GetService("Players")
 local __player=__players.LocalPlayer
 local __playerDeadline=os.clock()+20
 while not __player and os.clock()<__playerDeadline do
  task.wait(0.25)
  __player=__players.LocalPlayer
 end
 if not __player then error("LocalPlayer unavailable after game load") end

 -- IsLoaded() can become true while Walls is still constructing the playable
 -- client. Wait in the background for a stable camera/UI/character, but never
 -- block the game if character replication is slow.
 local __readyDeadline=os.clock()+20
 local __readyPasses=0
 while os.clock()<__readyDeadline and __readyPasses<3 do
  local __ready=workspace.CurrentCamera~=nil
   and __player:FindFirstChildOfClass("PlayerGui")~=nil
   and __player.Character~=nil
  __readyPasses=__ready and (__readyPasses+1) or 0
  task.wait(0.15)
 end

 -- Quiet window: let terrain, character and Walls' own startup finish before
 -- compiling the large hub chunk.
 task.wait(3)
local releases={
 {version="5.0.47-rc48",commit="18a5247242f6e9060e597bb2eedd1fa191df4395",path="roblox-tools/walls-hub-v5.0.47-rc48.lua",bytes=560733,markers={"local VERSION = \"5.0.47-rc48\"","Vexed Walls Hub 5.0.47-rc48","function U.confirmOwnMountEvidence(","function U.knownOwnMount(","function U.worldVisualCategoryEnabled(","function U.wildlifeDeathTargetsModel(","return nil,\"own-mount\"","self.health.rc48LocalRiddenWolfExclusion==true","cfg.settingsRevision=28"},health=true},
 {version="5.0.45-rc46",commit="e65a1babcc68403ee46758a4a6df43ec6f8d1dd1",path="roblox-tools/walls-hub-v5.0.45-rc46.lua",bytes=549729,markers={"local VERSION = \"5.0.45-rc46\"","Vexed Walls Hub 5.0.45-rc46","function U.wildlifeEventTerminal(","function U.wildlifeDeathTargetsModel(","function hub:debugWildlifeEventLifecycle()","local function plausibleImmediateThreat(model)","local projectileHUD=diag.projectile==true","self.health.rc46ModelScopedAnimalDeaths=","cfg.settingsRevision=28"},health=true},
 {version="5.0.44-rc45",commit="a3453d74946f3fe5945ec92f3f20fc6d44dd1c64",path="roblox-tools/walls-hub-v5.0.44-rc45.lua",bytes=544733,markers={"local VERSION = \"5.0.44-rc45\"","Vexed Walls Hub 5.0.44-rc45","function U.explicitWolfName(","function U.creatureRigEvidence(","function U.urgentCreatureRetryDelay(","pendingUrgentCombat[model]=\"retry\"","UDim2.fromOffset(19,19)","function U.visualCoverageSufficient(","function U.oreNodeStateAllows(","function U.planWorldVisualJobs(","self.health.corpseAimGuard=true","cfg.settingsRevision=28"},health=true},
 {version="5.0.43-rc44",commit="f5836de58a0fabb8443a655f7b23271613b67620",path="roblox-tools/walls-hub-v5.0.43-rc44.lua",bytes=538116,markers={"local VERSION = \"5.0.43-rc44\"","Vexed Walls Hub 5.0.43-rc44","function U.oreNodeStateAllows(","function U.oreVisiblePartAnchor(","function U.oreHasVisibleGeometry(","local function clearOreRecord(","oreFinder.validationRemaining=16","U.addTag(visual,category,label,labelDistance,10,","function U.visualCoverageSufficient(","function U.planWorldVisualJobs(","self.health.corpseAimGuard=true","cfg.settingsRevision=28"},health=true},
 {version="5.0.42-rc43",commit="345cff9144fe898ddddbcf3b107ff0a2dfcfe5c4",path="roblox-tools/walls-hub-v5.0.42-rc43.lua",bytes=522419,markers={"local VERSION = \"5.0.42-rc43\"","Vexed Walls Hub 5.0.42-rc43","function U.visualCoverageSufficient(","function U.planWorldVisualJobs(","local covered=hasAnyThreatVisual(model)","and not hasAnyThreatVisual(model)","function hub:debugSystemAudit()","and self.health.rc43FairVisualPlanner==true","self.health.corpseAimGuard=true","cfg.settingsRevision=28"},health=true},
 {version="5.0.41-rc42",commit="19da1a547e03b23273bfebe461933b30996e3aad",path="roblox-tools/walls-hub-v5.0.41-rc42.lua",bytes=519560,markers={"local VERSION = \"5.0.41-rc42\"","Vexed Walls Hub 5.0.41-rc42","function U.safeSubsystemCall(","function U.sameKnownFactionId(","function U.shouldBroadPhaseAimNPC(","local shortlist={}","function U.effectiveHubHighlightLimit(","U.safeSubsystemCall(\"oreBroadScan\"","function U.shouldToggleFreecamAlt(","function hub:debugSystemAudit()","self.health.rc42SystemAudit=type(self.debugSystemAudit)==\"function\"","cfg.settingsRevision=28"},health=true},
 {version="5.0.40-rc41",commit="a98e2cabf1771584f634d4b10f790392b563190a",path="roblox-tools/walls-hub-v5.0.40-rc41.lua",bytes=500849,markers={"local VERSION = \"5.0.40-rc41\"","Vexed Walls Hub 5.0.40-rc41","function U.combatAcquisitionRadius(","headLabel=\"Exposed body\"","function U.effectiveHubHighlightLimit(","function U.shouldBackoffAimInput(","function hub:debugCombatSafety()","self.health.rc41DynamicHighlightBudget=type(U.effectiveHubHighlightLimit)==\"function\"","self.health.corpseAimGuard=true"},health=true},
 {version="5.0.39-rc40",commit="662c7722bfa9a07923d5b03736e7daca86d4c370",path="roblox-tools/walls-hub-v5.0.39-rc40.lua",bytes=489405,markers={"local VERSION = \"5.0.39-rc40\"","Vexed Walls Hub 5.0.39-rc40","function U.firearmIntentRadius(","function U.shouldSwitchFirearmTarget(","local function humanScreenPixels(model)","diag.coverLockReleased=true","and pixels<=coveredIntentRadius","self.health.corpseAimGuard=true","cfg.settingsRevision=28"},health=true},
 {version="5.0.38-rc39",commit="de8cf90fd81af57beb052750f3de3b234f8110dd",path="roblox-tools/walls-hub-v5.0.38-rc39.lua",bytes=486540,markers={"local VERSION = \"5.0.38-rc39\"","Vexed Walls Hub 5.0.38-rc39","local function focusedFirearmPlayer()","diag.coverTarget=best.category==\"EnemyPlayer\" and not best.visible","hub.aimDiagnostics.coverShotBlocked=covered","local trackingGain=math.clamp(responseBoost,1,1.24)","self.health.corpseAimGuard=true","cfg.settingsRevision=28"},health=true},
 {version="5.0.37-rc38",commit="e4fff33e11d00d9559214ff551207ef0ca0bdb58",path="roblox-tools/walls-hub-v5.0.37-rc38.lua",bytes=483780,markers={"local VERSION = \"5.0.37-rc38\"","Vexed Walls Hub 5.0.37-rc38","local function scopedFocusedPlayer()","diag.scopedPlayerOverride=true","maxDistance=math.max(maxDistance,5000)","self.health.corpseAimGuard=true","cfg.settingsRevision=28"},health=true},
 {version="5.0.36-rc37",commit="b75ca7f27771a1cc3c55d2f566873a6967b71536",path="roblox-tools/walls-hub-v5.0.36-rc37.lua",bytes=479933,markers={"local VERSION = \"5.0.36-rc37\"","Vexed Walls Hub 5.0.36-rc37","do -- isolated ESP scope","end -- ESP scope","local queueUrgentCombat","local watchActorValue","function hub:debugNearbyThreatGaps(radius)","U.actorValueConnections=actorValueConnections","self.health.rc37LateNpcValueWatcher=","function U.isGunVisualContext(profile)","and not gunContext","U.settingsBackupPath=","self.health.rc37AimReliabilityAudit=","self.health.playerSafetyHollowRing=true","self.health.corpseAimGuard=true","self.health.nativeCharacterCollisions=true","cfg.settingsRevision=28"},health=true},
 {version="5.0.35-rc36",commit="4bdea8f59eebfe4069cda250c29369fa5d7649a7",path="roblox-tools/walls-hub-v5.0.35-rc36.lua",bytes=455456,markers={"local VERSION = \"5.0.35-rc36\"","Vexed Walls Hub 5.0.35-rc36","do -- isolated ESP scope","end -- ESP scope","local watchActorAttributes","local queueUrgentCombat","overlap.MaxParts=0","GetPartBoundsInRadius(origin,48,overlap)","self.health.urgentCombatQueue=true","self.health.forwardDeclaredActorWatch=true","self.health.playerSafetyHollowRing=true","self.health.corpseAimGuard=true","self.health.nativeCharacterCollisions=true","cfg.settingsRevision=28"},health=true},
 {version="5.0.34-rc35",commit="3e41ef8fd4a6211484da5015d453142b2604111b",path="roblox-tools/walls-hub-v5.0.34-rc35.lua",bytes=445482,markers={"local VERSION = \"5.0.34-rc35\"","Vexed Walls Hub 5.0.34-rc35","do -- isolated ESP scope","end -- ESP scope","U.addHighlight=addHighlight","U.clearVisual=clearVisual","self.health.playerSafetyHollowRing=true","self.health.headBoundedStrafeFollow=true","self.health.corpseAimGuard=true","self.health.nativeCharacterCollisions=true","cfg.settingsRevision=28"},health=true},
 {version="5.0.33-rc34",commit="45441d706be8a9d93d6a0c1e65382d6d84424b52",path="roblox-tools/walls-hub-v5.0.33-rc34.lua",bytes=444674,markers={"local VERSION = \"5.0.33-rc34\"","Vexed Walls Hub 5.0.33-rc34","self.health.playerSafetyHollowRing=true","self.health.mobFallbackHollowRing=true","self.health.continuousReplicatedActorSurvey=true","self.health.playerLifeInitialFalseGuard=true","function hub:debugEspReliability()","self.health.corpseAimGuard=true","cfg.settingsRevision=28"},health=true},
 {version="5.0.32-rc33",commit="18267dd34afa2796197b61348be47af505256272",path="roblox-tools/walls-hub-v5.0.32-rc33.lua",bytes=434807,markers={"local VERSION = \"5.0.32-rc33\"","Vexed Walls Hub 5.0.32-rc33","self.health.reversalResponsiveBallistics=true","self.health.headBoundedStrafeFollow=true","self.health.lastShotAimTelemetry=true","self.health.corpseAimGuard=true","cfg.settingsRevision=28"},health=true},
 {version="5.0.31-rc32",commit="e116341ba30e52a9ee540a328a87eeea3aacc2fb",path="roblox-tools/walls-hub-v5.0.31-rc32.lua",bytes=426719,markers={"local VERSION = \"5.0.31-rc32\"","Vexed Walls Hub 5.0.31-rc32","self.health.corpseAimGuard=true","self.health.worldLootBodyIsolated=true","function hub:debugCorpseTargetAudit()","cfg.settingsRevision=28"},health=true},
 {version="5.0.30-rc31",commit="58efc0426798199b070f74f43b073f6640a55d12",path="roblox-tools/walls-hub-v5.0.30-rc31.lua",bytes=419658,markers={"local VERSION = \"5.0.30-rc31\"","Vexed Walls Hub 5.0.30-rc31","self.health.nativeCharacterCollisions=true","cfg.settingsRevision=28","function hub:debugSectorCompass()","function hub:refreshOreFinder("},health=true},
 {version="5.0.29-rc30",commit="b5a55cd1ff230e53c0c41d138afbb19b97d0d370",path="roblox-tools/walls-hub-v5.0.29-rc30.lua",bytes=423752,markers={"local VERSION = \"5.0.29-rc30\"","Vexed Walls Hub 5.0.29-rc30","self.health.nestedZombieViewRecovery=true","self.health.playerDeathPostPositiveTerminal=true","self.health.enemyPlayerCoverPrefire=true","self.health.sectorHudRetired=true","cfg.settingsRevision=27"},health=true},
 {version="5.0.27-rc28",commit="e88d23738ebe3df1dae1a69f055242e2b92f75bf",path="roblox-tools/walls-hub-v5.0.27-rc28.lua",bytes=416509,markers={"local VERSION = \"5.0.27-rc28\"","Vexed Walls Hub 5.0.27-rc28","function hub:debugSectorCompass()","sectorHud.Name=\"SectorCompassHUD\"","self.health.liveSectorNeighbourCompass=","cfg.visuals.sectorCompass=boolOr","self.health.dualMenuBackquoteRightCtrl=true","cfg.settingsRevision=26"},health=true},
 {version="5.0.26-rc27",commit="b937e428d39dd1dd795badd558d5b7db621fdec8",path="roblox-tools/walls-hub-v5.0.26-rc27.lua",bytes=409227,markers={"local VERSION = \"5.0.26-rc27\"","Vexed Walls Hub 5.0.26-rc27","self.health.provisionalUnloadInstalled=","self.health.verifiableRuntimeStartup=true","self.health.weaponReadinessReport=","self.health.subsystemPerformanceProfile=true","self.health.dualMenuBackquoteRightCtrl=true","cfg.settingsRevision=26"},health=true},
 {version="5.0.24-rc25",commit="c7148881fea9f33e41bd4f6de3cc973040aed56f",path="roblox-tools/walls-hub-v5.0.24-rc25.lua",bytes=401232,markers={"local VERSION = \"5.0.24-rc25\"","Vexed Walls Hub 5.0.24-rc25","self.health.boundedWorldLabels=true","self.health.unlimitedPlayerAndDepositLabelsPreserved=true","self.health.oreFilterRefreshNoBroadScan=true","self.health.oreHiddenNodeReducedChurn=true","self.health.worldObserverReuse=true","self.health.dualMenuBackquoteRightCtrl=true","cfg.settingsRevision=26"},health=true},
 {version="5.0.23-rc24",commit="50bfde77016e16bdee34e3dd00c68e460445ba27",path="roblox-tools/walls-hub-v5.0.23-rc24.lua",bytes=399679,markers={"local VERSION = \"5.0.23-rc24\"","Vexed Walls Hub 5.0.23-rc24","self.health.dualMenuBackquoteRightCtrl=true","self.health.menuPerKeyDeduplication=true","self.health.mineableOffDefaultAndMigration=true","cfg.settingsRevision=26"},health=true},
 {version="5.0.22-rc23",commit="e71a4bb3d72882ab2d0854ae39f3fd7e2b27f40c",path="roblox-tools/walls-hub-v5.0.22-rc23.lua",bytes=397132,markers={"local VERSION = \"5.0.22-rc23\"","Vexed Walls Hub 5.0.22-rc23","self.health.ukUnknownMenuKeyRecovery=true","self.health.physicalMenuPolling=true","self.health.menuReleaseFallback=true","self.health.mineableOffDefaultAndMigration=true","cfg.settingsRevision=26"},health=true},
 {version="5.0.21-rc22",commit="c2b48cf704407c65a5c26253abeaf731103a5b0c",path="roblox-tools/walls-hub-v5.0.21-rc22.lua",bytes=393014,markers={"local VERSION = \"5.0.21-rc22\"","Vexed Walls Hub 5.0.21-rc22","self.health.altGrHoldNoclip=true","self.health.noclipRestoreOnRelease=true","AltGr noclip (hold)","cfg.settingsRevision=25"},health=true},
 {version="5.0.20-rc21",commit="662e63088f0a7fb082f2d6328fd09acebf810f55",path="roblox-tools/walls-hub-v5.0.20-rc21.lua",bytes=388632,markers={"local VERSION = \"5.0.20-rc21\"","Vexed Walls Hub 5.0.20-rc21","local preference={FILE=4,TELEPORT=3,SESSION=2,LEGACY=1}","saved settings readback mismatch","KEY RESERVED - BIND CANCELLED","cfg.settingsRevision=25"},health=true},
 {version="5.0.19-rc20",commit="96cc99fe158cb33b855d3182c2045f099ace6057",path="roblox-tools/walls-hub-v5.0.19-rc20.lua",bytes=386047,markers={"local VERSION = \"5.0.19-rc20\"","Vexed Walls Hub 5.0.19-rc20","self.health.depositGenericIdRejected=true","self.health.depositMaterialMetadataRecovery=true","self.health.depositLateMaterialRefresh=true","self.health.persistentPhysicalMenuBind=true","self.health.menuRawKeyDiagnostics=true","self.health.sectorTeleportSettings=true","cfg.settingsRevision=25"},health=true},

 {version="5.0.18-rc19",commit="f9688177e5c2ae6fa77a7092c8ad8bb081d5aa97",path="roblox-tools/walls-hub-v5.0.18-rc19.lua",bytes=378086,markers={"local VERSION = \"5.0.18-rc19\"","Vexed Walls Hub 5.0.18-rc19","self.health.originalDepositNamePreserved=true","self.health.oreCanonicalCleanupBounded=true","self.health.serializedTaggedOreScan=true","self.health.menuMissedKeyReleaseRecovery=true","self.health.nativeBowGuideOriginGate=true","self.health.sectorTeleportSettings=true","cfg.settingsRevision=25"},health=true},

 {version="5.0.17-rc18",commit="d08f474ce966985233b17bdac9849dd1298ffb6b",path="roblox-tools/walls-hub-v5.0.17-rc18.lua",bytes=377344,markers={"local VERSION = \"5.0.17-rc18\"","Vexed Walls Hub 5.0.17-rc18","self.health.oreCanonicalCleanupBounded=true","self.health.serializedTaggedOreScan=true","self.health.menuMissedKeyReleaseRecovery=true","self.health.nativeBowGuideOriginGate=true","self.health.separateBowNativeInputCalibration=true","self.health.sectorTeleportSettings=true","self.health.oreSectionStatusHonesty=true","cfg.settingsRevision=25"},health=true},

 {version="5.0.16-rc17",commit="b6f68ca192ab0ca5e64f555974823cf12b0ac71a",path="roblox-tools/walls-hub-v5.0.16-rc17.lua",bytes=376083,markers={"local VERSION = \"5.0.16-rc17\"","Vexed Walls Hub 5.0.16-rc17","self.health.ukWorldKeyMenuRecovery=true","self.health.oreSectionPriorityDiscovery=true","self.health.oreSectionStatusHonesty=true","self.health.oreTaggedScanBounded=true","self.health.sectorTeleportSettings=true","self.health.nativeBowArcAim=true","cfg.settingsRevision=25"},health=true},

 {version="5.0.14-rc15",commit="e6df3d84fafada44d7c594fd5cfc0f50200ceff9",path="roblox-tools/walls-hub-v5.0.14-rc15.lua",bytes=370389,markers={"local VERSION = \"5.0.14-rc15\"","Vexed Walls Hub 5.0.14-rc15","function U.decodeSettingsSnapshot(","function U.publishSettingsSnapshot(","self.health.nativeBowArcAim=true","self.health.sectorTeleportSettings=true","self.health.settingsFalsePreserved=true","cfg.settingsRevision=25"},health=true},

 {version="5.0.13-rc14",commit="002e1919fbe50cfbf3d04b1ce8c9a70746237ce8",path="roblox-tools/walls-hub-v5.0.13-rc14.lua",bytes=370319,markers={"local VERSION = \"5.0.13-rc14\"","Vexed Walls Hub 5.0.13-rc14","self.health.nativeBowArcAim=true","self.health.sectorTeleportSettings=true","self.health.settingsFalsePreserved=true","function U.nativeSpearGuideClosest(","function hub:refreshOreFinder()","cfg.settingsRevision=25"},health=true},
 {version="5.0.12-rc13",commit="1184c3f9dd7df61151781606cfb651359283a22f",path="roblox-tools/walls-hub-v5.0.12-rc13.lua",bytes=369077,markers={"local VERSION = \"5.0.12-rc13\"","Vexed Walls Hub 5.0.12-rc13","self.health.sectorTeleportSettings=true","self.health.settingsFalsePreserved=true","cfg.settingsRevision=25"},health=true},
 {version="5.0.11-rc12",commit="831af6f17a42f9725384a609f96c23eee8f5ccd0",path="roblox-tools/walls-hub-v5.0.11-rc12.lua",bytes=366309,markers={"local VERSION = \"5.0.11-rc12\"","Vexed Walls Hub 5.0.11-rc12","local function oreOwner(","function U.oreDisplayName(","function hub:refreshOreFinder()","self.health.ukBackquoteTildeMenu=true","self.health.oreEInteractionPriority=true","cfg.settingsRevision=24"},health=true},
 {version="5.0.9-rc10",commit="ae102ea93bc8ae037ed22c509547d0423d295e3d",path="roblox-tools/walls-hub-v5.0.9-rc10.lua",bytes=363985,markers={"local VERSION = \"5.0.9-rc10\"","Vexed Walls Hub 5.0.9-rc10","function U.oreDisplayName(","function hub:refreshOreFinder()","self.health.ukBackquoteTildeMenu=true","self.health.oreEInteractionPriority=true","self.health.unlimitedReplicatedWorldESP=true","cfg.settingsRevision=24"},health=true},
 {version="5.0.8-rc9",commit="afcfeb69eee375fc3dd5b919b7afa019565ce7cd",path="roblox-tools/walls-hub-v5.0.8-rc9.lua",bytes=362696,markers={"local VERSION = \"5.0.8-rc9\"","Vexed Walls Hub 5.0.8-rc9","self.health.oreEInteractionPriority=true","self.health.oreEReleaseOnlyToggle=true","self.health.oreEProximityPromptGuard=true","self.health.oreECustomUiGuard=true","self.health.oreEHoldGuard=true","self.health.ukBackquoteTildeMenu=true","self.health.priorityMenuInputBinding=true","function U.wallsIsMenuKey(keyCode)","function U.oreInteractionActive()","keyCode==Enum.KeyCode.Tilde","ContextActionService:BindActionAtPriority(","ContextActionService:UnbindAction(self._menuHotkeyAction)","self.health.bowCalibrationSchema2=true","self.health.unlimitedReplicatedWorldESP=true","self.health.unlimitedReplicatedOreESP=true","self.health.noStreamingRadiusOverrides=true","self.health.oreEHotkey=true","do\n-- ---------- Opt-in ore and drill-deposit finder ----------","cfg.settingsRevision=24"},health=true},
 {version="5.0.7-rc8",commit="28595803794a443add80f241b7b686ba081ea06e",path="roblox-tools/walls-hub-v5.0.7-rc8.lua",bytes=356107,markers={"local VERSION = \"5.0.7-rc8\"","Vexed Walls Hub 5.0.7-rc8","self.health.bowProvisionalGravityRamp=true","self.health.bowSampleKindIsolation=true","self.health.bowCalibrationSchema2=true","self.health.bowScreenDropAllowance=true","self.health.bowLaunchOriginSanity=true","self.health.unlimitedReplicatedPlayerESP=true","self.health.unlimitedReplicatedWorldESP=true","self.health.unlimitedReplicatedOreESP=true","self.health.roundRobinViewFolderCoverage=true","self.health.allEspRangesZero=true","self.health.oreEHotkey=true","self.health.backquoteMenuOnly=true","self.health.noStreamingRadiusOverrides=true","self.health.hammerRepairInputIsolation=true","self.health.deadTargetEviction=true","self.health.noExtraWolfRemoteCalls=true","do\n-- ---------- Opt-in ore and drill-deposit finder ----------","cfg.settingsRevision=24"},health=true},
 {version="5.0.6-rc7",commit="101996f6cf2d2af2fafae667c396321f6e6abe0f",path="roblox-tools/walls-hub-v5.0.6-rc7.lua",bytes=352096,markers={"local VERSION = \"5.0.6-rc7\"","Vexed Walls Hub 5.0.6-rc7","self.health.unlimitedReplicatedPlayerESP=true","self.health.unlimitedReplicatedWorldESP=true","self.health.unlimitedReplicatedOreESP=true","self.health.unlimitedWorldAndHostileLabels=true","self.health.allEspRangesZero=true","self.health.roundRobinViewFolderCoverage=true","self.health.localThreatPhysicsBounded=true","self.health.oreDisableCleanupSafe=true","self.health.oreEHotkey=true","self.health.backquoteMenuOnly=true","self.health.rightCtrlUnbound=true","self.health.noStreamingRadiusOverrides=true","self.health.hammerRepairInputIsolation=true","self.health.deadTargetEviction=true","self.health.noExtraWolfRemoteCalls=true","cfg.settingsRevision=24"},health=true},
 {version="5.0.5-rc6",commit="1f77ea5c09bc1d2d11bb6762914d70ae0b91318a",path="roblox-tools/walls-hub-v5.0.5-rc6.lua",bytes=350971,markers={"local VERSION = \"5.0.5-rc6\"","Vexed Walls Hub 5.0.5-rc6","self.health.oreEHotkey=true","self.health.backquoteMenuOnly=true","self.health.rightCtrlUnbound=true","self.health.independentOreFinder=true","self.health.oreNodeDepositFilters=true","self.health.oreReadOnlyScan=true","self.health.unlimitedReplicatedPlayerESP=true","self.health.unlimitedPlayerNameTags=true","self.health.noStreamingRadiusOverrides=true","self.health.hammerRepairInputIsolation=true","self.health.deadTargetEviction=true","self.health.noExtraWolfRemoteCalls=true","cfg.settingsRevision=23"},health=true},
 {version="5.0.4-rc5",commit="5d6515358033c1411b698637df121f6551755590",path="roblox-tools/walls-hub-v5.0.4-rc5.lua",bytes=342175,markers={"local VERSION = \"5.0.4-rc5\"","Vexed Walls Hub 5.0.4-rc5","self.health.unlimitedReplicatedPlayerESP=true","self.health.unlimitedPlayerNameTags=true","self.health.gearSafeCustomPlayerRoot=true","self.health.independentOreFinder=true","self.health.oreRightControlHotkey=true","self.health.cameraRelativeFreecamESP=true","self.health.hammerRepairInputIsolation=true","self.health.deadTargetEviction=true","self.health.noStreamingRadiusOverrides=true","self.health.noExtraWolfRemoteCalls=true","cfg.settingsRevision=23"},health=true},
 {version="5.0.3-rc4",commit="bff7cff6944577c4d0196c4362a89fedb401b6be",path="roblox-tools/walls-hub-v5.0.3-rc4.lua",bytes=339704,health=true,markers={"local VERSION = \"5.0.3-rc4\"","Vexed Walls Hub 5.0.3-rc4","self.health.cameraRelativeFreecamESP=true","self.health.extendedSectorPlayerRange=true","self.health.nestedPlayerBodyRecovery=true","self.health.independentOreFinder=true","self.health.oreNodeDepositFilters=true","self.health.oreRightControlHotkey=true","self.health.oreReadOnlyScan=true","self.health.hammerRepairInputIsolation=true","self.health.deadTargetEviction=true","self.health.noStreamingRadiusOverrides=true","self.health.noExtraWolfRemoteCalls=true","cfg.settingsRevision=22"}},
 {version="5.0.2-rc3",commit="d5af044f83d89fdbeb696874ae941424223c930a",path="roblox-tools/walls-hub-v5.0.2-rc3.lua",bytes=319861,health=true,markers={'local VERSION = "5.0.2-rc3"',"Vexed Walls Hub 5.0.2-rc3","self.health.rmbGestureCaptureIsolation=true","self.health.transparentHeadCacheRecovery=true","self.health.taggedThreatSweepFairness=true","self.health.terrainStreamingLoadGuard=true","self.health.independentLongRangePlayerESP=true","self.health.hammerRepairInputIsolation=true","self.health.deadTargetEviction=true","self.health.nativeSpearGuideAim=true","self.health.noExtraWolfRemoteCalls=true","cfg.settingsRevision=21"}},
 {version="5.0.1-rc2",commit="c1f86e7133d10b4824a016f335cd208adcce1649",path="roblox-tools/walls-hub-v5.0.1-rc2.lua",bytes=317346,health=true,markers={'local VERSION = "5.0.1-rc2"',"Vexed Walls Hub 5.0.1-rc2","self.health.terrainStreamingLoadGuard=true","self.health.incrementalWorldScan=true","self.health.noStreamingRadiusOverrides=true","self.health.pressureAwareWideScan=true","self.health.terrainReadOnlyDiagnostics=true","self.health.independentLongRangePlayerESP=true","self.health.playerNameFullRange=true","self.health.playerStreamingTransparency=true","self.health.unifiedEntityRegistry=true","self.health.registryEspReconciliation=true","self.health.emergencyThreatMarker=true","self.health.weaponProfileInvariants=true","self.health.explicitInputModeLedger=true","self.health.adaptiveViewScanCadence=true","self.health.compactLiveDiagnostics=true","self.health.optInDiagnosticsCopy=true","self.health.hammerRepairInputIsolation=true","self.health.sniperFirearmPriority=true","self.health.deadTargetEviction=true","self.health.nativeSpearGuideAim=true","self.health.noExtraWolfRemoteCalls=true","cfg.settingsRevision=21"}},
 {version="5.0.0-rc1",commit="8a3041da2e7ce0c21ebdbb108e6e0ec8fadd168a",path="roblox-tools/walls-hub-v5.0.0-rc1.lua",bytes=307606,health=true,markers={'local VERSION = "5.0.0-rc1"',"Vexed Walls Hub 5.0.0-rc1","self.health.unifiedEntityRegistry=true","self.health.canonicalAimDiscovery=true","self.health.registryDeathReconciliation=true","self.health.registryEspReconciliation=true","self.health.nearestFirstEspRepair=true","self.health.emergencyThreatMarker=true","self.health.weaponProfileInvariants=true","self.health.explicitInputModeLedger=true","self.health.adaptiveViewScanCadence=true","self.health.runtimeFrameProfiling=true","self.health.compactLiveDiagnostics=true","self.health.optInDiagnosticsCopy=true","self.health.playerPriorityHighlightBudget=true","self.health.hammerRepairInputIsolation=true","self.health.sniperFirearmPriority=true","self.health.deadTargetEviction=true","self.health.nativeSpearGuideAim=true","self.health.mountedPointerReticle=true","self.health.noExtraWolfRemoteCalls=true","cfg.settingsRevision=21"}},
 {version="4.1.79",commit="ff1720127e7cc08b0de439aaa6ebe05de3fe7786",path="roblox-tools/walls-hub-v4.1.79.lua",bytes=287894,health=true,markers={'local VERSION = "4.1.79"',"Vexed Walls Hub 4.1.79","self.health.twoTierThreatDiscovery=true","self.health.closeThreatRefreshPriority=true","self.health.scanSaturationDiagnostics=true","self.health.readOnlyEspCoverage=true","self.health.nearbyThreatESPRecovery=true","self.health.transientZombieStreamRecovery=true","self.health.taggedZombieRescan=true","self.health.roundRobinZombieDiscovery=true","self.health.playerPriorityHighlightBudget=true","self.health.highlightVisualRecovery=true","self.health.hammerRepairInputIsolation=true","self.health.noHammerBallisticLearning=true","self.health.deadTargetEviction=true","self.health.sniperFirearmPriority=true","self.health.playerAppearanceIsolation=true","self.health.nativeSpearGuideAim=true","self.health.mountedPointerReticle=true","self.health.boundedDeathListeners=true","self.health.noExtraWolfRemoteCalls=true","self.health.cursorLifecycleRecovery=true","cfg.settingsRevision=21"}},
 {version="4.1.78",commit="6d7c73bcf41890e8e185fb067d0249e884c23eee",path="roblox-tools/walls-hub-v4.1.78.lua",bytes=282735,health=true,markers={'local VERSION = "4.1.78"',"Vexed Walls Hub 4.1.78","self.health.nearbyThreatESPRecovery=true","self.health.transientZombieStreamRecovery=true","self.health.taggedZombieRescan=true","self.health.roundRobinZombieDiscovery=true","self.health.playerPriorityHighlightBudget=true","self.health.highlightVisualRecovery=true","self.health.hammerRepairInputIsolation=true","self.health.noHammerBallisticLearning=true","self.health.deadTargetEviction=true","self.health.sniperFirearmPriority=true","self.health.playerAppearanceIsolation=true","self.health.nativeSpearGuideAim=true","self.health.mountedPointerReticle=true","self.health.boundedDeathListeners=true","self.health.noExtraWolfRemoteCalls=true","self.health.cursorLifecycleRecovery=true","cfg.settingsRevision=21"}},
 {version="4.1.77",commit="d9173e60d666dd76ef575c4f738164e71cc613b8",path="roblox-tools/walls-hub-v4.1.77.lua",bytes=265551,health=true,markers={'local VERSION = "4.1.77"',"Vexed Walls Hub 4.1.77","self.health.coalescedWorldStreaming=true","self.health.ownerValueTypeSafe=true","self.health.boundedDeathListeners=true","self.health.playerLifecycleDisconnect=true","self.health.negativeEntityIdCache=true","self.health.boundedHealthLookup=true","self.health.ownedMountLookupCache=true","self.health.sniperMeleeGuard=true","self.health.lastFrameDeathGuard=true","self.health.deadTargetEviction=true","self.health.sniperFirearmPriority=true","self.health.firearmLeadMarkerOff=true","self.health.playerAppearanceIsolation=true","self.health.nativeSpearGuideAim=true","self.health.mountedPointerReticle=true","self.health.wolfNativeOnly=true","self.health.noExtraWolfRemoteCalls=true","self.health.cursorLifecycleRecovery=true","cfg.settingsRevision=21"}},
 {version="4.1.76",commit="43a23499b946508409d4549e5458ffd1755ac1c4",path="roblox-tools/walls-hub-v4.1.76.lua",bytes=258208,health=true,markers={'local VERSION = "4.1.76"',"Vexed Walls Hub 4.1.76","self.health.deadTargetEviction=true","self.health.retiredPlayerCorpseIsolation=true","self.health.eventDrivenDeathWatch=true","self.health.sniperFirearmPriority=true","self.health.directRangedIdentityPriority=true","self.health.firearmLeadMarkerOff=true","self.health.playerAppearanceIsolation=true","self.health.nativeSpearGuideAim=true","self.health.mountedPointerReticle=true","self.health.wolfNativeOnly=true","self.health.noExtraWolfRemoteCalls=true","self.health.cursorLifecycleRecovery=true","cfg.settingsRevision=21"}},
 {version="4.1.75",commit="893f7bdeaadc1678e93c917c29fda0944280aa28",path="roblox-tools/walls-hub-v4.1.75.lua",bytes=250283,health=true,markers={'local VERSION = "4.1.75"',"Vexed Walls Hub 4.1.75","self.health.playerNativeHeadPriority=true","self.health.armorCacheInvalidation=true","self.health.tagAnchorRecovery=true","self.health.playerGuiLabelHost=true","self.health.readOnlyAppearanceAudit=true","self.health.batchedWorldRefresh=true","self.health.boundedAimMemory=true","self.health.respawnAimCacheReset=true","self.health.playerAppearanceIsolation=true","self.health.wolfNativeOnly=true","self.health.noExtraWolfRemoteCalls=true","self.health.nativeSpearGuideAim=true","self.health.mountedPointerReticle=true","self.health.cursorLifecycleRecovery=true","cfg.settingsRevision=21"}},
 {version="4.1.74",commit="03d6eef477fadf5cdfb54bc511aa41b618d654f8",path="roblox-tools/walls-hub-v4.1.74.lua",bytes=242910,health=true,markers={'local VERSION = "4.1.74"',"Vexed Walls Hub 4.1.74","self.health.playerAppearanceIsolation=true","self.health.armorSafeWorldScan=true","self.health.clientVisualContainer=true","self.health.wolfNativeOnly=true","self.health.noExtraWolfRemoteCalls=true","self.health.nativeSpearGuideAim=true","self.health.mountedPointerReticle=true","self.health.sniperOffscreenRetention=true","self.health.cursorLifecycleRecovery=true","cfg.settingsRevision=21"}},
 {version="4.1.73",commit="6489a9f120014219559c9619e2bfebf71b6f4873",path="roblox-tools/walls-hub-v4.1.73.lua",bytes=241545,health=true,markers={'local VERSION = "4.1.73"',"Vexed Walls Hub 4.1.73","self.health.wolfNativeOnly=true","self.health.noExtraWolfRemoteCalls=true","self.health.nativeSpearGuideAim=true","self.health.mountedPointerReticle=true","self.health.mountedWeaponIdentityFix=true","self.health.sniperOffscreenRetention=true","self.health.cursorLifecycleRecovery=true","cfg.settingsRevision=21"}},
 {version="4.1.72",commit="9cc69b8a429411886445b70f992fffa710e80ec4",path="roblox-tools/walls-hub-v4.1.72.lua",bytes=245432,health=true,markers={'local VERSION = "4.1.72"',"Vexed Walls Hub 4.1.72","self.health.nativeSpearGuideAim=true","self.health.wolfNativeRequestOnly=true","self.health.mountedPointerReticle=true","self.health.mountedWeaponIdentityFix=true","self.health.sniperOffscreenRetention=true","self.health.cursorLifecycleRecovery=true","cfg.settingsRevision=21"}},
 {version="4.1.71",commit="e8877b7bcbabd95e462530f010fd2b4171e54175",path="roblox-tools/walls-hub-v4.1.71.lua",bytes=241621,health=true,markers={'local VERSION = "4.1.71"',"Vexed Walls Hub 4.1.71","self.health.mountedThirdPersonDetection=true","self.health.mountedRiderOcclusion=true","self.health.mountedWeaponHandoff=true","self.health.mountedInputCalibrationIsolation=true","self.health.sniperOffscreenRetention=true","self.health.cursorLifecycleRecovery=true","cfg.settingsRevision=21"}},
 {version="4.1.70",commit="7e07a07e92bd72586ae78539e155f6516be28cca",path="roblox-tools/walls-hub-v4.1.70.lua",bytes=234906,health=true,markers={'local VERSION = "4.1.70"',"Vexed Walls Hub 4.1.70","self.health.selectiveTargetInvalidation=true","self.health.lowerDiscoveryScanRate=true","self.health.persistedProjectileCalibration=true","self.health.cursorLifecycleRecovery=true","self.health.sniperOffscreenRetention=true","cfg.settingsRevision=21"}},
 {version="4.1.69",commit="26e271a6e27bcf50b31569def50ac60a8effda5f",path="roblox-tools/walls-hub-v4.1.69.lua",bytes=230182,health=true,markers={'local VERSION = "4.1.69"',"Vexed Walls Hub 4.1.69","self.health.throwingSpearProfile=true","self.health.spearBallisticLearning=true","self.health.explicitFactionAllies=true","self.health.cursorLifecycleRecovery=true","self.health.sniperOffscreenRetention=true","cfg.settingsRevision=21"}},
 {version="4.1.68",commit="cab364d36bd01c9f7d70b7ac445128c8c779cfe6",path="roblox-tools/walls-hub-v4.1.68.lua",bytes=226746,health=true,markers={'local VERSION = "4.1.68"',"Vexed Walls Hub 4.1.68","self.health.cursorLifecycleRecovery=true","self.health.sniperOffscreenRetention=true","self.health.sniperAdsWeaponRetention=true","cfg.settingsRevision=21"}},
 {version="4.1.67",commit="b4c21437ede5c1a0498e9664e8dbbf63681bc8a2",path="roblox-tools/walls-hub-v4.1.67.lua",bytes=224527,health=true,markers={'local VERSION = "4.1.67"',"Vexed Walls Hub 4.1.67","self.health.sniperOffscreenRetention=true","self.health.sniperAdsWeaponRetention=true","self.health.sniperHoldTrace=true","cfg.settingsRevision=21"}},
 {version="4.1.66",commit="1423a75db5d68870e81e2bf20b7a92a55f3ec166",path="roblox-tools/walls-hub-v4.1.66.lua",bytes=219371,health=true,markers={'local VERSION = "4.1.66"',"Vexed Walls Hub 4.1.66","self.health.sniperSingleLoop=true","self.health.sniperFovTransitionSafe=true","cfg.settingsRevision=21"}},
 {version="4.1.65",commit="353256e4e1b6c2207e8f877feb41b42f920b2c12",path="roblox-tools/walls-hub-v4.1.65.lua",bytes=218064,health=true,markers={'local VERSION = "4.1.65"',"Vexed Walls Hub 4.1.65","self.health.scopedHeadMicroTracking=true","self.health.wolfGroundRecovery=true","cfg.settingsRevision=21"}},
 {version="4.1.64",commit="093c383c90295a3a8b7e2ffa4d608988504d6aa0",path="roblox-tools/walls-hub-v4.1.64.lua",bytes=217165,health=true,markers={'local VERSION = "4.1.64"',"Vexed Walls Hub 4.1.64","self.health.wolfGroundAdvisory=true","self.health.wolfGroundRecovery=true","cfg.settingsRevision=21"}},
 {version="4.1.63",commit="8a4400b69d54c9de9f94a37602c3ba70ae9da724",path="roblox-tools/walls-hub-v4.1.63.lua",bytes=215858,health=true,markers={'local VERSION = "4.1.63"',"Vexed Walls Hub 4.1.63","self.health.scopedCalibrationPersistence=true","self.health.scopedLowSensitivityProbe=true","self.health.wolfGroundPreflight=true","cfg.settingsRevision=21"}},
 {version="4.1.62",commit="91b80203cce271e6847c0fc6557d70dd291bf68d",path="roblox-tools/walls-hub-v4.1.62.lua",bytes=212677,health=true,markers={'local VERSION = "4.1.62"',"Vexed Walls Hub 4.1.62","self.health.scopeFovPreservation=true","self.health.scopedAimCalibration=true","self.health.sniperRecognition=true","self.health.freecamHandoffCleanup=true","cfg.settingsRevision=21"}},
 {version="4.1.61",commit="9df8d8010565c717d78a4f92c195de53c208992e",path="roblox-tools/walls-hub-v4.1.61.lua",bytes=211587,health=true,markers={'local VERSION = "4.1.61"',"Vexed Walls Hub 4.1.61","self.health.sniperRecognition=true","self.health.freecamHandoffCleanup=true","self.health.nativeAimSync=true","self.health.aimMotionSafeCalibration=true","cfg.settingsRevision=21"}},
 {version="4.1.59",commit="df5119f6e0307b161f08cecefa78794a3ea9ced7",path="roblox-tools/walls-hub-v4.1.59.lua",bytes=211488,health=true,markers={'local VERSION = "4.1.59"',"Vexed Walls Hub 4.1.59","self.health.potassiumRegisterSafe=true","self.health.namespaceRegisterReduction=true","self.health.freecamSnapshotSafe=true","self.health.freecamHandoffSafe=true","self.health.discoveryCache=true","self.health.espRootReuse=true","self.health.aimMotionSafeCalibration=true","self.health.weaponSpecificAimCalibration=true","self.health.predictionOffsetSmoothing=true","self.health.projectilePoolActiveScan=true","self.health.matureAimCalibration=true","self.health.motionSafeOvershoot=true","self.health.namedHeadCentre=true","self.health.helperOcclusionSafe=true","resolveExecutorFunction","cfg.settingsRevision=21"}},

 {version="4.1.58",commit="209363760a46e7bc7885497f18fbec8b71e2945b",path="roblox-tools/walls-hub-v4.1.58.lua",bytes=203494,health=true,markers={'local VERSION = "4.1.58"',"Vexed Walls Hub 4.1.58","self.health.potassiumRegisterSafe=true","self.health.namespaceRegisterReduction=true","self.health.freecamSnapshotSafe=true","self.health.freecamHandoffSafe=true","self.health.discoveryCache=true","self.health.espRootReuse=true","self.health.freecamVisibilityRelease=true","self.health.menuStateSnapshot=true","self.health.uiScaleConnectionSafe=true","self.health.factionUiThrottled=true","resolveExecutorFunction","cfg.settingsRevision=21"}},

 {version="4.1.57",commit="d1e30a7cf28e6fb578fd17f1564532e6d2d5339a",path="roblox-tools/walls-hub-v4.1.57.lua",bytes=200720,health=true,markers={'local VERSION = "4.1.57"',"Vexed Walls Hub 4.1.57","self.health.potassiumRegisterSafe=true","self.health.namespaceRegisterReduction=true","self.health.freecamSnapshotSafe=true","self.health.freecamHandoffSafe=true","self.health.discoveryCache=true","self.health.espRootReuse=true","targetDiscoveryCache={expires=0,list=nil}","collectTargets(forceFresh)","updatePlayerVisual(player,ownRoot)","updateWorldVisual(obj,category,ownRoot)","self.health.nativeAimSync=true","self.health.bowHeadAnchor=true","resolveExecutorFunction","cfg.settingsRevision=21"}},

 {version="4.1.56",commit="d1c2296873651688e53bb7325c5557f75489b741",path="roblox-tools/walls-hub-v4.1.56.lua",bytes=200009,health=true,markers={'local VERSION = "4.1.56"',"Vexed Walls Hub 4.1.56","self.health.potassiumRegisterSafe=true","self.health.namespaceRegisterReduction=true","self.health.freecamSnapshotSafe=true","self.health.freecamHandoffSafe=true","freecamRestore.wasFirstPerson","Never overwrite the original entry snapshot","self.health.nativeAimSync=true","self.health.bowHeadAnchor=true","self.health.boundedProjectileLead=true","resolveExecutorFunction","cfg.settingsRevision=21"}},

 {version="4.1.55",commit="dd36dfb2b68d6790f4d0a0c090a986722c4f9b29",path="roblox-tools/walls-hub-v4.1.55.lua",bytes=197204,health=true,markers={'local VERSION = "4.1.55"',"Vexed Walls Hub 4.1.55","self.health.nativeAimSync=true","self.health.bowHeadAnchor=true","self.health.boundedProjectileLead=true","self.health.projectileShotObserver=true","self.health.potassiumRegisterSafe=true","self.health.namespaceRegisterReduction=true","self.health.projectilePoolSafe=true","self.health.weaponSpecificBallistics=true","self.health.gravityConsensus=true","self.health.menuReleaseSafe=true","self.health.nativeCursorRestore=true","resolveExecutorFunction","cfg.settingsRevision=21"}},

 {version="4.1.50",commit="091861912488031f97bc2306a76449f67a4a8c8f",path="roblox-tools/walls-hub-v4.1.50.lua",bytes=181589,health=true,markers={'local VERSION = "4.1.50"',"Vexed Walls Hub 4.1.50","heldNonRangedUseObject","self.health.shotSynchronized=true","cfg.settingsRevision=19"}},
 {version="4.1.49",commit="4dd1432fd6d507b24abda82e8d97102007be13bb",path="roblox-tools/walls-hub-v4.1.49.lua",bytes=178232,health=true,markers={'local VERSION = "4.1.49"',"Vexed Walls Hub 4.1.49","uiRmbGuardStrict=true","self.health.shotSynchronized=true","cfg.settingsRevision=19"}},
 {version="4.1.45",commit="bd3e3681314b6babf3be071dd73ea397516bf156",path="roblox-tools/walls-hub-v4.1.45.lua",bytes=174914,health=true,markers={'local VERSION = "4.1.45"',"Vexed Walls Hub 4.1.45","calibrationCache","response<=0.02","cfg.settingsRevision=19"}},
 {version="4.1.44",commit="08e3d67733cb2dd47d8425b67e8796eede1258f4",path="roblox-tools/walls-hub-v4.1.44.lua",bytes=173145,health=true,markers={'local VERSION = "4.1.44"',"Vexed Walls Hub 4.1.44","VirtualInputManager","self.health.runtimeSafe=true","cfg.settingsRevision=19"}}
}
-- A small cache-busted manifest means the 120-byte Potassium autoexec can
-- acquire a newly published stable release without a local file replacement.
-- Every candidate is still bound to an immutable commit and exact byte count.
do
 local query="https://raw.githubusercontent.com/GSVexed/vexed-schematics/main/roblox-tools/walls-current.json"
  .."?wallshub="..tostring(os.time()).."-"..tostring(math.floor(os.clock()*1000))
 local ok,body=pcall(function() return game:HttpGet(query) end)
 if ok and type(body)=="string" and #body>50 and #body<4000 then
  local decoded,manifest=pcall(function() return game:GetService("HttpService"):JSONDecode(body) end)
  if decoded and type(manifest)=="table" then
   local v,c,p,b=manifest.version,manifest.commit,manifest.path,manifest.bytes
   local valid=manifest.schema==1 and manifest.gameId==10771328092
    and type(v)=="string" and v:match("^%d+%.%d+%.%d+%-rc%d+$")~=nil
    and type(c)=="string" and #c==40 and not c:find("[^0-9a-f]")
    and type(p)=="string" and p=="roblox-tools/walls-hub-v"..v..".lua"
    and type(b)=="number" and b>=250000 and b<=850000 and b%1==0
    and v=="5.0.47-rc48" -- pinned manifest cannot re-enable retired/collision editions
   if valid then
    if releases[1].version~=v then
     table.insert(releases,1,{version=v,commit=c,path=p,bytes=b,
      markers={'local VERSION = "'..v..'"',"Vexed Walls Hub "..v,
       "function hub:healthCheck()"},health=true})
    end
    print("[Walls Hub] Verified manifest candidate "..v)
   else warn("[Walls Hub] Manifest rejected: invalid release identity") end
  end
 else
  warn("[Walls Hub] Release manifest unavailable; using pinned rollback chain")
 end
end
local function healthy(h)
 if type(h)~="table" or h.active~=true then return false end
 if type(h.healthCheck)=="function" then local ok,v=pcall(h.healthCheck,h); return ok and v==true end
 return true
end
local function rejectCandidate(result,reason)
 if type(result)=="table" and type(result.unload)=="function" then pcall(result.unload,result,reason or "stable candidate rejected") end
 if type(getgenv)=="function" then
  local env=getgenv()
  if env.VEXED_WALLS_HUB==result then env.VEXED_WALLS_HUB=nil end
 end
end
local function run(spec)
 local url="https://raw.githubusercontent.com/GSVexed/vexed-schematics/"..spec.commit.."/"..spec.path
 local body
 for attempt=1,3 do
  local ok,candidate=pcall(function() return game:HttpGet(url) end)
  if ok and type(candidate)=="string" and #candidate==spec.bytes then body=candidate; break end
  if attempt<3 then task.wait(0.25*attempt) end
 end
 if not body then return nil,"fetch/size" end
 for _,m in ipairs(spec.markers) do if not body:find(m,1,true) then return nil,"identity" end end
 -- A compiler error must not abort the fallback chain.
 local compiled,chunk,compileError=pcall(loadstring,body)
 if not compiled or type(chunk)~="function" then
  return nil,"compile: "..tostring(compileError or chunk)
 end
 local ran,result=pcall(chunk)
 if not ran then
  -- An early exception publishes a partial hub before the chunk can return.
  -- RC27 registers provisional cleanup before creating event subscriptions.
  local currentEnv=type(getgenv)=="function" and getgenv() or _G
  local partial=currentEnv.VEXED_WALLS_HUB
  if type(partial)=="table" and tostring(partial.version)==spec.version then
   rejectCandidate(partial,"candidate runtime exception")
  end
  return nil,"runtime: "..tostring(result)
 end
 if type(result)~="table" or result.active~=true then
  if type(result)=="table" then rejectCandidate(result,"runtime rejected") end
  return nil,"runtime: "..tostring(result)
 end
 if tostring(result.version)~=spec.version then rejectCandidate(result,"version rejected"); return nil,"version" end
 if spec.health and not healthy(result) then rejectCandidate(result,"health rejected"); return nil,"health" end
 return result
end
-- Keep the locally visible boot report consistent with the selected
-- stable build. An older pinned RC9 bootstrap could otherwise leave a stale
-- bootVersion while the running hub is actually RC12 or newer.
local env=type(getgenv)=="function" and getgenv() or _G
local boot={stableLoader=true,job=game.JobId,startedAt=os.clock(),
  loading=true,hub=nil,release=nil,version=nil,source=nil,
  attempted={},rejections={},lastError=nil,fallBackCount=0}
env.VEXED_WALLS_BOOT=boot
local lastErr
for index,spec in ipairs(releases) do
 -- Previously published builds remain in this file for audit/rollback history.
 -- Do not automatically execute them: some had now-retired collision changes.
 if spec.version~="5.0.47-rc48" and spec.version~="5.0.45-rc46" and spec.version~="5.0.44-rc45" and spec.version~="5.0.43-rc44" and spec.version~="5.0.42-rc43" and spec.version~="5.0.41-rc42" and spec.version~="5.0.40-rc41" and spec.version~="5.0.39-rc40" and spec.version~="5.0.38-rc39" and spec.version~="5.0.37-rc38" and spec.version~="5.0.36-rc37" and spec.version~="5.0.35-rc36" and spec.version~="5.0.34-rc35" and spec.version~="5.0.30-rc31" then continue end
 local result,err=run(spec)
 boot.attempted[#boot.attempted+1]=spec.version
 if result then
  boot.loading=false
  boot.release=spec.version
  boot.version=spec.version
  boot.hub=result
  boot.source=spec.commit
  boot.loadedAt=os.clock()
  boot.fallBackCount=index-1
  env.VEXED_WALLS_HUB=result
  print("[Walls Hub] Stable loaded "..spec.version)
  if index>1 then
   warn("[Walls Hub] Fallback selected "..spec.version.." after "..tostring(index-1).." rejected release(s)")
  end
  return result
 end
 if index<=8 then
  boot.rejections[#boot.rejections+1]={version=spec.version,reason=tostring(err)}
  warn("[Walls Hub] "..spec.version.." rejected: "..tostring(err))
 end
 lastErr=err
end
boot.loading=false
boot.lastError=tostring(lastErr)
warn("[Walls Hub] Stable recovery chain failed: "..tostring(lastErr))


end

task.defer(function()
 local __ok,__err=pcall(__wallsJoinSafeStart)
 __wallsEnv.VEXED_WALLS_BOOT_PENDING=nil
 if not __ok then
  warn("[Walls Hub] Join-safe bootstrap failed: "..tostring(__err))
 end
end)
return

-- Vexed Walls Hub stable loader (v4.1.77 long-match stability and streaming polish; v4.1.76 fallback).
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 10771328092 then return end
local releases={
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
 local chunk,err=loadstring(body); if not chunk then return nil,"compile: "..tostring(err) end
 local ran,result=pcall(chunk); if not ran or type(result)~="table" or result.active~=true then
  if type(result)=="table" then rejectCandidate(result,"runtime rejected") end
  return nil,"runtime: "..tostring(result)
 end
 if tostring(result.version)~=spec.version then rejectCandidate(result,"version rejected"); return nil,"version" end
 if spec.health and not healthy(result) then rejectCandidate(result,"health rejected"); return nil,"health" end
 return result
end
local lastErr
for _,spec in ipairs(releases) do
 local result,err=run(spec)
 if result then return result end
 lastErr=err
end
warn("[Walls Hub] Stable recovery chain failed: "..tostring(lastErr))


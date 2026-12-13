-- Vexed Walls Hub stable loader (v4.1.57 polish primary + verified recovery chain).
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 10771328092 then return end
local releases={
 {version="4.1.57",commit="d1e30a7cf28e6fb578fd17f1564532e6d2d5339a",path="roblox-tools/walls-hub-v4.1.57.lua",bytes=200720,health=true,markers={'local VERSION = "4.1.57"',"Vexed Walls Hub 4.1.57","self.health.potassiumRegisterSafe=true","self.health.namespaceRegisterReduction=true","self.health.freecamSnapshotSafe=true","self.health.freecamHandoffSafe=true","self.health.discoveryCache=true","self.health.espRootReuse=true","targetDiscoveryCache={expires=0,list=nil}","collectTargets(forceFresh)","updatePlayerVisual(player,ownRoot)","updateWorldVisual(obj,category,ownRoot)","self.health.nativeAimSync=true","self.health.bowHeadAnchor=true","resolveExecutorFunction","cfg.settingsRevision=21"}},

 {version="4.1.56",commit="d1c2296873651688e53bb7325c5557f75489b741",path="roblox-tools/walls-hub-v4.1.56.lua",bytes=200009,health=true,markers={'local VERSION = "4.1.56"',"Vexed Walls Hub 4.1.56","self.health.potassiumRegisterSafe=true","self.health.namespaceRegisterReduction=true","self.health.freecamSnapshotSafe=true","self.health.freecamHandoffSafe=true","freecamRestore.wasFirstPerson","Never overwrite the original entry snapshot","self.health.nativeAimSync=true","self.health.bowHeadAnchor=true","self.health.boundedProjectileLead=true","resolveExecutorFunction","cfg.settingsRevision=21"}},

 {version="4.1.55",commit="dd36dfb2b68d6790f4d0a0c090a986722c4f9b29",path="roblox-tools/walls-hub-v4.1.55.lua",bytes=197204,health=true,markers={'local VERSION = "4.1.55"',"Vexed Walls Hub 4.1.55","self.health.nativeAimSync=true","self.health.bowHeadAnchor=true","self.health.boundedProjectileLead=true","self.health.projectileShotObserver=true","self.health.potassiumRegisterSafe=true","self.health.namespaceRegisterReduction=true","self.health.projectilePoolSafe=true","self.health.weaponSpecificBallistics=true","self.health.gravityConsensus=true","self.health.menuReleaseSafe=true","self.health.nativeCursorRestore=true","resolveExecutorFunction","cfg.settingsRevision=21"}},

 {version="4.1.54",commit="2238687e654789e1e90e5a9d12f371bf396c8f93",path="roblox-tools/walls-hub-v4.1.54.lua",bytes=194421,health=true,markers={'local VERSION = "4.1.54"',"Vexed Walls Hub 4.1.54","self.health.nativeAimSync=true","self.health.bowHeadAnchor=true","self.health.boundedProjectileLead=true","self.health.projectileShotObserver=true","self.health.potassiumRegisterSafe=true","self.health.uniqueProjectileCalibration=true","self.health.boundedWildlifeRefresh=true","resolveExecutorFunction","cfg.settingsRevision=21"}},

 {version="4.1.53",commit="05b289d2fcdf5ad76b7416daf4ed45a3185647d3",path="roblox-tools/walls-hub-v4.1.53.lua",bytes=191812,health=true,markers={'local VERSION = "4.1.53"',"Vexed Walls Hub 4.1.53","self.health.nativeAimSync=true","self.health.bowHeadAnchor=true","self.health.boundedProjectileLead=true","self.health.projectileShotObserver=true","AIM_SHOT_OBSERVER_ACTION","armBallisticLearning","HEAD-ANCHORED INTERCEPT","cfg.settingsRevision=21"}},
 {version="4.1.52",commit="a961e9e0322990937112f3b164fca226cf2f02f5",path="roblox-tools/walls-hub-v4.1.52.lua",bytes=189854,health=true,markers={'local VERSION = "4.1.52"',"Vexed Walls Hub 4.1.52","self.health.nativeAimSync=true","self.health.bowHeadAnchor=true","self.health.boundedProjectileLead=true","HEAD-ANCHORED INTERCEPT","cfg.settingsRevision=21"}},
 {version="4.1.51",commit="4420a8389b3e45e4bac76cf838e79d45aefbea2f",path="roblox-tools/walls-hub-v4.1.51.lua",bytes=186329,health=true,markers={'local VERSION = "4.1.51"',"Vexed Walls Hub 4.1.51","self.health.nativeAimSync=true","self.health.lifecycleSafe=true","resetAimSession","cfg.settingsRevision=20"}},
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
 local ran,result=pcall(chunk); if not ran or type(result)~="table" or result.active~=true then return nil,"runtime: "..tostring(result) end
 if tostring(result.version)~=spec.version then return nil,"version" end
 if spec.health and not healthy(result) then return nil,"health" end
 return result
end
local lastErr
for _,spec in ipairs(releases) do
 local result,err=run(spec)
 if result then return result end
 lastErr=err
end
warn("[Walls Hub] Stable recovery chain failed: "..tostring(lastErr))


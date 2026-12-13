-- Vexed Walls Hub v4.1.57 autoexec (polish pass: lower discovery/ESP overhead).
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 10771328092 then return end

local env=type(getgenv)=="function" and getgenv() or _G
local PRIMARY_VERSION="4.1.57"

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
    if healthy(previous.hub) and v==PRIMARY_VERSION then return end
    if healthy(previous.hub) and type(previous.hub.unload)=="function" then
        pcall(previous.hub.unload,previous.hub,"upgrade")
    elseif previous.loading and type(previous.startedAt)=="number" and os.clock()-previous.startedAt<8 then
        return
    end
end

local state={job=game.JobId,loading=true,startedAt=os.clock(),hub=nil,release=nil,lastError=nil}
env.VEXED_WALLS_BOOT=state

local RELEASES={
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
        version="4.1.54",
        commit="2238687e654789e1e90e5a9d12f371bf396c8f93",
        path="roblox-tools/walls-hub-v4.1.54.lua",
        bytes=194421,
        markers={
            'local VERSION = "4.1.54"',
            "Vexed Walls Hub 4.1.54",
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
            "self.health.uniqueProjectileCalibration=true",
            "self.health.boundedWildlifeRefresh=true",
            'hub._aimShotObserverAction="VexedWallsProjectileShotObserver"',
            "armBallisticLearning",
            "HEAD-ANCHORED INTERCEPT",
            "gravityMeasured",
            "leadAcceleration=Vector3.zero",
            "resetAimSession",
            "DIRECT HEAD",
            "function hub:debugAimSnapshot()",
            "self.health.runtimeSafe=true",
            "cfg.settingsRevision=21",
            "resolveExecutorFunction"
        }
    },

    {
        version="4.1.53",
        commit="05b289d2fcdf5ad76b7416daf4ed45a3185647d3",
        path="roblox-tools/walls-hub-v4.1.53.lua",
        bytes=191812,
        markers={
            'local VERSION = "4.1.53"',
            "Vexed Walls Hub 4.1.53",
            "heldNonRangedUseObject",
            'diag.reason="ITEM USE"',
            'diag.reason="NO RANGED WEAPON"',
            "self.health.rangedOnlyAim=true",
            "uiRmbGuardStrict=true",
            "self.health.shotSynchronized=true",
            "self.health.nativeAimSync=true",
            "self.health.lifecycleSafe=true",
            "self.health.bowHeadAnchor=true",
            "self.health.boundedProjectileLead=true",
            "self.health.projectileShotObserver=true",
            "AIM_SHOT_OBSERVER_ACTION",
            "armBallisticLearning",
            "HEAD-ANCHORED INTERCEPT",
            "gravityMeasured",
            "leadAcceleration=Vector3.zero",
            "resetAimSession",
            "DIRECT HEAD",
            "function hub:debugAimSnapshot()",
            "self.health.runtimeSafe=true",
            "cfg.settingsRevision=21"
        }
    },
    {
        version="4.1.52",
        commit="a961e9e0322990937112f3b164fca226cf2f02f5",
        path="roblox-tools/walls-hub-v4.1.52.lua",
        bytes=189854,
        markers={
            'local VERSION = "4.1.52"',
            "Vexed Walls Hub 4.1.52",
            "heldNonRangedUseObject",
            'diag.reason="ITEM USE"',
            'diag.reason="NO RANGED WEAPON"',
            "self.health.rangedOnlyAim=true",
            "uiRmbGuardStrict=true",
            "self.health.shotSynchronized=true",
            "self.health.nativeAimSync=true",
            "self.health.lifecycleSafe=true",
            "self.health.bowHeadAnchor=true",
            "self.health.boundedProjectileLead=true",
            "HEAD-ANCHORED INTERCEPT",
            "gravityMeasured",
            "leadAcceleration=Vector3.zero",
            "resetAimSession",
            "DIRECT HEAD",
            "function hub:debugAimSnapshot()",
            "self.health.runtimeSafe=true",
            "cfg.settingsRevision=21"
        }
    },
    {
        version="4.1.51",
        commit="4420a8389b3e45e4bac76cf838e79d45aefbea2f",
        path="roblox-tools/walls-hub-v4.1.51.lua",
        bytes=186329,
        markers={
            'local VERSION = "4.1.51"',
            "Vexed Walls Hub 4.1.51",
            "heldNonRangedUseObject",
            'diag.reason="ITEM USE"',
            'diag.reason="NO RANGED WEAPON"',
            "self.health.rangedOnlyAim=true",
            "uiRmbGuardStrict=true",
            "self.health.shotSynchronized=true",
            "self.health.nativeAimSync=true",
            "self.health.lifecycleSafe=true",
            "candidateClassifyDue",
            "rangedEvidenceCache",
            "uiPointerCache",
            "resetAimSession",
            "FLINTLOCK PISTOL",
            "DIRECT HEAD",
            "function hub:debugAimSnapshot()",
            "self.health.runtimeSafe=true",
            "cfg.settingsRevision=20"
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
    local ok,body=pcall(function() return game:HttpGet(url) end)
    if not ok or type(body)~="string" then return nil,"fetch" end
    if #body~=release.bytes then return nil,"bytes:"..tostring(#body) end
    for _,marker in ipairs(release.markers) do
        if not body:find(marker,1,true) then return nil,"marker:"..marker end
    end
    return body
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
                state.loadedAt=os.clock()
                env.VEXED_WALLS_HUB=result
                print("[Walls Hub] Loaded "..release.version)
                return result
            end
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





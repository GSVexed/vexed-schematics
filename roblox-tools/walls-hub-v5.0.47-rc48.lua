-- Vexed Walls Hub 5.0.47-rc48 - live sector compass with verified neighbour biome profiles and Ashlands hints.
-- Scope: Walls by Hook Inc (universe 10771328092).
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 10771328092 then return end

local VERSION = "5.0.47-rc48"
local BUILD = "2026-12-15"
local ENV = type(getgenv) == "function" and getgenv() or _G
if type(ENV.VEXED_WALLS_HUB) == "table" and type(ENV.VEXED_WALLS_HUB.unload) == "function" then
    pcall(ENV.VEXED_WALLS_HUB.unload, ENV.VEXED_WALLS_HUB, "reload")
end

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
-- Resolve TeleportService on demand to avoid an extra file-scope local.

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

local U = {} -- register-pressure reduction namespace

local CONST = {
    relationAttrs={"FactionId","FactionID","Faction","SquadId","SquadID","PartyId","PartyID","ClanId","ClanID","Clan","TribeId","TribeID","Tribe"},
    knownZombieTokens={
        "zombie","undead","cavezombie","zombiearcher","zombiebloom","zombiebrute","zombiechief","zombiecustodian",
        "zombieforeman","zombieharbourmaster","zombielode","zombielunger","zombiematron","zombiemire",
        "zombiepatient","zombierunner","zombiespear","zombiespecimen","zombiespitter","zombiesunken",
        "zombiethawed","zombiethunderhead","zombiewalker"
    },
    bossTokens={"lamplighter","frozendeer","frozen deer","colossus","collosus","boss"},
    eliteTokens={"brute","chief","matron","harbourmaster","foreman","thunderhead","specimen","spitter","archer"},
    wildlifeNameTokens={
        "horse","deer","bull","cow","boar","pig","wolf","bear","elk","moose","goat","sheep",
        "rabbit","hare","chicken","fox","bison","buffalo","stag","doe","buck","ram"
    },
    directIdAttrs={"Id","ID","EntityId","EntityID","AnimalId","AnimalID","NetworkId","NetworkID"},
    deathStateTokens={dead=true,died=true,death=true,killed=true,defeated=true,eliminated=true,destroyed=true},
    idAttrs={"Id","ID","EntityId","EntityID","AnimalId","AnimalID","NetworkId","NetworkID"},
    speciesAttrs={"Species","species","AnimalSpecies","EntitySpecies","MobSpecies","NPCSpecies","AnimalType","MobType","NPCType"},
    displayAttrNames={"DisplayName","displayName","SpeciesName","speciesName","AnimalName","animalName","CommonName","commonName","Title","title","Label","label","TargetName","targetName"},
    headStrongNames={"Head","Skull","Face","Muzzle","Snout","Cranium"},
    headNameTokens={"head","skull","face","muzzle","snout","cranium","brow"},
    headRejectTokens={"horn","antler","ear","eye","tooth","teeth","hair","mane","hat","accessory","tail","hoof","foot","leg"},
    bowWeaponTokens={"bow","crossbow","longbow","blowgun"},
    bowViewmodelTokens={"arrow","bowstring","bow string","nock","nocked","drawstring","draw string"},
    throwableSpearTokens={"spear","javelin"},
    gunWeaponTokens={"rifle","sniper","pistol","gun","shotgun","revolver","carbine","musket","smg","flintlock","flint lock"},
    specificFirearmTokens={"flintlock","flint lock","pistol","rifle","sniper","shotgun","revolver","carbine","musket","smg"},
    -- Spear/javelin support is handled as a distinct thrown projectile below.
    -- Pure melee weapons remain excluded from the RMB assist.
    obviousMeleeTokens={"throwingknife","throwing knife","sword","axe","hatchet","hammer","mace","pickaxe","club"},
    launchPointNames={"Muzzle","MuzzleAttachment","MuzzlePoint","FirePoint","FireAttachment","ShootPoint","ShotOrigin","ProjectileOrigin","ArrowOrigin","BarrelEnd","BarrelTip","Tip"},
    launchPointTokens={"muzzle","firepoint","fireattachment","shootpoint","shotorigin","projectileorigin","arroworigin","barrelend","barreltip"},
    speedAttrs={"ProjectileSpeed","ProjectileVelocity","BulletSpeed","ArrowSpeed","MuzzleVelocity","Velocity","Speed"},
    gravityAttrs={"ProjectileGravity","Gravity","DropGravity","BulletGravity","ArrowGravity"},
    openedStateAttrs={"Opened","IsOpened","Open","IsOpen","Looted","IsLooted","Claimed","IsClaimed","Empty","IsEmpty","Depleted","IsDepleted"},
    unopenedStateAttrs={"Closed","IsClosed","Sealed","IsSealed","Full","IsFull","Unopened","IsUnopened"},
}

local hub = {
    active = true,
    version = VERSION,
    build = BUILD,
    connections = {},
    drawings = {},
    highlights = {},
    highlightInfo = setmetatable({}, {__mode="k"}),
    highlightStats = {created=0,evicted=0,denied=0,repairs=0,
        deniedByCategory={},peak=0,atBudget=0},
    emergencyMarkers=setmetatable({}, {__mode="k"}),
    espReconcile={passes=0,scanned=0,missing=0,attempts=0,repaired=0,skipped=0},
    interaction={mode="IDLE",since=0,changes=0,history={},historyCursor=0},
    weaponProfileCorrections=0,
    performance={frames=0,avgFrameMs=16.67,maxFrameMs=0,spikes=0,
        discoveryAvgMs=0,discoveryMaxMs=0,discoveryCalls=0,outerScanBackoffs=0},
    streamingGuard={
        startedAt=0,mode="INITIAL",lastMode="INITIAL",updates=0,changes=0,
        nextAt=0,windowStart=0,recentModelAdds=0,modelAddsTotal=0,
        lastPosition=nil,lastPositionAt=0,lastJumpAt=-1e9,
        fullScanNodes=0,fullScanYields=0,fullScanCompleted=false,
        broadScansDeferred=0,reconcileBackoffs=0,
        terrainProbeAt=0,terrainSurfaceHit=nil,streamingEnabled=nil,
    },
    entityRegistry = {
        records=setmetatable({}, {__mode="k"}),
        stats={created=0,updates=0,deaths=0,revivals=0,streamed=0,conflicts=0},
        events={},eventCursor=0,
    },
    tags = {},
    trackedWorld = setmetatable({}, {__mode = "k"}),
    combatCandidates = setmetatable({}, {__mode = "k"}),
    combatTargets = setmetatable({}, {__mode = "k"}),
    wildlifeSpeciesById = {},
    wildlifeDeadById = {},
    wildlifeLiveById = {},
    wildlifeEventStats = {events=0,boundDeaths=0,unboundDeaths=0,initialFalseIgnored=0,revivals=0},
    pendingWildlifeIds = {},
    factionMates = {},
    factionGuiMates = {},
    lastTarget = nil,
    lastTargetAt = 0,
    shotStats = {seen = 0, adjusted = 0, unsupported = 0, blocked = 0},
    capability = {namecall = false, shootRemote = false, persistence = false},
    saveState = "UNAVAILABLE",
    lastSaveAt = 0,
    health = {gui = false, input = false, camera = false},
    runtime = {
        candidateClassifyDue=setmetatable({}, {__mode="k"}),
        descendantTokenCache=setmetatable({}, {__mode="k"}),
        rangedEvidenceCache=setmetatable({}, {__mode="k"}),
        equippedObjectCache={object=nil,character=nil,camera=nil,expires=0},
        uiPointerCache={nextAt=0,result=false,x=-1,y=-1,icon=false,behavior=nil},
        observedProjectileParts=setmetatable({}, {__mode="k"}),
        observedProjectileRoots=setmetatable({}, {__mode="k"}),
        lastAimReleaseCommitAt=0,
        nextWildlifeBroadScanAt=0,
        targetDiscoveryCache={expires=0,list=nil},
        deadModels=setmetatable({}, {__mode="k"}),
        retiredPlayerCharacters=setmetatable({}, {__mode="k"}),
        deathWatched=setmetatable({}, {__mode="k"}),
        deathWatchConnections=setmetatable({}, {__mode="k"}),
        deathWatchCount=0,
        playerLifecycleWatched=setmetatable({}, {__mode="k"}),
        playerLifecycleConnections=setmetatable({}, {__mode="k"}),
        characterChildConnections=setmetatable({}, {__mode="k"}),
        factionGuiDirty=true,
        factionGuiLastScanAt=0,
        subsystemErrors={total=0,byName={},recent={}},
        altTap={armed=false,cancelled=false,started=0},
    },
}

-- A candidate can throw before its final unload method exists. Install a
-- provisional cleanup before publishing this hub or creating any listeners.
do
    local nativeCamera=Workspace.CurrentCamera
    local native={
        camera=nativeCamera,
        cameraType=nativeCamera and nativeCamera.CameraType,
        cameraSubject=nativeCamera and nativeCamera.CameraSubject,
        fieldOfView=nativeCamera and nativeCamera.FieldOfView,
        mouseIcon=UserInputService.MouseIconEnabled,
        mouseBehavior=UserInputService.MouseBehavior,
        zoomMin=LocalPlayer.CameraMinZoomDistance,
        zoomMax=LocalPlayer.CameraMaxZoomDistance,
    }
    local function disconnectOne(connection)
        if connection then pcall(function() connection:Disconnect() end) end
    end
    function hub:earlyUnload(reason)
        if self._earlyUnloaded then return end
        self._earlyUnloaded=true
        self.active=false
        self.startupFailure=tostring(reason or "bootstrap failure"):sub(1,150)
        if type(self.resetAimSession)=="function" then
            pcall(self.resetAimSession,"BOOT FAILURE",true)
        end
        local actions=game:GetService("ContextActionService")
        for _,name in ipairs({"VexedWallsMenuTilde","VexedWallsAimPrime",
            "VexedWallsProjectileShotObserver","VexedWallsFreecamSink"}) do
            pcall(function() actions:UnbindAction(name) end)
        end
        pcall(function() RunService:UnbindFromRenderStep("VexedWallsCameraAssist") end)
        disconnectOne(self._scaleCameraConnection)
        for _,connection in ipairs(self.connections) do disconnectOne(connection) end
        table.clear(self.connections)
        for _,collection in ipairs({
            self.runtime.deathWatchConnections,self.runtime.playerLifecycleConnections,
            self.runtime.characterChildConnections,
            self.runtime.factionAttrConnections or {},
            self.runtime.factionGuiTextWatchers or {}
        }) do
            for _,value in pairs(collection) do
                if type(value)=="table" and type(value.Disconnect)~="function" then
                    for _,connection in ipairs(value) do disconnectOne(connection) end
                else disconnectOne(value) end
            end
        end
        for _,map in ipairs({self.highlights,self.tags,self.emergencyMarkers}) do
            for _,obj in pairs(map) do
                if typeof(obj)=="Instance" then pcall(function() obj:Destroy() end) end
            end
        end
        for _,obj in ipairs({self.gui,self.aimGui,self.visualContainer}) do
            if typeof(obj)=="Instance" then pcall(function() obj:Destroy() end) end
        end
        pcall(function()
            LocalPlayer.CameraMinZoomDistance=native.zoomMin
            LocalPlayer.CameraMaxZoomDistance=native.zoomMax
            if native.camera and native.camera.Parent then
                if native.cameraType then native.camera.CameraType=native.cameraType end
                if native.cameraSubject then native.camera.CameraSubject=native.cameraSubject end
                if native.fieldOfView then native.camera.FieldOfView=native.fieldOfView end
            end
            UserInputService.MouseIconEnabled=native.mouseIcon
            UserInputService.MouseBehavior=native.mouseBehavior
        end)
        if type(U.actorAttributeConnections)=="table" then
            for model,connection in pairs(U.actorAttributeConnections) do
                disconnectOne(connection)
                U.actorAttributeConnections[model]=nil
            end
        end
        if type(U.actorValueConnections)=="table" then
            for node,connection in pairs(U.actorValueConnections) do
                disconnectOne(connection)
                U.actorValueConnections[node]=nil
            end
        end
        if ENV.VEXED_WALLS_HUB==self then ENV.VEXED_WALLS_HUB=nil end
    end
    hub.unload=hub.earlyUnload
end

ENV.VEXED_WALLS_HUB = hub

local defaults = {
    settingsRevision = 28,
    savedAtMs = 0,
    menuVisible = false,
    page = "Visuals",
    input = {menuKeyCode="Backquote"},
    visuals = {
        worldESP = true,
        players = true,
        playerTags = true,
        -- Player ESP is independent of shorter world/mob scanning distance.
        playerRange = 0, -- zero means no distance cap for replicated player characters
        sleepingBags = true,
        hostiles = true,
        hostileTags = true,
        airdrops = true,
        worldTags = true,
        ores = false, -- independent of World ESP; E toggles this
        oreDeposits = true,
        oreNodes = false, -- initial preference: mineable nodes hidden unless explicitly enabled
        oreLabels = true,
        sectorCompass = false, -- floating HUD retired; biome data remains available in Utility
        oreRange = 0, -- zero is unlimited for already-replicated ore models
        maxDistance = 0, -- zero is unlimited for all world ESP categories
        preset = "Clean",
    },
    combat = {
        -- Visible RMB camera assistance only; no shot/network interception.
        silentAim = false,
        aimAssist = true,
        aimWhileFiring = false,
        targetMode = "Smart", -- Smart / Players / PvE
        headPriority = true,
        radius = 900,
        maxDistance = 1800,
        prediction = true,
        stickiness = true,
        prefireCover = true, -- aim at covered enemy players for prefiring
    },
    camera = {
        zoom = true,
        zoomDistance = 1000,
        fov = false,
        fovValue = 90,
        freeView = false,
        freecamSpeed = 90,
    },
}

local function deepCopy(value)
    if type(value) ~= "table" then return value end
    local out = {}
    for k,v in pairs(value) do out[k] = deepCopy(v) end
    return out
end
local cfg = deepCopy(defaults)
hub.cfg = cfg

-- Typed schema merge: invalid nested saved values cannot replace tables.
local function merge(dst,src)
    if type(src)~="table" then return end
    for key,value in pairs(src) do
        local original=dst[key]
        if type(original)=="table" then
            if type(value)=="table" then merge(original,value) end
        elseif original~=nil and type(original)==type(value) then
            dst[key]=value
        end
    end
end

local settingsFolder = "Vexed"
-- Stable across hub versions: future Walls builds should keep using this file.
local settingsPath = settingsFolder.."/Walls.json"
U.settingsBackupPath=settingsFolder.."/Walls-lastgood.json"
hub.settingsBackupState="NONE"
local legacySettingsPaths = {
    settingsFolder.."/Walls-v4.1.1.json",
    settingsFolder.."/Walls-v4.1.0.json",
}
local migratedLegacySettings = false
local loadedSettingsRevision = 0
local lastSettingsJson = nil
U.settingsDiskPending = false
U.settingsSource = "DEFAULTS"
U.teleportSettingsKey = "VexedWallsSettingsV1"
function U.decodeSettingsSnapshot(value)
    if type(value)=="table" then
        return type(value.visuals)=="table" and value or nil
    end
    if type(value)~="string" or #value<2 or #value>100000 then return nil end
    local ok,decoded=pcall(function() return HttpService:JSONDecode(value) end)
    return ok and type(decoded)=="table" and type(decoded.visuals)=="table"
        and decoded or nil
end
function U.readSettingsSnapshot(path)
    if type(readfile)~="function" then return nil end
    local ok,raw=pcall(readfile,path)
    return ok and U.decodeSettingsSnapshot(raw) or nil
end
function U.publishSettingsSnapshot(raw)
    ENV.VEXED_WALLS_PREFERENCES=raw
    local ok=pcall(function() game:GetService("TeleportService"):SetTeleportSetting(U.teleportSettingsKey,raw) end)
    hub.capability.teleportPersistence=ok
    return ok
end
hub.capability.persistence=type(writefile)=="function" and type(readfile)=="function"
if type(makefolder)=="function" then
    pcall(function()
        if type(isfolder)~="function" or not isfolder(settingsFolder) then makefolder(settingsFolder) end
    end)
end
do
    local restored,restoreError=pcall(function()
        local loaded=false
        local candidate=nil
        -- Compare persisted snapshots before selecting; a stale teleport
        -- preference must not replace a newer verified file on rejoin.
        local snapshots={}
        local function consider(source,value)
            local decoded=U.decodeSettingsSnapshot(value)
            if decoded then
                snapshots[#snapshots+1]={source=source,value=decoded,
                    stamp=tonumber(decoded.savedAtMs) or 0}
            end
        end
        consider("FILE",U.readSettingsSnapshot(settingsPath))
        consider("BACKUP",U.readSettingsSnapshot(U.settingsBackupPath))
        local okTeleport,teleportContents=pcall(function()
            return game:GetService("TeleportService"):GetTeleportSetting(U.teleportSettingsKey)
        end)
        if okTeleport then consider("TELEPORT",teleportContents) end
        consider("SESSION",ENV.VEXED_WALLS_PREFERENCES)
        if #snapshots==0 then
            for _,legacyPath in ipairs(legacySettingsPaths) do
                local legacy=U.readSettingsSnapshot(legacyPath)
                if legacy then consider("LEGACY",legacy) break end
            end
        end
        local preference={FILE=5,BACKUP=4,TELEPORT=3,SESSION=2,LEGACY=1}
        table.sort(snapshots,function(a,b)
            if a.stamp~=b.stamp then return a.stamp>b.stamp end
            return preference[a.source]>preference[b.source]
        end)
        if snapshots[1] then
            candidate=snapshots[1].value
            U.settingsSource=snapshots[1].source
            migratedLegacySettings=U.settingsSource=="LEGACY"
        end
        if candidate then
            loadedSettingsRevision=tonumber(candidate.settingsRevision) or 0
            merge(cfg,candidate)
            loaded=true
        end

        -- v4.1.8 one-time combat migration: retire silent aim/network hooking and
        -- make the visible weapon-aware aim helper the automatic baseline.
        if loadedSettingsRevision < 2 then
            cfg.combat.silentAim = false
            cfg.combat.aimAssist = true
            cfg.combat.aimWhileFiring = true
            cfg.combat.prediction = true
            cfg.combat.stickiness = true
            cfg.combat.radius = math.max(tonumber(cfg.combat.radius) or 0, 520)
            cfg.combat.aimStrength = 16
            cfg.combat.predictionScale = 1.0
            cfg.settingsRevision = 2
        end
        -- Historical v4.1.8 marker-era migration. v4.1.22 upgrades its output to
        -- the visible RMB camera helper below.
        if loadedSettingsRevision < 3 then
            cfg.combat.silentAim = false
            cfg.combat.aimAssist = true
            cfg.combat.aimWhileFiring = true
            cfg.combat.prediction = true
            cfg.combat.stickiness = true
            cfg.combat.radius = math.max(tonumber(cfg.combat.radius) or 0, 650)
            cfg.combat.aimStrength = math.max(tonumber(cfg.combat.aimStrength) or 0, 22)
            cfg.combat.predictionScale = tonumber(cfg.combat.predictionScale) or 1.0
            cfg.visuals.worldESP = cfg.visuals.worldESP ~= false
            cfg.settingsRevision = 3
        end
        if loadedSettingsRevision < 4 then
            cfg.visuals.worldESP = cfg.visuals.worldESP ~= false
            cfg.settingsRevision = 4
        end
        -- v4.1.10: the requested baseline is RMB-only visible aiming against all valid
        -- hostile targets. This also repairs older saved Players-only target modes.
        if loadedSettingsRevision < 5 then
            cfg.combat.aimAssist = true
            cfg.combat.aimWhileFiring = false
            cfg.combat.targetMode = "Smart"
            cfg.combat.radius = math.max(tonumber(cfg.combat.radius) or 0, 650)
            cfg.combat.aimStrength = math.max(tonumber(cfg.combat.aimStrength) or 0, 22)
            cfg.settingsRevision = 5
        end
        if loadedSettingsRevision < 6 then
            cfg.settingsRevision = 6
        end
        if loadedSettingsRevision < 7 then
            cfg.settingsRevision = 7
        end
        if loadedSettingsRevision < 8 then
            cfg.settingsRevision = 8
        end
        -- v4.1.15: make RMB aiming unmistakable and repair old weak/soft-head settings.
        if loadedSettingsRevision < 9 then
            cfg.combat.aimAssist = true
            cfg.combat.aimWhileFiring = false
            cfg.combat.targetMode = "Smart"
            cfg.combat.headPriority = true
            cfg.combat.prediction = true
            cfg.combat.stickiness = true
            cfg.combat.radius = math.max(tonumber(cfg.combat.radius) or 0, 900)
            cfg.combat.aimStrength = math.max(tonumber(cfg.combat.aimStrength) or 0, 30)
            cfg.settingsRevision = 9
        end
        if loadedSettingsRevision < 10 then
            cfg.combat.aimAssist = cfg.combat.aimAssist ~= false
            cfg.combat.aimWhileFiring = false
            cfg.combat.headPriority = cfg.combat.headPriority ~= false
            cfg.combat.stickiness = cfg.combat.stickiness ~= false
            cfg.combat.radius = math.clamp(tonumber(cfg.combat.radius) or 900,120,1400)
            cfg.combat.aimStrength = math.clamp(tonumber(cfg.combat.aimStrength) or 30,6,40)
            cfg.camera.freeView = false
            cfg.settingsRevision = 10
        end
        -- v4.1.17 preserves user tuning while normalising transient state.
        if loadedSettingsRevision < 11 then
            cfg.combat.aimWhileFiring = false
            cfg.combat.radius = math.clamp(tonumber(cfg.combat.radius) or 900,120,1400)
            cfg.combat.aimStrength = math.clamp(tonumber(cfg.combat.aimStrength) or 30,6,40)
            cfg.combat.predictionScale = math.clamp(tonumber(cfg.combat.predictionScale) or 1,0.5,1.6)
            cfg.camera.freeView = false
            cfg.settingsRevision = 11
        end
        -- v4.1.18: precision RMB aim baseline. Preserve higher user values.
        if loadedSettingsRevision < 12 then
            cfg.combat.aimAssist = true
            cfg.combat.aimWhileFiring = false
            cfg.combat.targetMode = "Smart"
            cfg.combat.headPriority = true
            cfg.combat.prediction = true
            cfg.combat.stickiness = true
            cfg.combat.radius = math.max(math.clamp(tonumber(cfg.combat.radius) or 900,120,1400),1000)
            cfg.combat.aimStrength = math.max(math.clamp(tonumber(cfg.combat.aimStrength) or 30,6,40),36)
            cfg.combat.predictionScale = math.clamp(tonumber(cfg.combat.predictionScale) or 1,0.5,1.6)
            cfg.settingsRevision = 12
        end
        if loadedSettingsRevision < 13 then
            -- v4.1.19 only normalises transient state; user tuning is preserved.
            cfg.camera.freeView = false
            cfg.settingsRevision = 13
        end
        if loadedSettingsRevision < 14 then
            cfg.camera.freeView = false
            cfg.settingsRevision = 14
        end
        -- v4.1.22: repair the old marker-only configuration and make the visible
        -- RMB camera helper a strong, head-prioritised baseline.
        if loadedSettingsRevision < 15 then
            cfg.combat.silentAim = false
            cfg.combat.aimAssist = true
            cfg.combat.aimWhileFiring = false
            cfg.combat.headPriority = true
            cfg.combat.stickiness = true
            cfg.combat.radius = math.max(math.clamp(tonumber(cfg.combat.radius) or 900,120,1400),900)
            cfg.combat.aimStrength = 40
            cfg.camera.freeView = false
            cfg.settingsRevision = 15
        end
        if loadedSettingsRevision < 16 then
            -- v4.1.30: aim response and prediction scaling are automatic. Remove
            -- historical hidden tuning so stale values cannot weaken future builds.
            cfg.combat.aimStrength = nil
            cfg.combat.predictionScale = nil
            cfg.camera.freeView = false
            cfg.settingsRevision = 16
        end
        if loadedSettingsRevision < 17 then
            -- v4.1.31 visual declutter/aim hysteresis are automatic runtime polish;
            -- no user feature is removed and no additional tuning is required.
            cfg.settingsRevision = 17
        end
        if loadedSettingsRevision < 18 then
            -- v4.1.32 adds a server-authoritative VIP wolf fallback; no entitlement
            -- or cooldown state is stored locally.
            cfg.settingsRevision = 18
        end
        if loadedSettingsRevision < 19 then
            -- v4.1.37 restores the intended all-target automatic baseline. Older
            -- saved Players/PvE-only modes can otherwise make valid targets appear
            -- completely unsupported even though the aim code is healthy.
            cfg.combat.aimAssist = true
            cfg.combat.aimWhileFiring = false
            cfg.combat.targetMode = "Smart"
            cfg.combat.headPriority = true
            cfg.combat.prediction = true
            cfg.combat.stickiness = true
            cfg.combat.radius = math.max(tonumber(cfg.combat.radius) or 900,1000)
            cfg.settingsRevision = 19
        end
        if loadedSettingsRevision < 20 then
            -- v4.1.51 keeps the proven native-input aim behaviour and only hardens
            -- lifecycle/performance state. No user-selected feature is overwritten.
            cfg.settingsRevision = 20
        end
        if loadedSettingsRevision < 21 then
            -- v4.1.52 bounds provisional bow ballistics around the resolved head.
            -- This is a runtime solver correction and does not change preferences.
            cfg.settingsRevision = 21
        end
        if loadedSettingsRevision < 22 then
            -- The former 15k player cap was inadvertently treated as full-sector
            -- coverage. Widen it once when upgrading, preserving higher choices.
            cfg.visuals.playerRange=math.max(tonumber(cfg.visuals.playerRange) or 0,60000)
            cfg.settingsRevision=22
        end
        if loadedSettingsRevision < 23 then
            -- Remove the artificial section-range gate. Player ESP must follow
            -- any visible replicated character regardless of stud distance.
            cfg.visuals.playerRange=0
            cfg.settingsRevision=23
        end
        if loadedSettingsRevision < 24 then
            -- All ESPs now use the same full-replicated-section policy, even
            -- when old presets saved 2,500 or 20,000 stud distance caps.
            cfg.visuals.maxDistance=0
            cfg.visuals.oreRange=0
            cfg.settingsRevision=24
        end
        if loadedSettingsRevision < 25 then
            -- Only update schema metadata. Preserve explicit false switches.
            cfg.settingsRevision=25
        end
        if loadedSettingsRevision < 26 then
            -- Initial user preference for this hub: mineable ore nodes are OFF.
            -- One-time migration only: a deliberate ON change made afterward
            -- is retained in revision 26 and must never be reset on rejoin.
            cfg.visuals.oreNodes=false
            cfg.settingsRevision=26
        end
        if loadedSettingsRevision < 27 then
            -- Retire RC28 floating compass even for previously persisted ON.
            cfg.visuals.sectorCompass=false
            cfg.combat.prefireCover=true
            cfg.settingsRevision=27
        end
        if loadedSettingsRevision < 28 then
            -- Retire the previous collision modifier, not just its menu entry.
            -- Typed merge now discards the legacy key automatically.
            cfg.settingsRevision=28
        end
        if migratedLegacySettings or not loaded then
            cfg.camera.zoom = true
            cfg.camera.freeView = false
        end

        -- Repair malformed/hand-edited/stale settings before any UI or runtime code sees them.
        local function boolOr(value,fallback) return type(value)=="boolean" and value or fallback end
        local function numOr(value,fallback,lo,hi)
            value=tonumber(value)
            if not value or value~=value then value=fallback end
            return math.clamp(value,lo,hi)
        end
        cfg.page=table.find({"Visuals","Combat","Camera","Utility"},cfg.page) and cfg.page or defaults.page
        -- Persist a physical key chosen on this keyboard without requiring
        -- its UK glyph to match Roblox's US-centric enum translation.
        if type(cfg.input)~="table" then cfg.input={menuKeyCode="Backquote"} end
        if type(cfg.input.menuKeyCode)~="string" or #cfg.input.menuKeyCode>40
            or #cfg.input.menuKeyCode<1 then
            cfg.input.menuKeyCode="Backquote"
        end
        cfg.visuals.preset=table.find({"Clean","Explore","Raid"},cfg.visuals.preset) and cfg.visuals.preset or defaults.visuals.preset
        cfg.visuals.worldESP=boolOr(cfg.visuals.worldESP,defaults.visuals.worldESP)
        cfg.visuals.players=boolOr(cfg.visuals.players,defaults.visuals.players)
        cfg.visuals.playerTags=boolOr(cfg.visuals.playerTags,defaults.visuals.playerTags)
        cfg.visuals.playerRange=0 -- intentionally always unbounded for living replicated players
        cfg.visuals.sleepingBags=boolOr(cfg.visuals.sleepingBags,defaults.visuals.sleepingBags)
        cfg.visuals.hostiles=boolOr(cfg.visuals.hostiles,defaults.visuals.hostiles)
        cfg.visuals.hostileTags=boolOr(cfg.visuals.hostileTags,defaults.visuals.hostileTags)
        cfg.visuals.airdrops=boolOr(cfg.visuals.airdrops,defaults.visuals.airdrops)
        cfg.visuals.worldTags=boolOr(cfg.visuals.worldTags,defaults.visuals.worldTags)
        cfg.visuals.ores=boolOr(cfg.visuals.ores,defaults.visuals.ores)
        cfg.visuals.oreDeposits=boolOr(cfg.visuals.oreDeposits,defaults.visuals.oreDeposits)
        cfg.visuals.oreNodes=boolOr(cfg.visuals.oreNodes,defaults.visuals.oreNodes)
        cfg.visuals.oreLabels=boolOr(cfg.visuals.oreLabels,defaults.visuals.oreLabels)
        cfg.visuals.sectorCompass=false -- the standalone HUD is permanently retired
        cfg.visuals.oreRange=0 -- unlimited detection and labels; no ore-specific stud cutoff
        cfg.visuals.maxDistance=0 -- unlimited world/mob distance; no stud cutoff
        cfg.combat.silentAim=false
        cfg.combat.aimAssist=boolOr(cfg.combat.aimAssist,defaults.combat.aimAssist)
        cfg.combat.aimWhileFiring=false
        cfg.combat.targetMode=table.find({"Smart","Players","PvE"},cfg.combat.targetMode) and cfg.combat.targetMode or defaults.combat.targetMode
        cfg.combat.headPriority=boolOr(cfg.combat.headPriority,defaults.combat.headPriority)
        cfg.combat.prediction=boolOr(cfg.combat.prediction,defaults.combat.prediction)
        cfg.combat.stickiness=boolOr(cfg.combat.stickiness,defaults.combat.stickiness)
        cfg.combat.prefireCover=boolOr(cfg.combat.prefireCover,defaults.combat.prefireCover)
        cfg.combat.radius=numOr(cfg.combat.radius,1000,120,1400)
        cfg.combat.maxDistance=numOr(cfg.combat.maxDistance,defaults.combat.maxDistance,200,5000)
        cfg.combat.aimStrength=nil
        cfg.combat.predictionScale=nil
        cfg.camera.zoom=boolOr(cfg.camera.zoom,defaults.camera.zoom)
        cfg.camera.zoomDistance=numOr(cfg.camera.zoomDistance,defaults.camera.zoomDistance,50,5000)
        cfg.camera.fov=boolOr(cfg.camera.fov,defaults.camera.fov)
        cfg.camera.fovValue=numOr(cfg.camera.fovValue,defaults.camera.fovValue,50,120)
        cfg.camera.freeView=false
        cfg.camera.freecamSpeed=numOr(cfg.camera.freecamSpeed,defaults.camera.freecamSpeed,20,300)
        cfg.settingsRevision=28
        cfg.savedAtMs=math.max(0,tonumber(cfg.savedAtMs) or 0)
        if hub.settingsRepairNeeded then hub.settingsRepairNeeded=false end

        -- Menu/freecam visibility are session state, not preferences.
        cfg.menuVisible = false
        local persisted = deepCopy(cfg)
        persisted.menuVisible = false
        if persisted.camera then persisted.camera.freeView = false end
        if persisted.combat then
            persisted.combat.aimStrength=nil
            persisted.combat.predictionScale=nil
        end
        lastSettingsJson=HttpService:JSONEncode(persisted)
        U.publishSettingsSnapshot(lastSettingsJson)
        -- Avoid clobbering an existing but temporarily unreadable file with
        -- default ON values at startup. Do not write until a valid restore or
        -- a user-initiated setting change.
        if loaded and hub.capability.persistence then
            local okWrite,errWrite=pcall(writefile,settingsPath,lastSettingsJson)
            if okWrite then
                local okRead,actual=pcall(readfile,settingsPath)
                if not okRead or actual~=lastSettingsJson then
                    okWrite=false errWrite="saved settings readback mismatch"
                end
            end
            U.settingsDiskPending=not okWrite
            if okWrite then
                local backupOk=pcall(writefile,U.settingsBackupPath,lastSettingsJson)
                if backupOk then
                    local readOk,backup=pcall(readfile,U.settingsBackupPath)
                    backupOk=readOk and backup==lastSettingsJson
                end
                hub.settingsBackupState=backupOk and "READY" or "ERROR"
            else
                hub.lastSaveError=tostring(errWrite)
            end
        end
    end)
    if not restored then
        hub.settingsLoadFailure=tostring(restoreError):sub(1,160)
        U.settingsSource="RECOVERED_DEFAULTS"
        U.settingsDiskPending=true
    end
end
hub.settingsLoadSource=U.settingsSource
hub.saveState=U.settingsDiskPending and "ERROR"
    or (hub.capability.persistence and "READY"
        or (hub.capability.teleportPersistence and "SESSION" or "UNAVAILABLE"))
local function saveSettings(force)
    local changed=false
    local wrote=false
    local ok,err=pcall(function()
        local persisted=deepCopy(cfg)
        persisted.menuVisible=false
        if persisted.camera then persisted.camera.freeView=false end
        if persisted.combat then
            persisted.combat.aimStrength=nil
            persisted.combat.predictionScale=nil
        end
        local encoded=HttpService:JSONEncode(persisted)
        changed=force==true or encoded~=lastSettingsJson
        if changed then
            -- Timestamp only actual edits, never routine 12-second checks.
            local stamp=DateTime.now().UnixTimestampMillis
            cfg.savedAtMs=math.max((tonumber(cfg.savedAtMs) or 0)+1,stamp)
            persisted.savedAtMs=cfg.savedAtMs
            encoded=HttpService:JSONEncode(persisted)
            U.publishSettingsSnapshot(encoded)
            lastSettingsJson=encoded
        end
        if hub.capability.persistence and (changed or U.settingsDiskPending) then
            local diskOk,diskErr=pcall(writefile,settingsPath,encoded)
            if diskOk then
                local readOk,readBack=pcall(readfile,settingsPath)
                if not readOk or readBack~=encoded then
                    diskOk=false diskErr="saved settings readback mismatch"
                end
            end
            if diskOk then
                wrote=true
                U.settingsDiskPending=false
                hub.lastSaveError=nil
                -- Independent readback-verified recovery snapshot; a corrupt
                -- future settings edit cannot silently destroy preferences.
                local backupOk=pcall(writefile,U.settingsBackupPath,encoded)
                if backupOk then
                    local readOk,backup=pcall(readfile,U.settingsBackupPath)
                    backupOk=readOk and backup==encoded
                end
                hub.settingsBackupState=backupOk and "READY" or "ERROR"
            else
                U.settingsDiskPending=true
                hub.lastSaveError=tostring(diskErr)
            end
        end
    end)
    if not ok then
        hub.saveState="ERROR"
        hub.lastSaveError=tostring(err)
        return false
    end
    if wrote then
        hub.saveState="SAVED"
        hub.lastSaveAt=os.clock()
    elseif U.settingsDiskPending then
        hub.saveState="ERROR"
    elseif hub.capability.persistence then
        -- A verified local file is persistent, not merely a sector/session save.
        hub.saveState="READY"
    elseif hub.capability.teleportPersistence then
        hub.saveState="SESSION"
    else
        hub.saveState="UNAVAILABLE"
    end
    return wrote or hub.capability.teleportPersistence==true
end

-- Also catches settings changed programmatically, not only UI button presses.
task.spawn(function()
    while hub.active do
        task.wait(12)
        if hub.active then saveSettings(false) end
    end
end)

local function connect(signal, fn)
    local c = signal:Connect(fn)
    hub.connections[#hub.connections+1] = c
    return c
end
local function destroyObject(obj)
    if typeof(obj) == "Instance" then pcall(function() obj:Destroy() end) end
end
local function now() return os.clock() end

-- Shared circuit breaker for cross-feature calls. The old loops could stop
-- forever when one streamed model throws; errors are now counted and isolated.
-- This helper never retries immediately or swallows a successful return.
function U.safeSubsystemCall(name,callback,...)
    local ok,a,b,c=pcall(callback,...)
    if ok then return true,a,b,c end
    local ledger=hub.runtime.subsystemErrors
    if not ledger then
        ledger={total=0,byName={},recent={}}
        hub.runtime.subsystemErrors=ledger
    end
    ledger.total+=1
    local key=tostring(name or "unknown"):sub(1,40)
    ledger.byName[key]=(ledger.byName[key] or 0)+1
    ledger.recent[#ledger.recent+1]={
        at=math.floor(now()*100)/100,
        subsystem=key,error=tostring(a):sub(1,160)
    }
    if #ledger.recent>16 then table.remove(ledger.recent,1) end
    return false,nil,nil,nil
end
function U.worldVisualBatchBudget(frameMs)
    return (tonumber(frameMs) or 16.67)>=36 and 34 or 82
end
function U.combatRefreshBatchBudget(frameMs)
    return (tonumber(frameMs) or 16.67)>=36 and 26 or 70
end
-- Measure only the hub's own scheduled batches, not native game rendering.
hub.performance.subsystems={
    aim={calls=0,avgMs=0,maxMs=0,slow=0},
    worldVisual={calls=0,avgMs=0,maxMs=0,slow=0},
    threatRescue={calls=0,avgMs=0,maxMs=0,slow=0},
    closeThreatLane={calls=0,avgMs=0,maxMs=0,slow=0},
    urgentCombat={calls=0,avgMs=0,maxMs=0,slow=0},
    oreVisual={calls=0,avgMs=0,maxMs=0,slow=0},
}
function U.profileWork(name,startedAt)
    local entry=hub.performance.subsystems[name]
    if not entry or type(startedAt)~="number" then return end
    local ms=math.clamp((now()-startedAt)*1000,0,1500)
    entry.calls+=1
    entry.lastMs=ms
    entry.avgMs=entry.calls==1 and ms or entry.avgMs*0.92+ms*0.08
    entry.maxMs=math.max(entry.maxMs,ms)
    if ms>=8 then entry.slow+=1 end
end
-- Terrain/instance streaming is controlled by the Walls server and Roblox.
-- This passive guard only throttles OUR broad scans during initial load,
-- high frame-time pressure or large streaming/movement bursts.
hub.streamingGuard.startedAt=now()
hub.streamingGuard.windowStart=now()
pcall(function() hub.streamingGuard.streamingEnabled=Workspace.StreamingEnabled end)
function U.worldLoadMode(joinAge,frameMs,modelAdds,jumpAge)
    if joinAge<7.5 then return "INITIAL_LOAD" end
    if jumpAge<2.25 then return "AREA_TRANSITION" end
    if frameMs>=36 then return "FRAME_PRESSURE" end
    if modelAdds>=110 then return "STREAMING_BURST" end
    return "NORMAL"
end
function U.updateWorldLoadGuard()
    local guard=hub.streamingGuard
    local t=now()
    if t<guard.nextAt then return guard.mode end
    guard.nextAt=t+0.35
    if t-guard.windowStart>=2.0 then
        guard.recentModelAdds=0
        guard.windowStart=t
    end
    local root=LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    if root and root:IsA("BasePart") then
        local position=root.Position
        if guard.lastPosition and (position-guard.lastPosition).Magnitude>165
            and t-(guard.lastPositionAt or 0)<1.5 then
            guard.lastJumpAt=t
        end
        guard.lastPosition=position
        guard.lastPositionAt=t
        -- A ray hit is only evidence that nearby terrain is present, never a
        -- guarantee of complete terrain streaming. Sample at most every 3 sec.
        if t-guard.terrainProbeAt>=3 and Workspace.Terrain then
            guard.terrainProbeAt=t
            local params=RaycastParams.new()
            params.FilterType=Enum.RaycastFilterType.Include
            params.FilterDescendantsInstances={Workspace.Terrain}
            local ok,hit=pcall(function()
                return Workspace:Raycast(position+Vector3.new(0,90,0),
                    Vector3.new(0,-350,0),params)
            end)
            if ok then guard.terrainSurfaceHit=hit~=nil end
        end
    end
    local mode=U.worldLoadMode(t-guard.startedAt,
        hub.performance.avgFrameMs,guard.recentModelAdds,t-guard.lastJumpAt)
    if guard.mode~=mode then
        guard.lastMode=guard.mode
        guard.mode=mode
        guard.changes+=1
    end
    guard.updates+=1
    return guard.mode
end
function U.deferBroadWorldScan()
    return U.updateWorldLoadGuard()~="NORMAL"
end
function hub:debugWorldStreaming()
    local guard=self.streamingGuard
    return {version=VERSION,mode=U.updateWorldLoadGuard(),
        streamingEnabled=guard.streamingEnabled,
        elapsed=math.floor((now()-guard.startedAt)*10)/10,
        recentModels=guard.recentModelAdds,
        totalModels=guard.modelAddsTotal,
        avgFrameMs=math.floor(self.performance.avgFrameMs*10)/10,
        lastJumpAgo=math.floor((now()-guard.lastJumpAt)*10)/10,
        initialNodes=guard.fullScanNodes,
        initialScanComplete=guard.fullScanCompleted,
        initialScanYields=guard.fullScanYields,
        broadScansDeferred=guard.broadScansDeferred,
        reconcileBackoffs=guard.reconcileBackoffs,
        sampledTerrainSurfaceHit=guard.terrainSurfaceHit}
end
local function clampNumber(v, lo, hi, fallback)
    v = tonumber(v)
    if not v or v ~= v then return fallback end
    return math.clamp(v, lo, hi)
end

-- ---------- relationship / faction safety ----------
local function relationValue(player)
    if not player then return nil end
    for _,name in ipairs(CONST.relationAttrs) do
        local value = player:GetAttribute(name)
        if value ~= nil and value ~= "" and value ~= 0 then return name, tostring(value) end
    end
    local character = player.Character
    if character then
        for _,name in ipairs(CONST.relationAttrs) do
            local value = character:GetAttribute(name)
            if value ~= nil and value ~= "" and value ~= 0 then return name, tostring(value) end
        end
    end
end
-- Walls exposes FactionAllies and FactionId; accept exact game IDs only.
-- Cached parsing avoids JSON work inside per-frame target filtering.
function U.explicitFactionAlly(player)
    if not player then return false end
    local theirId=player:GetAttribute("FactionId")
    if theirId==nil and player.Character then
        theirId=player.Character:GetAttribute("FactionId")
    end
    if theirId==nil then return false end
    local raw=LocalPlayer:GetAttribute("FactionAllies")
    if type(raw)~="string" or raw=="" then return false end
    local cache=hub.runtime.explicitAlliesCache
    if not cache or cache.raw~=raw then
        local ids={[raw]=true}
        local ok,decoded=pcall(function() return HttpService:JSONDecode(raw) end)
        if ok and type(decoded)=="table" then
            for key,item in pairs(decoded) do
                if type(item)=="string" or type(item)=="number" then
                    ids[tostring(item)]=true
                elseif item==true then
                    ids[tostring(key)]=true
                end
            end
        end
        for token in raw:gmatch("[^,%s;|]+") do
            local cleaned=token:gsub('^[%[{}"]+',""):gsub('[%]{}"]+$',"")
            if cleaned~="" then ids[cleaned]=true end
        end
        cache={raw=raw,ids=ids}
        hub.runtime.explicitAlliesCache=cache
    end
    return cache.ids[tostring(theirId)]==true
end

-- Stable faction identity protects allies even when squad/party metadata
-- differs. Empty and sentinel values cannot accidentally imply an alliance.
function U.sameKnownFactionId(ours,theirs)
    if ours==nil or theirs==nil then return false end
    local a=tostring(ours):match("^%s*(.-)%s*$")
    local b=tostring(theirs):match("^%s*(.-)%s*$")
    return a~=nil and b~=nil and a~="" and a~="0" and a==b
end
local function playerFactionId(player)
    if not player then return nil end
    local v=player:GetAttribute("FactionId")
    if v==nil and player.Character then
        v=player.Character:GetAttribute("FactionId")
    end
    return v
end
local function isFriendly(player)
    if not player or player == LocalPlayer then return true end
    if hub.factionMates[player.UserId] or hub.factionGuiMates[player.UserId]
        or U.explicitFactionAlly(player)
        or U.sameKnownFactionId(playerFactionId(LocalPlayer),
            playerFactionId(player)) then return true end
    if LocalPlayer.Team and player.Team and not LocalPlayer.Neutral and not player.Neutral and LocalPlayer.Team == player.Team then return true end
    local lk,lv = relationValue(LocalPlayer)
    local pk,pv = relationValue(player)
    if lk and pk and lk == pk and lv == pv then return true end
    return false
end
hub.isFriendly = isFriendly

local function absorbFactionValue(value, hint, depth)
    depth = depth or 0
    if depth > 5 then return end
    if typeof(value) == "Instance" and value:IsA("Player") then
        hub.factionMates[value.UserId] = true
        return
    end
    if type(value) == "number" and type(hint) == "string" then
        local h = hint:lower()
        if h:find("userid",1,true) or h:find("playerid",1,true) or h:find("member",1,true) or h:find("mate",1,true) or h:find("player",1,true) then
            hub.factionMates[value] = true
        end
        return
    end
    if type(value) ~= "table" then return end
    for k,v in pairs(value) do
        local ks = tostring(k)
        local low = ks:lower()
        if low:find("member",1,true) or low:find("mate",1,true) or low:find("player",1,true) or low:find("faction",1,true) then
            absorbFactionValue(v, ks, depth+1)
        elseif depth < 2 then
            absorbFactionValue(v, hint, depth+1)
        end
    end
end

local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
if not Remotes then
    for _,d in ipairs(ReplicatedStorage:GetDescendants()) do
        if d:IsA("Folder") and d.Name == "Remotes" then Remotes = d break end
    end
end
hub.capability.shootRemote = Remotes and Remotes:FindFirstChild("Shoot") ~= nil
local FactionSyncRemote = Remotes and Remotes:FindFirstChild("FactionSync")
local MapMatesRemote = Remotes and Remotes:FindFirstChild("MapMates")
local AnimalEventRemote = Remotes and Remotes:FindFirstChild("AnimalEvent")
local VipMountRemote = Remotes and Remotes:FindFirstChild("VipMount")
hub.capability.vipMount = VipMountRemote ~= nil and VipMountRemote:IsA("RemoteFunction")

-- Observe the game's wolf button without invoking the summon remote.
-- All server summon requests belong to Walls' own native WolfPaw handler.
local mountState={cachedWolfPaw=nil,nextWolfPawScanAt=0}
hub.mountState=mountState

local function findWolfPaw()
    if mountState.cachedWolfPaw and mountState.cachedWolfPaw.Parent then return mountState.cachedWolfPaw end
    local t=now()
    if t<mountState.nextWolfPawScanAt then return nil end
    mountState.nextWolfPawScanAt=t+1.25
    local pg=LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then return nil end
    for _,obj in ipairs(pg:GetDescendants()) do
        if obj:IsA("GuiButton") and obj.Name=="WolfPaw" then
            mountState.cachedWolfPaw=obj
            return obj
        end
    end
    return nil
end

local function passiveWolfMountStatus()
    local paw=findWolfPaw()
    if paw then
        return paw.Visible and "GAME PAW VISIBLE" or "GAME PAW HIDDEN"
    end
    return "GAME PAW NOT FOUND"
end
hub.passiveWolfMountStatus=passiveWolfMountStatus

-- Passive only: Walls tells the client which streamed wildlife IDs/species exist.
-- This lets numeric zombie models be identified without firing or mutating remotes.
function hub.queueWildlifeRefresh(key,ttl)
    key=tostring(key)
    local t=now()
    local record=hub.pendingWildlifeIds[key]
    if type(record)~="table" then record={attempts=0,nextCheck=t} end
    record.expires=math.max(tonumber(record.expires) or 0,t+math.max(tonumber(ttl) or 2,0.5))
    hub.pendingWildlifeIds[key]=record
end
-- Numeric AnimalIds are reused and can arrive before a streamed render model.
-- An initial Alive=false is not proof of death. Never store death as an
-- ID-wide permanent tombstone: a later live zombie can carry the same ID.
function U.wildlifeEventTerminal(kind,explicitDeath,aliveFalse,seenAlive)
    local label=tostring(kind or ""):lower()
    local named=label=="death" or label=="dead" or label=="died"
        or label=="kill" or label=="killed" or label=="despawn"
        or label=="remove" or label=="removed"
    return named or explicitDeath==true or (aliveFalse==true and seenAlive==true)
end
function U.wildlifeDeathTargetsModel(record,model)
    return type(record)=="table" and type(record.models)=="table"
        and record.models[model]==true
end
local function bindWildlifeDeathToObservedModels(key)
    local models=setmetatable({}, {__mode="k"})
    local count,checked=0,0
    local seen=setmetatable({}, {__mode="k"})
    local function consider(model)
        if checked>=380 or not model or seen[model] or not model.Parent then return end
        seen[model]=true
        checked+=1
        if type(U.creatureEntityId)=="function"
            and U.creatureEntityId(model)==key then
            models[model]=true
            count+=1
        end
    end
    for model in pairs(hub.combatTargets) do consider(model) end
    for model in pairs(hub.trackedWorld) do consider(model) end
    for model in pairs(hub.combatCandidates) do consider(model) end
    return models,count
end
local function absorbAnimalEvent(value,depth)
    if type(value)~="table" or (depth or 0)>3 then return end
    local id=value.id or value.Id or value.entityId or value.EntityId or value.animalId or value.AnimalId
    local species=value.species or value.Species or value.animal or value.Animal or value.mob or value.Mob
    local kind=tostring(value.kind or value.Kind or value.event or value.Event or value.action or value.Action or ""):lower()
    if id~=nil then
        local key=tostring(id)
        local flagsDead=value.dead==true or value.Dead==true
            or value.isDead==true or value.IsDead==true
        local flagsAlive=value.alive==true or value.Alive==true
            or value.isAlive==true or value.IsAlive==true
        local flagsNotAlive=value.alive==false or value.Alive==false
            or value.isAlive==false or value.IsAlive==false
        local seenAlive=hub.wildlifeLiveById[key]==true
        local terminal=U.wildlifeEventTerminal(kind,flagsDead,flagsNotAlive,seenAlive)
        local revived=kind=="spawn" or kind=="spawned" or kind=="create" or kind=="created"
            or kind=="add" or kind=="added" or kind=="respawn" or kind=="respawned"
            or flagsAlive
        local stats=hub.wildlifeEventStats
        stats.events+=1
        if terminal then
            local models,count=bindWildlifeDeathToObservedModels(key)
            if count>0 then
                hub.wildlifeDeadById[key]={models=models,at=now(),kind=kind,bound=count}
                stats.boundDeaths+=count
                if type(U.markDead)=="function" then
                    for model in pairs(models) do U.markDead(model,"AnimalEvent death") end
                end
            else
                -- Unknown past ID: do not poison a future live instance.
                hub.wildlifeDeadById[key]=nil
                stats.unboundDeaths+=1
            end
            hub.wildlifeLiveById[key]=false
            if kind=="despawn" or kind=="remove" or kind=="removed" then
                hub.wildlifeSpeciesById[key]=nil
                hub.pendingWildlifeIds[key]=nil
            else
                hub.queueWildlifeRefresh(key,1.5)
            end
        elseif revived then
            hub.wildlifeDeadById[key]=nil
            hub.wildlifeLiveById[key]=true
            stats.revivals+=1
            hub.queueWildlifeRefresh(key,6)
            if type(species)=="string" and species~="" then
                hub.wildlifeSpeciesById[key]=species:lower()
            end
        else
            if flagsNotAlive and not seenAlive then stats.initialFalseIgnored+=1 end
            if type(species)=="string" and species~="" then
                hub.wildlifeSpeciesById[key]=species:lower()
                hub.queueWildlifeRefresh(key,6)
            end
        end
    end
    for _,child in pairs(value) do
        if type(child)=="table" then absorbAnimalEvent(child,(depth or 0)+1) end
    end
end
function hub:debugWildlifeEventLifecycle()
    local ids,bound=0,0
    for _,record in pairs(self.wildlifeDeadById) do
        if type(record)=="table" then
            ids+=1
            bound+=tonumber(record.bound) or 0
        end
    end
    return {version=VERSION,tombstoneIds=ids,boundInstances=bound,
        events=self.wildlifeEventStats.events,
        boundDeaths=self.wildlifeEventStats.boundDeaths,
        unboundDeaths=self.wildlifeEventStats.unboundDeaths,
        initialFalseIgnored=self.wildlifeEventStats.initialFalseIgnored,
        revivals=self.wildlifeEventStats.revivals}
end
if AnimalEventRemote and AnimalEventRemote:IsA("RemoteEvent") then
    connect(AnimalEventRemote.OnClientEvent,function(...)
        local args=table.pack(...)
        for i=1,args.n do absorbAnimalEvent(args[i],0) end
    end)
end
for _,remote in ipairs({FactionSyncRemote, MapMatesRemote}) do
    if remote and remote:IsA("RemoteEvent") then
        connect(remote.OnClientEvent, function(...)
            local args = table.pack(...)
            for i=1,args.n do absorbFactionValue(args[i], remote.Name, 0) end
            hub.factionMates[LocalPlayer.UserId] = true
        end)
    end
end

-- The capture did not include a live FactionSync/MapMates payload.  Walls does,
-- however, keep a FactionScreen in PlayerGui.  Treat exact player-name labels
-- inside faction/member UI as a second, deliberately conservative source of
-- friendly evidence.  False positives here only make silent aim refuse a PvP
-- target; they never make it attack somebody.
local function factionUiContext(guiObject)
    local node = guiObject
    local sawFaction = false
    local sawMemberList = false
    for _=1,7 do
        if not node or node == LocalPlayer.PlayerGui then break end
        local low = node.Name:lower()
        if low:find("faction",1,true) or low:find("clan",1,true) or low:find("tribe",1,true) then sawFaction = true end
        if low:find("member",1,true) or low:find("roster",1,true) or low:find("mate",1,true)
            or low:find("party",1,true) or low:find("squad",1,true) or low:find("list",1,true) then
            sawMemberList = true
        end
        node = node.Parent
    end
    return sawFaction and sawMemberList
end
-- Only unique roster names are trusted. DisplayName collisions must
-- never mark an unrelated player as friendly (or hostile) during a fight.
function U.uniqueRosterNames(players,localPlayer)
    local names,collisions={},{}
    for _,player in ipairs(players) do
        if player~=localPlayer then
            local id=player.UserId
            local actual=tostring(player.Name or ""):lower()
            if actual~="" then
                if names[actual] and names[actual]~=id then collisions[actual]=true end
                names[actual]=id
            end
        end
    end
    for _,player in ipairs(players) do
        if player~=localPlayer then
            local actual=tostring(player.Name or ""):lower()
            local display=tostring(player.DisplayName or ""):lower()
            if display~="" and display~=actual then
                if names[display] and names[display]~=player.UserId then
                    collisions[display]=true
                else
                    names[display]=player.UserId
                end
            end
        end
    end
    for name,_ in pairs(collisions) do names[name]=nil end
    return names
end
local factionGuiTextWatchers=setmetatable({}, {__mode="k"})
hub.runtime.factionGuiTextWatchers=factionGuiTextWatchers
local function watchFactionRosterText(obj)
    if not obj or factionGuiTextWatchers[obj]
        or not (obj:IsA("TextLabel") or obj:IsA("TextButton"))
        or not factionUiContext(obj) then return end
    local ok,connection=pcall(function()
        return obj:GetPropertyChangedSignal("Text"):Connect(function()
            if hub.active then
                hub.runtime.factionGuiDirty=true
                if hub.runtime.targetDiscoveryCache then
                    hub.runtime.targetDiscoveryCache.expires=0
                end
            end
        end)
    end)
    if ok and connection then factionGuiTextWatchers[obj]=connection end
end
local function refreshFactionGuiMates()
    table.clear(hub.factionGuiMates)
    hub.runtime.factionGuiDirty=false
    hub.runtime.factionGuiLastScanAt=now()
    local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then return end
    local roster=U.uniqueRosterNames(Players:GetPlayers(),LocalPlayer)
    for _,obj in ipairs(pg:GetDescendants()) do
        if (obj:IsA("TextLabel") or obj:IsA("TextButton")) and factionUiContext(obj) then
            watchFactionRosterText(obj)
            local label = tostring(obj.Text or ""):gsub("^%s+",""):gsub("%s+$",""):lower()
            local userId=roster[label]
            if userId then hub.factionGuiMates[userId]=true end
        end
    end
    if hub.runtime.targetDiscoveryCache then hub.runtime.targetDiscoveryCache.expires=0 end
end
hub.refreshFactionGuiMates = refreshFactionGuiMates
local factionPlayerGui=LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:FindFirstChild("PlayerGui")
local function markFactionGuiDirty(obj)
    if obj then
        if factionGuiTextWatchers[obj] and not obj:IsDescendantOf(LocalPlayer) then
            pcall(function() factionGuiTextWatchers[obj]:Disconnect() end)
            factionGuiTextWatchers[obj]=nil
        end
        watchFactionRosterText(obj)
    end
    hub.runtime.factionGuiDirty=true
end
refreshFactionGuiMates()
connect(Players.PlayerAdded, function()
    hub.runtime.factionGuiDirty=true
end)
connect(Players.PlayerRemoving, function(player)
    hub.factionMates[player.UserId] = nil
    hub.factionGuiMates[player.UserId] = nil
    hub.runtime.factionGuiDirty=true
end)
local observedFactionGuis=setmetatable({}, {__mode="k"})
local function bindFactionGui(pg)
    if not pg or observedFactionGuis[pg] then return end
    observedFactionGuis[pg]=true
    connect(pg.DescendantAdded,markFactionGuiDirty)
    connect(pg.DescendantRemoving,markFactionGuiDirty)
    hub.runtime.factionGuiDirty=true
end
bindFactionGui(factionPlayerGui)
connect(LocalPlayer.ChildAdded,function(obj)
    if obj and obj:IsA("PlayerGui") then bindFactionGui(obj) end
end)
task.spawn(function()
    while hub.active do
        task.wait(1)
        if not hub.active then break end
        local t=now()
        if hub.runtime.factionGuiDirty or t-(hub.runtime.factionGuiLastScanAt or 0)>=5 then
            pcall(refreshFactionGuiMates)
        end
    end
end)

-- Faction and team membership can change mid-session. Invalidate target
-- discovery immediately rather than leaving an obsolete ally in a cached
-- candidate list. Every per-player connection is released on PlayerRemoving
-- and on the hub's own unload.
hub.runtime.factionAttrConnections=setmetatable({}, {__mode="k"})
local function invalidateFactionTargets(key)
    if not hub.active then return end
    local changed=tostring(key or ""):lower()
    if changed=="factionallies" or changed=="factionid" or changed=="faction"
        or changed=="squadid" or changed=="partyid" or changed=="clanid"
        or changed=="tribeid" or changed=="team" or changed=="neutral" then
        hub.runtime.factionGuiDirty=true
        if hub.runtime.targetDiscoveryCache then
            hub.runtime.targetDiscoveryCache.expires=0
        end
        hub.runtime.factionIdentityChanges=(hub.runtime.factionIdentityChanges or 0)+1
    end
end
local function watchFactionPlayer(player)
    if hub.runtime.factionAttrConnections[player] then return end
    local watchers={}
    watchers[#watchers+1]=player.AttributeChanged:Connect(invalidateFactionTargets)
    watchers[#watchers+1]=player:GetPropertyChangedSignal("Team"):Connect(function()
        invalidateFactionTargets("Team")
    end)
    watchers[#watchers+1]=player:GetPropertyChangedSignal("Neutral"):Connect(function()
        invalidateFactionTargets("Neutral")
    end)
    hub.runtime.factionAttrConnections[player]=watchers
end
for _,player in ipairs(Players:GetPlayers()) do watchFactionPlayer(player) end
connect(Players.PlayerAdded,watchFactionPlayer)
connect(Players.PlayerRemoving,function(player)
    local watchers=hub.runtime.factionAttrConnections[player]
    if watchers then
        for _,watcher in ipairs(watchers) do
            pcall(function() watcher:Disconnect() end)
        end
        hub.runtime.factionAttrConnections[player]=nil
    end
end)
function hub:debugFactionRelations()
    local report={version=VERSION,identityChanges=hub.runtime.factionIdentityChanges or 0,
        players={}}
    for _,player in ipairs(Players:GetPlayers()) do
        if player~=LocalPlayer then
            local theirs=player:GetAttribute("FactionId")
            local ally=U.explicitFactionAlly(player)
            report.players[#report.players+1]={
                name=player.Name,friendly=isFriendly(player),
                faction=tostring(theirs or "?"),
                explicitAlly=ally,remoteMate=hub.factionMates[player.UserId]==true,
                guiMate=hub.factionGuiMates[player.UserId]==true,
                sameTeam=LocalPlayer.Team~=nil and player.Team==LocalPlayer.Team,
            }
        end
        if #report.players>=25 then break end
    end
    return report
end

-- F6 is intentionally left unbound; only the native WolfPaw button summons.

-- ---------- entity classification ----------
function U.containsAny(text, list)
    text = tostring(text or ""):lower()
    for _,token in ipairs(list) do if text:find(token,1,true) then return true end end
    return false
end
-- A creature's server identity and rendered rig can stream in separate
-- nested Models. Direct-child Humanoid/Root checks alone miss wolves and
-- numbered zombies whose animated body lives under a wrapper.
-- Exact wolf identity is stronger than a substring such as WolfStatue,
-- WolfPaw or WolfFur, yet works for an early replicated rig whose
-- Humanoid/Species attributes have not arrived.
function U.explicitWolfName(name)
    local key=tostring(name or ""):lower():gsub("[^%a]","")
    return key=="wolf" or key=="wildwolf" or key=="direwolf"
        or key=="graywolf" or key=="greywolf" or key=="alphawolf"
        or key=="packwolf" or key=="cavewolf" or key=="blackwolf"
        or key=="whitewolf" or key=="timberwolf" or key=="arcticwolf"
        or key=="snowwolf" or key=="frozenwolf"
end
function U.creatureRigEvidence(model)
    if not model or not model:IsA("Model") then return false,false,false end
    local hum=model:FindFirstChildOfClass("Humanoid")
    local controller=model:FindFirstChildOfClass("AnimationController")
    local root=model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Root")
        or model:FindFirstChild("RootPart") or model.PrimaryPart
    local head=model:FindFirstChild("Head",true) or model:FindFirstChild("Skull",true)
        or model:FindFirstChild("Face",true) or model:FindFirstChild("Muzzle",true)
        or model:FindFirstChild("Snout",true)
    local likelyCreature=U.containsAny(model.Name,CONST.knownZombieTokens)
        or U.containsAny(model.Name,CONST.wildlifeNameTokens)
        or (U.creatureViewAncestor and U.creatureViewAncestor(model)~=nil)
    if likelyCreature and not ((hum or controller) and root) then
        if not hum then hum=model:FindFirstChildWhichIsA("Humanoid",true) end
        if not controller then controller=model:FindFirstChildWhichIsA("AnimationController",true) end
        root=root or model:FindFirstChild("HumanoidRootPart",true)
            or model:FindFirstChild("Root",true) or model:FindFirstChild("RootPart",true)
            or model:FindFirstChild("Torso",true) or model:FindFirstChild("Body",true)
            or model:FindFirstChild("Chest",true)
    end
    local animated=hum~=nil or controller~=nil
    local shaped=root~=nil and root:IsA("BasePart") and head~=nil
        and head:IsA("BasePart")
    return animated or shaped,animated,shaped
end
function U.hasCreatureRig(model)
    local rig=U.creatureRigEvidence(model)
    return rig==true
end
function U.strongCreatureRig(model)
    local _,animated,shaped=U.creatureRigEvidence(model)
    if model and model:FindFirstChildOfClass("Humanoid") then return true end
    return animated and shaped
end
-- A ridden VIP wolf may have no Owner or Seat fields on its rendered
-- WildlifeViews Model. Record only confirmed player-rider relationships:
-- owner identity, a mounted seat, player/character ObjectValue, welded body,
-- shared physical assembly, or an explicit native riding state. Pure proximity
-- must NEVER make a wild wolf friendly.
local knownLocalMount=setmetatable({}, {__mode="k"})
local mountRiderCache=setmetatable({}, {__mode="k"})
hub.runtime.knownLocalMountModels=knownLocalMount
hub.runtime.localMountEvidence={confirmed=0,lookups=0,cacheHits=0,invalidated=0,lastReason="none"}
local ownMountAttrIds={"OwnerUserId","OwnerId","UserId","PlayerUserId",
    "RiderUserId","RiderId","MountedByUserId","MountOwnerId","SummonerUserId",
    "TamerUserId","SpawnedByUserId","ControllerUserId"}
local ownMountAttrNames={"Owner","OwnerName","PlayerName","Rider","RiderName",
    "MountedBy","MountOwner","Summoner","Tamer","SpawnedBy","Controller"}
local ownMountValueLinks={"Rider","RiderRef","Driver","MountRider","Owner",
    "OwnerPlayer","MountOwner","Player","Controller","RidingPlayer"}
function U.confirmOwnMountEvidence(mount,character,humanoid,localPlayer)
    if not mount or not character or not localPlayer then return false,"missing" end
    local playerId=localPlayer.UserId
    local playerName=tostring(localPlayer.Name):lower()
    local function sameOwner(v)
        if type(v)=="number" or type(v)=="string" then
            if tonumber(v)==playerId then return true end
            return type(v)=="string" and v:lower()==playerName
        end
        return v==localPlayer or v==character or (humanoid and v==humanoid)
    end
    local obj=mount
    for depth=1,4 do
        if not obj or not obj:IsA("Model") then break end
        for _,key in ipairs(ownMountAttrIds) do
            if sameOwner(obj:GetAttribute(key)) then return true,"owner-id" end
            local v=obj:FindFirstChild(key)
            if v and v:IsA("ValueBase") and sameOwner(v.Value) then return true,"owner-id-value" end
        end
        for _,key in ipairs(ownMountAttrNames) do
            if sameOwner(obj:GetAttribute(key)) then return true,"owner-name" end
            local v=obj:FindFirstChild(key)
            if v and v:IsA("ValueBase") and sameOwner(v.Value) then return true,"owner-name-value" end
        end
        for _,key in ipairs(ownMountValueLinks) do
            local v=obj:FindFirstChild(key)
            if v and v:IsA("ObjectValue") and sameOwner(v.Value) then return true,"rider-object" end
        end
        local parent=obj.Parent
        if depth>=4 or not parent or not parent:IsA("Model") then break end
        -- Owner on a genuine mount wrapper is relevant. An ambient parent
        -- such as the global WildlifeViews folder is never relevant.
        obj=parent
    end
    local seat=humanoid and humanoid.SeatPart
    if seat and seat:IsDescendantOf(mount) then return true,"rider-seat" end
    local myRoot=character:FindFirstChild("HumanoidRootPart") or character.PrimaryPart
    if not myRoot or not myRoot:IsA("BasePart") then return false,"no-player-root" end
    local mountPart=mount.PrimaryPart or mount:FindFirstChild("Torso",true)
        or mount:FindFirstChild("Body",true) or mount:FindFirstChild("Head",true)
        or mount:FindFirstChildWhichIsA("BasePart",true)
    if not mountPart or (mountPart.Position-myRoot.Position).Magnitude>19 then
        return false,"far"
    end
    -- Native game rider metadata can identify the exact summoned AnimalId.
    local id=U.directEntityId(mount)
    local nativeMounted=false
    for _,key in ipairs({"Mounted","IsMounted","Riding","IsRiding",
        "RidingWolf","WolfMounted","OnMount","MountedWolf"}) do
        if localPlayer:GetAttribute(key)==true or character:GetAttribute(key)==true then
            nativeMounted=true break
        end
    end
    for _,key in ipairs({"MountId","MountedAnimalId","RidingAnimalId","WolfId"}) do
        local declared=localPlayer:GetAttribute(key) or character:GetAttribute(key)
        if declared~=nil and id and tostring(declared)==id then
            return true,"native-mount-id"
        end
    end
    local camera=Workspace.CurrentCamera
    local subject=camera and camera.CameraSubject
    if subject and subject~=humanoid and subject:IsDescendantOf(mount) then
        return true,"native-camera-subject"
    end
    local rootAssembly=myRoot.AssemblyRootPart
    if rootAssembly then
        local partAssembly=mountPart.AssemblyRootPart
        if partAssembly and partAssembly==rootAssembly then
            return true,"physical-assembly"
        end
    end
    local scanned=0
    for _,desc in ipairs(mount:GetDescendants()) do
        scanned+=1
        if scanned>230 then break end
        if humanoid and (desc:IsA("Seat") or desc:IsA("VehicleSeat"))
            and desc.Occupant==humanoid then return true,"occupied-seat" end
        if desc:IsA("ObjectValue") and sameOwner(desc.Value) then
            local n=desc.Name:lower()
            if n:find("owner",1,true) or n:find("player",1,true)
                or n:find("rider",1,true) or n:find("mount",1,true)
                or n:find("controller",1,true) then
                return true,"nested-rider-object"
            end
        end
        if desc:IsA("Weld") or desc:IsA("WeldConstraint")
            or desc:IsA("Motor6D") then
            local a,b=desc.Part0,desc.Part1
            if a and b and ((a:IsDescendantOf(character) and b:IsDescendantOf(mount))
                or (b:IsDescendantOf(character) and a:IsDescendantOf(mount))) then
                return true,"rider-joint"
            end
        end
    end
    for _,desc in ipairs(character:GetDescendants()) do
        if desc:IsA("ObjectValue") and desc.Value
            and (desc.Value==mount or desc.Value:IsDescendantOf(mount)) then
            return true,"character-mount-object"
        end
        if desc:IsA("Weld") or desc:IsA("WeldConstraint")
            or desc:IsA("Motor6D") then
            local a,b=desc.Part0,desc.Part1
            if a and b and ((a:IsDescendantOf(mount) and b:IsDescendantOf(character))
                or (b:IsDescendantOf(mount) and a:IsDescendantOf(character))) then
                return true,"character-rider-joint"
            end
        end
    end
    -- Seatless custom controls: use a native riding flag PLUS rider elevated
    -- directly over the wolf body. Spatial contact alone is not ownership.
    if nativeMounted and not seat then
        local offset=myRoot.Position-mountPart.Position
        if offset.Magnitude<=4.6 and offset.Y>-0.5 and offset.Y<5.1 then
            return true,"native-ride-overlap"
        end
    end
    return false,"not-confirmed"
end
local function rememberLocalMount(model,reason)
    if not knownLocalMount[model] then
        local stats=hub.runtime.localMountEvidence
        stats.confirmed+=1
        stats.lastReason=reason
    end
    knownLocalMount[model]=true
    local parent=model.Parent
    for _=1,3 do
        if not parent or not parent:IsA("Model") then break end
        local low=parent.Name:lower()
        if not (low:find("wolf",1,true) or low:find("mount",1,true)
            or low:find("pet",1,true) or low:find("ride",1,true)) then break end
        knownLocalMount[parent]=true
        parent=parent.Parent
    end
end
function U.knownOwnMount(model)
    if not model then return false end
    if knownLocalMount[model] and model.Parent then return true end
    local parent=model.Parent
    for _=1,4 do
        if not parent or not parent:IsA("Model") then break end
        if knownLocalMount[parent] and parent.Parent then return true end
        parent=parent.Parent
    end
    return false
end

local occupiedSeatCache=setmetatable({}, {__mode="k"})
function U.ownedCreature(model)
    if not model or not model:IsA("Model") then return false end
    if U.knownOwnMount(model) then return true end
    local low=model.Name:lower()
    local species=tostring(model:GetAttribute("Species") or ""):lower()
    local possibleMount=U.explicitWolfName(model.Name) or species:find("wolf",1,true)~=nil
        or low:find("wolfmount",1,true)~=nil or low:find("vipwolf",1,true)~=nil
        or low:find("mountwolf",1,true)~=nil
    if possibleMount then
        local char=LocalPlayer.Character
        local hum=char and char:FindFirstChildOfClass("Humanoid")
        local t=now()
        local cache=mountRiderCache[model]
        if cache and cache.character==char and cache.expires>t then
            hub.runtime.localMountEvidence.cacheHits+=1
            if cache.owned then return true end
        else
            hub.runtime.localMountEvidence.lookups+=1
            local confirmed,why=U.confirmOwnMountEvidence(model,char,hum,LocalPlayer)
            mountRiderCache[model]={character=char,owned=confirmed,expires=t+(confirmed and 2 or 0.25)}
            if confirmed then
                rememberLocalMount(model,why)
                return true
            end
        end
    end
    local uid=LocalPlayer.UserId
    local uname=LocalPlayer.Name:lower()
    for _,name in ipairs({"OwnerUserId","OwnerId","UserId","PlayerUserId"}) do
        local v=model:GetAttribute(name)
        if tonumber(v)==uid then return true end
        local child=model:FindFirstChild(name)
        if child and (child:IsA("StringValue") or child:IsA("NumberValue")
            or child:IsA("IntValue")) and tonumber(child.Value)==uid then return true end
    end
    for _,name in ipairs({"Owner","OwnerName","PlayerName"}) do
        local v=model:GetAttribute(name)
        if type(v)=="string" and v:lower()==uname then return true end
        local child=model:FindFirstChild(name)
        if child and (child:IsA("StringValue") or child:IsA("NumberValue")
            or child:IsA("IntValue")) and tostring(child.Value):lower()==uname then return true end
    end
    -- VIP wolves can render as a nested "Wolf" rig beneath a named mount
    -- wrapper carrying the owner identity. Preserve the own-mount exclusion
    -- even if the inner Wolf body has no Owner attribute.
    if U.explicitWolfName(model.Name) then
        local wrapper=model.Parent
        for _=1,3 do
            if not wrapper or not wrapper:IsA("Model") then break end
            local name=wrapper.Name:lower()
            if not (name:find("wolf",1,true) or name:find("mount",1,true)
                or name:find("pet",1,true)) then break end
            for _,key in ipairs({"OwnerUserId","OwnerId","UserId","PlayerUserId"}) do
                if tonumber(wrapper:GetAttribute(key))==uid then return true end
                local marker=wrapper:FindFirstChild(key)
                if marker and (marker:IsA("StringValue") or marker:IsA("IntValue")
                    or marker:IsA("NumberValue"))
                    and tonumber(marker.Value)==uid then return true end
            end
            for _,key in ipairs({"Owner","OwnerName","PlayerName"}) do
                local v=wrapper:GetAttribute(key)
                if type(v)=="string" and v:lower()==uname then return true end
            end
            wrapper=wrapper.Parent
        end
    end
    local localHum=LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    if not localHum then return false end
    local t=now()
    local cached=occupiedSeatCache[model]
    if cached and cached.humanoid==localHum and cached.expires>t then return cached.value end
    local seated=false
    for _,d in ipairs(model:GetDescendants()) do
        if (d:IsA("Seat") or d:IsA("VehicleSeat")) and d.Occupant==localHum then
            seated=true
            break
        end
    end
    occupiedSeatCache[model]={humanoid=localHum,value=seated,expires=t+(seated and 0.18 or 0.35)}
    return seated
end
-- Health lookup is hot for ESP and aim. Cache both hits and misses briefly,
-- while refreshing promptly when a model streams a new Humanoid or Value.
local healthObjectCache=setmetatable({}, {__mode="k"})
function U.getHealthObject(model)
    if not model then return nil end
    local t=now()
    local record=healthObjectCache[model]
    if record and record.expires>t
        and (not record.object or record.object:IsDescendantOf(model)) then
        return record.object
    end
    local h=model:FindFirstChildOfClass("Humanoid") or model:FindFirstChildWhichIsA("Humanoid",true)
    if not h then
        for _,name in ipairs({"Health","HP","HitPoints","health","hp"}) do
            local value=model:FindFirstChild(name,true)
            if value and (value:IsA("NumberValue") or value:IsA("IntValue")) then
                h=value
                break
            end
        end
    end
    healthObjectCache[model]={object=h,expires=t+(h and 0.6 or 0.4)}
    return h
end
-- Corpse/loot-body evidence is deliberately independent of health: static
-- dead rigs may retain a positive default Humanoid.Health, and live creatures
-- may temporarily stream with missing health. Only concrete loot/death signals
-- can classify an otherwise living-shaped model as a body.
function U.corpseName(name)
    local n=tostring(name or ""):lower():gsub("[^%w]","")
    return n:find("corpse",1,true)~=nil
        or n:find("carcass",1,true)~=nil
        or n:find("remains",1,true)~=nil
        or n:find("deadbody",1,true)~=nil
        or n:find("deadplayer",1,true)~=nil
        or n:find("deadnpc",1,true)~=nil
        or n:find("lootbody",1,true)~=nil
        or n:find("bodyloot",1,true)~=nil
        or n:find("lootablebody",1,true)~=nil
        or n=="ragdoll" or n=="deceased"
end
local corpseFolderNames={
    bodies=true,deadbodies=true,corpses=true,carcasses=true,
    remains=true,ragdolls=true,lootbodies=true,deathloot=true,
}
local corpseEvidenceCache=setmetatable({}, {__mode="k"})
function U.corpseEvidence(model)
    if not model or not model:IsA("Model") or not model.Parent then return false end
    -- Live/retired player characters are governed by their own death lifecycle,
    -- not by the appearance of a loot prompt inside an inventory or accessory.
    if Players:GetPlayerFromCharacter(model) then return false end
    if U.playerCharacterAncestor and U.playerCharacterAncestor(model) then return false end
    local t=now()
    local old=corpseEvidenceCache[model]
    if old and old.expires>t and old.name==model.Name then return old.value end
    local corpse=U.corpseName(model.Name)
    if not corpse then
        local parent=model.Parent
        for _=1,4 do
            if not parent or parent==Workspace then break end
            if parent:IsA("Folder") or parent:IsA("Model") then
                local compact=parent.Name:lower():gsub("[^%w]","")
                if U.corpseName(parent.Name) or corpseFolderNames[compact] then
                    corpse=true
                    break
                end
            end
            parent=parent.Parent
        end
    end
    if not corpse then
        for _,child in ipairs(model:GetChildren()) do
            if (child:IsA("Model") or child:IsA("Folder"))
                and U.corpseName(child.Name) then corpse=true break end
        end
    end
    if not corpse then
        for _,name in ipairs({"IsCorpse","Corpse","IsDeadBody","DeadBody",
                "LootBody","LootableBody","LootableCorpse","DeathLoot"}) do
            if model:GetAttribute(name)==true then corpse=true break end
            local node=model:FindFirstChild(name)
            if node and node:IsA("BoolValue") and node.Value==true then
                corpse=true
                break
            end
        end
    end
    if not corpse then
        pcall(function()
            for _,tag in ipairs(CollectionService:GetTags(model)) do
                if U.corpseName(tag) then corpse=true break end
            end
        end)
    end
    -- A rig with a body-looting prompt is not a combatant, even if it still
    -- contains the Humanoid/Head parts used by the ordinary NPC fallback.
    if not corpse and U.hasCreatureRig(model) then
        local prompt=model:FindFirstChildWhichIsA("ProximityPrompt",true)
        if prompt then
            local action=tostring(prompt.ActionText or ""):lower()
            local object=tostring(prompt.ObjectText or ""):lower()
            if action:find("loot",1,true) or action:find("scavenge",1,true)
                or action:find("search",1,true)
                or (action:find("harvest",1,true)
                    and (U.corpseName(object) or object:find("body",1,true)))
                or ((action:find("open",1,true) or action:find("interact",1,true))
                    and (U.corpseName(object) or object:find("dead body",1,true))) then
                corpse=true
            end
        end
    end
    corpseEvidenceCache[model]={value=corpse,expires=t+(corpse and 1.5 or 0.55),name=model.Name}
    return corpse
end
function U.directEntityId(model)
    if not model then return nil end
    for _,name in ipairs(CONST.directIdAttrs) do
        local v=model:GetAttribute(name)
        if type(v)=="number" or type(v)=="string" then return tostring(v) end
        local child=model:FindFirstChild(name)
        if child and (child:IsA("StringValue") or child:IsA("IntValue") or child:IsA("NumberValue")) then
            return tostring(child.Value)
        end
    end
    if tostring(model.Name):match("^%d+$") then return tostring(model.Name) end
end
local creatureIdCache=setmetatable({}, {__mode="k"})
function U.creatureEntityId(model)
    if not model then return nil end
    -- Fast direct IDs may appear or change with streaming; read before cache.
    local direct=U.directEntityId(model)
    if direct then
        creatureIdCache[model]={id=direct,expires=now()+2.0}
        return direct
    end
    local t=now()
    local cached=creatureIdCache[model]
    if cached and cached.expires>t then return cached.id end
    local scanned=0
    for _,d in ipairs(model:GetDescendants()) do
        if d:IsA("Model") then
            local id=U.directEntityId(d)
            if id then
                creatureIdCache[model]={id=id,expires=t+2.0}
                return id
            end
        end
        scanned+=1
        if scanned>=180 then break end
    end
    -- Missing IDs are common on cosmetic rigs. Never allocate descendants on
    -- every RenderStep; a short expiry still permits late species metadata.
    creatureIdCache[model]={id=nil,expires=t+0.8}
    return nil
end
-- Death watchers have model-scoped ownership. Never add thousands of mob
-- connections to the hub's lifetime-wide UI/global signal list.
function U.releaseDeathWatch(model)
    local watchers=hub.runtime.deathWatchConnections[model]
    if watchers then
        for _,connection in ipairs(watchers) do
            pcall(function() connection:Disconnect() end)
        end
        hub.runtime.deathWatchConnections[model]=nil
        hub.runtime.deathWatchCount=math.max(0,hub.runtime.deathWatchCount-#watchers)
    end
    hub.runtime.deathWatched[model]=nil
end
-- Per-player character evidence lives on the model (not the reused username).
-- A transient initial Health=0 can recover, but Health=0 AFTER confirmed life
-- is terminal for that particular character, even with stale positive snapshots.
local playerLifeEvidence=setmetatable({}, {__mode="k"})
local function playerLife(model)
    local evidence=playerLifeEvidence[model]
    if not evidence then
        evidence={sawPositiveHealth=false,hadHumanoid=false,missingSince=nil,aliveFlags={},modelAliveFlags={}}
        playerLifeEvidence[model]=evidence
    end
    return evidence
end
-- NPC activation evidence is instance-specific. Initial Alive=false or
-- Health=0 while an NPC streams in must not permanently mark it as a corpse.
U.npcLifeEvidence=setmetatable({}, {__mode="k"})
function U.npcLife(model)
    local life=U.npcLifeEvidence[model]
    if not life then
        life={aliveFlags={},sawPositiveHealth=false}
        U.npcLifeEvidence[model]=life
    end
    return life
end
-- Per-instance death state: corpses can retain rigged parts and stale
-- Health objects, but must never be reacquired until a new model spawns.
function U.markDead(model,reason)
    if not model or hub.runtime.deadModels[model] then return end
    -- Some streamed actors initially report Health=0 / Alive=false before
    -- their authoritative values arrive. Only those provisional reports may
    -- be cleared by later positive evidence; explicit death events stay final.
    local provisional=reason=="alive false" or reason=="alive BoolValue false"
        or reason=="humanoid health 0" or reason=="health value 0"
        or reason=="health attribute 0" or reason=="health already zero"
        or reason=="Humanoid.HealthChanged" or reason=="health Value changed"
    local playerEvidence=playerLifeEvidence[model]
    local npcEvidence=U.npcLifeEvidence[model]
    if provisional and ((playerEvidence and playerEvidence.sawPositiveHealth)
        or (npcEvidence and npcEvidence.sawPositiveHealth)) then
        provisional=false -- actual post-life death is terminal on this model
    end
    hub.runtime.deadModels[model]={reason=reason,provisional=provisional,at=now()}
    if U.registryDeath then U.registryDeath(model,reason) end
    U.releaseDeathWatch(model)
    hub.deathDiagnostics=hub.deathDiagnostics or {evicted=0,lastReason="none"}
    hub.deathDiagnostics.evicted+=1
    hub.deathDiagnostics.lastReason=reason or "observed dead"
    if type(hub.onTargetDeath)=="function" then hub.onTargetDeath(model,reason) end
end
function U.explicitDead(model)
    if not model or not model.Parent then return true end
    if hub.runtime.retiredPlayerCharacters[model] then return true end
    -- A detected loot body stays dead even if its decorative rig reports
    -- positive health. This guard also runs on cached aim locks every frame.
    if U.corpseEvidence(model) then
        if not hub.runtime.deadModels[model] then U.markDead(model,"loot body evidence") end
        return true
    end
    local currentPlayer=Players:GetPlayerFromCharacter(model)
    local npcEvidence
    if not currentPlayer then
        npcEvidence=U.npcLifeEvidence[model]
        -- Most Workspace Models are buildings/props. Do not allocate permanent
        -- lifecycle tables for them during the global survey.
        local possibleActor=npcEvidence~=nil
            or model:FindFirstChildOfClass("Humanoid")~=nil
            or model:FindFirstChildOfClass("AnimationController")~=nil
            or model:GetAttribute("Health")~=nil or model:GetAttribute("HP")~=nil
            or model:GetAttribute("Alive")~=nil or model:GetAttribute("IsAlive")~=nil
            or U.containsAny(model.Name,CONST.knownZombieTokens)
        if possibleActor then
            npcEvidence=U.npcLife(model)
            local earlyHealth=U.getHealthObject(model)
            local positive=earlyHealth and ((earlyHealth:IsA("Humanoid") and earlyHealth.Health>0)
                or ((earlyHealth:IsA("NumberValue") or earlyHealth:IsA("IntValue"))
                    and earlyHealth.Value>0))
            if positive then npcEvidence.sawPositiveHealth=true end
            for _,name in ipairs({"Alive","IsAlive"}) do
                if model:GetAttribute(name)==true then npcEvidence.aliveFlags[name]=true end
                local flag=model:FindFirstChild(name)
                if flag and flag:IsA("BoolValue") and flag.Value==true then
                    npcEvidence.aliveFlags[name]=true
                end
            end
        end
    end
    local tombstone=hub.runtime.deadModels[model]
    if tombstone then
        if type(tombstone)=="table" and tombstone.provisional
            and now()-(tombstone.at or 0)>0.22 then
            local health=U.getHealthObject(model)
            local positive=health and ((health:IsA("Humanoid") and health.Health>0
                and health:GetState()~=Enum.HumanoidStateType.Dead)
                or ((health:IsA("NumberValue") or health:IsA("IntValue")) and health.Value>0))
            local liveFlag=model:GetAttribute("Alive")==true
                or model:GetAttribute("IsAlive")==true
            local flags=currentPlayer and playerLife(model).modelAliveFlags
                or (npcEvidence and npcEvidence.aliveFlags or {})
            -- False during initial replication is not proof of death. Only
            -- a transition AFTER a known true Alive/IsAlive value is terminal.
            local notAlive=(model:GetAttribute("Alive")==false and flags.Alive==true)
                or (model:GetAttribute("IsAlive")==false and flags.IsAlive==true)
            if not currentPlayer and npcEvidence and npcEvidence.sawPositiveHealth then
                positive=positive or npcEvidence.sawPositiveHealth
            end
            local explicitKill=model:GetAttribute("Dead")==true or model:GetAttribute("IsDead")==true
                or model:GetAttribute("Eliminated")==true or model:GetAttribute("Killed")==true
            for _,name in ipairs({"Dead","IsDead","Killed","Eliminated"}) do
                local flag=model:FindFirstChild(name)
                if flag and flag:IsA("BoolValue") and flag.Value then explicitKill=true break end
            end
            for _,name in ipairs({"Alive","IsAlive"}) do
                local flag=model:FindFirstChild(name)
                if flag and flag:IsA("BoolValue") and flag.Value==false
                    and flags[name]==true then notAlive=true end
                if flag and flag:IsA("BoolValue") and flag.Value==true then liveFlag=true end
            end
            if (liveFlag or (positive and not notAlive)) and not explicitKill then
                hub.runtime.deadModels[model]=nil
                if U.registryRevive then U.registryRevive(model,"positive health evidence") end
                hub.deathDiagnostics.recovered=(hub.deathDiagnostics.recovered or 0)+1
            end
        end
        if hub.runtime.deadModels[model] then return true end
    end
    local h=U.getHealthObject(model)
    if npcEvidence and not npcEvidence.sawPositiveHealth then
        for _,name in ipairs({"Health","HP","HitPoints","health","hp"}) do
            local amount=model:GetAttribute(name)
            if type(amount)=="number" and amount>0 then
                npcEvidence.sawPositiveHealth=true
                break
            end
        end
    end
    if currentPlayer then
        local evidence=playerLife(model)
        if currentPlayer.Character~=model or not model:IsDescendantOf(Workspace) then
            U.markDead(model,"retired or unparented player character")
            return true
        end
        local humanoid=model:FindFirstChildOfClass("Humanoid")
        if humanoid then
            evidence.hadHumanoid=true
            evidence.missingSince=nil
            if humanoid.Health>0 then evidence.sawPositiveHealth=true end
            local stateOk,state=pcall(function() return humanoid:GetState() end)
            if stateOk and state==Enum.HumanoidStateType.Dead then
                U.markDead(model,"player humanoid dead state")
                return true
            end
            if humanoid.Health<=0 and evidence.sawPositiveHealth then
                U.markDead(model,"player health depleted after life")
                return true
            end
        elseif evidence.hadHumanoid then
            evidence.missingSince=evidence.missingSince or now()
            if now()-evidence.missingSince>0.4 then
                U.markDead(model,"player humanoid removed")
                return true
            end
        end
        -- Player-level replicated death state may precede a rig change. A
        -- FALSE Alive flag is terminal only if TRUE was seen on this character.
        for _,name in ipairs({"Dead","IsDead","Killed","Eliminated"}) do
            if currentPlayer:GetAttribute(name)==true then
                U.markDead(model,"player death attribute "..name)
                return true
            end
            local flag=currentPlayer:FindFirstChild(name)
            if flag and flag:IsA("BoolValue") and flag.Value==true then
                U.markDead(model,"player death value "..name)
                return true
            end
        end
        for _,name in ipairs({"Alive","IsAlive"}) do
            local value=currentPlayer:GetAttribute(name)
            if value==true then evidence.aliveFlags[name]=true
            elseif value==false and evidence.aliveFlags[name] then
                U.markDead(model,"player alive transition "..name)
                return true
            end
        end
        -- Death flags on the current CHARACTER must transition from true to
        -- false; an initial false is not proof of death during replication.
        for _,name in ipairs({"Alive","IsAlive"}) do
            local value=model:GetAttribute(name)
            local flag=model:FindFirstChild(name)
            local childValue=nil
            if flag and flag:IsA("BoolValue") then childValue=flag.Value end
            if value==true or childValue==true then
                evidence.modelAliveFlags[name]=true
            elseif evidence.modelAliveFlags[name] and (value==false or childValue==false) then
                U.markDead(model,"player character alive transition "..name)
                return true
            end
        end
        for _,name in ipairs({"State","Status","LifeState"}) do
            local value=currentPlayer:GetAttribute(name)
            if type(value)=="string" and CONST.deathStateTokens[value:lower()] then
                U.markDead(model,"player death state "..name)
                return true
            end
        end
    else
        -- Detached ragdolls/loot copies can retain a real player's name and rig.
        -- They are not current player characters and must never be NPC targets.
        local namedPlayer=Players:FindFirstChild(model.Name)
        if namedPlayer and namedPlayer:IsA("Player") and namedPlayer.Character~=model
            and (model:FindFirstChildOfClass("Humanoid") or model:FindFirstChild("Head")) then
            U.markDead(model,"detached player corpse")
            return true
        end
    end
    -- Do not interpret a player's armour/item IDs as wildlife death IDs.
    if not currentPlayer then
        local entityId=U.creatureEntityId(model)
        if entityId and U.wildlifeDeathTargetsModel(hub.wildlifeDeadById[entityId],model) then
            U.markDead(model,"AnimalEvent death")
            return true
        end
        local n=model.Name:lower():gsub("[%s_%-]","")
        if n:find("corpse",1,true) or n:find("carcass",1,true)
            or n:find("remains",1,true) then
            U.markDead(model,"corpse model")
            return true
        end
    end
    for _,name in ipairs({"Dead","IsDead","Died","Defeated","Eliminated","Killed"}) do
        if model:GetAttribute(name)==true then U.markDead(model,"dead flag") return true end
        local child=model:FindFirstChild(name)
        if child and child:IsA("BoolValue") and child.Value==true then
            U.markDead(model,"dead BoolValue")
            return true
        end
    end
    if not currentPlayer then
        for _,name in ipairs({"Alive","IsAlive"}) do
            -- NPCs can be created with default false before the first update.
            -- Treat only TRUE -> FALSE as a definitive death transition.
            local wasAlive=npcEvidence and npcEvidence.aliveFlags[name]==true
            if wasAlive and model:GetAttribute(name)==false then
                U.markDead(model,"alive false") return true
            end
            local child=model:FindFirstChild(name)
            if wasAlive and child and child:IsA("BoolValue") and child.Value==false then
                U.markDead(model,"alive BoolValue false")
                return true
            end
        end
    end
    for _,name in ipairs({"State","Status","LifeState","EntityState"}) do
        local attribute=model:GetAttribute(name)
        if type(attribute)=="string" and CONST.deathStateTokens[attribute:lower()] then
            U.markDead(model,"dead state")
            return true
        end
        local child=model:FindFirstChild(name)
        if child and child:IsA("StringValue")
            and CONST.deathStateTokens[tostring(child.Value):lower()] then
            U.markDead(model,"dead StringValue state")
            return true
        end
    end
    if h and h:IsA("Humanoid") then
        if h.Health<=0 then U.markDead(model,"humanoid health 0") return true end
        local ok,state=pcall(function() return h:GetState() end)
        if ok and state==Enum.HumanoidStateType.Dead then
            U.markDead(model,"humanoid dead state")
            return true
        end
    elseif h and (h:IsA("NumberValue") or h:IsA("IntValue")) and h.Value<=0 then
        U.markDead(model,"health value 0")
        return true
    end
    -- Check each attribute independently; Health/HP can coexist on Walls rigs.
    for _,name in ipairs({"Health","HP","HitPoints","health","hp"}) do
        local n=model:GetAttribute(name)
        if type(n)=="number" and n<=0 then
            U.markDead(model,"health attribute 0")
            return true
        end
    end
    return false
end
function U.alive(model)
    return not U.explicitDead(model)
end
function U.playerFromCharacter(model)
    if not model then return nil end
    return Players:GetPlayerFromCharacter(model)
end
-- Gear, layered outfits and cosmetic rigs often live inside the player's Model.
-- Never treat any of their descendants as standalone wildlife or world props.
function U.playerCharacterAncestor(obj)
    local cursor=obj
    while cursor and cursor~=Workspace do
        if cursor:IsA("Model") then
            local owner=Players:GetPlayerFromCharacter(cursor)
            if owner then return owner,cursor end
            local retiredOwner=hub.runtime.retiredPlayerCharacters[cursor]
            if retiredOwner then return retiredOwner,cursor end
        end
        cursor=cursor.Parent
    end
    return nil
end

-- Unified, read-only identity ledger. ESP and aim still retain their proven
-- fast caches, but every confirmed living actor now shares a canonical record.
-- Records never contain a reference back to their model: weak keys can expire.
local function entityEvent(kind,model,source)
    local registry=hub.entityRegistry
    registry.eventCursor=(registry.eventCursor%128)+1
    registry.events[registry.eventCursor]={
        at=math.floor(now()*100+0.5)/100,
        kind=kind,
        actor=model and tostring(model.Name):sub(1,64) or "?",
        source=tostring(source or ""):sub(1,36)
    }
end
function U.registryUpsert(model,category,player,source)
    if not hub.active or not model or not model:IsA("Model") or not model.Parent then return nil end
    if category~="EnemyPlayer" and category~="FriendlyPlayer"
        and category~="Boss" and category~="Elite" and category~="Mob" then return nil end
    local isPlayer=category=="EnemyPlayer" or category=="FriendlyPlayer"
    if isPlayer then
        player=player or Players:GetPlayerFromCharacter(model)
        if not player or player==LocalPlayer or player.Character~=model or not U.alive(model) then return nil end
    elseif U.playerCharacterAncestor(model) or U.ownedCreature(model)
        or U.corpseEvidence(model) or not U.alive(model) then
        return nil
    end
    local registry=hub.entityRegistry
    local record=registry.records[model]
    local t=now()
    if not record then
        record={category=category,state="observed",firstSeen=t,updated=t,
            source=tostring(source or "unknown"),userId=isPlayer and player.UserId or nil,
            confidence=isPlayer and 1 or 0.8}
        registry.records[model]=record
        registry.stats.created+=1
        entityEvent("SEEN",model,source)
    else
        if record.category~=category then
            if (record.category=="EnemyPlayer" or record.category=="FriendlyPlayer")~=isPlayer then
                registry.stats.conflicts+=1
                return nil
            end
            record.category=category
            entityEvent("RECLASSIFY",model,source)
        end
        record.updated=t
        record.source=tostring(source or record.source)
        record.userId=isPlayer and player.UserId or nil
        registry.stats.updates+=1
    end
    if record.state~="dead" then
        record.state="alive"
    elseif U.alive(model) then
        record.state="alive"
        registry.stats.revivals+=1
        entityEvent("REVIVED",model,"validated alive")
    else
        return record
    end
    if not isPlayer then
        -- The old tables are compatibility mirrors, not separate classifiers.
        hub.combatCandidates[model]=true
        hub.combatTargets[model]=category
        hub.trackedWorld[model]=category
    end
    return record
end
function U.registryDeath(model,reason)
    local registry=hub.entityRegistry
    local record=model and registry.records[model]
    if record and record.state~="dead" then
        record.state="dead"
        record.updated=now()
        record.lastReason=reason
        registry.stats.deaths+=1
        entityEvent("DEAD",model,reason)
    end
end
function U.registryRevive(model,reason)
    local registry=hub.entityRegistry
    local record=model and registry.records[model]
    if record and record.state=="dead" then
        record.state="observed"
        record.updated=now()
        registry.stats.revivals+=1
        entityEvent("RECOVERED",model,reason)
    end
end
function U.registryForget(model,reason)
    local registry=hub.entityRegistry
    if model and registry.records[model] then
        registry.records[model]=nil
        registry.stats.streamed+=1
        entityEvent("STREAMED",model,reason)
    end
end
function hub:debugEntityRegistry(maxDistance)
    local limit=math.clamp(tonumber(maxDistance) or 600,60,2500)
    local own=LocalPlayer.Character and U.getRoot and U.getRoot(LocalPlayer.Character)
    local cam=Workspace.CurrentCamera
    local origin=own and own.Position or (cam and cam.CFrame.Position)
    local report={version=VERSION,range=limit,alive=0,dead=0,observed=0,
        players=0,mobs=0,mirrored=0,missingESP=0,aimEligible=0,
        stats=deepCopy(self.entityRegistry.stats),examples={}}
    for model,record in pairs(self.entityRegistry.records) do
        if model and model.Parent and record then
            local root=U.getRoot and U.getRoot(model)
            local distance=origin and root and (root.Position-origin).Magnitude or math.huge
            if distance<=limit or (record.userId and not root) then
                if record.state=="dead" then report.dead+=1
                elseif record.state=="alive" then report.alive+=1
                else report.observed+=1 end
                if record.userId then report.players+=1 else report.mobs+=1 end
                if record.state=="alive" then
                    if record.userId or self.combatTargets[model]==record.category then
                        report.mirrored+=1
                    end
                    if self.highlights[model]==nil then
                        report.missingESP+=1
                        if #report.examples<12 then
                            report.examples[#report.examples+1]={
                                category=record.category,name=model.Name,
                                distance=distance<math.huge and math.floor(distance+0.5) or -1,
                                source=record.source
                            }
                        end
                    end
                    if record.category=="EnemyPlayer" or record.category=="Mob"
                        or record.category=="Elite" or record.category=="Boss" then
                        report.aimEligible+=1
                    end
                end
            end
        end
    end
    return report
end

-- Death events remove an outline/lock as soon as Humanoid or custom health
-- reports zero; polling remains a fallback for unknown Walls mob controllers.
function U.watchDeathModel(model)
    if not hub.active or not model or not model.Parent
        or hub.runtime.deadModels[model] then return end
    local h=U.getHealthObject(model)
    if not h then
        if hub.runtime.deathWatched[model] then U.releaseDeathWatch(model) end
        return
    end
    if hub.runtime.deathWatched[model]==h then return end
    U.releaseDeathWatch(model)
    local watchers={}
    local function watch(signal,fn)
        local ok,c=pcall(function() return signal:Connect(fn) end)
        if ok and c then watchers[#watchers+1]=c end
    end
    if h:IsA("Humanoid") then
        local owner=Players:GetPlayerFromCharacter(model)
        if not owner and h.Health>0 then U.npcLife(model).sawPositiveHealth=true end
        if owner then
            local evidence=playerLife(model)
            evidence.hadHumanoid=true
            if h.Health>0 then evidence.sawPositiveHealth=true end
        end
        watch(h.StateChanged,function(_,state)
            if hub.active and state==Enum.HumanoidStateType.Dead then
                U.markDead(model,"Humanoid.StateChanged dead")
            end
        end)
        watch(h.Died,function()
            if hub.active then U.markDead(model,"Humanoid.Died") end
        end)
        watch(h.HealthChanged,function(health)
            if owner and health>0 then playerLife(model).sawPositiveHealth=true end
            if not owner and health>0 then U.npcLife(model).sawPositiveHealth=true end
            if hub.active and health<=0 then U.markDead(model,"Humanoid.HealthChanged") end
        end)
    elseif h:IsA("NumberValue") or h:IsA("IntValue") then
        if not Players:GetPlayerFromCharacter(model) and h.Value>0 then
            U.npcLife(model).sawPositiveHealth=true
        end
        watch(h:GetPropertyChangedSignal("Value"),function()
            if h.Value>0 and not Players:GetPlayerFromCharacter(model) then
                U.npcLife(model).sawPositiveHealth=true
            end
            if hub.active and h.Value<=0 then U.markDead(model,"health Value changed") end
        end)
    end
    hub.runtime.deathWatched[model]=h
    hub.runtime.deathWatchConnections[model]=watchers
    hub.runtime.deathWatchCount+=#watchers
    -- Handle health reaching zero between registration and connecting.
    if (h:IsA("Humanoid") and h.Health<=0)
        or ((h:IsA("NumberValue") or h:IsA("IntValue")) and h.Value<=0) then
        U.markDead(model,"health already zero")
    end
end
local function retirePlayerCharacter(player,model)
    if not model then return end
    local childConnection=hub.runtime.characterChildConnections[model]
    if childConnection then
        pcall(function() childConnection:Disconnect() end)
        hub.runtime.characterChildConnections[model]=nil
    end
    hub.runtime.retiredPlayerCharacters[model]=player
    U.markDead(model,"old player character")
end
local function releasePlayerLifecycle(player)
    local connections=hub.runtime.playerLifecycleConnections[player]
    if connections then
        for _,c in ipairs(connections) do pcall(function() c:Disconnect() end) end
        hub.runtime.playerLifecycleConnections[player]=nil
    end
    hub.runtime.playerLifecycleWatched[player]=nil
end
local function watchPlayerLifecycle(player)
    if hub.runtime.playerLifecycleWatched[player] then return end
    hub.runtime.playerLifecycleWatched[player]=true
    local lastCharacter=nil
    local function registerCharacter(model)
        if not model then return end
        if lastCharacter and lastCharacter~=model then retirePlayerCharacter(player,lastCharacter) end
        lastCharacter=model
        if player~=LocalPlayer then
            U.registryUpsert(model,isFriendly(player) and "FriendlyPlayer" or "EnemyPlayer",player,"player-spawn")
        end
        U.watchDeathModel(model)
        local old=hub.runtime.characterChildConnections[model]
        if old then pcall(function() old:Disconnect() end) end
        hub.runtime.characterChildConnections[model]=model.ChildAdded:Connect(function(child)
            if hub.active and (child:IsA("Humanoid") or child:IsA("NumberValue")
                or child:IsA("IntValue")) then U.watchDeathModel(model) end
        end)
    end
    local connections={}
    connections[#connections+1]=player.CharacterAdded:Connect(registerCharacter)
    connections[#connections+1]=player.CharacterRemoving:Connect(function(model)
        retirePlayerCharacter(player,model or lastCharacter)
        if lastCharacter==model then lastCharacter=nil end
    end)
    hub.runtime.playerLifecycleConnections[player]=connections
    if player.Character then registerCharacter(player.Character) end
end
for _,player in ipairs(Players:GetPlayers()) do watchPlayerLifecycle(player) end
connect(Players.PlayerAdded,watchPlayerLifecycle)
connect(Players.PlayerRemoving,function(player)
    if player.Character then retirePlayerCharacter(player,player.Character) end
    releasePlayerLifecycle(player)
end)

function U.scalarChild(model,names)
    for _,name in ipairs(names) do
        local child=model:FindFirstChild(name)
        if child and (child:IsA("StringValue") or child:IsA("IntValue") or child:IsA("NumberValue")) then return child.Value end
    end
end
function U.modelEntityId(model)
    for _,name in ipairs(CONST.idAttrs) do
        local v=model:GetAttribute(name)
        if type(v)=="number" or type(v)=="string" then return tostring(v) end
    end
    local child=U.scalarChild(model,CONST.idAttrs)
    if child~=nil then return tostring(child) end
    if tostring(model.Name):match("^%d+$") then return tostring(model.Name) end
end
function U.modelSpecies(model)
    local node=model
    for _=1,4 do
        if not node or node==Workspace then break end
        for _,name in ipairs(CONST.speciesAttrs) do
            local v=node:GetAttribute(name)
            if type(v)=="string" and v~="" then return v:lower() end
        end
        local child=U.scalarChild(node,CONST.speciesAttrs)
        if type(child)=="string" and child~="" then return child:lower() end
        local id=U.modelEntityId(node)
        if id and hub.wildlifeSpeciesById[id] then return hub.wildlifeSpeciesById[id] end
        node=node.Parent
    end
end

-- Confirm only recognised Walls wildlife/NPC view containers, never arbitrary
-- scenery folders. Numeric IDs here may load before species metadata.
function U.creatureViewAncestor(model)
    local node=model and model.Parent
    for _=1,8 do
        if not node or node==Workspace then break end
        if node:IsA("Folder") or node:IsA("Model") then
            local n=node.Name:lower():gsub("[%s_%-]","")
            if n=="wildlifeviews" or n=="animalviews" or n=="creatureviews"
                or n=="zombieviews" or n=="npcviews" or n=="mobviews"
                or n=="enemyviews" or n=="zombies" or n=="npcs"
                or n=="mobs" or n=="enemies" or n=="creatures"
                or n=="animals" or (n:find("view",1,true) and
                (n:find("wild",1,true) or n:find("animal",1,true)
                 or n:find("zombie",1,true) or n:find("creature",1,true)
                 or n:find("npc",1,true) or n:find("mob",1,true)
                 or n:find("enemy",1,true))) then return node end
        end
        node=node.Parent
    end
    return nil
end
function U.classifyModel(model)
    if not model or not model:IsA("Model") or not model:IsDescendantOf(Workspace) then return nil end
    if U.corpseEvidence(model) then return nil end
    local liveCamera=Workspace.CurrentCamera
    if liveCamera and model:IsDescendantOf(liveCamera) then return nil end
    if not U.alive(model) then return nil end
    local player = U.playerFromCharacter(model)
    if player then
        if player == LocalPlayer then return nil end
        return isFriendly(player) and "FriendlyPlayer" or "EnemyPlayer"
    end
    if U.playerCharacterAncestor(model) then return nil end
    if U.ownedCreature(model) then return nil end
    local n = model.Name:lower()
    local species = U.modelSpecies(model) or ""
    -- The game may encode the same signals as BoolValue children rather than
    -- attributes. These can arrive or change after the model has spawned.
    local function signal(name)
        local value=model:GetAttribute(name)
        if value==true then return true end
        local child=model:FindFirstChild(name)
        return child and child:IsA("BoolValue") and child.Value==true or false
    end
    local hostileAttr=signal("Hostile") or signal("Enemy") or signal("Aggressive")
    local bossAttr=signal("Boss") or signal("IsBoss")
    local npcAttr=signal("NPC") or signal("Mob") or signal("IsNPC")
    local tags = ""
    pcall(function() tags = table.concat(CollectionService:GetTags(model), " "):lower() end)
    local identity=n.." "..species.." "..tags
    if bossAttr or U.containsAny(identity, CONST.bossTokens) or tags:find("boss",1,true) then return "Boss" end
    if identity:find("zombie",1,true) or U.containsAny(identity, CONST.knownZombieTokens) then
        return U.containsAny(identity, CONST.eliteTokens) and "Elite" or "Mob"
    end
    if species~="" then return U.containsAny(identity,CONST.eliteTokens) and "Elite" or "Mob" end
    -- Some ordinary wildlife (notably horses) can stream before Walls attaches
    -- species metadata. A conservative name + creature-rig fallback keeps them
    -- targetable without classifying arbitrary scenery/models as mobs.
    if U.containsAny(identity,CONST.wildlifeNameTokens)
        and (U.hasCreatureRig(model) or
            (U.creatureViewAncestor(model) and model:FindFirstChildWhichIsA("BasePart",true))
            or (U.explicitWolfName(model.Name)
                and model:FindFirstChildWhichIsA("BasePart",true)))
        then return "Mob" end
    if hostileAttr == true and (U.getHealthObject(model) or npcAttr) then return "Mob" end
    if (tags:find("hostile",1,true) or tags:find("enemy",1,true) or tags:find("animal",1,true)
        or tags:find("wildlife",1,true) or tags:find("npc",1,true) or tags:find("creature",1,true))
        and (U.getHealthObject(model) or npcAttr) then return "Mob" end
    if npcAttr == true then return U.containsAny(identity, CONST.eliteTokens) and "Elite" or "Mob" end
    -- Numeric/server wildlife can already be present when the hub starts, after the
    -- one-shot AnimalEvent that named it. A strongly shaped animated creature rig
    -- is therefore valid PvE evidence even when species metadata is no longer replayed.
    if U.strongCreatureRig(model) then return U.containsAny(identity,CONST.eliteTokens) and "Elite" or "Mob" end
    -- Late-streamed numeric creatures in a verified view container are living
    -- models even if their species event/metadata has not yet reached this client.
    if U.creatureViewAncestor(model)
        and (U.directEntityId(model) or U.hasCreatureRig(model)
            or U.containsAny(model.Name,CONST.knownZombieTokens)
            or U.containsAny(model.Name,CONST.wildlifeNameTokens))
        and model:FindFirstChildWhichIsA("BasePart",true) then
        return U.containsAny(identity,CONST.eliteTokens) and "Elite" or "Mob"
    end
    return nil
end
hub.classifyModel = U.classifyModel

function U.potentialNPC(model)
    if not model or not model:IsA("Model") or not model:IsDescendantOf(Workspace) then return false end
    local liveCamera=Workspace.CurrentCamera
    if liveCamera and model:IsDescendantOf(liveCamera) then return false end
    if U.playerCharacterAncestor(model) or U.ownedCreature(model)
        or not U.alive(model) then return false end
    local n=model.Name:lower()
    if U.containsAny(n,CONST.knownZombieTokens) or U.containsAny(n,CONST.bossTokens) then return true end
    if U.containsAny(n,CONST.wildlifeNameTokens) and (
        U.hasCreatureRig(model) or
        (U.creatureViewAncestor(model)
            and model:FindFirstChildWhichIsA("BasePart",true))
        or (U.explicitWolfName(model.Name)
            and model:FindFirstChildWhichIsA("BasePart",true))) then return true end
    -- Animated doors/windows are not animals without an anatomical rig.
    if model:FindFirstChildOfClass("Humanoid")
        or (model:FindFirstChildOfClass("AnimationController")
            and U.strongCreatureRig(model)) then return true end
    if U.creatureViewAncestor(model)
        and (U.directEntityId(model) or U.hasCreatureRig(model)
            or U.containsAny(n,CONST.wildlifeNameTokens)
            or U.containsAny(n,CONST.knownZombieTokens))
        and model:FindFirstChildWhichIsA("BasePart",true) then return true end
    local id=U.modelEntityId(model)
    if id and hub.wildlifeSpeciesById[id] then return true end
    if U.modelSpecies(model) then return true end
    for _,name in ipairs({"Hostile","Enemy","Aggressive","NPC","Mob","IsNPC","Boss","IsBoss"}) do
        if model:GetAttribute(name)~=nil then return true end
        local value=model:FindFirstChild(name)
        if value and value:IsA("BoolValue") then return true end
    end
    local tagged=false
    pcall(function()
        for _,tag in ipairs(CollectionService:GetTags(model)) do
            local low=tag:lower()
            if low:find("zombie",1,true) or low:find("npc",1,true) or low:find("mob",1,true)
                or low:find("enemy",1,true) or low:find("hostile",1,true) or low:find("animal",1,true)
                or low:find("wildlife",1,true) then tagged=true break end
        end
    end)
    return tagged
end
function U.refreshCombatModel(model)
    if not model or not model.Parent then
        hub.combatCandidates[model]=nil
        hub.combatTargets[model]=nil
        hub.trackedWorld[model]=nil
        return
    end
    -- If a wildlife-like model is later reparented under an avatar, discard
    -- cached NPC identities. Never remove the avatar's actual player ESP.
    if U.playerCharacterAncestor(model) then
        if not U.playerFromCharacter(model) then
            hub.combatCandidates[model]=nil
            hub.combatTargets[model]=nil
            local old=hub.trackedWorld[model]
            if old=="Boss" or old=="Elite" or old=="Mob" then
                hub.trackedWorld[model]=nil
                destroyObject(hub.highlights[model])
                destroyObject(hub.tags[model])
                hub.highlights[model]=nil
                hub.tags[model]=nil
            end
        end
        return
    end
    if not U.alive(model) then
        U.markDead(model,"combat refresh death")
        return
    end
    if not U.potentialNPC(model) then return end
    U.watchDeathModel(model)
    if not U.alive(model) then return end
    hub.combatCandidates[model]=true
    local cat=U.classifyModel(model)
    if cat=="Boss" or cat=="Elite" or cat=="Mob" then
        U.registryUpsert(model,cat,nil,"combat-refresh")
        hub.combatTargets[model]=cat
        -- Keep hostile ESP in sync even when species/hostility metadata streams
        -- in after the model itself was first inserted into Workspace.
        hub.trackedWorld[model]=cat
    else
        hub.combatTargets[model]=nil
        local old=hub.trackedWorld[model]
        if old=="Boss" or old=="Elite" or old=="Mob" then
            hub.trackedWorld[model]=nil
            destroyObject(hub.highlights[model])
            hub.highlights[model]=nil
            destroyObject(hub.tags[model])
            hub.tags[model]=nil
        end
    end
end

-- AnimalEvent metadata can arrive after the model. Process IDs in batches and
-- reclassify the matching streamed model, so late species data never leaves a
-- permanent hole in aim/ESP discovery.
task.spawn(function()
    while hub.active do
        if next(hub.pendingWildlifeIds) then
            local t=now()
            local unresolved={}
            for key,record in pairs(hub.pendingWildlifeIds) do
                if type(record)~="table" then
                    record={attempts=0,nextCheck=t,expires=t+2}
                    hub.pendingWildlifeIds[key]=record
                end
                if t>=(tonumber(record.expires) or 0) then
                    hub.pendingWildlifeIds[key]=nil
                elseif t>=(tonumber(record.nextCheck) or 0) then
                    local found=Workspace:FindFirstChild(key,true)
                    local model=found and (found:IsA("Model") and found or found:FindFirstAncestorOfClass("Model"))
                    if model then
                        U.refreshCombatModel(model)
                        hub.pendingWildlifeIds[key]=nil
                    else
                        record.attempts=(tonumber(record.attempts) or 0)+1
                        record.nextCheck=t+math.min(0.35+record.attempts*0.20,1.35)
                        unresolved[key]=true
                    end
                end
            end
            if next(unresolved) and U.deferBroadWorldScan() then
                hub.streamingGuard.broadScansDeferred+=1
            end
            if next(unresolved) and t>=(hub.runtime.nextWildlifeBroadScanAt or 0)
                and not U.deferBroadWorldScan() then
                hub.runtime.nextWildlifeBroadScanAt=t+2.8
                local scanned=0
                for _,d in ipairs(Workspace:GetDescendants()) do
                    if d:IsA("Model") then
                        local id=U.modelEntityId(d)
                        if id and unresolved[id] then
                            U.refreshCombatModel(d)
                            hub.pendingWildlifeIds[id]=nil
                            unresolved[id]=nil
                            if not next(unresolved) then break end
                        end
                    end
                    scanned+=1
                    if scanned%1200==0 then task.wait() end
                end
            end
        end
        task.wait(0.30)
    end
end)

-- Prefer the game's player-facing wildlife name instead of internal names like
-- EliteBull/ZombieSpear. Pinned Billboard labels are strongest, followed by
-- explicit metadata/species, then a cleaned internal fallback.
local displayNames=setmetatable({}, {__mode="k"})
function U.cleanDisplayText(value)
    if type(value)~="string" then return nil end
    local s=value:gsub("^%s+",""):gsub("%s+$","")
    if s=="" or #s>60 then return nil end
    if s:match("^%d+[%s%.]*$") or s:lower():find("stud",1,true) then return nil end
    return s
end
function U.humanizeName(value)
    local s=tostring(value or "")
    s=s:gsub("_"," "):gsub("%-"," ")
    s=s:gsub("(%l)(%u)","%1 %2")
    s=s:gsub("(%a)(%d)","%1 %2"):gsub("(%d)(%a)","%1 %2")
    s=s:gsub("%s+"," "):gsub("^%s+",""):gsub("%s+$","")
    return s
end
function U.explicitDisplayName(model)
    local node=model
    for _=1,3 do
        if not node or node==Workspace then break end
        for _,name in ipairs(CONST.displayAttrNames) do
            local v=U.cleanDisplayText(node:GetAttribute(name))
            if v then return v end
            local child=node:FindFirstChild(name)
            if child and child:IsA("StringValue") then
                v=U.cleanDisplayText(child.Value)
                if v then return v end
            end
        end
        node=node.Parent
    end
end
function U.billboardModel(gui)
    if not gui:IsA("BillboardGui") then return nil end
    local adornee=gui.Adornee
    if not adornee then return nil end
    if adornee:IsA("Model") then return adornee end
    return adornee:FindFirstAncestorOfClass("Model")
end
local pinnedBillboards=setmetatable({}, {__mode="k"})
function U.registerPinnedBillboard(obj)
    if obj and obj:IsA("BillboardGui") then pinnedBillboards[obj]=true end
end
function U.inspectPinnedBillboard(gui)
    if not gui or not gui.Parent then pinnedBillboards[gui]=nil return end
    local model=U.billboardModel(gui)
    if not model or not model:IsDescendantOf(Workspace) or not U.potentialNPC(model) then return end
    local context=(gui.Name.." "..(gui.Parent and gui.Parent.Name or "")):lower()
    local best
    for _,d in ipairs(gui:GetDescendants()) do
        if d:IsA("TextLabel") or d:IsA("TextButton") then
            local txt=U.cleanDisplayText(d.Text)
            if txt and not txt:find("HP",1,true) and not txt:find("%",1,true) then
                local low=txt:lower()
                local useful=context:find("pin",1,true) or context:find("track",1,true)
                    or context:find("marker",1,true) or context:find("animal",1,true)
                    or context:find("wild",1,true) or low:find("bull",1,true)
                    or low:find("zombie",1,true) or low:find("deer",1,true)
                    or low:find("horse",1,true) or low:find("cow",1,true)
                if useful and (not best or #txt>#best) then best=txt end
            end
        end
    end
    if best then displayNames[model]=best end
end
function U.refreshPinnedDisplayNames()
    for gui,_ in pairs(pinnedBillboards) do U.inspectPinnedBillboard(gui) end
end
local playerGuiForNames=LocalPlayer:FindFirstChildOfClass("PlayerGui")
if playerGuiForNames then
    for _,d in ipairs(playerGuiForNames:GetDescendants()) do U.registerPinnedBillboard(d) end
    connect(playerGuiForNames.DescendantAdded,U.registerPinnedBillboard)
end
local displayNameCache=setmetatable({}, {__mode="k"})
function U.creatureDisplayName(model)
    if not model then return "Unknown" end
    local t=now()
    local pinned=displayNames[model]
    if pinned then
        displayNameCache[model]={value=pinned,strong=true,expires=t+30}
        return pinned
    end
    local cached=displayNameCache[model]
    -- Even strong names must expire, so streaming a species rename cannot
    -- leave a stale animal/elite label for the remainder of a long session.
    if cached and cached.expires>t then return cached.value end
    local explicit=U.explicitDisplayName(model)
    if explicit then
        displayNameCache[model]={value=explicit,strong=true,expires=t+30}
        return explicit
    end
    local species=U.modelSpecies(model)
    if species and species~="" then
        local value=U.humanizeName(species)
        displayNameCache[model]={value=value,strong=true,expires=t+30}
        return value
    end
    local value=U.humanizeName(model.Name)
    -- Internal/fallback names are intentionally short-lived so a streamed
    -- player-facing label can replace them as soon as Walls exposes it.
    displayNameCache[model]={value=value,strong=false,expires=t+1.25}
    return value
end
hub.creatureDisplayName=U.creatureDisplayName

function U.creatureRigModels(model)
    local out={}
    local seen={}
    local function add(m,allowPlayerCharacter)
        if m and m:IsA("Model") and not seen[m] and m:IsDescendantOf(Workspace)
            and (allowPlayerCharacter or not Players:GetPlayerFromCharacter(m)) then
            seen[m]=true
            out[#out+1]=m
        end
    end
    -- The direct model may legitimately be our character or another player.
    -- Only the outer-wrapper search excludes player characters.
    add(model,true)
    local node=model and model.Parent
    local modelLevels=0
    while node and node~=Workspace and modelLevels<3 do
        if node:IsA("Model") then
            modelLevels+=1
            local low=node.Name:lower()
            local id=U.modelEntityId(node)
            local species=U.modelSpecies(node)
            if id or species or U.containsAny(low,CONST.knownZombieTokens) or U.containsAny(low,CONST.wildlifeNameTokens)
                or U.strongCreatureRig(node) then
                add(node,false)
            end
        end
        node=node.Parent
    end
    return out
end

-- Only atypical player rigs need this fallback; avoid re-traversing large
-- inventories/armour trees on each high-frequency visual refresh.
local playerBodyRootCache=setmetatable({}, {__mode="k"})
function U.getRoot(model)
    if not model then return nil end
    if Players:GetPlayerFromCharacter(model) then
        -- Never substitute a helmet or accessory handle for a player body.
        for _,name in ipairs({"HumanoidRootPart","UpperTorso","Torso","LowerTorso","Head"}) do
            local part=model:FindFirstChild(name)
            if part and part:IsA("BasePart") then return part end
        end
        for _,part in ipairs(model:GetChildren()) do
            if part:IsA("BasePart") then return part end
        end
        -- Some Walls avatars stream their native rig into a nested wrapper.
        -- Do not confuse helmet/accessory handles with body parts.
        for _,name in ipairs({"HumanoidRootPart","UpperTorso","Torso","LowerTorso","Head"}) do
            local nested=model:FindFirstChild(name,true)
            if nested and nested:IsA("BasePart")
                and not nested:FindFirstAncestorOfClass("Accessory")
                and not nested:FindFirstAncestorOfClass("Tool") then
                return nested
            end
        end
        -- Final fallback for custom rigs that visibly replicate physical body
        -- parts but have no native named root. Never anchor an accessory or
        -- equipped tool, and throttle negative scans while parts stream in.
        local cached=playerBodyRootCache[model]
        if cached and cached.part and cached.part.Parent
            and cached.part:IsDescendantOf(model) then return cached.part end
        if cached and now()<(cached.nextScan or 0) then return nil end
        local best,bestScore=nil,-math.huge
        local queue={model}
        local cursor,visited=1,0
        -- BFS over body wrappers instead of truncating the first 320
        -- descendants, which were often entirely helmets and accessories.
        while cursor<=#queue and visited<560 do
            local node=queue[cursor]
            cursor+=1
            for _,child in ipairs(node:GetChildren()) do
                visited+=1
                if visited>560 then break end
                local name=child.Name:lower()
                local cosmetic=name:find("armor",1,true) or name:find("armour",1,true)
                    or name:find("helmet",1,true) or name:find("vest",1,true)
                    or name:find("weapon",1,true)
                if child:IsA("Model") or child:IsA("Folder") then
                    if not cosmetic then queue[#queue+1]=child end
                elseif child:IsA("BasePart") and child.Size.Magnitude>0.08
                    and not cosmetic then
                    local score=(name:find("root",1,true) and 100
                        or name:find("body",1,true) and 90
                        or name:find("chest",1,true) and 80
                        or name:find("head",1,true) and 70
                        or name:find("torso",1,true) and 70
                        or name:find("leg",1,true) and 60
                        or name:find("arm",1,true) and 60
                        or 15)+math.min(child.Size.Magnitude,30)*0.05
                    if score>bestScore then best,bestScore=child,score end
                end
            end
        end
        playerBodyRootCache[model]={part=best,nextScan=now()+0.40}
        return best
    end
    local rigs=U.creatureRigModels(model)
    for _,m in ipairs(rigs) do
        local root=m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("UpperTorso")
            or m:FindFirstChild("Torso") or m:FindFirstChild("Root") or m:FindFirstChild("RootPart")
            or m.PrimaryPart
        if root and root:IsA("BasePart") then return root end
    end
    for _,m in ipairs(rigs) do
        local any=m:FindFirstChildWhichIsA("BasePart",true)
        if any then return any end
    end
end
function U.partUsable(part)
    if not part or not part:IsA("BasePart") or part.Transparency>=1 or part.Size.Magnitude<=0.08 then return false end
    if part:FindFirstAncestorOfClass("Tool") or part:FindFirstAncestorOfClass("Accessory") then return false end
    return true
end
function U.namedHeadPart(model)
    -- Always prioritise the actual native player Head over nested armour/helmet
    -- models that may themselves contain a part named Head.
    if Players:GetPlayerFromCharacter(model) then
        local nativeHead=model:FindFirstChild("Head")
        if nativeHead and nativeHead:IsA("BasePart") and nativeHead.Size.Magnitude>0.08 then
            return nativeHead,"Head"
        end
    end
    for _,name in ipairs(CONST.headStrongNames) do
        local part=model:FindFirstChild(name,true)
        -- A transparent named Head/Skull can still be the game's real hit part.
        -- Accept strong anatomical names unless they belong to equipment.
        if part and part:IsA("BasePart") and part.Size.Magnitude>0.08
            and not part:FindFirstAncestorOfClass("Tool")
            and not part:FindFirstAncestorOfClass("Accessory") then
            return part,name
        end
    end
    local best,bestScore
    for _,d in ipairs(model:GetDescendants()) do
        if U.partUsable(d) then
            local low=d.Name:lower()
            local rejected=U.containsAny(low,CONST.headRejectTokens)
            if not rejected and U.containsAny(low,CONST.headNameTokens) then
                local score=100
                if low=="head" then score=1000
                elseif low:find("skull",1,true) then score=900
                elseif low:find("face",1,true) then score=820
                elseif low:find("muzzle",1,true) or low:find("snout",1,true) then score=760
                elseif low:find("cranium",1,true) then score=720 end
                score+=math.min(d.Size.Magnitude,8)
                if not bestScore or score>bestScore then best,bestScore=d,score end
            end
        end
    end
    if best then return best,best.Name end
end
function U.inferredHeadPart(model)
    local root=U.getRoot(model)
    if not root then return nil end
    local best,bestScore
    local rootCF=root.CFrame
    for _,p in ipairs(model:GetDescendants()) do
        if U.partUsable(p) and p~=root then
            local low=p.Name:lower()
            if not U.containsAny(low,CONST.headRejectTokens) then
                local lp=rootCF:PointToObjectSpace(p.Position)
                -- Roblox forward is -Z. Favor forward + upper anatomy, while
                -- penalizing tiny decorative pieces and obvious extremities.
                local score=(-lp.Z)*1.15 + lp.Y*0.72 + math.min(p.Size.Magnitude,5)*0.08
                if not bestScore or score>bestScore then best,bestScore=p,score end
            end
        end
    end
    return best
end
local headAimCache=setmetatable({}, {__mode="k"})
function U.cachedHeadStillValid(model,cached)
    if not cached or not cached.part or not cached.part.Parent
        or not cached.part:IsA("BasePart") or cached.part.Size.Magnitude<=0.08 then return false end
    -- A real named Head can be transparent because Walls owns an invisible hit
    -- volume. Cache it just as reliably as an opaque part; inferred head parts
    -- still need normal visual/assembly checks to reject accessories and props.
    if cached.named then
        if cached.part:FindFirstAncestorOfClass("Tool")
            or cached.part:FindFirstAncestorOfClass("Accessory") then return false end
    elseif not U.partUsable(cached.part) then return false end
    if Players:GetPlayerFromCharacter(model) then
        local nativeHead=model:FindFirstChild("Head")
        if nativeHead and nativeHead:IsA("BasePart") and cached.part~=nativeHead then return false end
    end
    for _,rig in ipairs(U.creatureRigModels(model)) do
        if cached.part:IsDescendantOf(rig) then return true end
    end
    return false
end
function U.resolveHeadAim(model)
    local cached=headAimCache[model]
    if U.cachedHeadStillValid(model,cached) then
        local lift=cached.named and math.clamp(cached.part.Size.Y*0.08,0,0.35)
            or math.clamp(cached.part.Size.Y*0.12,0.05,0.45)
        return cached.part.Position+cached.part.CFrame.UpVector*lift,cached.part,cached.label,cached.named
    end

    local rigs=U.creatureRigModels(model)
    for _,rig in ipairs(rigs) do
        local named,label=U.namedHeadPart(rig)
        if named then
            headAimCache[model]={part=named,label=label or "Head",named=true}
            local lift=math.clamp(named.Size.Y*0.08,0,0.35)
            return named.Position+named.CFrame.UpVector*lift,named,label or "Head",true
        end
    end
    for _,rig in ipairs(rigs) do
        local inferred=U.inferredHeadPart(rig)
        if inferred then
            headAimCache[model]={part=inferred,label="Upper head",named=false}
            local lift=math.clamp(inferred.Size.Y*0.12,0.05,0.45)
            return inferred.Position+inferred.CFrame.UpVector*lift,inferred,"Upper head",false
        end
    end

    local root=U.getRoot(model)
    if not root then return nil,nil,"none",false end
    local boundsModel=rigs[#rigs] or model
    local cf,size=boundsModel:GetBoundingBox()
    local point=cf.Position + root.CFrame.UpVector*(size.Y*0.20) + root.CFrame.LookVector*(size.Z*0.24)
    return point,root,"Head point",false
end

function U.categoryPriority(category)
    if category=="EnemyPlayer" then return -85 end
    if category=="Boss" then return -70 end
    if category=="Elite" then return -35 end
    if category=="Mob" then return 0 end
    return 1000
end
function U.modeAllows(category)
    local mode=cfg.combat.targetMode
    if mode=="Players" then return category=="EnemyPlayer" end
    if mode=="PvE" then return category=="Boss" or category=="Elite" or category=="Mob" end
    return category=="EnemyPlayer" or category=="Boss" or category=="Elite" or category=="Mob"
end

function U.creatureModelDistance(inner,outer,maxLevels)
    if not inner or not outer then return nil end
    local node=inner
    local modelLevels=0
    for _=1,10 do
        if not node or node==Workspace then break end
        if node==outer then return modelLevels end
        node=node.Parent
        if node and node:IsA("Model") then
            modelLevels+=1
            if modelLevels>(maxLevels or 3) then break end
        end
    end
end

function U.sameCreatureAssembly(hitInstance,targetModel)
    if not hitInstance or not targetModel then return false end
    if hitInstance:IsDescendantOf(targetModel) then return true end

    local hitModel=hitInstance:IsA("Model") and hitInstance or hitInstance:FindFirstAncestorOfClass("Model")
    if not hitModel then return false end
    if hitModel==targetModel then return true end

    -- Walls frequently nests a numeric/server entity model inside a rendered
    -- zombie rig (or the reverse). Accept only a very short model ancestry
    -- relationship so the target's own wrapper/body cannot occlude its head,
    -- while unrelated zombies and world geometry still block normally.
    local upFromTarget=U.creatureModelDistance(targetModel,hitModel,3)
    if upFromTarget~=nil then return true end
    local upFromHit=U.creatureModelDistance(hitModel,targetModel,3)
    if upFromHit~=nil then return true end

    -- Last conservative check: matching server entity IDs on nested wrappers.
    local targetId=U.modelEntityId(targetModel)
    local hitId=U.modelEntityId(hitModel)
    if targetId and hitId and targetId==hitId then return true end
    return false
end

function U.pointVisible(origin,point,targetModel)
    local own=LocalPlayer.Character
    local delta=point-origin
    if delta.Magnitude<0.01 then return true end
    local params=RaycastParams.new()
    params.FilterType=Enum.RaycastFilterType.Exclude
    params.IgnoreWater=true
    -- Walls renders first-person equipment through its own camera/viewmodel stack
    -- rather than standard Roblox Tools. Ignore both our character and the
    -- current camera subtree so local arms/weapons cannot falsely occlude a target.
    local ignore={}
    if own then ignore[#ignore+1]=own end
    local liveCamera=Workspace.CurrentCamera
    if liveCamera then ignore[#ignore+1]=liveCamera end
    -- In the wolf's over-the-shoulder view the camera can sit BEHIND the mount.
    -- Ignore only the player's own identified mount, never unrelated animals
    -- or opaque world cover, when testing visibility to a target.
    local mounted=U.mountedAimContext and U.mountedAimContext()
    if mounted and mounted.active and mounted.model and mounted.model.Parent then
        ignore[#ignore+1]=mounted.model
    end
    params.FilterDescendantsInstances=ignore
    for _=1,4 do
        local hit=Workspace:Raycast(origin,delta,params)
        if not hit then return true end
        if U.sameCreatureAssembly(hit.Instance,targetModel) then return true end
        local blocker=hit.Instance
        -- Ignore only invisible, non-collidable helper/trigger geometry. Solid or
        -- visible world cover still blocks acquisition normally.
        if blocker and blocker:IsA("BasePart") and blocker.Transparency>=0.95
            and blocker.CanCollide==false then
            ignore[#ignore+1]=blocker
            params.FilterDescendantsInstances=ignore
        else
            return false
        end
    end
    return false
end

-- Pure scheduling rules: nearby threats remain on the independent 0.70s
-- rescue loop; only lower-priority wide discovery backs off under load.
function U.viewScanInterval(candidateCount,frameMs)
    if candidateCount>=4 then return 0.68 end
    return frameMs>32 and 0.34 or 0.24
end
function U.outerScanEvery(frameMs)
    return frameMs>32 and 3 or 2
end
local function collectTargets(forceFresh)
    local t=now()
    local perf=hub.performance
    local fullScanStart=t
    local cache=hub.runtime.targetDiscoveryCache
    if not forceFresh and cache and type(cache.list)=="table" and t<(tonumber(cache.expires) or 0) then
        hub.aimDiagnostics.discoveryCandidates=#cache.list
        return cache.list
    end
    local list,seen,seenRoots={}, {}, {}
    local function add(model,category,player)
        if not model or seen[model] or not model.Parent or not U.alive(model) then return end
        if category~="EnemyPlayer" and U.corpseEvidence(model) then return end
        if category=="EnemyPlayer" and (not player or player.Character~=model or isFriendly(player)) then return end
        if not (category=="EnemyPlayer" or category=="Boss" or category=="Elite" or category=="Mob") then return end
        if category~="EnemyPlayer" and
            (U.playerCharacterAncestor(model) or U.ownedCreature(model)) then return end
        local root=U.getRoot(model)
        if root and seenRoots[root] then
            seen[model]=true
            return
        end
        seen[model]=true
        if root then seenRoots[root]=true end
        U.registryUpsert(model,category,player,"aim-discovery")
        list[#list+1]={model=model,category=category,player=player}
    end
    for _,player in ipairs(Players:GetPlayers()) do
        if player~=LocalPlayer and not isFriendly(player) then add(player.Character,"EnemyPlayer",player) end
    end
    -- The shared registry is now the first aim-discovery source. Legacy
    -- caches below remain a compatibility fallback for late replication.
    for model,record in pairs(hub.entityRegistry.records) do
        if record and record.state=="alive" then
            if record.userId then
                local owner=Players:GetPlayerByUserId(record.userId)
                if owner and owner~=LocalPlayer and not isFriendly(owner)
                    and owner.Character==model then add(model,"EnemyPlayer",owner) end
            else
                add(model,record.category,nil)
            end
        end
    end
    for model,category in pairs(hub.combatTargets) do add(model,category,nil) end
    -- Re-check candidates live. This closes the streaming race where metadata changed
    -- after insertion but before the slower background refresh loop saw the model.
    -- Negative candidates are rate-limited so decorative streamed models cannot
    -- force a full classification/descendant scan on every rendered aim frame.
    for model,_ in pairs(hub.combatCandidates) do
        if model and model.Parent and not seen[model] then
            local category=hub.combatTargets[model]
            local due=hub.runtime.candidateClassifyDue[model] or 0
            if not category and t>=due then
                category=U.classifyModel(model)
                hub.runtime.candidateClassifyDue[model]=t+0.35
            end
            if category=="Boss" or category=="Elite" or category=="Mob" then
                hub.combatTargets[model]=category
                add(model,category,nil)
            end
        end
    end
    -- World tracking is a second source so aim does not silently fail just because
    -- a streamed hostile has not reached the combat cache yet.
    for model,category in pairs(hub.trackedWorld) do
        if category=="Boss" or category=="Elite" or category=="Mob" then add(model,category,nil) end
    end

    hub._nearbyDiscovery=hub._nearbyDiscovery or setmetatable({}, {__mode="k"})

    -- Prefer Walls' real streamed creature view containers. Live v4.1.42 evidence
    -- shows ordinary wildlife under Workspace.WildlifeViews; this path is cheaper
    -- and more complete than a broad physics query, and it also tolerates late
    -- species metadata because strong creature rigs can be promoted conservatively.
    if t-(hub._lastViewContainerRefreshAt or 0)>=2.0 or type(hub._viewContainerCache)~="table" then
        hub._lastViewContainerRefreshAt=t
        hub._viewContainerCache={}
        for _,container in ipairs(Workspace:GetChildren()) do
            local low=container.Name:lower()
            local looksLikeViews=(low:find("view",1,true)~=nil)
                and (low:find("wild",1,true) or low:find("animal",1,true)
                    or low:find("creature",1,true) or low:find("zombie",1,true)
                    or low:find("npc",1,true) or low:find("mob",1,true)
                    or low:find("enemy",1,true))
            if looksLikeViews and (container:IsA("Folder") or container:IsA("Model")) then
                hub._viewContainerCache[#hub._viewContainerCache+1]=container
                if #hub._viewContainerCache>=12 then break end
            end
        end
    end
    -- Once the shared registry has multiple confirmed targets, scan full view
    -- containers less often. Nearby rescue still runs independently.
    local viewScanInterval=U.deferBroadWorldScan() and 1.1
        or U.viewScanInterval(#list,perf.avgFrameMs)
    if t-(hub._lastViewContainerScanAt or 0)>=viewScanInterval then
        hub._lastViewContainerScanAt=t
        local containers=0
        local childrenSeen=0
        for _,container in ipairs(hub._viewContainerCache or {}) do
            if container and container.Parent then
                containers+=1
                for _,model in ipairs(container:GetChildren()) do
                    childrenSeen+=1
                    if childrenSeen>320 then break end
                    if model:IsA("Model") and not U.ownedCreature(model)
                        and U.alive(model) then
                        local category=U.classifyModel(model)
                        if not category and U.strongCreatureRig(model) then category="Mob" end
                        if category=="Boss" or category=="Elite" or category=="Mob" then
                            hub.combatCandidates[model]=true
                            hub.combatTargets[model]=category
                            hub.trackedWorld[model]=category
                            hub._nearbyDiscovery[model]=t+1.5
                            add(model,category,nil)
                        end
                    end
                end
                if childrenSeen>320 then break end
            end
        end
        hub.aimDiagnostics.viewContainers=containers
        hub.aimDiagnostics.viewChildren=childrenSeen
    end

    -- Spatial safety net for places/encounters that do not use a recognised view
    -- container. Run it less often, and only when the normal/container paths are
    -- sparse, so dense maps do not spend every few frames at the overlap-part cap.
    local proximityInterval=U.deferBroadWorldScan() and 2.0 or 0.70
    if #list<4 and t-(hub._lastProximityScanAt or 0)>=proximityInterval then
        hub._lastProximityScanAt=t
        local own=LocalPlayer.Character
        local ownRoot=own and U.getRoot(own)
        if ownRoot then
            local params=OverlapParams.new()
            params.FilterType=Enum.RaycastFilterType.Exclude
            params.FilterDescendantsInstances=own and {own} or {}
            params.MaxParts=U.deferBroadWorldScan() and 120 or 360
            local ok,parts=pcall(function()
                return Workspace:GetPartBoundsInRadius(
                    ownRoot.Position,
                    math.min(cfg.combat.maxDistance,420),
                    params
                )
            end)
            if ok and type(parts)=="table" then
                hub.aimDiagnostics.proximityParts=#parts
                for _,part in ipairs(parts) do
                    local model=part:FindFirstAncestorOfClass("Model")
                    local levels=0
                    while model and model~=Workspace and levels<4 do
                        levels+=1
                        local player=Players:GetPlayerFromCharacter(model)
                        if player then
                            if player~=LocalPlayer and not isFriendly(player) then
                                add(model,"EnemyPlayer",player)
                            end
                            break
                        end
                        if not U.ownedCreature(model) and U.alive(model)
                            and (U.potentialNPC(model) or U.strongCreatureRig(model)) then
                            local category=U.classifyModel(model)
                            if not category and U.strongCreatureRig(model) then category="Mob" end
                            if category=="Boss" or category=="Elite" or category=="Mob" then
                                hub.combatCandidates[model]=true
                                hub.combatTargets[model]=category
                                hub._nearbyDiscovery[model]=t+1.5
                                add(model,category,nil)
                                break
                            end
                        end
                        local parent=model.Parent
                        model=parent and (parent:IsA("Model") and parent or parent:FindFirstAncestorOfClass("Model")) or nil
                    end
                end
            end
        end
    end
    for model,expires in pairs(hub._nearbyDiscovery) do
        if model and model.Parent and expires>t then
            local category=hub.combatTargets[model] or U.classifyModel(model)
            if category=="Boss" or category=="Elite" or category=="Mob" then add(model,category,nil) end
        else
            hub._nearbyDiscovery[model]=nil
        end
    end
    hub.aimDiagnostics.discoveryCandidates=#list
    local elapsedMs=math.max(0,(now()-fullScanStart)*1000)
    perf.discoveryCalls+=1
    perf.discoveryAvgMs=perf.discoveryAvgMs*0.86+elapsedMs*0.14
    perf.discoveryMaxMs=math.max(perf.discoveryMaxMs,elapsedMs)
    if cache then
        cache.list=list
        -- Target membership can refresh at 10 Hz while head position and the
        -- already-selected target are still tracked every render frame.
        cache.expires=t+0.10
    end
    return list
end

local function currentOrigin()
    Camera=Workspace.CurrentCamera or Camera
    local char=LocalPlayer.Character
    local root=char and U.getRoot(char)
    return Camera and Camera.CFrame.Position or (root and root.Position)
end

-- The VIP wolf's Ctrl view is a game camera, not the hub freecam. Walls can
-- offset its Scriptable camera while CameraMode remains LockFirstPerson, so
-- detect the ACTUAL camera/head separation instead of relying on CameraMode.
-- Cache the result; never inspect the Workspace on every render frame.
function U.mountedAimContext()
    local t=now()
    local char=LocalPlayer.Character
    local camera=Workspace.CurrentCamera
    local ctrl=UserInputService:IsKeyDown(Enum.KeyCode.LeftControl)
    local cached=hub.runtime.mountedAimContext
    if cached and cached.character==char and cached.camera==camera
        and cached.ctrl==ctrl and cached.expires>t then return cached end
    local head=char and (char:FindFirstChild("Head") or U.getRoot(char))
    local root=char and U.getRoot(char)
    local hum=char and char:FindFirstChildOfClass("Humanoid")
    local separation=(camera and head) and (camera.CFrame.Position-head.Position).Magnitude or 0
    -- Ctrl may toggle or transition the native mount camera. Measure the real
    -- head/camera offset: do not require that Ctrl remains held every frame.
    local thirdPerson=separation>3.1 and cfg.camera.freeView~=true
    local mountModel=nil
    if thirdPerson and hum and hum.SeatPart then
        mountModel=hum.SeatPart:FindFirstAncestorOfClass("Model")
    end
    if thirdPerson and not mountModel and camera and camera.CameraSubject
        and not camera.CameraSubject:IsDescendantOf(char or Workspace) then
        mountModel=camera.CameraSubject:FindFirstAncestorOfClass("Model")
    end
    if thirdPerson and not mountModel and root then
        local params=OverlapParams.new()
        params.FilterType=Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances={char}
        params.MaxParts=90
        local ok,parts=pcall(function()
            return Workspace:GetPartBoundsInRadius(root.Position,9,params)
        end)
        if ok and type(parts)=="table" then
            local seen={}
            for _,part in ipairs(parts) do
                local node=part:FindFirstAncestorOfClass("Model")
                for _=1,3 do
                    if not node or seen[node] then break end
                    seen[node]=true
                    local name=node.Name:lower()
                    if name:find("wolf",1,true) or name:find("mount",1,true)
                        or name:find("horse",1,true) then
                        local linked=root.AssemblyRootPart~=nil and part.AssemblyRootPart==root.AssemblyRootPart
                        if U.ownedCreature(node) or linked
                            or (hum and hum.Sit and (part.Position-root.Position).Magnitude<5) then
                            mountModel=node
                            break
                        end
                    end
                    if node.Parent and node.Parent:IsA("Model") then
                        node=node.Parent
                    else
                        node=node.Parent and node.Parent:FindFirstAncestorOfClass("Model") or nil
                    end
                end
                if mountModel then break end
            end
        end
    end
    local info={
        active=thirdPerson,model=mountModel,character=char,camera=camera,ctrl=ctrl,
        origin=head and head.Position or (root and root.Position),separation=separation,
        expires=t+0.24
    }
    hub.runtime.mountedAimContext=info
    return info
end
hub.mountedAimContext=U.mountedAimContext

-- Walls' equipped bow wrapper is often generically named. These are the stable
-- descendant clues exposed by the first-person viewmodel while a bow is drawn.
local function objectMatchesTokens(obj,tokens)
    if typeof(obj)~="Instance" then return false end
    local n=obj.Name:lower()
    for _,token in ipairs(tokens) do
        if n:find(token,1,true) then return true end
    end
    return false
end
local function descendantMatchesTokens(obj,tokens)
    if typeof(obj)~="Instance" then return false end
    local t=now()
    local objectCache=hub.runtime.descendantTokenCache[obj]
    local cached=objectCache and objectCache[tokens]
    if cached and cached.expires>t then return cached.value end
    local matched=false
    for _,d in ipairs(obj:GetDescendants()) do
        if objectMatchesTokens(d,tokens) then matched=true break end
    end
    if not objectCache then
        objectCache=setmetatable({}, {__mode="k"})
        hub.runtime.descendantTokenCache[obj]=objectCache
    end
    objectCache[tokens]={value=matched,expires=t+0.22}
    return matched
end
local function itemIdentity(obj)
    if typeof(obj)~="Instance" then return "" end
    local out={obj.Name}
    for _,name in ipairs({"Item","ItemName","Weapon","WeaponName","Type","WeaponType"}) do
        local v=obj:GetAttribute(name)
        if type(v)=="string" and v~="" then out[#out+1]=v end
    end
    return table.concat(out," "):lower()
end
-- Building hammer/repair equipment uses native Walls input. Treat it as a
-- utility, never a ranged weapon merely because shared viewmodels contain
-- generic bullet/arrow asset names.
local repairToolTokens={"hammer","repair","build tool","buildtool","construction","builder","upgrade tool"}
function U.isBuildRepairObject(obj)
    if typeof(obj)~="Instance" then return false end
    local identity=itemIdentity(obj)
    return U.containsAny(identity,repairToolTokens)
        and not U.containsAny(identity,CONST.specificFirearmTokens)
end
function U.isThrowingSpearObject(obj)
    if typeof(obj)~="Instance" then return false end
    local identity=itemIdentity(obj)
    -- Never misclassify a named hostile zombie/decoration as held equipment.
    if U.containsAny(identity,{"zombiespear","speartrap","spear trap"}) then return false end
    if U.containsAny(identity,CONST.throwableSpearTokens) then return true end
    return descendantMatchesTokens(obj,CONST.throwableSpearTokens)
end
local function isRangedWeaponObject(obj)
    if typeof(obj)~="Instance" then return false end
    local t=now()
    local cached=hub.runtime.rangedEvidenceCache[obj]
    if cached and cached.expires>t then return cached.value end
    local identity=itemIdentity(obj)
    if U.isBuildRepairObject(obj) then
        hub.runtime.rangedEvidenceCache[obj]={value=false,expires=t+0.2}
        return false
    end
    -- A confirmed sniper/pistol/bow Tool can contain harmless parts such as
    -- Hammer/Blade named by the game's asset author. Never let those internal
    -- names override a strongly identified equipped ranged weapon.
    local directRanged=U.containsAny(identity,CONST.gunWeaponTokens)
        or U.containsAny(identity,CONST.bowWeaponTokens)
        or U.containsAny(identity,CONST.throwableSpearTokens)
    local melee=U.containsAny(identity,CONST.obviousMeleeTokens)
        or (not directRanged and descendantMatchesTokens(obj,CONST.obviousMeleeTokens))
    if melee then
        hub.runtime.rangedEvidenceCache[obj]={value=false,expires=t+0.18}
        return false
    end
    local ranged=false
    if U.containsAny(identity,CONST.bowWeaponTokens) or U.containsAny(identity,CONST.gunWeaponTokens)
        or U.isThrowingSpearObject(obj)
        or descendantMatchesTokens(obj,CONST.bowWeaponTokens) or descendantMatchesTokens(obj,CONST.bowViewmodelTokens)
        or descendantMatchesTokens(obj,CONST.gunWeaponTokens) then
        ranged=true
    end
    if not ranged then
        for _,name in ipairs({"IsRanged","Ranged"}) do
            if obj:GetAttribute(name)==true then ranged=true break end
        end
    end
    if not ranged then
        for _,name in ipairs({"ProjectileSpeed","ProjectileVelocity","BulletSpeed","ArrowSpeed","MuzzleVelocity"}) do
            local v=obj:GetAttribute(name)
            if type(v)=="number" and v>0 then ranged=true break end
        end
    end
    hub.runtime.rangedEvidenceCache[obj]={value=ranged,expires=t+0.18}
    return ranged
end
function U.actualRangedWeaponModel(obj)
    if typeof(obj)~="Instance" then return obj end
    local n=obj.Name:lower()
    if n~="viewmodel" and n~="view model" and n~="arms" then return obj end
    -- An active scoped firearm can share a viewmodel wrapper with bow/arrow
    -- cosmetics or stale equipment. Select the strongest explicit named item,
    -- not whichever child happens to come first.
    local best,bestScore=nil,0
    local checked=0
    for _,child in ipairs(obj:GetDescendants()) do
        checked+=1
        if checked>180 then break end
        if (child:IsA("Model") or child:IsA("Folder") or child:IsA("Tool"))
            and child~=obj and child.Name:lower()~="arms" then
            local identity=itemIdentity(child)
            local score=U.containsAny(identity,CONST.specificFirearmTokens) and 100
                or (U.containsAny(identity,CONST.bowWeaponTokens) and 88)
                or (U.containsAny(identity,CONST.throwableSpearTokens) and 84)
                or (U.containsAny(identity,CONST.bowViewmodelTokens) and 20)
                or 0
            if score>bestScore then best,bestScore=child,score end
        end
    end
    return best or obj
end
function hub.rememberEquippedObject(obj,char,cam,t)
    obj=U.actualRangedWeaponModel(obj)
    hub.runtime.equippedObjectCache.object=obj
    hub.runtime.equippedObjectCache.character=char
    hub.runtime.equippedObjectCache.camera=cam
    hub.runtime.equippedObjectCache.expires=t+0.10
    return obj
end
local function equippedAimObject()
    local char=LocalPlayer.Character
    if not char then return nil end
    local cam=Workspace.CurrentCamera
    local t=now()
    if hub.runtime.equippedObjectCache.character==char and hub.runtime.equippedObjectCache.camera==cam
        and hub.runtime.equippedObjectCache.expires>t
        and (not hub.runtime.equippedObjectCache.object or hub.runtime.equippedObjectCache.object.Parent) then
        return hub.runtime.equippedObjectCache.object
    end

    -- Compatibility path for games/places that still expose a conventional Tool.
    -- Never accept an arbitrary Tool here: food, healing items and utilities often
    -- use RMB too, and treating them as weapons makes normal use trigger aim.
    for _,child in ipairs(char:GetChildren()) do
        if child:IsA("Tool") and isRangedWeaponObject(child) then return hub.rememberEquippedObject(child,char,cam,t) end
    end

    -- CurrentCamera is the authoritative active first-person viewmodel in Walls.
    -- Check it before character-worn models, which can include holstered bows,
    -- arrows or decorative gear while a sniper is actually equipped.
    if cam then
        for _,child in ipairs(cam:GetChildren()) do
            if (child:IsA("Model") or child:IsA("Folder"))
                and (isRangedWeaponObject(child)
                    or descendantMatchesTokens(child,CONST.bowViewmodelTokens)
                    or descendantMatchesTokens(child,CONST.gunWeaponTokens)) then
                local actual=U.actualRangedWeaponModel(child)
                if isRangedWeaponObject(actual) then
                    return hub.rememberEquippedObject(actual,char,cam,t)
                end
            end
        end
        for _,d in ipairs(cam:GetDescendants()) do
            if (d:IsA("Model") or d:IsA("Folder"))
                and isRangedWeaponObject(d) then
                local actual=U.actualRangedWeaponModel(d)
                if isRangedWeaponObject(actual) then
                    return hub.rememberEquippedObject(actual,char,cam,t)
                end
            end
        end
    end

    -- Native third-person/wolf mode can temporarily remove the camera viewmodel.
    -- Fall back to character equipment only when no active camera weapon exists.
    for _,child in ipairs(char:GetChildren()) do
        if (child:IsA("Model") or child:IsA("Folder"))
            and (isRangedWeaponObject(child) or descendantMatchesTokens(child,CONST.bowWeaponTokens)
                or descendantMatchesTokens(child,CONST.throwableSpearTokens)
                or descendantMatchesTokens(child,CONST.gunWeaponTokens)) then
            return hub.rememberEquippedObject(child,char,cam,t)
        end
    end

    -- Unknown equipment stays paused. This is deliberate: an unidentified item may
    -- be food or a utility that also uses RMB, so combat input must never guess.
    return hub.rememberEquippedObject(nil,char,cam,t)
end

local nonRangedUseTokens={
    "hammer","repair","build tool","buildtool","construction","builder","upgrade tool",
    "food","eat","edible","consume","consumable","drink","water","canteen","bottle",
    "meat","steak","berry","berries","apple","bread","fish","soup","stew","ration",
    "bandage","medkit","medicine","heal","healing","potion","antidote","torch","lantern"
}
local function isNonRangedUseObject(obj)
    if typeof(obj)~="Instance" then return false end
    if U.isBuildRepairObject(obj) then return true end
    if isRangedWeaponObject(obj) then return false end
    local identity=itemIdentity(obj)
    if U.containsAny(identity,nonRangedUseTokens) then return true end
    for _,name in ipairs({"Consumable","IsConsumable","Edible","IsEdible","Food","IsFood","Drink","IsDrink","Healing","IsHealing"}) do
        if obj:GetAttribute(name)==true then return true end
    end
    for _,name in ipairs({"Use","UseAction","Action","ActionType","ItemType","Category"}) do
        local value=obj:GetAttribute(name)
        if type(value)=="string" and U.containsAny(value,nonRangedUseTokens) then return true end
    end
    return false
end
local function heldNonRangedUseObject()
    local char=LocalPlayer.Character
    if char then
        for _,child in ipairs(char:GetChildren()) do
            if child:IsA("Tool") and not isRangedWeaponObject(child) then
                return child
            end
            if (child:IsA("Model") or child:IsA("Folder")) and isNonRangedUseObject(child) then
                return child
            end
        end
    end
    local cam=Workspace.CurrentCamera
    if cam then
        local viewmodel=cam:FindFirstChild("Viewmodel") or cam:FindFirstChild("ViewModel")
        if viewmodel then
            if U.isBuildRepairObject(viewmodel) then return viewmodel end
            for _,child in ipairs(viewmodel:GetChildren()) do
                if isNonRangedUseObject(child) then return child end
                -- Hammer meshes can be nested under cosmetic folders. Only
                -- consider named Tool/Model/Folder assets, never a firearm's
                -- internal BasePart named Hammer.
                for _,sub in ipairs(child:GetChildren()) do
                    if (sub:IsA("Tool") or sub:IsA("Model") or sub:IsA("Folder"))
                        and U.isBuildRepairObject(sub) then return sub end
                end
            end
        end
    end
end
hub.heldNonRangedUseObject=heldNonRangedUseObject

local function isObviousMelee(obj)
    if typeof(obj)~="Instance" then return false end
    local identity=itemIdentity(obj)
    return U.containsAny(identity,CONST.obviousMeleeTokens) or descendantMatchesTokens(obj,CONST.obviousMeleeTokens)
end

local function worldPositionOf(obj)
    if not obj then return nil end
    if obj:IsA("Attachment") then return obj.WorldPosition end
    if obj:IsA("BasePart") then return obj.Position end
    return nil
end
local function projectileLaunchOrigin(obj)
    if typeof(obj)~="Instance" then return nil,nil end
    for _,name in ipairs(CONST.launchPointNames) do
        local found=obj:FindFirstChild(name,true)
        local point=worldPositionOf(found)
        if point then return point,found end
    end
    local best,bestScore
    for _,d in ipairs(obj:GetDescendants()) do
        if d:IsA("Attachment") or d:IsA("BasePart") then
            local low=d.Name:lower()
            local score=U.containsAny(low,CONST.launchPointTokens) and 100 or 0
            if d:IsA("Attachment") then score+=12 end
            if low=="muzzle" or low=="firepoint" or low=="shootpoint" then score+=50 end
            if score>0 and (not bestScore or score>bestScore) then best,bestScore=d,score end
        end
    end
    return worldPositionOf(best),best
end

local function numberFromObject(obj,names)
    local cursor=obj
    for _=1,3 do
        if not cursor then break end
        for _,name in ipairs(names) do
            local value=cursor:GetAttribute(name)
            if type(value)=="number" and value>0 then return value end
            local child=cursor:FindFirstChild(name)
            if child and (child:IsA("NumberValue") or child:IsA("IntValue")) and child.Value>0 then return child.Value end
        end
        cursor=cursor.Parent
    end
end
local weaponProfileCache=setmetatable({}, {__mode="k"})

-- v4.1.26 adaptive ballistics: learn Walls' real launched projectile during ordinary
-- gameplay. Measurements stay in memory only; no diagnostics, exports, remotes, or decompile.
local learnedBallistics={}
local ballisticLearnWindow={untilAt=0,releasedAt=0,origin=nil,look=nil,key=nil,kind=nil,sequence=0}
-- Keep weapon-specific trajectory measurements across reconnects without
-- mixing spear, bow or crossbow models. The new schema quarantines previously
-- unverified bow gravity measurements, which could persist large arc errors.
local BALLISTIC_SCHEMA=2
function U.isBowProjectileKind(kind)
    return kind=="bow" or kind=="longbow" or kind=="crossbow"
end
-- Strict shot-kind evidence: a nearby spear, firearm round, or cosmetic part
-- must not teach the local bow a wildly inaccurate muzzle speed/arc.
function U.projectileSampleMatchesKind(kind,partAndParentName)
    local n=tostring(partAndParentName or ""):lower()
    if U.isBowProjectileKind(kind) then
        if U.containsAny(n,{"spear","javelin","bullet","pellet","rocket","shell","grenade"}) then
            return false
        end
        return U.containsAny(n,{"arrow","bolt","dart","projectile"})
    end
    if kind=="spear" then
        if U.containsAny(n,{"arrow","bolt","bullet","pellet","rocket","shell"}) then
            return false
        end
        return U.containsAny(n,{"spear","javelin","projectile"})
    end
    return false
end
-- Dynamic provisional gravity for a bow not yet backed by multiple reliable
-- arrow flights. The old fixed 18% was far too flat at medium/long range.
function U.projectileGravityFraction(profile,distance)
    if not profile or profile.gravityMeasured==true or profile.projectile~=true then
        return 1
    end
    if U.isBowProjectileKind(profile.kind) then
        local d=tonumber(distance) or 0
        return 0.48+0.28*math.clamp((d-35)/240,0,1)
    end
    return 0.18
end
function U.saveBallistics()
    if not hub.capability.persistence or type(writefile)~="function" then return end
    local records={}
    local count=0
    for key,record in pairs(learnedBallistics) do
        if type(key)=="string" and #key<=180 and type(record)=="table"
            and (key:find("^spear") or key:find("^bow") or key:find("^longbow")
                or key:find("^crossbow")) and count<36 then
            local speed=tonumber(record.speed)
            if speed and speed>=45 and speed<=4000 then
                records[key]={
                    speed=speed,gravity=tonumber(record.gravity),
                    releaseDelay=tonumber(record.releaseDelay),
                    samples=math.clamp(tonumber(record.samples) or 1,1,200),
                    gravitySamples=math.clamp(tonumber(record.gravitySamples) or 0,0,200),
                    delaySamples=math.clamp(tonumber(record.delaySamples) or 0,0,200)
                }
                count+=1
            end
        end
    end
    local ok=pcall(function()
        writefile(settingsFolder.."/Walls-Ballistics.json",
            HttpService:JSONEncode({schema=BALLISTIC_SCHEMA,records=records}))
    end)
    hub.runtime.ballisticsPersisted=ok
end
function U.loadBallistics()
    if not hub.capability.persistence or type(readfile)~="function"
        or type(isfile)~="function" then return end
    pcall(function()
        local path=settingsFolder.."/Walls-Ballistics.json"
        if not isfile(path) then return end
        local raw=readfile(path)
        if type(raw)~="string" or #raw>28000 then return end
        local decoded=HttpService:JSONDecode(raw)
        if type(decoded)~="table" or (decoded.schema~=1 and decoded.schema~=BALLISTIC_SCHEMA)
            or type(decoded.records)~="table" then return end
        local count=0
        for key,record in pairs(decoded.records) do
            if count>=36 then break end
            local legacyBow=decoded.schema==1 and type(key)=="string"
                and (key:find("^bow") or key:find("^longbow") or key:find("^crossbow"))
            if not legacyBow and type(key)=="string" and #key<=180 and type(record)=="table"
                and (key:find("^spear") or key:find("^bow")
                    or key:find("^longbow") or key:find("^crossbow")) then
                local speed=tonumber(record.speed)
                local gravity=tonumber(record.gravity)
                if speed and speed>=45 and speed<=4000 then
                    if gravity and (gravity<Workspace.Gravity*0.08
                        or gravity>Workspace.Gravity*1.6) then gravity=nil end
                    learnedBallistics[key]={
                        speed=speed,gravity=gravity,
                        releaseDelay=math.clamp(tonumber(record.releaseDelay) or 0,0,0.22),
                        samples=math.clamp(tonumber(record.samples) or 1,1,200),
                        gravitySamples=math.clamp(tonumber(record.gravitySamples) or 0,0,200),
                        delaySamples=math.clamp(tonumber(record.delaySamples) or 0,0,200),
                        updatedAt=now()
                    }
                    count+=1
                end
            end
        end
        hub.runtime.ballisticsRestored=count
    end)
end
U.loadBallistics()
local function ballisticKey(obj,kind)
    local generic=tostring(kind or "projectile")
    local id=typeof(obj)=="Instance" and itemIdentity(obj) or ""
    if id=="" then return generic end
    -- Keep calibration separated by projectile class as well as the visible item
    -- identity. Generic viewmodel wrapper names can otherwise mix a bow/crossbow.
    return generic.."|"..id
end
local function learnedProfileFor(obj,kind)
    local key=ballisticKey(obj,kind)
    local learned=learnedBallistics[key]
    if learned then return learned end
    -- Only unidentified weapons use a kind-wide profile. A newly equipped named
    -- bow must earn its own calibration instead of inheriting another bow's arc.
    local generic=tostring(kind or "projectile")
    if key==generic then return learnedBallistics[generic] end
    return nil
end
local function rememberBallistics(key,kind,speed,gravity,releaseDelay)
    speed=tonumber(speed)
    gravity=tonumber(gravity)
    releaseDelay=tonumber(releaseDelay)
    if not speed or speed<(kind=="spear" and 45 or 90) or speed>4000 then return end
    if U.isBowProjectileKind(kind) then
        -- Camera decorations and non-arrow effects can report very high
        -- velocities that are valid physical values but invalid bow samples.
        if speed>1150 then return end
        if gravity and (gravity<Workspace.Gravity*0.22
            or gravity>Workspace.Gravity*1.30) then gravity=nil end
    elseif gravity and (gravity<Workspace.Gravity*0.08
        or gravity>Workspace.Gravity*1.6) then
        gravity=nil
    end
    if releaseDelay and (releaseDelay<0 or releaseDelay>0.22) then releaseDelay=nil end
    local generic=tostring(kind or "projectile")
    local old=learnedBallistics[key]
    if old and tonumber(old.speed) then
        local ratio=speed/math.max(old.speed,1)
        local low=(tonumber(old.samples) or 0)>=2 and 0.58 or 0.48
        local high=(tonumber(old.samples) or 0)>=2 and 1.72 or 2.08
        if ratio<low or ratio>high then return end
    end
    if gravity and old and tonumber(old.gravity) and old.gravity>1 then
        local gravityRatio=gravity/old.gravity
        if gravityRatio<0.48 or gravityRatio>1.95 then gravity=nil end
    end

    local n=(old and tonumber(old.samples) or 0)+1
    local blend=math.clamp(1/n,0.18,1)

    local priorGravitySamples=old and tonumber(old.gravitySamples) or 0
    if priorGravitySamples<=0 and old and tonumber(old.gravity) then priorGravitySamples=1 end
    local gravitySamples=priorGravitySamples+(gravity and 1 or 0)
    local gravityBlend=gravity and math.clamp(1/math.max(gravitySamples,1),0.18,1) or 0

    local priorDelaySamples=old and tonumber(old.delaySamples) or 0
    if priorDelaySamples<=0 and old and tonumber(old.releaseDelay) then priorDelaySamples=1 end
    local delaySamples=priorDelaySamples+(releaseDelay and 1 or 0)
    local delayBlend=releaseDelay and math.clamp(1/math.max(delaySamples,1),0.18,1) or 0

    local learned={
        speed=old and (old.speed+(speed-old.speed)*blend) or speed,
        gravity=gravity and (old and old.gravity and (old.gravity+(gravity-old.gravity)*gravityBlend) or gravity) or (old and old.gravity),
        releaseDelay=releaseDelay and (old and old.releaseDelay and (old.releaseDelay+(releaseDelay-old.releaseDelay)*delayBlend) or releaseDelay) or (old and old.releaseDelay),
        samples=n,
        gravitySamples=gravitySamples,
        delaySamples=delaySamples,
        updatedAt=now(),
    }
    learnedBallistics[key]=learned
    if key==generic then learnedBallistics[generic]=learned end
    table.clear(weaponProfileCache)
    hub.learnedBallistics=learnedBallistics
    -- A short debounce prevents a disk write on each observed projectile.
    if not hub.runtime.ballisticsSavePending then
        hub.runtime.ballisticsSavePending=true
        task.delay(5,function()
            hub.runtime.ballisticsSavePending=false
            if hub.active then U.saveBallistics() end
        end)
    end
end

local function inspectLaunchedPart(part)
    if not hub.active or not part or not part:IsA("BasePart") then return end
    local observedAt=now()
    local window=ballisticLearnWindow
    if observedAt>window.untilAt or typeof(window.origin)~="Vector3" or typeof(window.look)~="Vector3" then return end
    local sequence=window.sequence
    if hub.runtime.observedProjectileParts[part]==sequence then return end
    hub.runtime.observedProjectileParts[part]=sequence
    local sample={
        untilAt=window.untilAt,releasedAt=window.releasedAt,origin=window.origin,look=window.look,
        key=window.key,kind=window.kind,sequence=sequence,
    }
    local observedDelay=(tonumber(sample.releasedAt) or 0)>0
        and math.clamp(observedAt-sample.releasedAt,0,0.30) or nil
    task.defer(function()
        if not hub.active or not part.Parent or now()>sample.untilAt then return end
        local probeStartPos=part.Position
        local probeStartAt=now()
        local pos0=probeStartPos
        local vel0=part.AssemblyLinearVelocity
        local lowName=(part.Name.." "..(part.Parent and part.Parent.Name or "")):lower()
        local projectileNamed=U.containsAny(lowName,{"arrow","bolt","projectile","bullet","dart","shot","javelin","spear"})
        if not U.projectileSampleMatchesKind(sample.kind,lowName) then return end
        -- A held spear moves with the player's hands but is NOT a thrown
        -- projectile. Never teach ballistics from our own character/viewmodel.
        if (LocalPlayer.Character and part:IsDescendantOf(LocalPlayer.Character))
            or (Workspace.CurrentCamera and part:IsDescendantOf(Workspace.CurrentCamera)) then return end
        local originLimit=projectileNamed and 30 or 18
        if (pos0-sample.origin).Magnitude>originLimit then return end
        local speed0=vel0.Magnitude
        local minSpeed=sample.kind=="spear" and 45
            or ((sample.kind=="bow" or sample.kind=="longbow" or sample.kind=="crossbow") and 105 or 90)

        -- Some Walls projectile instances are pooled or receive velocity a few
        -- frames after reparenting. Observe briefly instead of rejecting them on
        -- the first zero-velocity frame. Position delta also catches CFrame-driven
        -- projectiles whose AssemblyLinearVelocity is not populated immediately.
        for _=1,5 do
            if speed0>=minSpeed then break end
            RunService.Heartbeat:Wait()
            if not hub.active or not part.Parent or now()>sample.untilAt then return end
            local dtProbe=math.max(now()-probeStartAt,1/240)
            local positional=(part.Position-probeStartPos)/dtProbe
            local assemblyNow=part.AssemblyLinearVelocity
            if positional.Magnitude>assemblyNow.Magnitude then
                vel0=positional
                speed0=positional.Magnitude
            else
                vel0=assemblyNow
                speed0=assemblyNow.Magnitude
            end
        end
        if speed0<minSpeed then return end
        local alignment=vel0.Magnitude>0 and vel0.Unit:Dot(sample.look) or -1
        local minAlignment=projectileNamed and 0.55 or 0.72
        if alignment<minAlignment then return end
        local projectileRoot=part:FindFirstAncestorOfClass("Model") or part
        -- Walls may recycle projectile instances. Dedupe only within this launch
        -- sequence so a pooled arrow/bolt can contribute again on the next shot.
        if hub.runtime.observedProjectileRoots[projectileRoot]==sequence then return end
        hub.runtime.observedProjectileRoots[projectileRoot]=sequence
        local t0=now()
        local p0=part.Position
        local v0=part.AssemblyLinearVelocity
        task.wait(0.08)
        if not part.Parent then
            rememberBallistics(sample.key,sample.kind,speed0,nil,observedDelay)
            return
        end
        local dt=math.max(now()-t0,1/120)
        local p1=part.Position
        local v1=part.AssemblyLinearVelocity
        local travel=(p1-p0).Magnitude/dt
        local measuredSpeed=travel>60 and travel or speed0
        local measuredGravity=nil
        if v0.Magnitude>20 and v1.Magnitude>20 then
            local ay=(v1.Y-v0.Y)/dt
            if ay<0 then measuredGravity=math.clamp(-ay,0,Workspace.Gravity*2.5) end
        end
        rememberBallistics(sample.key,sample.kind,measuredSpeed,measuredGravity,observedDelay)
    end)
end
connect(Workspace.DescendantAdded,function(obj)
    if now()>ballisticLearnWindow.untilAt then return end
    if obj:IsA("BasePart") then
        inspectLaunchedPart(obj)
    elseif obj:IsA("Model") then
        task.defer(function()
            local p=obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart",true)
            if p then inspectLaunchedPart(p) end
        end)
    end
end)

-- Input/weapon profiles must be mutually exclusive. The invariant guard
-- protects both the rendering guide and the ballistic observer from a shared
-- viewmodel being classified simultaneously as a firearm and projectile.
function U.normalizeWeaponProfile(profile)
    if type(profile)~="table" then return profile,false end
    local corrected=false
    if profile.kind=="utility" then
        if profile.firearm or profile.projectile or profile.direct then corrected=true end
        profile.firearm=false
        profile.projectile=false
        profile.direct=false
        profile.gravity=0
    elseif profile.firearm==true then
        if profile.projectile or profile.direct~=true or profile.gravity~=0
            or profile.kind~="firearm" then corrected=true end
        profile.kind="firearm"
        profile.projectile=false
        profile.direct=true
        profile.gravity=0
    elseif profile.projectile==true then
        if profile.direct then corrected=true end
        profile.direct=false
    end
    return profile,corrected
end
local function weaponProfile(preferred)
    local obj=preferred
    if obj and U.isBuildRepairObject(obj) then
        return {object=obj,name=obj.Name,kind="utility",speed=nil,
            gravity=0,projectile=false,firearm=false,direct=false,
            maxTime=0,trackGain=1,releaseDelay=0,calibrated=false,
            calibrationSamples=0,gravityMeasured=false}
    end
    if not obj then
        return {
            object=nil,name="",kind="unknown",speed=nil,gravity=0,projectile=false,firearm=false,
            maxTime=0,trackGain=1,releaseDelay=0,calibrated=false,calibrationSamples=0,gravityMeasured=false
        }
    end
    local t=now()
    local cached=weaponProfileCache[obj]
    if cached and cached.expires>t and (obj.Parent or hub.aimReleaseCommit==true) then return cached.profile end
    local name=obj.Name
    local low=itemIdentity(obj)
    local speed=numberFromObject(obj,CONST.speedAttrs)
    local gravity=numberFromObject(obj,CONST.gravityAttrs)
    local explicitFirearm=U.containsAny(low,CONST.specificFirearmTokens) or descendantMatchesTokens(obj,CONST.specificFirearmTokens)
    local isCrossbow=not explicitFirearm and (low:find("crossbow",1,true)~=nil or descendantMatchesTokens(obj,{"crossbow"}))
    local isLongbow=not explicitFirearm and (low:find("longbow",1,true)~=nil or descendantMatchesTokens(obj,{"longbow"}))
    local isBow=(not explicitFirearm) and (not isCrossbow) and (not isLongbow)
        and (U.containsAny(low,CONST.bowWeaponTokens) or descendantMatchesTokens(obj,CONST.bowWeaponTokens)
            or U.containsAny(low,CONST.bowViewmodelTokens) or descendantMatchesTokens(obj,CONST.bowViewmodelTokens))
    local isSpear=not explicitFirearm and not isCrossbow and not isLongbow and not isBow
        and U.isThrowingSpearObject(obj)
    local firearm=explicitFirearm or ((not isBow) and (not isSpear)
        and (U.containsAny(low,CONST.gunWeaponTokens) or descendantMatchesTokens(obj,CONST.gunWeaponTokens)))
    local kind="unknown"
    if firearm then kind="firearm"
    elseif isCrossbow then kind="crossbow"
    elseif isLongbow then kind="longbow"
    elseif isBow then kind="bow"
    elseif isSpear then kind="spear" end
    if not speed then
        if isCrossbow then speed=360
        elseif isLongbow then speed=305
        elseif isBow and low:find("blowgun",1,true) then speed=220
        elseif isBow then speed=270
        elseif isSpear then speed=145 -- provisional only; learn real throw from launched spear
        elseif firearm then speed=1700 end
    end
    if not gravity then
        if isCrossbow then gravity=Workspace.Gravity*0.46
        elseif isLongbow then gravity=Workspace.Gravity*0.53
        elseif isBow then gravity=Workspace.Gravity*0.58
        elseif isSpear then gravity=Workspace.Gravity*0.90 -- independently learned arc
        else gravity=0 end
    end
    -- Firearms must never enter ballistic bow/spear aiming or show its lead icon.
    local projectile=(not firearm) and (isCrossbow or isLongbow or isBow or isSpear)
    local releaseDelay=isCrossbow and 0.035 or (isLongbow and 0.065 or (isBow and 0.085 or (isSpear and 0.10 or 0)))
    local learned=projectile and learnedProfileFor(obj,kind) or nil
    local calibrationSamples=learned and math.max(tonumber(learned.samples) or 0,0) or 0
    local gravitySamples=learned and math.max(tonumber(learned.gravitySamples) or 0,0) or 0
    local calibrated=calibrationSamples>=2
    -- Full drop compensation requires two independent gravity observations, not
    -- merely two speed samples with one inherited/noisy vertical measurement.
    local gravityMeasured=gravitySamples>=2 and tonumber(learned and learned.gravity)~=nil
    if learned then
        if tonumber(learned.speed) and learned.speed>1 then speed=learned.speed end
        -- One observed frame is enough to improve launch speed, but not enough to
        -- trust a vertical acceleration sample. Requiring a second launch prevents
        -- replication jitter from turning a bow estimate into a sky-high lock.
        if gravityMeasured then gravity=learned.gravity end
        if tonumber(learned.releaseDelay) then releaseDelay=math.clamp(learned.releaseDelay,0,0.30) end
    end
    local maxTime=firearm and 0.65 or (isSpear and 2.40 or (isCrossbow and 3.0 or (isLongbow and 3.6 or 4.0)))
    local trackGain=firearm and 1.12 or (isSpear and 1.0 or (isCrossbow and 1.04 or 0.98))
    local profile={
        object=obj,name=name,kind=kind,speed=speed,gravity=gravity or 0,
        projectile=projectile,firearm=firearm,direct=firearm,maxTime=maxTime,trackGain=trackGain,
        releaseDelay=releaseDelay,calibrated=calibrated,calibrationSamples=calibrationSamples,
        gravitySamples=gravitySamples,gravityMeasured=gravityMeasured
    }
    local corrected
    profile,corrected=U.normalizeWeaponProfile(profile)
    if corrected then hub.weaponProfileCorrections+=1 end
    weaponProfileCache[obj]={profile=profile,expires=t+0.75}
    return profile
end

local function weaponDisplayName(obj,profile)
    if typeof(obj)~="Instance" then return "UNKNOWN" end
    local identity=itemIdentity(obj)
    local function has(tokens)
        return U.containsAny(identity,tokens) or descendantMatchesTokens(obj,tokens)
    end
    if has({"flintlock","flint lock"}) then return "FLINTLOCK PISTOL" end
    if has({"crossbow"}) then return "CROSSBOW" end
    if has({"longbow"}) then return "LONGBOW" end
    if has({"blowgun"}) then return "BLOWGUN" end
    if has({"shotgun"}) then return "SHOTGUN" end
    if has({"revolver"}) then return "REVOLVER" end
    if has({"pistol"}) then return "PISTOL" end
    if has({"spear","javelin"}) then return "THROWING SPEAR" end
    if has({"musket"}) then return "MUSKET" end
    if has({"sniper"}) then return "CONSTRUCT SNIPER" end
    if has({"rifle"}) then return "RIFLE" end
    if has({"carbine"}) then return "CARBINE" end
    if has({"smg"}) then return "SMG" end
    if profile and profile.kind=="bow" then return "BOW" end
    local raw=tostring(obj.Name or "UNKNOWN")
    if #raw>24 then raw=raw:sub(1,24) end
    return raw:upper()
end
hub.weaponDisplayName=weaponDisplayName

local motionCache=setmetatable({}, {__mode="k"})
-- Pure numeric motion rules shared by projectile lead and gun tracking.
-- Dot-product reversals cannot be predicted accurately with a long, stale lead.
function U.motionReversal2D(ax,az,bx,bz)
    ax=tonumber(ax) or 0
    az=tonumber(az) or 0
    bx=tonumber(bx) or 0
    bz=tonumber(bz) or 0
    local before=math.sqrt(ax*ax+az*az)
    local after=math.sqrt(bx*bx+bz*bz)
    if before<3 or after<3 then return false end
    return ax*bx+az*bz < -0.18*before*after
end
local function smoothedVelocity(part)
    if not part or not part:IsA("BasePart") then return Vector3.zero,Vector3.zero end
    local t=now()
    local position=part.Position
    local assembly=part.AssemblyLinearVelocity
    if assembly.Magnitude>220 then assembly=assembly.Unit*220 end
    local state=motionCache[part]
    if not state or t-state.t>0.35 then
        state={v=assembly,a=Vector3.zero,p=position,t=t,turnUntil=0}
    elseif t-state.t<1/300 and (position-state.p).Magnitude<0.005 then
        -- Aim selection and native trajectory tracking can request this twice
        -- in one frame. Do not manufacture acceleration from a near-zero dt.
        return state.v,state.a,t<(state.turnUntil or 0)
    else
        local dt=math.max(t-state.t,1/240)
        local positional=(position-state.p)/dt
        if positional.Magnitude>220 then positional=positional.Unit*220 end
        local raw
        if positional.Magnitude>3 and assembly.Magnitude<1 then
            raw=positional
        elseif positional.Magnitude>1 and assembly.Magnitude>1 then
            local alignment=positional.Unit:Dot(assembly.Unit)
            -- Remote AssemblyLinearVelocity can lag a sudden strafe reversal.
            -- Trust an actual, plausible position delta instead of continuing to
            -- extrapolate the old direction, but reject single-frame teleports.
            local credibleTurn=alignment< -0.24 and dt>=0.012 and dt<=0.14
                and positional.Magnitude>=5 and positional.Magnitude<=100
                and (position-state.p).Magnitude<=10
            local positionalWeight=credibleTurn and 0.78
                or (alignment>0.75 and 0.42 or (alignment>0.25 and 0.18 or 0))
            raw=assembly:Lerp(positional,positionalWeight)
        elseif positional.Magnitude>1 then
            raw=positional
        else
            raw=assembly
        end
        if raw.Magnitude>110 then raw=raw.Unit*110 end
        local reversed=U.motionReversal2D(state.v.X,state.v.Z,raw.X,raw.Z)
        local measuredA=(raw-state.v)/dt
        if measuredA.Magnitude>90 then measuredA=measuredA.Unit*90 end
        local blend=reversed and 0.84 or math.clamp(dt*8,0.16,0.56)
        if reversed then
            -- Abandon stale horizontal velocity quickly; do not extrapolate an
            -- estimated acceleration through unpredictable side-to-side dodges.
            state.turnUntil=t+0.17
            state.a=Vector3.zero
        else
            state.a=state.a:Lerp(measuredA,math.clamp(dt*3.2,0.08,0.28))
        end
        state.v=state.v:Lerp(raw,blend)
        state.p=position
        state.t=t
    end
    local horizontal=Vector3.new(state.v.X,0,state.v.Z)
    if horizontal.Magnitude>110 then horizontal=horizontal.Unit*110 end
    state.v=Vector3.new(horizontal.X,math.clamp(state.v.Y,-48,48),horizontal.Z)
    motionCache[part]=state
    return state.v,state.a,t<(state.turnUntil or 0)
end

local function interceptTime(relative,velocity,speed,fallback,maxTime)
    local a=velocity:Dot(velocity)-speed*speed
    local b=2*relative:Dot(velocity)
    local c=relative:Dot(relative)
    local t=nil
    if math.abs(a)<1e-5 then
        if math.abs(b)>1e-5 then
            local candidate=-c/b
            if candidate>0 then t=candidate end
        end
    else
        local disc=b*b-4*a*c
        if disc>=0 then
            local root=math.sqrt(disc)
            local t1=(-b-root)/(2*a)
            local t2=(-b+root)/(2*a)
            if t1>0 and t2>0 then t=math.min(t1,t2)
            elseif t1>0 then t=t1
            elseif t2>0 then t=t2 end
        end
    end
    return math.clamp(t or fallback,0,maxTime)
end

local function predictedAimPoint(basePoint,motionPart,launchOrigin,profile)
    if not cfg.combat.prediction or not profile or not profile.speed or profile.speed<=1 then return basePoint,true end
    local velocity,acceleration,turning=smoothedVelocity(motionPart)
    local scale=1.0
    local maxTime=math.max(tonumber(profile.maxTime) or 1.5,0.08)
    -- Acceleration is too noisy to extrapolate with t^2, but it is useful as a
    -- confidence signal. Rapid replication/animation changes gently reduce lead
    -- rather than throwing the intercept point around.
    local stability=math.clamp(1-(acceleration.Magnitude/320),0.72,1)
    if turning then stability=math.min(stability,0.58) end
    local leadVelocity=Vector3.new(
        velocity.X*stability,
        math.clamp(velocity.Y,-42,42)*math.max(stability,0.82),
        velocity.Z*stability
    )*scale
    -- Re-solve from current velocity every rendered frame. Root-part acceleration is
    -- extremely noisy on animated animals (landing, slopes and replication snaps),
    -- and the old t^2 term could amplify one vertical spike into a point in the sky.
    local leadAcceleration=Vector3.zero
    local launchDelay=profile.projectile and math.clamp(tonumber(profile.releaseDelay) or 0,0,0.18) or 0
    local directDistance=(basePoint-launchOrigin).Magnitude

    -- Point-blank mode: at very short range, full ballistic arc compensation is
    -- counterproductive and can throw the guide far above a target. Keep only the
    -- tiny amount of movement lead that can matter before impact.
    if profile.projectile and directDistance<=32 then
        local travel=math.clamp(directDistance/profile.speed,0,0.12)
        local lead=leadVelocity*travel
        local maxLead=math.max(1.5,directDistance*0.20)
        if lead.Magnitude>maxLead then lead=lead.Unit*maxLead end
        return basePoint+lead,true
    end

    local delayedBase=basePoint
        + leadVelocity*launchDelay
        + leadAcceleration*(0.5*launchDelay*launchDelay)
    local delayedVelocity=leadVelocity + leadAcceleration*launchDelay
    local relative=delayedBase-launchOrigin
    local fallback=relative.Magnitude/profile.speed
    local gravity=math.max(tonumber(profile.gravity) or 0,0)
    if profile.projectile and profile.gravityMeasured~=true then
        -- Before Walls has supplied two real projectile samples, retain just a
        -- conservative amount of drop compensation. Horizontal motion lead remains
        -- active, while an assumed gravity value cannot pull the camera off the head.
        gravity*=U.projectileGravityFraction(profile,directDistance)
    end

    if gravity<=0 then
        local travel=interceptTime(relative,delayedVelocity,profile.speed,fallback,maxTime)
        local predicted=delayedBase
        for _=1,4 do
            predicted=delayedBase + delayedVelocity*travel + leadAcceleration*(0.5*travel*travel)
            travel=math.clamp((predicted-launchOrigin).Magnitude/profile.speed,0,maxTime)
        end
        return predicted,true
    end

    local function compensatedDelta(t)
        return relative
            + delayedVelocity*t
            + leadAcceleration*(0.5*t*t)
            + Vector3.yAxis*(0.5*gravity*t*t)
    end
    local function residual(t)
        return compensatedDelta(t).Magnitude-profile.speed*t
    end

    local previousT=0
    local previousResidual=relative.Magnitude
    local low,high=nil,nil
    for i=1,40 do
        local t=maxTime*(i/40)
        local value=residual(t)
        if value<=0 and previousResidual>0 then
            low,high=previousT,t
            break
        end
        previousT=t
        previousResidual=value
    end
    if low then
        for _=1,16 do
            local mid=(low+high)*0.5
            if residual(mid)>0 then low=mid else high=mid end
        end
        return launchOrigin+compensatedDelta((low+high)*0.5),true
    end

    local travel=math.clamp(fallback,0,maxTime)
    return launchOrigin+compensatedDelta(travel),false
end

local function sanitizeProjectilePrediction(basePoint,predicted,launchOrigin,profile,motionPart)
    if typeof(predicted)~="Vector3" or typeof(basePoint)~="Vector3" then return basePoint,true end
    if not profile or profile.projectile~=true then return predicted,false end
    local distance=(basePoint-launchOrigin).Magnitude
    local offset=predicted-basePoint
    local horizontalOffset=Vector3.new(offset.X,0,offset.Z)
    local horizontal=horizontalOffset.Magnitude
    local calibrated=profile.calibrated==true and profile.gravityMeasured==true

    -- Provisional profiles stay tightly head-anchored. A measured profile is given
    -- enough room for a genuine long-range arc, but remains finite if the game emits
    -- a bad sample or the target teleports.
    local maxHorizontal=calibrated and math.max(12,distance*0.62) or math.max(5,distance*0.28)
    -- Uncalibrated bows still need enough upward room to counter their
    -- ballistic falloff. The old 4.5%-of-range cap discarded most correction.
    local maxUp=calibrated and math.max(14,distance*0.55)
        or math.max(4,distance*0.23)
    local maxDown=calibrated and math.max(10,distance*0.32) or math.max(3,distance*0.10)
    local bounded=false
    if horizontal>maxHorizontal and horizontal>0 then
        horizontalOffset=horizontalOffset.Unit*maxHorizontal
        bounded=true
    end
    local vertical=math.clamp(offset.Y,-maxDown,maxUp)
    if math.abs(vertical-offset.Y)>1e-3 then bounded=true end
    local safe=basePoint+horizontalOffset+Vector3.yAxis*vertical

    -- Final finite-distance guard. This is deliberately independent of calibration
    -- so a corrupt learned value can never create an unlimited camera excursion.
    local absoluteLimit=math.max(18,distance*0.90)
    local safeOffset=safe-basePoint
    if safeOffset.Magnitude>absoluteLimit then
        safe=basePoint+safeOffset.Unit*absoluteLimit
        bounded=true
    end
    return safe,bounded
end

-- A third-person mounted camera may free the native mouse pointer.
-- When it does, Walls can aim at that pointer rather than at screen centre.
-- Use the actual reticle coordinate only in that case; preserve the proven
-- locked-centre first-person/sniper path byte-for-byte.
function U.aimReticleCentre(mounted)
    local camera=Workspace.CurrentCamera
    local centre=camera and camera.ViewportSize*0.5 or Vector2.zero
    local pointerMode=mounted and mounted.active
        and UserInputService.MouseBehavior==Enum.MouseBehavior.Default
        and UserInputService.MouseIconEnabled
        and not UserInputService:GetFocusedTextBox()
    if pointerMode and camera then
        local mouse=UserInputService:GetMouseLocation()
        local inset=Vector2.zero
        pcall(function()
            local topLeft=GuiService:GetGuiInset()
            if typeof(topLeft)=="Vector2" then inset=topLeft end
        end)
        local pointer=mouse-inset
        if pointer.X>=0 and pointer.Y>=0
            and pointer.X<=camera.ViewportSize.X
            and pointer.Y<=camera.ViewportSize.Y then
            hub.aimDiagnostics.mountedAimPointer=true
            return pointer
        end
    end
    hub.aimDiagnostics.mountedAimPointer=false
    return centre
end

-- Narrow, viewport-scaled initial acquisition. Never widen merely because
-- a creature exists somewhere on-screen; retention gets a separate tolerance.
function U.combatAcquisitionRadius(height,scoped,retention,closeRange)
    local h=math.clamp(tonumber(height) or 720,200,2400)
    local radius=scoped and math.clamp(h*0.12,76,158)
        or math.clamp(h*0.18,105,238)
    if closeRange then radius*=1.28 end
    if retention then radius*=1.55 end
    return radius
end

-- Cheap broad-phase spatial screening. All player characters remain eligible;
-- the cap applies only to NPC precision checks. Never hide actual ESP here.
function U.shouldBroadPhaseAimNPC(distance,screenPixels,viewDepth,radius)
    local d=tonumber(distance) or math.huge
    if d<=42 then return true end
    if d==math.huge or d>5000 or (tonumber(viewDepth) or -1)<=0 then return false end
    return (tonumber(screenPixels) or math.huge)
        <=(tonumber(radius) or 150)+360
end

-- Pure reticle-intent rules. Covered players require tighter deliberate aim
-- than visible opponents; this avoids pulling toward distant ESP-only targets.
function U.firearmIntentRadius(screenHeight,scoped,covered)
    local h=math.max(tonumber(screenHeight) or 720,200)
    if covered then
        return scoped and math.clamp(h*0.026,18,30)
            or math.clamp(h*0.038,25,50)
    end
    return scoped and math.clamp(h*0.040,25,43)
        or math.clamp(h*0.055,37,76)
end
function U.shouldSwitchFirearmTarget(oldPixels,newPixels,oldVisible,newVisible,scoped)
    oldPixels=tonumber(oldPixels) or math.huge
    newPixels=tonumber(newPixels)
    if not newPixels or newPixels<0 then return false end
    if oldPixels==math.huge then return true end
    -- A newly exposed player right on the reticle beats a covered old lock,
    -- even when both bodies project nearly on top of each other.
    if not oldVisible and newVisible and newPixels<=(scoped and 18 or 30) then
        return true
    end
    local advantage=scoped and 12 or 19
    if oldVisible and not newVisible then advantage+=12 end
    return newPixels+advantage<oldPixels
end

local aimRuntime={lockedModel=nil,lockedCategory=nil,lockedPlayer=nil,lastVisibleAt=0,lockStartedAt=0,lastPoint=nil,lastPredictionOffset=nil,lastAppliedLook=nil,intentSwitchAt=0}
hub.aimDiagnostics={
    reason="IDLE",weapon="UNKNOWN",candidates=0,visible=0,blocked=0,range=0,fov=0,arc=0,
    invalid=0,dead=0,gone=0,behind=0,screen=0,selfOcclusionAccepted=0
}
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
    -- Scoped zoom can move the crosshair onto a human after RMB originally
    -- locked a wild animal. Keep the player's *visible* reticle intent separate
    -- from ordinary sticky target retention.
    local firearmPlayerIntent=profile.firearm==true and not mounted.active
    local scopedPeopleMode=firearmPlayerIntent
        and (scopedSniper or (tonumber(Camera.FieldOfView) or 70)<43)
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
        -- Never trust a stale hostile category or lock when a loot prompt/body
        -- is revealed after the original NPC classification.
        if category~="EnemyPlayer" and U.corpseEvidence(model) then return nil,"dead" end
        if not U.alive(model) then return nil,"dead" end
        if category=="EnemyPlayer" then
            player=player or Players:GetPlayerFromCharacter(model)
            if not player or player.Character~=model then return nil,"dead" end
        end
        if not U.modeAllows(category) then return nil,"invalid" end
        if category~="EnemyPlayer" and
            (U.playerCharacterAncestor(model) or U.ownedCreature(model)) then
            return nil,"own-mount"
        end
        if player and isFriendly(player) then return nil,"invalid" end
        if mounted.active and mounted.model and
            (model==mounted.model or model:IsDescendantOf(mounted.model)) then
            return nil,"invalid"
        end
        local root=U.getRoot(model)
        if not root then return nil,"invalid" end
        local distance=(root.Position-origin).Magnitude
        local maxDistance=cfg.combat.maxDistance*(retention and 1.12 or 1)
        -- Long-range scope acquisition applies only to replicated enemy players;
        -- preserve the configured ranges for animals, normal ADS and bows.
        if scopedPeopleMode and category=="EnemyPlayer" then
            maxDistance=math.max(maxDistance,5000)
        end
        if distance>maxDistance then return nil,"range" end
        local pointBlank=distance<=18
        local closeRange=distance<=40
        -- Cheap screen rejection BEFORE anatomy scanning or raycasts. Keep a
        -- generous root-to-head allowance for tall/moving rigs, and do not
        -- reject close attackers or a previously held target here.
        if not retention and not closeRange then
            local rootScreen=Camera:WorldToViewportPoint(root.Position)
            if rootScreen.Z<=0 then return nil,"screen" end
            local rootError=(Vector2.new(rootScreen.X,rootScreen.Y)-centre).Magnitude
            local broad=U.combatAcquisitionRadius(Camera.ViewportSize.Y,
                scopedPeopleMode,false,false)
            local anatomyAllowance=math.clamp(Camera.ViewportSize.Y*0.28,120,320)
            if rootError>broad+anatomyAllowance then return nil,"fov" end
        end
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
        if retention and scopedSniper and aimRuntime.lockedModel==model
            and tNow-(aimRuntime.lockStartedAt or 0)<=1.15 then
            -- A scope FOV change can push the head outside the viewport even
            -- while it remains directly ahead. Keep this single locked target
            -- within a bounded forward cone until the crosshair catches up.
            local offset=aimPoint-Camera.CFrame.Position
            if offset.Magnitude>0.01 and Camera.CFrame.LookVector:Dot(offset.Unit)>0.72 then
                scopedRecovery=true
            end
        end
        -- The historical radius=900 plus a half-screen floor could pull to
        -- unrelated players/animals. Retain the user's smaller custom limit,
        -- but cap default acquisition to a deliberate crosshair region.
        local desired=math.clamp(tonumber(cfg.combat.radius) or 900,18,2000)
        local radius=math.min(desired*(retention and 1.16 or 1),
            U.combatAcquisitionRadius(Camera.ViewportSize.Y,
                scopedPeopleMode,retention,closeRange))
        if not pointBlank and (not onScreen and not closeRange) and not scopedRecovery then
            return nil,"screen"
        end
        if not pointBlank and screenDist>radius and not scopedRecovery then
            return nil,"fov"
        end
        local visible=U.pointVisible(origin,aimPoint,model)
        local partialExposureBody=false
        -- Rifles should not aim into a wall just because a player's HEAD is
        -- obscured while the torso is exposed. Only accept an actually
        -- unobstructed body ray; re-check the head every subsequent frame.
        if not visible and profile.firearm and U.pointVisible(origin,fallback,model) then
            aimPoint=fallback
            aimPart=root
            headLabel="Exposed body"
            visible=true
            partialExposureBody=true
            local bodyScreen=Camera:WorldToViewportPoint(aimPoint)
            if bodyScreen.Z>0 then
                acquireScreen=bodyScreen
                screenDist=(Vector2.new(bodyScreen.X,bodyScreen.Y)-centre).Magnitude
            end
        elseif not visible and closeRange and U.pointVisible(origin,fallback,model) then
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
            scopedRecovery=scopedRecovery,partialExposureBody=partialExposureBody
        }
        -- This changes only camera acquisition, never the shot's ray or hit rules.
        -- Keep PvE line-of-sight behaviour intact; cover-prefire is player-only.
        local coverPrefire=category=="EnemyPlayer" and cfg.combat.prefireCover==true
        return candidate,visible and "visible" or (coverPrefire and "cover" or "occluded")
    end

    -- Evaluate player intention every firearm frame, including while a human
    -- is already locked. Do NOT make normal locks switch targets merely because
    -- another character exists on screen: require clear crosshair advantage.
    local visibleIntentRadius=U.firearmIntentRadius(Camera.ViewportSize.Y,scopedPeopleMode,false)
    local coveredIntentRadius=U.firearmIntentRadius(Camera.ViewportSize.Y,scopedPeopleMode,true)
    local function humanScreenPixels(model)
        if not model or not model.Parent then return math.huge end
        local root=U.getRoot(model)
        if not root then return math.huge end
        local pixels=math.huge
        local torso,onScreen=Camera:WorldToViewportPoint(root.Position)
        if onScreen and torso.Z>0 then
            pixels=(Vector2.new(torso.X,torso.Y)-centre).Magnitude
        end
        local head=model:FindFirstChild("Head")
        if head and head:IsA("BasePart") and head.Parent then
            local pos,visibleOnScreen=Camera:WorldToViewportPoint(head.Position)
            if visibleOnScreen and pos.Z>0 then
                pixels=math.min(pixels,(Vector2.new(pos.X,pos.Y)-centre).Magnitude)
            end
        end
        return pixels
    end
    local function focusedFirearmPlayer()
        if not firearmPlayerIntent or not U.modeAllows("EnemyPlayer") then
            return nil,nil,nil
        end
        local maxRange=scopedPeopleMode
            and math.max(tonumber(cfg.combat.maxDistance) or 1800,5000)
            or (tonumber(cfg.combat.maxDistance) or 1800)
        local nearest,nearestPixels,nearestState,nearestScore
        for _,person in ipairs(Players:GetPlayers()) do
            if person~=LocalPlayer and not isFriendly(person) then
                local model=person.Character
                local root=model and U.getRoot(model)
                if root and root.Parent and (root.Position-origin).Magnitude<=maxRange then
                    local pixels=humanScreenPixels(model)
                    if pixels<=visibleIntentRadius then
                        local candidate,state=buildCandidate(model,"EnemyPlayer",person,false)
                        local allowed=candidate and (state=="visible"
                            or (state=="cover" and cfg.combat.prefireCover==true
                                and pixels<=coveredIntentRadius))
                        if allowed then
                            local score=pixels+(state=="visible" and 0 or 8)
                            if nearestScore==nil or score<nearestScore then
                                nearest,nearestPixels,nearestState,nearestScore=
                                    candidate,pixels,state,score
                            end
                        end
                    end
                end
            end
        end
        return nearest,nearestPixels,nearestState
    end
    local focusedPlayer,focusedPixels,focusedState
    diag.scopedPlayerOverride=false
    diag.intentPlayerSwitch=false
    diag.coverLockReleased=false
    diag.scopedPlayerFocusPixels=nil
    diag.scopedPlayerFocusName=nil
    diag.coverIntent=false
    if firearmPlayerIntent then
        focusedPlayer,focusedPixels,focusedState=focusedFirearmPlayer()
        if focusedPlayer then
            diag.scopedPlayerFocusPixels=focusedPixels
            diag.scopedPlayerFocusName=focusedPlayer.player
                and focusedPlayer.player.Name
            diag.coverIntent=focusedState=="cover"
            if aimRuntime.lockedModel and aimRuntime.lockedModel~=focusedPlayer.model then
                local previousCategory=aimRuntime.lockedCategory
                local switchAllowed=previousCategory~="EnemyPlayer"
                if not switchAllowed then
                    local previous,previousState=buildCandidate(aimRuntime.lockedModel,
                        previousCategory,aimRuntime.lockedPlayer,true)
                    local oldPixels=humanScreenPixels(aimRuntime.lockedModel)
                    switchAllowed=not previous
                        or (tNow-(aimRuntime.intentSwitchAt or 0)>=0.12
                        and U.shouldSwitchFirearmTarget(
                            oldPixels,focusedPixels,previousState=="visible",
                            focusedState=="visible",scopedPeopleMode))
                end
                if switchAllowed then
                    aimRuntime.lockedModel=nil
                    aimRuntime.lockedCategory=nil
                    aimRuntime.lockedPlayer=nil
                    aimRuntime.lastPoint=nil
                    aimRuntime.lastPredictionOffset=nil
                    aimRuntime.intentSwitchAt=tNow
                    diag.scopedPlayerOverride=true
                    diag.intentPlayerSwitch=previousCategory=="EnemyPlayer"
                else
                    -- No deliberate reticle advantage: keep the original lock.
                    focusedPlayer=nil
                end
            end
        end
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
            -- Covered prefire must not tug the camera after the user turns away.
            -- A short grace interval preserves a normal peek without indefinite
            -- magnetic tracking of an ESP-only player behind solid geometry.
            if candidate and category=="EnemyPlayer" and state=="cover"
                and firearmPlayerIntent
                and tNow-(aimRuntime.lockStartedAt or 0)>0.22
                and humanScreenPixels(aimRuntime.lockedModel)>
                    math.max(scopedPeopleMode and 90 or 135,coveredIntentRadius*2.2) then
                candidate=nil
                state="cover-intent-lost"
                diag.coverLockReleased=true
            end
            if candidate and (state=="visible" or state=="cover") then
                if state=="visible" then aimRuntime.lastVisibleAt=tNow end
                diag.coverTarget=category=="EnemyPlayer" and state=="cover"
                diag.partialExposureBody=candidate.partialExposureBody==true
                if state=="cover" then diag.reason="PREFIRE" end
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

    -- A focused human takes priority ONLY while the scope truly overlaps them.
    -- Normal sticky retention resumes once the human has been acquired.
    local best,bestScore=focusedPlayer,(focusedPlayer and -math.huge or nil)
    local targetList=collectTargets(fresh==true)
    diag.weaponKind=profile.kind
    diag.projectile=profile.projectile==true
    diag.coverTarget=false
    diag.partialExposureBody=false
    diag.candidates=#targetList
    diag.visible=0
    diag.cover=0
    diag.blocked=0
    diag.range=0
    diag.fov=0
    diag.arc=0
    diag.invalid=0
    diag.dead=0
    diag.gone=0
    diag.behind=0
    diag.screen=0
    -- Probe all enemy players, but only a limited, screen-near subset of
    -- NPCs per rendered frame. The target cache and ESP are independent, so
    -- this cannot suppress zombie visibility. Costly raycasts are limited to
    -- likely targets and targets near the user's own aim.
    local shortlist={}
    local ignored=0
    local broadRadius=U.combatAcquisitionRadius(Camera.ViewportSize.Y,
        scopedPeopleMode,false,false)
    for _,entry in ipairs(targetList) do
        if entry.category=="EnemyPlayer" then
            shortlist[#shortlist+1]={entry=entry,score=-100000}
        else
            local root=U.getRoot(entry.model)
            if root then
                local distance=(root.Position-origin).Magnitude
                local projection=Camera:WorldToViewportPoint(root.Position)
                local pixels=(Vector2.new(projection.X,projection.Y)-centre).Magnitude
                if U.shouldBroadPhaseAimNPC(distance,pixels,projection.Z,broadRadius) then
                    shortlist[#shortlist+1]={entry=entry,
                        score=pixels+distance*0.008+
                            U.categoryPriority(entry.category)*0.04}
                else ignored+=1 end
            else
                ignored+=1
            end
        end
    end
    table.sort(shortlist,function(a,b) return a.score<b.score end)
    local npcChecks=0
    local npcBudget=(hub.performance.avgFrameMs>32) and 18 or 32
    diag.broadPhaseRejected=ignored
    diag.broadPhaseEligible=#shortlist
    diag.precisionBudget=npcBudget
    diag.precisionChecks=0
    diag.precisionSkipped=0
    for _,listed in ipairs(shortlist) do
        local entry=listed.entry
        if entry.category=="EnemyPlayer" or npcChecks<npcBudget then
            if entry.category~="EnemyPlayer" then npcChecks+=1 end
            diag.precisionChecks+=1
        local candidate,state=buildCandidate(entry.model,entry.category,entry.player,false)
        if candidate and (state=="visible" or state=="cover") then
            if state=="visible" then diag.visible+=1 else diag.cover+=1 end
            -- Crosshair proximity dominates, but point-blank/close targets should
            -- never lose merely because their head is near an edge of the screen.
            local screenWeight=candidate.pointBlank and 0.24 or (candidate.closeRange and 0.58 or 1)
            local score=candidate.screenDistance*screenWeight + candidate.distance*0.006 + U.categoryPriority(entry.category)*0.08
            if state=="visible" then
                if not bestScore or score<bestScore then bestScore=score best=candidate end
            end
            -- Covered players never enter the generic score fallback: only a
            -- deliberately reticle-centred focusedFirearmPlayer may prefire.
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
        else
            diag.precisionSkipped+=1
        end
    end
    if best then
        diag.reason=best.visible and "LEAD" or "PREFIRE"
        diag.coverTarget=best.category=="EnemyPlayer" and not best.visible
        diag.partialExposureBody=best.partialExposureBody==true
        aimRuntime.lockedModel=best.model
        aimRuntime.lockedCategory=best.category
        aimRuntime.lockedPlayer=best.player
        aimRuntime.lastVisibleAt=best.visible and tNow or 0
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

do -- isolated ESP scope: all private locals expire before later bundled modules
-- ---------- visual system ----------
local colours = {
    FriendlyPlayer = Color3.fromRGB(92,174,255),
    EnemyPlayer = Color3.fromRGB(255,92,106),
    Boss = Color3.fromRGB(255,174,64),
    Elite = Color3.fromRGB(235,111,255),
    Mob = Color3.fromRGB(255,214,94),
    LootBody = Color3.fromRGB(170,196,184),
    SleepingBag = Color3.fromRGB(120,220,184),
    Airdrop = Color3.fromRGB(107,190,255),
    AirdropOpened = Color3.fromRGB(132,139,151),
    DrillDeposit = Color3.fromRGB(100,233,169),
    OreNode = Color3.fromRGB(208,172,255),
}
-- Keep all ESP UI outside player/NPC/armour assemblies: never mutate their
-- character hierarchy just to draw an outline or name tag.
local oldVisualContainer=Workspace:FindFirstChild("VexedWallsVisuals")
if oldVisualContainer and oldVisualContainer:IsA("Folder") then
    destroyObject(oldVisualContainer)
end
local visualContainer=Instance.new("Folder")
visualContainer.Name="VexedWallsVisuals"
visualContainer.Parent=Workspace
hub.visualContainer=visualContainer
-- Roblox has finite Highlight rendering slots. Preserve space for native
-- game highlights by prioritising players and nearby hostile mobs.
local MAX_HUB_OUTLINES=200
local MAX_WORLD_OUTLINES=155
local MAX_DECOR_OUTLINES=88
local MAX_ORE_OUTLINES=70
-- The client has a shared 255-Highlight limit, including disabled instances.
-- Track *native* Highlights incrementally, without per-frame GetDescendants
-- calls. Scan the existing DataModel in small yields once after startup.
local nativeHighlights=setmetatable({}, {__mode="k"})
local nativeHighlightCount=0
local nativeScanComplete=false
local function isNativeHighlight(node)
    return node and node:IsA("Highlight")
        and not node:IsDescendantOf(visualContainer)
end
local function accountNativeHighlight(node)
    if isNativeHighlight(node) and not nativeHighlights[node] then
        nativeHighlights[node]=true
        nativeHighlightCount+=1
        hub.highlightStats.nativeCount=nativeHighlightCount
    end
end
connect(game.DescendantAdded,function(node)
    if hub.active and node:IsA("Highlight") then accountNativeHighlight(node) end
end)
connect(game.DescendantRemoving,function(node)
    if nativeHighlights[node] then
        nativeHighlights[node]=nil
        nativeHighlightCount=math.max(0,nativeHighlightCount-1)
        hub.highlightStats.nativeCount=nativeHighlightCount
    end
end)
function U.effectiveHubHighlightLimit(nativeCount,complete)
    local native=math.max(0,tonumber(nativeCount) or 0)
    -- Reserve twenty engine slots so transient game effects still render.
    -- Before initial reconciliation, be conservative about native usage.
    return math.min(MAX_HUB_OUTLINES,complete and math.max(0,235-native) or 150)
end
local function currentHubHighlightLimit()
    local cap=U.effectiveHubHighlightLimit(nativeHighlightCount,nativeScanComplete)
    hub.highlightStats.effectiveLimit=cap
    hub.highlightStats.nativeCount=nativeHighlightCount
    hub.highlightStats.nativeScanComplete=nativeScanComplete
    return cap
end
task.spawn(function()
    local stack={game}
    local visited=0
    while hub.active and #stack>0 do
        for _=1,180 do
            local node=table.remove(stack)
            if not node then break end
            if node~=visualContainer and (node==game or node.Parent~=nil) then
                if node:IsA("Highlight") then accountNativeHighlight(node) end
                for _,child in ipairs(node:GetChildren()) do
                    if child~=visualContainer then stack[#stack+1]=child end
                end
            end
            visited+=1
        end
        task.wait(0.04)
    end
    nativeScanComplete=true
    currentHubHighlightLimit()
    hub.highlightStats.nativeScanVisited=visited
end)
local highlightRetryAt=setmetatable({}, {__mode="k"})
local outlineDirty=setmetatable({}, {__mode="k"})
local outlineRefreshAt=setmetatable({}, {__mode="k"})
local function markOutlineAssemblyChanged(child)
    -- Rebuilding rigs and adding armour can invalidate Roblox' outline cache.
    -- Mark only existing highlighted ancestors and debounce the subsequent pulse.
    local node=child and child.Parent
    for _=1,8 do
        if not node or node==Workspace then break end
        if hub.highlights[node] then outlineDirty[node]=true end
        node=node.Parent
    end
end
local function isPlayerVisual(cat)
    return cat=="EnemyPlayer" or cat=="FriendlyPlayer"
end
local function isOreVisual(cat)
    return cat=="DrillDeposit" or cat=="OreNode"
end
-- Freecam can move to a fully replicated player while the avatar remains
-- thousands of studs behind. Distance gates must follow the viewing camera.
function U.espObserverPosition()
    local camera=Workspace.CurrentCamera
    if cfg.camera.freeView and camera then return camera.CFrame.Position,"freecam" end
    local own=LocalPlayer.Character and U.getRoot(LocalPlayer.Character)
    return own and own.Position or (camera and camera.CFrame.Position),
        own and "character" or "camera"
end
local function isThreatVisual(cat)
    return cat=="Boss" or cat=="Elite" or cat=="Mob"
end
-- Hostile PvE is a separately persisted category, not a child of World ESP.
-- The Z / World ESP toggle controls loot bodies, bags and airdrops only;
-- no hidden dependency may suppress combat mobs or their repair workers.
function U.worldVisualCategoryEnabled(cat,worldEnabled,hostileEnabled)
    if cat=="Mob" or cat=="Elite" or cat=="Boss" then
        return hostileEnabled~=false
    end
    return worldEnabled~=false
end
-- Outline and backup marker are independent coverage paths, not both needed.
function U.visualCoverageSufficient(outlineReady,backupReady)
    return outlineReady==true or backupReady==true
end
local function hasAnyThreatVisual(model)
    local highlight=hub.highlights[model]
    local marker=hub.emergencyMarkers[model]
    local outlined=highlight and highlight.Parent and highlight.Enabled
        and highlight.Adornee==model
    local backed=marker and marker.Parent and marker.Adornee
        and marker.Adornee:IsDescendantOf(model)
    return U.visualCoverageSufficient(outlined==true,backed==true)
end
local function distanceToVisual(obj)
    local root=U.getRoot(obj)
    local origin=U.espObserverPosition()
    return root and origin and (root.Position-origin).Magnitude or math.huge
end
local function addHighlight(model,category,distance)
    if not model or not model.Parent then return nil end
    local existing=hub.highlights[model]
    if existing and existing.Parent then
        if existing.Adornee~=model then existing.Adornee=model end
        if existing.Enabled~=true then existing.Enabled=true hub.highlightStats.repairs+=1 end
        if existing.OutlineTransparency~=0 then existing.OutlineTransparency=0 end
        if existing.FillTransparency~=1 then existing.FillTransparency=1 end
        local t=now()
        if outlineDirty[model] and t>=(outlineRefreshAt[model] or 0) then
            outlineDirty[model]=nil
            outlineRefreshAt[model]=t+0.72
            existing.Enabled=false
            local pulse=existing
            task.delay(0.04,function()
                if hub.active and hub.highlights[model]==pulse and pulse.Parent then
                    pulse.Enabled=true
                end
            end)
            hub.highlightStats.geometryRefreshes=(hub.highlightStats.geometryRefreshes or 0)+1
        end
        hub.highlightInfo[model]={category=category,distance=distance or distanceToVisual(model)}
        return existing
    end
    local t=now()
    if t<(highlightRetryAt[model] or 0) then return nil end
    local total,world,decor,ore=0,0,0,0
    local victims={}
    for other,h in pairs(hub.highlights) do
        if h and h.Parent and h.Adornee and h.Adornee.Parent then
            total+=1
            local info=hub.highlightInfo[other]
            local cat=info and info.category or "Other"
            if not isPlayerVisual(cat) then
                world+=1
                if not isThreatVisual(cat) then decor+=1 end
                if isOreVisual(cat) then ore+=1 end
                victims[#victims+1]={model=other,category=cat,
                    distance=info and info.distance or distanceToVisual(other)}
            end
        else
            hub.highlights[other]=nil
            hub.highlightInfo[other]=nil
        end
    end
    local incomingPlayer=isPlayerVisual(category)
    local incomingThreat=isThreatVisual(category)
    local incomingOre=isOreVisual(category)
    local incomingDistance=distance or distanceToVisual(model)
    hub.highlightStats.peak=math.max(hub.highlightStats.peak,total)
    local effectiveLimit=currentHubHighlightLimit()
    -- If the game added many native highlights, the low-rate quota worker
    -- first frees capacity. Never create new hidden/silent-overflow slots.
    if effectiveLimit<=0 or total>effectiveLimit then
        highlightRetryAt[model]=t+0.85
        hub.highlightStats.atBudget+=1
        hub.highlightStats.denied+=1
        return nil
    end
    if total>=effectiveLimit
        or (not incomingPlayer and world>=MAX_WORLD_OUTLINES)
        or (not incomingPlayer and not incomingThreat and decor>=MAX_DECOR_OUTLINES)
        or (incomingOre and ore>=MAX_ORE_OUTLINES) then
        hub.highlightStats.atBudget+=1
        local victim,highest=nil,-math.huge
        for _,v in ipairs(victims) do
            local decorative=not isThreatVisual(v.category)
            local canEvict=(incomingPlayer or
                (incomingThreat and (decorative or incomingDistance+65<v.distance))
                or (not incomingThreat and decorative and incomingDistance+100<v.distance))
                and (not (incomingOre and ore>=MAX_ORE_OUTLINES) or isOreVisual(v.category))
            if canEvict then
                local score=v.distance+(decorative and 100000 or 0)
                if score>highest then highest=score victim=v.model end
            end
        end
        if not victim then
            highlightRetryAt[model]=t+0.85
            hub.highlightStats.denied+=1
            local key=tostring(category or "Other")
            hub.highlightStats.deniedByCategory[key]=(hub.highlightStats.deniedByCategory[key] or 0)+1
            return nil
        end
        destroyObject(hub.highlights[victim])
        hub.highlights[victim]=nil
        hub.highlightInfo[victim]=nil
        highlightRetryAt[victim]=t+0.85
        hub.highlightStats.evicted+=1
    end
    local h=Instance.new("Highlight")
    h.Name="VexedWallsOutline"
    h.Adornee=model
    h.Enabled=true
    h.FillTransparency=1
    h.OutlineTransparency=0
    h.OutlineColor=colours[category] or Color3.new(1,1,1)
    h.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop
    h.Parent=visualContainer
    hub.highlights[model]=h
    hub.highlightInfo[model]={category=category,distance=incomingDistance}
    hub.highlightStats.created+=1
    return h
end
local function removeHighlight(model)
    destroyObject(hub.highlights[model])
    hub.highlights[model]=nil
    hub.highlightInfo[model]=nil
    highlightRetryAt[model]=nil
    outlineDirty[model]=nil
    outlineRefreshAt[model]=nil
end
-- Periodically release decorative/far-away Highlight slots when the game
-- introduces native Highlights. Player and nearby-threat rings remain.
task.spawn(function()
    while hub.active do
        local limit=currentHubHighlightLimit()
        local count=0
        local candidates={}
        for model,h in pairs(hub.highlights) do
            if h and h.Parent then
                count+=1
                local info=hub.highlightInfo[model]
                local category=info and info.category or "Other"
                local player=isPlayerVisual(category)
                local threat=isThreatVisual(category)
                candidates[#candidates+1]={model=model,
                    score=(player and -1000000 or (threat and 0 or 100000))
                        +(info and info.distance or distanceToVisual(model))}
            end
        end
        if count>limit then
            table.sort(candidates,function(a,b) return a.score>b.score end)
            for i=1,math.min(count-limit,#candidates) do
                local model=candidates[i].model
                destroyObject(hub.highlights[model])
                hub.highlights[model]=nil
                hub.highlightInfo[model]=nil
                highlightRetryAt[model]=now()+2.2
                hub.highlightStats.evicted+=1
            end
            hub.highlightStats.nativeQuotaPrunes=
                (hub.highlightStats.nativeQuotaPrunes or 0)+1
        end
        task.wait(1.35)
    end
end)
local function tagAnchor(model)
    if model:IsA("Model") then
        if Players:GetPlayerFromCharacter(model) then
            local direct=model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart")
                or model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")
            return direct or U.getRoot(model)
        end
        return model:FindFirstChild("Head",true) or U.getRoot(model)
    end
    if model:IsA("BasePart") then return model end
end
-- Minimal non-Highlight fallback for a nearby confirmed living threat when
-- Roblox has exhausted its finite outline allocation. Kept inside PlayerGui,
-- not attached to or modifying the game's character/armour hierarchy.
local function removeEmergencyMarker(model)
    destroyObject(hub.emergencyMarkers[model])
    hub.emergencyMarkers[model]=nil
end
local function ensureEmergencyMarker(model,category,distance)
    if not model or not model.Parent then
        removeEmergencyMarker(model)
        return
    end
    local anchor=tagAnchor(model)
    if not anchor or not anchor.Parent then return end
    local old=hub.emergencyMarkers[model]
    if old and old.Parent then
        if old.Adornee~=anchor then old.Adornee=anchor end
        local mark=old:FindFirstChild("Mark")
        local stroke=mark and mark:FindFirstChildOfClass("UIStroke")
        if stroke then stroke.Color=colours[category] or Color3.fromRGB(255,92,106) end
        return
    end
    local uiHost=LocalPlayer:FindFirstChildOfClass("PlayerGui")
    if not uiHost then return end
    local gui=Instance.new("BillboardGui")
    gui.Name="VexedWallsEmergencyDot"
    gui.AlwaysOnTop=true
    gui.Adornee=anchor
    gui.Size=UDim2.fromOffset(19,19)
    gui.StudsOffset=Vector3.new(0,1.05,0)
    gui.MaxDistance=0 -- unlimited, but shown only if a Highlight could not be allocated
    gui.Parent=uiHost
    local dot=Instance.new("Frame")
    dot.Name="Mark"
    dot.Size=UDim2.fromOffset(13,13)
    dot.Position=UDim2.fromOffset(3,3)
    dot.BorderSizePixel=0
    dot.BackgroundTransparency=1 -- hollow outline, no fill on characters
    dot.Parent=gui
    local rounded=Instance.new("UICorner")
    rounded.CornerRadius=UDim.new(1,0)
    rounded.Parent=dot
    local stroke=Instance.new("UIStroke")
    stroke.Thickness=1.65
    stroke.Color=colours[category] or Color3.fromRGB(255,92,106)
    stroke.Parent=dot
    hub.emergencyMarkers[model]=gui
end
local tagRenderState=setmetatable({}, {__mode="k"})
-- Range 0 means full replicated-sector ESP coverage, not an automatic
-- request to draw every category's text labels across the entire sector.
-- Player names and drill-deposit names remain unlimited when requested.
function U.visualLabelRange(globalRange,desiredRange)
    local bound=math.max(0,tonumber(globalRange) or 0)
    local wanted=math.max(0,tonumber(desiredRange) or 0)
    if bound==0 then return wanted end
    if wanted==0 then return bound end
    return math.min(bound,wanted)
end
local function addTag(model, category, text, maxDistance, textSize, physicalAnchor)
    local categoryLimit=(category=="FriendlyPlayer" or category=="EnemyPlayer")
        and cfg.visuals.playerRange
        or (isOreVisual(category) and cfg.visuals.oreRange or cfg.visuals.maxDistance)
    maxDistance=U.visualLabelRange(categoryLimit,maxDistance)
    textSize=math.clamp(tonumber(textSize) or 10,9,12)
    local existing=hub.tags[model]
    -- OreNode labels should attach to an actual visible rock mesh, not an
    -- invisible Model PrimaryPart/pivot metres away in empty space.
    -- All other ESP categories keep their existing native anchor behaviour.
    local anchor=physicalAnchor and physicalAnchor.Parent
        and physicalAnchor:IsA("BasePart")
        and (physicalAnchor==model or physicalAnchor:IsDescendantOf(model))
        and physicalAnchor or tagAnchor(model)
    if not anchor or not anchor.Parent then
        if existing then destroyObject(existing) hub.tags[model]=nil tagRenderState[model]=nil end
        return nil
    end
    local uiHost=LocalPlayer:FindFirstChildOfClass("PlayerGui")
    if existing and existing.Parent then
        if existing.Adornee~=anchor then existing.Adornee=anchor end
        if uiHost and existing.Parent~=uiHost then existing.Parent=uiHost end
        local state=tagRenderState[model]
        local label=existing:FindFirstChild("Text")
        if label and (not state or state.text~=text) then label.Text=text end
        if label and (not state or state.category~=category) then label.TextColor3=colours[category] or Color3.new(1,1,1) end
        if label and (not state or state.textSize~=textSize) then label.TextSize=textSize end
        if not state or state.maxDistance~=maxDistance then existing.MaxDistance=maxDistance end
        tagRenderState[model]={text=text,category=category,maxDistance=maxDistance,textSize=textSize}
        return existing
    end
    local gui=Instance.new("BillboardGui")
    gui.Name="VexedWallsTag"
    gui.AlwaysOnTop=true
    gui.Size=UDim2.fromOffset(154,20)
    gui.StudsOffset=Vector3.new(0,2.35,0)
    gui.MaxDistance=maxDistance
    gui.Adornee=anchor
    -- Roblox documents PlayerGui + Adornee as the stable client-side label path.
    -- Keep Workspace only as a temporary fallback before PlayerGui appears.
    gui.Parent=uiHost or visualContainer
    local label=Instance.new("TextLabel")
    label.Name="Text"
    label.BackgroundTransparency=1
    label.Size=UDim2.fromScale(1,1)
    label.Font=Enum.Font.GothamMedium
    label.TextSize=textSize
    label.TextColor3=colours[category] or Color3.new(1,1,1)
    label.TextStrokeTransparency=0.55
    label.Text=text
    label.TextTruncate=Enum.TextTruncate.AtEnd
    label.Parent=gui
    hub.tags[model]=gui
    tagRenderState[model]={text=text,category=category,maxDistance=maxDistance,textSize=textSize}
    return gui
end
local function removeTag(model)
    destroyObject(hub.tags[model])
    hub.tags[model]=nil
    tagRenderState[model]=nil
end
local function clearVisual(model)
    removeHighlight(model)
    removeTag(model)
    removeEmergencyMarker(model)
end
-- One eviction path for ESP and the aim cache. Never change the game's
-- corpse, Humanoid, health value, or armour: this cleans only our UI/state.
function hub.onTargetDeath(model,reason)
    if U.registryDeath then U.registryDeath(model,reason) end
    hub.combatTargets[model]=nil
    hub.combatCandidates[model]=nil
    local category=hub.trackedWorld[model]
    if U.corpseEvidence(model) then
        -- A dead lootable rig moves to World ESP, never back to combat ESP.
        hub.trackedWorld[model]="LootBody"
    elseif category=="Mob" or category=="Elite" or category=="Boss"
        or category=="FriendlyPlayer" or category=="EnemyPlayer" then
        hub.trackedWorld[model]=nil
    end
    clearVisual(model)
    if hub.runtime.targetDiscoveryCache then hub.runtime.targetDiscoveryCache.expires=0 end
    if aimRuntime.lockedModel==model then
        aimRuntime.lockedModel=nil
        aimRuntime.lockedCategory=nil
        aimRuntime.lockedPlayer=nil
        aimRuntime.lastPoint=nil
        aimRuntime.lastPredictionOffset=nil
        aimRuntime.lastVisibleAt=0
    end
    if hub.lastTarget==model then
        hub.lastTarget=nil
        hub.lastTargetAt=0
        hub.lastAimPoint=nil
        hub.aimState="SEARCH"
        hub.aimPart="none"
        hub.aimTargetName="none"
        hub.aimTargetDistance=nil
        if hub.aimDiagnostics then hub.aimDiagnostics.reason="DEAD" end
    end
end
-- Read-only check for the high-value-sector loot bodies. A corpse should
-- have a World ESP record, but zero combat records and no active aim lock.
function hub:debugCorpseTargetAudit()
    local count,leaks,samples=0,0,{}
    for model,category in pairs(self.trackedWorld) do
        if model and model.Parent and (category=="LootBody" or U.corpseEvidence(model)) then
            count+=1
            if #samples<10 then
                samples[#samples+1]={name=tostring(model.Name):sub(1,60),
                    worldCategory=category,
                    inCombat=self.combatTargets[model]~=nil}
            end
        end
    end
    for model,_ in pairs(self.combatTargets) do
        if model and model.Parent and U.corpseEvidence(model) then leaks+=1 end
    end
    local target=self.lastTarget
    local locked=aimRuntime.lockedModel
    return {version=VERSION,worldLootBodies=count,combatLeaks=leaks,
        lockedOnLootBody=locked and U.corpseEvidence(locked) or false,
        lastTargetIsLootBody=target and U.corpseEvidence(target) or false,
        worldESP=cfg.visuals.worldESP~=false,bodySamples=samples}
end

function hub:debugDeathState()
    return {version=VERSION,evicted=self.deathDiagnostics and self.deathDiagnostics.evicted or 0,
        lastReason=self.deathDiagnostics and self.deathDiagnostics.lastReason or "none",
        recovered=self.deathDiagnostics and self.deathDiagnostics.recovered or 0,
        locked=aimRuntime.lockedModel and aimRuntime.lockedModel.Name or "none",
        lastTarget=self.lastTarget and self.lastTarget.Name or "none"}
end

local function isSleepingBag(obj)
    local n=obj.Name:lower()
    return n=="sleepingbag" or n=="sleeping bag" or n:find("sleepingbag",1,true)~=nil
end
local function hasAirdropEvidence(obj)
    local cursor=obj
    for _=1,5 do
        if not cursor or cursor==Workspace then break end
        local n=cursor.Name:lower()
        if n=="airdrop" or n=="air drop" or n=="supplydrop" or n=="supply drop"
            or n:find("airdrop",1,true) or n:find("supplydrop",1,true) then
            return true
        end
        for _,attr in ipairs({"AirDrop","Airdrop","IsAirDrop","SupplyDrop","IsSupplyDrop"}) do
            if cursor:GetAttribute(attr)==true then return true end
        end
        local tagged=false
        pcall(function()
            for _,tag in ipairs(CollectionService:GetTags(cursor)) do
                local low=tag:lower()
                if low:find("airdrop",1,true) or low:find("supplydrop",1,true) then tagged=true break end
            end
        end)
        if tagged then return true end
        cursor=cursor.Parent
    end
    return false
end
local function isAirdrop(obj)
    local n=obj.Name:lower()
    if n=="airdrop" or n=="air drop" or n=="supplydrop" or n=="supply drop" then return true end
    if n:find("airdrop",1,true) or n:find("supplydrop",1,true) then return true end
    -- Generic SupplyCrate/Crate objects are common at POIs (including the mine);
    -- require explicit drop evidence so static loot boxes are never labelled AIRDROP.
    if n=="supplycrate" or n=="supply crate" then return hasAirdropEvidence(obj) end
    return false
end
local airdropStateCache=setmetatable({}, {__mode="k"})
local function stateWord(value)
    if type(value)~="string" then return nil end
    local s=value:lower()
    if s:find("opened",1,true) or s=="open" or s:find("looted",1,true)
        or s:find("empty",1,true) or s:find("depleted",1,true) or s:find("claimed",1,true) then return "OPENED" end
    if s:find("closed",1,true) or s:find("sealed",1,true) or s:find("unopened",1,true)
        or s=="full" or s=="ready" then return "UNOPENED" end
end
local function computeAirdropState(obj)
    local scope=obj
    if not scope:IsA("Model") then scope=scope:FindFirstAncestorOfClass("Model") or scope end
    local opened=false
    local unopened=false
    local function inspect(node)
        local low=node.Name:lower():gsub("[%s_%-]","")
        if low=="crateempty" or low=="emptycrate" or low=="openedcrate" or low=="opencrate"
            or low=="lootedcrate" or low=="depletedcrate" then opened=true end
        for _,name in ipairs(CONST.openedStateAttrs) do
            local v=node:GetAttribute(name)
            if v==true or stateWord(v)=="OPENED" then opened=true end
        end
        for _,name in ipairs(CONST.unopenedStateAttrs) do
            local v=node:GetAttribute(name)
            if v==true or stateWord(v)=="UNOPENED" then unopened=true end
        end
        if node:IsA("BoolValue") then
            local n=node.Name:lower()
            if (n:find("open",1,true) or n:find("loot",1,true) or n:find("empty",1,true)
                or n:find("claim",1,true) or n:find("deplet",1,true)) and node.Value==true then opened=true end
            if (n:find("closed",1,true) or n:find("sealed",1,true) or n:find("unopened",1,true)) and node.Value==true then unopened=true end
        elseif node:IsA("StringValue") then
            local word=stateWord(node.Value)
            if word=="OPENED" then opened=true elseif word=="UNOPENED" then unopened=true end
        elseif node:IsA("ProximityPrompt") then
            local action=(tostring(node.ActionText or "").." "..tostring(node.ObjectText or "")):lower()
            if node.Enabled and (action:find("open",1,true) or action:find("loot",1,true)
                or action:find("search",1,true) or action:find("unlock",1,true)) then unopened=true end
            if action:find("close",1,true) then opened=true end
        end
    end
    inspect(scope)
    if scope:IsA("Model") or scope:IsA("Folder") then
        local count=0
        for _,d in ipairs(scope:GetDescendants()) do
            inspect(d)
            count+=1
            if count>=320 then break end
        end
    end
    if opened then return "OPENED" end
    if unopened then return "UNOPENED" end
    return "UNKNOWN"
end
local function airdropState(obj)
    local t=now()
    local cached=airdropStateCache[obj]
    if cached and cached.expires>t then return cached.value end
    local value=computeAirdropState(obj)
    airdropStateCache[obj]={value=value,expires=t+0.65}
    return value
end
hub.airdropState=airdropState

local function worldCategory(obj)
    if U.playerCharacterAncestor(obj) then return nil end
    if obj:IsA("Model") and U.corpseEvidence(obj) then return "LootBody" end
    if obj:IsA("Model") then
        local class=U.classifyModel(obj)
        if class == "Boss" or class == "Elite" or class == "Mob" then return class end
    end
    if isSleepingBag(obj) then return "SleepingBag" end
    if isAirdrop(obj) then return "Airdrop" end
end
-- Local must be visible to world-discovery, not first declared below it.
-- RC36 referenced a nil global here, silently losing the fast spawn path.
local queueUrgentCombat
local function registerWorld(obj)
    if not hub.active or not obj or not obj.Parent then return end
    if U.playerCharacterAncestor(obj) then
        hub.trackedWorld[obj]=nil
        clearVisual(obj)
        return
    end
    local cat=worldCategory(obj)
    if cat then
        hub.trackedWorld[obj]=cat
        if (cat=="Boss" or cat=="Elite" or cat=="Mob") and obj:IsA("Model") then
            U.registryUpsert(obj,cat,nil,"world-discovery")
            U.watchDeathModel(obj)
            -- Make new nearby mobs bypass the slow global visual iteration.
            if queueUrgentCombat then
                local root=U.getRoot(obj)
                local origin=U.espObserverPosition()
                if root and origin and (root.Position-origin).Magnitude<200 then
                    queueUrgentCombat(obj,"discovered")
                end
            end
        end
    end
end
-- Forward declarations are intentionally BEFORE the asynchronous first scan.
-- Previously the initial scan's watchActorAttributes name resolved as a global
-- nil (its local was declared below task.spawn), skipping late metadata watches.
local watchActorAttributes
local watchActorValue
local updateWorldVisual
-- Incremental DFS avoids materialising every Workspace descendant in a
-- single giant table at join. Yield on TOTAL nodes, not just models (the old
-- scanner could traverse thousands of decorative parts without yielding).
local function initialWorldScan()
    local guard=hub.streamingGuard
    -- Let Roblox deliver the closest terrain/character before broad discovery.
    task.wait(2.5)
    local stack=Workspace:GetChildren()
    local visited=0
    while hub.active and #stack>0 do
        local d=stack[#stack]
        stack[#stack]=nil
        if d and d.Parent then
            if d:IsA("BillboardGui") then U.registerPinnedBillboard(d) end
            if d:IsA("ValueBase") and watchActorValue then watchActorValue(d) end
            if d:IsA("Model") or (d:IsA("BasePart") and (isSleepingBag(d) or isAirdrop(d))) then
                registerWorld(d)
                if d:IsA("Model") then
                    if watchActorAttributes then watchActorAttributes(d) end
                    if U.potentialNPC(d) then U.refreshCombatModel(d) end
                end
            end
            local children=d:GetChildren()
            for i=#children,1,-1 do stack[#stack+1]=children[i] end
        end
        visited+=1
        if visited%110==0 then
            guard.fullScanNodes=visited
            guard.fullScanYields+=1
            task.wait(U.deferBroadWorldScan() and 0.045 or 0.012)
        end
    end
    guard.fullScanNodes=visited
    guard.fullScanCompleted=hub.active
end

task.spawn(function()
    local ok=U.safeSubsystemCall("initialWorldScan",initialWorldScan)
    if not ok and hub.active then
        task.wait(1.5)
        U.safeSubsystemCall("initialWorldScanRetry",initialWorldScan)
    end
end)
-- Streaming dense settlements can introduce thousands of descendants in one
-- burst. Queue and deduplicate world/NPC registrations instead of spawning a
-- separate deferred task for every part/model.
local pendingWorldModels=setmetatable({}, {__mode="k"})
local pendingCombatModels=setmetatable({}, {__mode="k"})
local function queueWorldModel(obj)
    if obj and obj.Parent then pendingWorldModels[obj]=true end
end
local function queueCombatModel(obj)
    if obj and obj.Parent then pendingCombatModels[obj]=true end
end
-- Urgent stream-in work is kept OUT of the general model queue, where
-- thousands of terrain/decorative additions can delay a nearby attacker.
local pendingUrgentCombat=setmetatable({}, {__mode="k"})
local urgentNextAttempt=setmetatable({}, {__mode="k"})
local urgentFirstSeen=setmetatable({}, {__mode="k"})
local urgentLastGap=setmetatable({}, {__mode="k"})
local urgentRetryAttempts=setmetatable({}, {__mode="k"})
-- A failed initial classification is not proof that a streamed zombie/wolf
-- has disappeared. Retry with a bounded backoff, not every render frame.
function U.urgentCreatureRetryDelay(attempts,ageSeconds,classified)
    if attempts>=14 or ageSeconds>18 then return nil end
    return math.min((classified and 0.24 or 0.36)+attempts*0.21,2.2)
end
hub.urgentGapHistory={}
local urgentStats={queued=0,attempted=0,classified=0,visuals=0,skipped=0,
    nearPasses=0,nearParts=0,nearMax=0,nearQueryErrors=0,nearCandidateModels=0,
    nearProcessed=0,backoffs=0,lastAt=0,missingMarkers=0,unclassified=0,
    withoutRoot=0,repairFailed=0,maxQueue=0,avgVisibleMs=0,lastVisibleMs=0,
    lateMetadata=0,foundBySpawn=0,coveragePasses=0,
    retried=0,retryExhausted=0,classificationRetries=0,markerRetries=0}
hub.urgentThreatStats=urgentStats
queueUrgentCombat=function(model,reason)
    if not hub.active or not model or not model:IsA("Model")
        or not model:IsDescendantOf(Workspace) or U.playerCharacterAncestor(model)
        or U.ownedCreature(model) then return end
    if reason=="close" and now()<(urgentNextAttempt[model] or 0) then return end
    if not urgentFirstSeen[model] then
        urgentFirstSeen[model]=now()
        if reason=="stream" or reason=="discovered" then urgentStats.foundBySpawn+=1 end
    end
    if reason=="metadata" then
        urgentStats.lateMetadata+=1
        urgentRetryAttempts[model]=nil -- new evidence permits a fresh cycle
        urgentNextAttempt[model]=nil
    end
    if not pendingUrgentCombat[model] then urgentStats.queued+=1 end
    pendingUrgentCombat[model]=reason or "unknown"
end
-- Sort urgent work by actual proximity, never by unpredictable pairs order.
task.spawn(function()
    while hub.active do
        local startedAt=now()
        local t=startedAt
        local observer=U.espObserverPosition()
        local jobs={}
        for model,reason in pairs(pendingUrgentCombat) do
            if not model.Parent then
                pendingUrgentCombat[model]=nil
            elseif t>=(urgentNextAttempt[model] or 0) then
                local root=U.getRoot(model)
                local dist=root and observer and (root.Position-observer).Magnitude or math.huge
                jobs[#jobs+1]={model=model,distance=dist,reason=reason,
                    first=urgentFirstSeen[model] or t}
            end
        end
        urgentStats.maxQueue=math.max(urgentStats.maxQueue,#jobs)
        table.sort(jobs,function(a,b)
            if a.distance~=b.distance then return a.distance<b.distance end
            return a.first<b.first
        end)
        local budget=U.deferBroadWorldScan() and 12 or 24
        for i=1,math.min(budget,#jobs) do
            local item=jobs[i]
            local model=item.model
            pendingUrgentCombat[model]=nil
            urgentNextAttempt[model]=t+0.16
            urgentStats.attempted+=1
            if model.Parent and not U.playerCharacterAncestor(model) then
                local refreshed=U.safeSubsystemCall("urgentRefresh",U.refreshCombatModel,model)
                local cat=refreshed and (hub.combatTargets[model] or hub.trackedWorld[model]) or nil
                if cat=="Mob" or cat=="Elite" or cat=="Boss" then
                    urgentStats.classified+=1
                    if cfg.visuals.hostiles~=false
                        and updateWorldVisual and U.alive(model) then
                        local drawn=U.safeSubsystemCall("urgentVisual",updateWorldVisual,model,cat)
                        if not drawn then urgentStats.repairFailed+=1 end
                        local h=hub.highlights[model]
                        local ring=hub.emergencyMarkers[model]
                        if (h and h.Parent and h.Enabled) or (ring and ring.Parent) then
                            urgentStats.visuals+=1
                            local first=urgentFirstSeen[model] or t
                            local latency=math.max(0,(now()-first)*1000)
                            urgentStats.lastVisibleMs=latency
                            urgentStats.avgVisibleMs=urgentStats.visuals==1 and latency
                                or urgentStats.avgVisibleMs*0.92+latency*0.08
                            urgentFirstSeen[model]=nil
                        else
                            urgentStats.repairFailed+=1
                        end
                    end
                else
                    urgentStats.skipped+=1
                end
                local isHostile=cat=="Mob" or cat=="Elite" or cat=="Boss"
                local name=model.Name:lower()
                local relevant=isHostile or name:find("zombie",1,true)
                    or name:find("undead",1,true) or U.explicitWolfName(name)
                    or (U.creatureViewAncestor(model) and
                        model:FindFirstChildWhichIsA("BasePart",true))
                if relevant and cfg.visuals.hostiles~=false
                    and not hasAnyThreatVisual(model)
                    and not U.ownedCreature(model) then
                    local retry=(urgentRetryAttempts[model] or 0)+1
                    local nextDelay=U.urgentCreatureRetryDelay(
                        retry,t-(urgentFirstSeen[model] or t),isHostile)
                    if nextDelay then
                        urgentRetryAttempts[model]=retry
                        urgentNextAttempt[model]=t+nextDelay
                        pendingUrgentCombat[model]="retry"
                        urgentStats.retried+=1
                        if isHostile then urgentStats.markerRetries+=1
                        else urgentStats.classificationRetries+=1 end
                    else
                        urgentStats.retryExhausted+=1
                        urgentRetryAttempts[model]=nil
                        urgentFirstSeen[model]=nil
                    end
                else
                    urgentRetryAttempts[model]=nil
                end
            end
        end
        U.profileWork("urgentCombat",startedAt)
        task.wait(0.055)
    end
end)
task.spawn(function()
    while hub.active do
        local budget=U.deferBroadWorldScan() and 22 or 70
        for obj,_ in pairs(pendingWorldModels) do
            pendingWorldModels[obj]=nil
            if obj.Parent then
                U.safeSubsystemCall("pendingWorld",registerWorld,obj)
            end
            budget-=1
            if budget<=0 then break end
        end
        budget=U.deferBroadWorldScan() and 28 or 70
        for obj,_ in pairs(pendingCombatModels) do
            pendingCombatModels[obj]=nil
            if obj.Parent then
                U.safeSubsystemCall("pendingCombat",U.refreshCombatModel,obj)
            end
            budget-=1
            if budget<=0 then break end
        end
        task.wait(0.05)
    end
end)
-- Passive actor metadata watchers: species, hostility and NPC attributes
-- often arrive AFTER the streamed model. A new descendant is not guaranteed.
local actorAttributeConnections=setmetatable({}, {__mode="k"})
local actorValueConnections=setmetatable({}, {__mode="k"})
local actorAttrKeys={
    Species=true,species=true,AnimalSpecies=true,EntitySpecies=true,
    MobSpecies=true,NPCSpecies=true,AnimalType=true,MobType=true,NPCType=true,
    Hostile=true,Enemy=true,Aggressive=true,NPC=true,Mob=true,IsNPC=true,
    Boss=true,IsBoss=true,Health=true,HP=true,Dead=true,IsDead=true,
    Alive=true,IsAlive=true,EntityId=true,AnimalId=true,NetworkId=true,
    State=true,Status=true,LifeState=true
}
watchActorAttributes=function(model)
    if not model or not model:IsA("Model") or actorAttributeConnections[model]
        or not model:IsDescendantOf(Workspace) or U.playerCharacterAncestor(model) then return end
    -- Attach before positive health/species exists. Spawns may initially have
    -- 0 Health and thus fail U.potentialNPC's "alive" prerequisite.
    local n=model.Name:lower()
    local earlyRig=model:FindFirstChildOfClass("Humanoid")
        or model:FindFirstChildOfClass("AnimationController")
        or n:find("zombie",1,true) or n:find("undead",1,true)
        or U.explicitWolfName(n)
        or ((U.creatureViewAncestor(model) or
            U.containsAny(n,CONST.wildlifeNameTokens))
            and U.hasCreatureRig(model))
    if not (U.creatureViewAncestor(model) or earlyRig or U.potentialNPC(model)) then return end
    actorAttributeConnections[model]=model.AttributeChanged:Connect(function(key)
        if hub.active and model.Parent and actorAttrKeys[key] then
            queueCombatModel(model)
            queueWorldModel(model)
            local root=model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
                or model:FindFirstChild("Root") or model:FindFirstChild("Torso")
                or model:FindFirstChildWhichIsA("BasePart",true)
            local origin=U.espObserverPosition()
            if root and origin and (root.Position-origin).Magnitude<200 then
                queueUrgentCombat(model,"metadata")
            end
            if hub.runtime.targetDiscoveryCache then
                hub.runtime.targetDiscoveryCache.expires=0
            end
            hub.streamingGuard.actorAttributeEvents=(hub.streamingGuard.actorAttributeEvents or 0)+1
        end
    end)
end

-- StringValue/BoolValue metadata can change Value without emitting a model
-- AttributeChanged or DescendantAdded event. Subscribe only to named NPC
-- status/species values already inside plausible wildlife containers.
watchActorValue=function(value)
    if not value or not value:IsA("ValueBase") or actorValueConnections[value] then return end
    local name=value.Name
    if not actorAttrKeys[name] and name~="EntityId" and name~="AnimalId"
        and name~="NPCType" and name~="MobType" and name~="State"
        and name~="Status" and name~="LifeState" then return end
    local model=value:FindFirstAncestorOfClass("Model")
    if not model or U.playerCharacterAncestor(model) then return end
    local n=model.Name:lower()
    local plausible=U.creatureViewAncestor(model) or n:find("zombie",1,true)
        or n:find("undead",1,true) or U.potentialNPC(model)
    if not plausible then return end
    actorValueConnections[value]=value:GetPropertyChangedSignal("Value"):Connect(function()
        if not hub.active or not value.Parent then return end
        local parent=value:FindFirstAncestorOfClass("Model")
        for _=1,5 do
            if not parent or parent==Workspace then break end
            if parent:IsA("Model") then
                queueCombatModel(parent)
                queueWorldModel(parent)
                local root=U.getRoot(parent)
                local observer=U.espObserverPosition()
                if root and observer and (root.Position-observer).Magnitude<180 then
                    queueUrgentCombat(parent,"metadata")
                end
            end
            parent=parent.Parent and parent.Parent:FindFirstAncestorOfClass("Model") or nil
        end
        if hub.runtime.targetDiscoveryCache then hub.runtime.targetDiscoveryCache.expires=0 end
        hub.streamingGuard.actorValueEvents=(hub.streamingGuard.actorValueEvents or 0)+1
    end)
end

-- Bounded, perpetual DFS over the CURRENT replicated world. A one-shot join
-- scan cannot detect a model whose metadata changes later without descendants.
-- Nearby rescue above remains fast; this survey gives remote/unusual containers
-- eventual coverage without a giant GetDescendants allocation each cycle.
local globalActorSurvey={stack={},cycle=0,visited=0,models=0,queued=0}
hub.globalActorSurvey=globalActorSurvey
task.spawn(function()
    task.wait(3.5)
    while hub.active do
        if #globalActorSurvey.stack==0 then
            globalActorSurvey.stack=Workspace:GetChildren()
            globalActorSurvey.cycle+=1
        end
        local budget=U.deferBroadWorldScan() and 160 or 330
        for _=1,budget do
            local stack=globalActorSurvey.stack
            if #stack==0 then break end
            local node=stack[#stack]
            stack[#stack]=nil
            if node and node.Parent and node:IsDescendantOf(Workspace) then
                globalActorSurvey.visited+=1
                if node:IsA("Model") then
                    globalActorSurvey.models+=1
                    if U.potentialNPC(node) then
                        watchActorAttributes(node)
                        queueCombatModel(node)
                        queueWorldModel(node)
                        globalActorSurvey.queued+=1
                    elseif U.creatureViewAncestor(node) then
                        watchActorAttributes(node)
                    end
                end
                local children=node:GetChildren()
                for i=#children,1,-1 do stack[#stack+1]=children[i] end
            end
        end
        task.wait(U.deferBroadWorldScan() and 0.68 or 0.56)
    end
end)

-- CLOSE-THREAT SAFETY LANE: the broad 130-stud query often hits
-- MaxParts=260 among buildings and props, so it is NOT a reliable nearest
-- threat query. Query an uncapped small sphere and inspect ALL returned parts.
-- This lane is independent of global DFS and capped rescue scans.
local function plausibleImmediateThreat(model)
    if not model or not model:IsA("Model") or U.playerCharacterAncestor(model)
        or U.ownedCreature(model) then return false end
    local tracked=hub.combatTargets[model] or hub.trackedWorld[model]
    if tracked=="Mob" or tracked=="Elite" or tracked=="Boss" then return true end
    local n=model.Name:lower()
    if n:find("zombie",1,true) or n:find("undead",1,true)
        or U.containsAny(n,CONST.knownZombieTokens) then return true end
    if U.explicitWolfName(n)
        and model:FindFirstChildWhichIsA("BasePart",true) then return true end
    if U.modelSpecies(model)
        and model:FindFirstChildWhichIsA("BasePart",true) then return true end
    if model:GetAttribute("Hostile")==true or model:GetAttribute("NPC")==true
        or model:GetAttribute("Enemy")==true or model:GetAttribute("IsNPC")==true then
        return true
    end
    if model:FindFirstChildOfClass("Humanoid") or U.strongCreatureRig(model) then
        return true
    end
    -- An AnimationController alone makes a moving prop, not a combatant.
    if U.creatureViewAncestor(model) then
        return U.directEntityId(model)~=nil
            or U.hasCreatureRig(model)
            or U.containsAny(n,CONST.wildlifeNameTokens)
    end
    return false
end
-- On-demand coverage proof scans raw replicated physical assemblies, not
-- merely mobs already present in the ESP registry. Bounding-box hits are
-- rechecked against the actor's anchor distance to avoid very large props.
function hub:debugNearbyThreatGaps(radius)
    radius=math.clamp(tonumber(radius) or 75,20,150)
    local own=LocalPlayer.Character
    local root=own and U.getRoot(own)
    local camera=Workspace.CurrentCamera
    local origin=root and root.Position or (camera and camera.CFrame.Position)
    local result={version=VERSION,radius=radius,available=origin~=nil,
        scannedParts=0,plausibleModels=0,identified=0,classified=0,visible=0,
        withoutRoot=0,unclassified=0,missingVisual=0,deadOrDormant=0,
        samples={},limitedToReplicatedInstances=true}
    if not origin then return result end
    local overlap=OverlapParams.new()
    overlap.FilterType=Enum.RaycastFilterType.Exclude
    overlap.FilterDescendantsInstances=own and {own} or {}
    overlap.MaxParts=0
    local ok,parts=pcall(function()
        return Workspace:GetPartBoundsInRadius(origin,radius,overlap)
    end)
    if not ok or type(parts)~="table" then result.queryFailed=true return result end
    result.scannedParts=#parts
    local seen={}
    for _,part in ipairs(parts) do
        local model=part:FindFirstAncestorOfClass("Model")
        for _=1,5 do
            if not model or model==Workspace then break end
            if not seen[model] then
                seen[model]=true
                if plausibleImmediateThreat(model) then
                    local actorRoot=U.getRoot(model)
                    local distance=actorRoot and (actorRoot.Position-origin).Magnitude
                        or (part.Position-origin).Magnitude
                    if distance<=radius+12 then
                        result.plausibleModels+=1
                        local cat=hub.combatTargets[model] or hub.trackedWorld[model]
                        local alive=U.alive(model)
                        local tracked=cat=="Mob" or cat=="Elite" or cat=="Boss"
                        local marked=hub.highlights[model]
                        local backup=hub.emergencyMarkers[model]
                        local outline=marked and marked.Parent and marked.Adornee==model
                            and marked.Enabled and marked.OutlineTransparency<1
                        local ring=backup and backup.Parent and backup.Adornee and backup.Enabled
                        local state=not alive and "DEAD_OR_DORMANT"
                            or not actorRoot and "NO_ROOT"
                            or not tracked and "UNCLASSIFIED"
                            or not (outline or ring) and "NO_VISUAL"
                            or "COVERED"
                        if state=="DEAD_OR_DORMANT" then result.deadOrDormant+=1
                        elseif state=="NO_ROOT" then result.withoutRoot+=1
                        elseif state=="UNCLASSIFIED" then result.unclassified+=1
                        elseif state=="NO_VISUAL" then result.missingVisual+=1
                        else result.visible+=1 end
                        if tracked then result.classified+=1 end
                        if #result.samples<18 and state~="COVERED" then
                            result.samples[#result.samples+1]={
                                name=tostring(model.Name):sub(1,65),
                                stage=state,distance=math.floor(distance+0.5),
                                category=cat or "UNCLASSIFIED",
                                replicated=actorRoot~=nil,outlined=not not outline,
                                backup=not not ring,
                            }
                        end
                    end
                end
            end
            local parent=model.Parent
            model=parent and (parent:IsA("Model") and parent
                or parent:FindFirstAncestorOfClass("Model")) or nil
        end
    end
    return result
end

task.spawn(function()
    local overlap=OverlapParams.new()
    overlap.FilterType=Enum.RaycastFilterType.Exclude
    overlap.MaxParts=0 -- 0 means uncapped; NEVER silently drop a close zombie.
    while hub.active do
        local t0=now()
        if cfg.visuals.hostiles~=false then
            local char=LocalPlayer.Character
            local own=char and U.getRoot(char)
            local camera=Workspace.CurrentCamera
            local origin=own and own.Position or (camera and camera.CFrame.Position)
            if origin then
                local ignore={}
                if char then ignore[#ignore+1]=char end
                if camera then ignore[#ignore+1]=camera end
                overlap.FilterDescendantsInstances=ignore
                local ok,parts=pcall(function()
                    return Workspace:GetPartBoundsInRadius(origin,48,overlap)
                end)
                urgentStats.nearPasses+=1
                if ok and type(parts)=="table" then
                    urgentStats.nearParts=#parts
                    urgentStats.nearMax=math.max(urgentStats.nearMax,#parts)
                    local seen={}
                    local added=0
                    for index,part in ipairs(parts) do
                        -- Yield through dense bases; never cap the safety sphere.
                        if index%220==0 then task.wait() end
                        local model=part:FindFirstAncestorOfClass("Model")
                        for level=1,4 do
                            if not model or model==Workspace then break end
                            if not seen[model] then
                                seen[model]=true
                                if plausibleImmediateThreat(model) then
                                    urgentStats.nearCandidateModels+=1
                                    local covered=hasAnyThreatVisual(model)
                                    if not covered and now()>=(urgentNextAttempt[model] or 0) then
                                        urgentStats.missingMarkers+=1
                                        local cat=hub.combatTargets[model] or hub.trackedWorld[model]
                                        local root=U.getRoot(model)
                                        local failure=not cat and "UNCLASSIFIED"
                                            or not root and "ROOT NOT REPLICATED"
                                            or "VISUAL NOT READY"
                                        if failure=="UNCLASSIFIED" then urgentStats.unclassified+=1 end
                                        if failure=="ROOT NOT REPLICATED" then urgentStats.withoutRoot+=1 end
                                        local last=urgentLastGap[model]
                                        if not last or last.reason~=failure or now()-last.at>=1.3 then
                                            urgentLastGap[model]={reason=failure,at=now()}
                                            local history=hub.urgentGapHistory
                                            history[#history+1]={age=math.floor(now()*10)/10,
                                                name=tostring(model.Name):sub(1,70),
                                                state=failure,category=cat or "UNKNOWN",
                                                distance=root and math.floor((root.Position-origin).Magnitude) or nil}
                                            if #history>24 then table.remove(history,1) end
                                        end
                                        queueUrgentCombat(model,"close")
                                        added+=1
                                    end
                                end
                            end
                            local parent=model.Parent
                            if parent and parent:IsA("Model") then
                                model=parent
                            elseif parent then
                                model=parent:FindFirstAncestorOfClass("Model")
                            else
                                model=nil
                            end
                        end
                    end
                    urgentStats.nearProcessed+=added
                else
                    urgentStats.nearQueryErrors+=1
                end
                urgentStats.lastAt=now()
                urgentStats.coveragePasses+=1
            end
        end
        -- Small-sphere query has no MaxParts starvation. Adapt cadence during
        -- heavy streaming, but keep prompt detection even in busy sections.
        local delay=U.deferBroadWorldScan() and 0.28 or 0.18
        if urgentStats.nearParts>1200 then delay=math.max(delay,0.35) urgentStats.backoffs+=1 end
        U.profileWork("closeThreatLane",t0)
        task.wait(delay)
    end
end)

-- Dedicated ESP recovery. Metadata-only zombies can appear in a view
-- container long before their species name/attributes arrive; an unrelated
-- collision part may also be the first nearby part streamed. Independently
-- revisit verified wildlife containers and nearby physical actor assemblies.
local threatRescueStats={
    passes=0,nearby=0,nearParts=0,outerParts=0,
    nearSaturated=0,outerSaturated=0,views=0,queued=0,lastAt=0
}
hub.threatRescueStats=threatRescueStats
local viewSweepCursor=setmetatable({}, {__mode="k"})
local viewFolderSweepCursor=1 -- never starve later streamed creature containers
-- Each CollectionService tag keeps its own cursor. When many zombies share a
-- tag, repeatedly scanning [1..50] silently starved those later in the list.
local taggedThreatSweepCursor={}
-- Recovery for nested/numbered zombie view containers. Rolling cursors keep
-- later streamed zombies from starving on densely populated sections.
local nestedZombieCursor=setmetatable({}, {__mode="k"})
local function rescueNestedThreat(node,maxCount)
    if not node or not node.Parent then return 0 end
    -- A live zombie may be under multiple numbered folders. Descend up to
    -- six wrappers, advancing independent cursors rather than reading first-N.
    local found,visited=0,0
    local queue={{node=node,depth=0}}
    local cursor=1
    local maxVisits=math.max(8,maxCount*5)
    while cursor<=#queue and found<maxCount and visited<maxVisits do
        local entry=queue[cursor]
        cursor+=1
        local current=entry.node
        if current and current.Parent then
            if current:IsA("Model") and plausibleImmediateThreat(current)
                and U.potentialNPC(current) then
                watchActorAttributes(current)
                queueWorldModel(current)
                queueCombatModel(current)
                found+=1
            end
            if entry.depth<6 and (current:IsA("Model") or current:IsA("Folder")) then
                local children=current:GetChildren()
                local count=#children
                if count>0 then
                    local start=nestedZombieCursor[current] or 1
                    local countRead=math.min(count,7,maxVisits-visited)
                    for j=0,countRead-1 do
                        local candidate=children[((start+j-1)%count)+1]
                        visited+=1
                        if candidate:IsA("Model") or candidate:IsA("Folder") then
                            queue[#queue+1]={node=candidate,depth=entry.depth+1}
                        end
                    end
                    nestedZombieCursor[current]=((start+countRead-1)%count)+1
                end
            end
        end
    end
    return found
end
task.spawn(function()
    local overlap=OverlapParams.new()
    overlap.FilterType=Enum.RaycastFilterType.Exclude
    while hub.active do
        local rescueStartedAt=now()
        if cfg.visuals.hostiles~=false then
            local own=LocalPlayer.Character and U.getRoot(LocalPlayer.Character)
            local camera=Workspace.CurrentCamera
            local origin=own and own.Position or (camera and camera.CFrame.Position)
            local queued=0
            if origin then
                local ignore={}
                if LocalPlayer.Character then ignore[#ignore+1]=LocalPlayer.Character end
                if camera then ignore[#ignore+1]=camera end
                overlap.FilterDescendantsInstances=ignore
                local seen={}
                local inspected=0
                local function scanNearby(radius,partLimit,modelBudget)
                    if radius<=0 or inspected>=modelBudget then return 0 end
                    overlap.MaxParts=partLimit
                    local ok,parts=pcall(function()
                        return Workspace:GetPartBoundsInRadius(origin,radius,overlap)
                    end)
                    if not ok or type(parts)~="table" then return 0 end
                    for _,part in ipairs(parts) do
                        local model=part:FindFirstAncestorOfClass("Model")
                        for _=1,4 do
                            if not model or model==Workspace then break end
                            if not seen[model] then
                                seen[model]=true
                                inspected+=1
                                if plausibleImmediateThreat(model)
                                    and U.potentialNPC(model) then
                                    queueCombatModel(model)
                                    queueWorldModel(model)
                                    queued+=1
                                end
                            end
                            local parent=model.Parent
                            if parent and parent:IsA("Model") then
                                model=parent
                            elseif parent then
                                model=parent:FindFirstAncestorOfClass("Model")
                            else
                                model=nil
                            end
                        end
                        if inspected>=modelBudget then break end
                    end
                    return #parts
                end
                -- Always scan the imminent-threat radius first. A single broad
                -- physics query can be filled with buildings/props, starving a
                -- nearby zombie that is about to enter melee range.
                -- The 48-stud urgent lane is uncapped and independently maintained.
                -- This wider pass is fallback coverage, not a critical attack timer.
                local closeRadius=125
                threatRescueStats.nearParts=scanNearby(closeRadius,185,85)
                if threatRescueStats.nearParts>=185 then
                    threatRescueStats.nearSaturated+=1
                end
                -- The wider pass runs every second cycle to keep long matches
                -- responsive even in large settlements.
                local outerEvery=U.deferBroadWorldScan() and 6
                    or math.max(3,U.outerScanEvery(hub.performance.avgFrameMs))
                if outerEvery>2 then hub.performance.outerScanBackoffs+=1 end
                if threatRescueStats.passes%outerEvery==0 then
                    local outerRadius=480 -- local rescue only; full-map instances arrive via streams/scans
                    threatRescueStats.outerParts=scanNearby(outerRadius,190,125)
                    if threatRescueStats.outerParts>=190 then
                        threatRescueStats.outerSaturated+=1
                    end
                end
                threatRescueStats.nearby=inspected
            end
            -- Round-robin, not first-N forever: cover all streamed numeric
            -- wildlife views even on densely populated maps.
            -- Bounded round-robin over all streamed creature containers.
            -- A fixed first-12 scan misses later sections forever; scanning
            -- every container on each pass can stall dense terrain streaming.
            local views={}
            for _,container in ipairs(Workspace:GetChildren()) do
                local n=container.Name:lower()
                local simple=n:gsub("[%s_%-]","")
                local namedActors=simple=="zombies" or simple=="npcs"
                    or simple=="mobs" or simple=="enemies"
                    or simple=="creatures" or simple=="animals"
                if (container:IsA("Folder") or container:IsA("Model"))
                    and (namedActors or (n:find("view",1,true)
                        and (n:find("wild",1,true) or n:find("animal",1,true)
                            or n:find("zombie",1,true) or n:find("creature",1,true)
                            or n:find("npc",1,true) or n:find("mob",1,true)
                            or n:find("enemy",1,true)))) then
                    views[#views+1]=container
                end
            end
            local seenViews=math.min(U.deferBroadWorldScan() and 4 or 7,#views)
            for offset=0,seenViews-1 do
                local idx=((viewFolderSweepCursor+offset-1)%#views)+1
                local container=views[idx]
                local children=container:GetChildren()
                local count=#children
                if count>0 then
                    local startIndex=viewSweepCursor[container] or 1
                    local budget=math.min(U.deferBroadWorldScan() and 25 or 55,count)
                    for step=0,budget-1 do
                        local index=((startIndex+step-1)%count)+1
                        local model=children[index]
                        if model and (model:IsA("Model") or model:IsA("Folder")) then
                            queued+=rescueNestedThreat(model,3)
                        end
                    end
                    viewSweepCursor[container]=((startIndex+budget-1)%count)+1
                end
            end
            if #views>0 then
                viewFolderSweepCursor=((viewFolderSweepCursor+seenViews-1)%#views)+1
            end
            threatRescueStats.views=seenViews
            -- Roblox server scripts can tag zombies without naming the model.
            -- Sweep the explicit hostile tags at a lower cadence (not per frame).
            if threatRescueStats.passes%5==0 then
                for _,tag in ipairs({"Zombie","Zombies","Mob","NPC","Enemy","Hostile","Creature"}) do
                    local ok,tagged=pcall(function() return CollectionService:GetTagged(tag) end)
                    if ok and type(tagged)=="table" and #tagged>0 then
                        local count=#tagged
                        local start=taggedThreatSweepCursor[tag] or 1
                        local budget=math.min(count,U.deferBroadWorldScan() and 18 or 36)
                        for step=0,budget-1 do
                            local index=((start+step-1)%count)+1
                            local node=tagged[index]
                            if node and node.Parent then
                                local model=node:IsA("Model") and node
                                    or node:FindFirstAncestorOfClass("Model")
                                if model and plausibleImmediateThreat(model)
                                    and U.potentialNPC(model) then
                                    queueCombatModel(model)
                                    queueWorldModel(model)
                                    queued+=1
                                end
                            end
                        end
                        taggedThreatSweepCursor[tag]=((start+budget-1)%count)+1
                    end
                end
            end
            threatRescueStats.passes+=1
            threatRescueStats.queued+=queued
            threatRescueStats.lastAt=now()
        end
        U.profileWork("threatRescue",rescueStartedAt)
        local profile=hub.performance.subsystems.threatRescue
        local busy=U.deferBroadWorldScan()
            or (profile and profile.avgMs and profile.avgMs>8)
        threatRescueStats.adaptiveDelay=busy and 1.50 or 1.05
        task.wait(threatRescueStats.adaptiveDelay)
    end
end)
-- Do not invalidate the entire aim target list for every bullet tracer,
-- particle, decoration part, or short-lived effect added to Workspace.
function U.targetCacheRelevantDescendant(d)
    if d:IsA("Model") or d:IsA("Humanoid") or d:IsA("AnimationController") then
        return true
    end
    if d:IsA("BasePart") then
        local n=d.Name:lower()
        return n=="head" or n=="humanoidrootpart" or n=="rootpart"
            or n=="root" or n=="torso" or n=="uppertorso"
            or n=="lowertorso" or n=="body" or n=="chest"
            or n=="muzzle" or n=="snout" or n=="skull"
            or n=="face" or n=="pelvis" or n=="hips"
            or n=="lower torso"
    end
    if d:IsA("ValueBase") then
        local n=d.Name:lower()
        return n=="species" or n=="animalspecies" or n=="entityspecies"
            or n=="mobspecies" or n=="npcspecies" or n=="animaltype"
            or n=="health" or n=="hp" or n=="hitpoints" or n=="entityid"
            or n=="animalid" or n=="mobtype" or n=="npctype"
            or n=="alive" or n=="isalive" or n=="hostile"
            or n=="dead" or n=="isdead" or n=="state" or n=="status"
    end
    return false
end
connect(Workspace.DescendantAdded,function(d)
    markOutlineAssemblyChanged(d)
    if d:IsA("Model") then
        watchActorAttributes(d)
        local guard=hub.streamingGuard
        guard.recentModelAdds+=1
        guard.modelAddsTotal+=1
    end
    if U.targetCacheRelevantDescendant(d) and hub.runtime.targetDiscoveryCache then
        hub.runtime.targetDiscoveryCache.expires=0
    end
    if d:IsA("BillboardGui") then U.registerPinnedBillboard(d) end
    if d:IsA("ValueBase") then watchActorValue(d) end
    if d:IsA("Model") or (d:IsA("BasePart") and (isSleepingBag(d) or isAirdrop(d))) then
        queueWorldModel(d)
    end
    -- Queue model reclassification once per streaming batch. Late health,
    -- humanoid and species metadata still refresh ancestors up to four levels.
    if U.targetCacheRelevantDescendant(d) then
        local node=d:IsA("Model") and d or d.Parent
        for _=1,4 do
            if not node or node==Workspace then break end
            if node:IsA("Model") then
                queueCombatModel(node)
                -- Humanoid/head/rig stream-in near the player gets an urgent
                -- priority pass instead of waiting behind decorative models.
                if plausibleImmediateThreat(node) then
                    watchActorAttributes(node)
                    local root=node.PrimaryPart or node:FindFirstChild("HumanoidRootPart")
                        or node:FindFirstChild("Root") or node:FindFirstChild("Torso")
                        or node:FindFirstChildWhichIsA("BasePart",true)
                    local origin=U.espObserverPosition()
                    if root and origin and (root.Position-origin).Magnitude<200 then
                        queueUrgentCombat(node,"stream")
                    end
                end
            end
            node=node.Parent
        end
    end
end)
connect(Workspace.DescendantRemoving,function(d)
    markOutlineAssemblyChanged(d)
    if d:IsA("Model") and actorAttributeConnections[d] then
        pcall(function() actorAttributeConnections[d]:Disconnect() end)
        actorAttributeConnections[d]=nil
    end
    if d:IsA("ValueBase") and actorValueConnections[d] then
        pcall(function() actorValueConnections[d]:Disconnect() end)
        actorValueConnections[d]=nil
    end
    if d:IsA("Model") then
        pendingUrgentCombat[d]=nil
        urgentNextAttempt[d]=nil
        urgentFirstSeen[d]=nil
        urgentLastGap[d]=nil
        urgentRetryAttempts[d]=nil
    end
    if U.targetCacheRelevantDescendant(d) and hub.runtime.targetDiscoveryCache then
        hub.runtime.targetDiscoveryCache.expires=0
    end
    if hub.trackedWorld[d] then hub.trackedWorld[d]=nil clearVisual(d) end
    if d:IsA("Model") then
        if Players:GetPlayerFromCharacter(d) then clearVisual(d) end
        U.releaseDeathWatch(d)
        if U.registryForget then U.registryForget(d,"Workspace removal") end
        pendingWorldModels[d]=nil
        pendingCombatModels[d]=nil
        healthObjectCache[d]=nil
        creatureIdCache[d]=nil
        occupiedSeatCache[d]=nil
        displayNames[d]=nil
        displayNameCache[d]=nil
        headAimCache[d]=nil
        if hub.lastTarget==d then hub.lastTarget=nil end
    end
    hub.combatCandidates[d]=nil
    hub.combatTargets[d]=nil
    hub.runtime.candidateClassifyDue[d]=nil
    airdropStateCache[d]=nil
end)

local function setWorldESP(value)
    cfg.visuals.worldESP=value~=false
    if not cfg.visuals.worldESP then
        -- Do not clear live zombie/wolf/animal markers when hiding loot/world
        -- objects. Their dedicated Hostile PvE toggle owns those visuals.
        for obj,cat in pairs(hub.trackedWorld) do
            if not isThreatVisual(cat) then clearVisual(obj) end
        end
    end
end
hub.setWorldESP=setWorldESP

-- On-demand, read-only inspection of streamed character equipment. It never
-- edits transparency, meshes, accessories, clothing, or Roblox avatar settings.
function hub:debugPlayerAppearance(maxDistance)
    maxDistance=math.clamp(tonumber(maxDistance) or 550,60,2000)
    local char=LocalPlayer.Character
    local ownRoot=char and (char:FindFirstChild("HumanoidRootPart") or U.getRoot(char))
    local players={}
    for _,player in ipairs(Players:GetPlayers()) do
        if player~=LocalPlayer and player.Character then
            local model=player.Character
            local root=model:FindFirstChild("HumanoidRootPart")
                or model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")
            local distance=(root and ownRoot) and (root.Position-ownRoot.Position).Magnitude or math.huge
            if distance<=maxDistance then
                local appearance={
                    name=player.Name, distance=math.floor(distance+0.5),
                    nativeHead=model:FindFirstChild("Head")~=nil,
                    nativeRoot=model:FindFirstChild("HumanoidRootPart")~=nil,
                    accessories=0, layeredClothing=0, meshParts=0,
                    visibleParts=0, invisibleParts=0, localHiddenParts=0,
                    suspectedArmourModels=0, clothing=0,
                    outline=hub.highlights[model]~=nil,
                    tag=hub.tags[model]~=nil,
                    tagAnchor=hub.tags[model] and hub.tags[model].Adornee and hub.tags[model].Adornee.Name or nil,
                }
                local descendants=model:GetDescendants()
                appearance.descendants=#descendants
                for i=1,math.min(#descendants,650) do
                    local d=descendants[i]
                    if d:IsA("Accessory") then appearance.accessories+=1 end
                    if d:IsA("WrapLayer") then appearance.layeredClothing+=1 end
                    if d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic") then appearance.clothing+=1 end
                    if d:IsA("Model") then
                        local name=d.Name:lower()
                        if name:find("armor",1,true) or name:find("armour",1,true)
                            or name:find("helmet",1,true) or name:find("vest",1,true) then
                            appearance.suspectedArmourModels+=1
                        end
                    end
                    if d:IsA("BasePart") then
                        if d:IsA("MeshPart") then appearance.meshParts+=1 end
                        if d.Transparency>=0.98 then appearance.invisibleParts+=1
                        else appearance.visibleParts+=1 end
                        if d.LocalTransparencyModifier>=0.98 then appearance.localHiddenParts+=1 end
                    end
                end
                players[#players+1]=appearance
            end
        end
    end
    table.sort(players,function(a,b) return a.distance<b.distance end)
    while #players>12 do table.remove(players) end
    return {version=VERSION,range=maxDistance,count=#players,players=players}
end

-- Zero is the explicit unlimited policy for client-replicated players.
-- Positive ranges remain meaningful to independently limited world objects.
function U.playerEspWithinRange(distance,range)
    return type(distance)=="number" and distance>=0
        and distance<math.huge and type(range)=="number"
        and range>=0 and (range==0 or distance<=range)
end
local function updatePlayerVisual(player,ownRoot)
    local model=player.Character
    if not model then return end
    if not U.alive(model) then clearVisual(model) return end
    if not cfg.visuals.players then clearVisual(model) return end
    local root=U.getRoot(model)
    ownRoot=ownRoot or (LocalPlayer.Character and U.getRoot(LocalPlayer.Character))
    local observer=U.espObserverPosition()
    -- Player ESP is unbounded for available client-side characters.
    -- No client-side technique can invent a server-only character location.
    if not root or not observer then
        -- A stream-in/stream-out frame is not a death event. Preserve an
        -- existing player marker briefly instead of blinking the enemy away.
        local last=hub.runtime.playerEspLastRootAt and hub.runtime.playerEspLastRootAt[model] or 0
        if now()-last>1.1 then clearVisual(model) end
        return
    end
    if not U.playerEspWithinRange((root.Position-observer).Magnitude,cfg.visuals.playerRange) then
        clearVisual(model)
        return
    end
    hub.runtime.playerEspLastRootAt=hub.runtime.playerEspLastRootAt
        or setmetatable({}, {__mode="k"})
    hub.runtime.playerEspLastRootAt[model]=now()
    local category=isFriendly(player) and "FriendlyPlayer" or "EnemyPlayer"
    U.registryUpsert(model,category,player,"player-visual")
    local distance=(root.Position-observer).Magnitude
    local h=addHighlight(model,category,distance)
    if h then h.OutlineColor=colours[category] end
    -- Player safety sentinel is independent of Highlight rendering and
    -- name-tag preferences; even an engine-hidden outline leaves a tiny
    -- always-on-top hollow ring. It never changes the player's rig/armour.
    ensureEmergencyMarker(model,category,distance)
    if cfg.visuals.playerTags then
        local dist=math.floor(distance+0.5)
        local tagRange=cfg.visuals.playerRange
        if tagRange==0 or dist<=tagRange then
            local nameText=dist>1800 and player.Name
                or string.format("%s  •  %d",player.Name,dist)
            addTag(model,category,nameText,tagRange,10)
        else
            removeTag(model)
        end
    else removeTag(model) end
end
connect(Players.PlayerRemoving,function(player)
    if player.Character then clearVisual(player.Character) end
end)

updateWorldVisual=function(obj,category,ownRoot)
    if not obj.Parent or U.playerCharacterAncestor(obj) then
        clearVisual(obj)
        hub.trackedWorld[obj]=nil
        return
    end
    -- Stale world/ESP records can remain after an unlabeled native mount
    -- becomes linked to our rider. Evict them before adding any visual.
    if (category=="Boss" or category=="Elite" or category=="Mob")
        and U.ownedCreature(obj) then
        clearVisual(obj)
        hub.trackedWorld[obj]=nil
        hub.combatTargets[obj]=nil
        hub.combatCandidates[obj]=nil
        if hub.lastTarget==obj then hub.lastTarget=nil end
        if hub.runtime.targetDiscoveryCache then
            hub.runtime.targetDiscoveryCache.expires=0
        end
        return
    end
    if (category=="Boss" or category=="Elite" or category=="Mob")
        and U.corpseEvidence(obj) then
        hub.trackedWorld[obj]="LootBody"
        hub.combatTargets[obj]=nil
        hub.combatCandidates[obj]=nil
        category="LootBody"
    end
    if (category=="Boss" or category=="Elite" or category=="Mob") and not U.alive(obj) then
        clearVisual(obj)
        hub.combatTargets[obj]=nil
        hub.trackedWorld[obj]=nil
        return
    end
    if not U.worldVisualCategoryEnabled(category,cfg.visuals.worldESP,
        cfg.visuals.hostiles) then clearVisual(obj) return end
    local root=tagAnchor(obj)
    local observer=U.espObserverPosition()
    if not observer or not root then
        clearVisual(obj)
        return
    end
    local distFromObserver=(root.Position-observer).Magnitude
    if not U.playerEspWithinRange(distFromObserver,cfg.visuals.maxDistance) then
        clearVisual(obj)
        return
    end
    local enabled = category=="LootBody"
        or (category=="SleepingBag" and cfg.visuals.sleepingBags) or (category=="Airdrop" and cfg.visuals.airdrops)
        or ((category=="Boss" or category=="Elite" or category=="Mob") and cfg.visuals.hostiles)
    if not enabled then clearVisual(obj) return end
    local visualCategory=category
    local dropState=nil
    if category=="Airdrop" then
        dropState=airdropState(obj)
        if dropState=="OPENED" then visualCategory="AirdropOpened" end
    end
    if category=="Boss" or category=="Elite" or category=="Mob" then
        U.registryUpsert(obj,category,nil,"mob-visual")
    end
    local h=addHighlight(obj,visualCategory,distFromObserver)
    if h then h.OutlineColor=colours[visualCategory] or Color3.new(1,1,1) end
    if category=="Boss" or category=="Elite" or category=="Mob" then
        -- Outlines may be denied by the finite Highlight budget, or silently
        -- not render after streamed rig changes. Keep an independent ring.
        ensureEmergencyMarker(obj,visualCategory,distFromObserver)
    else
        removeEmergencyMarker(obj)
    end
    local wantsTag=(category=="SleepingBag" or category=="Airdrop" or category=="LootBody") and cfg.visuals.worldTags
        or ((category=="Boss" or category=="Elite" or category=="Mob") and cfg.visuals.hostileTags)
    if wantsTag then
        local dist=math.floor(distFromObserver+0.5)
        local isAimTarget=hub.lastTarget==obj and (hub.aimState=="LOCK" or hub.aimState=="PULL" or hub.aimState=="HOLD")
        local tagRange,text,textSize
        if category=="LootBody" then
            tagRange=U.visualLabelRange(cfg.visuals.maxDistance,1000)
            local sourceName=tostring(U.creatureDisplayName(obj) or obj.Name)
            if U.corpseName(sourceName) then sourceName="BODY" end
            text="LOOT BODY  •  "..string.upper(sourceName)
            if dist<=300 then text=text.."  •  "..dist end
            textSize=10
        elseif category=="SleepingBag" then
            tagRange=U.visualLabelRange(cfg.visuals.maxDistance,500)
            text=dist<=180 and ("SLEEPING BAG  •  "..dist) or "SLEEPING BAG"
            textSize=10
        elseif category=="Airdrop" then
            tagRange=U.visualLabelRange(cfg.visuals.maxDistance,1400)
            text="AIRDROP  "..tostring(dropState or "UNKNOWN")
            if dist<=350 then text=text.."  •  "..dist end
            textSize=10
        else
            local name=string.upper(U.creatureDisplayName(obj))
            if isAimTarget then
                tagRange=U.visualLabelRange(cfg.visuals.maxDistance,800)
                text="▶  "..name.."  •  "..dist
                textSize=11
            elseif category=="Boss" then
                tagRange=U.visualLabelRange(cfg.visuals.maxDistance,650)
                text=dist<=250 and (name.."  •  "..dist) or name
                textSize=10
            elseif category=="Elite" then
                tagRange=U.visualLabelRange(cfg.visuals.maxDistance,450)
                text=dist<=220 and (name.."  •  "..dist) or name
                textSize=10
            else
                -- Ordinary mobs/animals keep their outline at full ESP range, but
                -- labels only appear nearby. This is the main video-guided clutter fix.
                tagRange=U.visualLabelRange(cfg.visuals.maxDistance,175)
                text=name.."  •  "..dist
                textSize=10
            end
        end
        if tagRange==0 or dist<=tagRange then
            addTag(obj,visualCategory,text,tagRange,textSize)
        else
            removeTag(obj)
        end
    else removeTag(obj) end
end

-- ESP reconciliation is separate from initial discovery and aiming.
-- The registry remains the canonical actor membership source; only a small
-- nearest-first batch of missing outlines is retried each cycle.
function hub:debugEspReliability()
    local observer=U.espObserverPosition()
    local people={eligible=0,outlined=0,backup=0,missingBoth=0,withoutRoot=0,examples={}}
    for _,player in ipairs(Players:GetPlayers()) do
        if player~=LocalPlayer and player.Character then
            local model=player.Character
            if model.Parent and U.alive(model) then
                local root=U.getRoot(model)
                if root and observer then
                    people.eligible+=1
                    local h=hub.highlights[model]
                    local b=hub.emergencyMarkers[model]
                    local outline=h and h.Parent and h.Adornee==model and h.Enabled
                    local backup=b and b.Parent and b.Adornee
                    if outline then people.outlined+=1 end
                    if backup then people.backup+=1 end
                    if not outline and not backup then
                        people.missingBoth+=1
                        if #people.examples<6 then people.examples[#people.examples+1]=player.Name end
                    end
                else
                    people.withoutRoot+=1
                end
            end
        end
    end
    return {version=VERSION,player=people,
        recentGaps=deepCopy(hub.urgentGapHistory),
        closeThreat={
            passes=urgentStats.nearPasses,parts=urgentStats.nearParts,maxParts=urgentStats.nearMax,
            queued=urgentStats.queued,attempted=urgentStats.attempted,
            classified=urgentStats.classified,visuals=urgentStats.visuals,
            skipped=urgentStats.skipped,queryErrors=urgentStats.nearQueryErrors,
            candidates=urgentStats.nearCandidateModels,backoffs=urgentStats.backoffs,
            noMarker=urgentStats.missingMarkers,unclassified=urgentStats.unclassified,
            withoutRoot=urgentStats.withoutRoot,repairFailed=urgentStats.repairFailed,
            maxQueue=urgentStats.maxQueue,avgVisibleMs=urgentStats.avgVisibleMs,
            retried=urgentStats.retried,
            retryExhausted=urgentStats.retryExhausted,
            classificationRetries=urgentStats.classificationRetries,
            markerRetries=urgentStats.markerRetries},
        highlightBudget=MAX_HUB_OUTLINES,
        geometryRefreshes=hub.highlightStats.geometryRefreshes or 0,
        surveyCycles=globalActorSurvey.cycle,
        surveyVisited=globalActorSurvey.visited,
        surveyQueued=globalActorSurvey.queued,
        actorAttributeEvents=hub.streamingGuard.actorAttributeEvents or 0,
        viewScanDepth=6}
end

local espNextRepair=setmetatable({}, {__mode="k"})
function U.espRepairPriority(record,distance)
    if record and record.userId then return 3 end
    if distance<180 then return 2 end
    return 1
end
task.spawn(function()
    while hub.active do
        local stats=hub.espReconcile
        local t=now()
        stats.passes+=1
        local own=LocalPlayer.Character and U.getRoot(LocalPlayer.Character)
        local observer=U.espObserverPosition()
        local candidates={}
        local scanned,missing=0,0
        if observer then
            for model,record in pairs(hub.entityRegistry.records) do
                scanned+=1
                if record and record.state=="alive" and model and model.Parent
                    and (record.userId or not U.ownedCreature(model))
                    and (record.userId and cfg.visuals.players
                        or (not record.userId and U.worldVisualCategoryEnabled(record.category,
                            cfg.visuals.worldESP,cfg.visuals.hostiles)))
                    and not hasAnyThreatVisual(model)
                    and t>=(espNextRepair[model] or 0) then
                    local root=U.getRoot(model)
                    if root then
                        local distance=(root.Position-observer).Magnitude
                        local coverage=record.userId and cfg.visuals.playerRange
                            or cfg.visuals.maxDistance
                        if U.playerEspWithinRange(distance,coverage) then
                            missing+=1
                            candidates[#candidates+1]={
                                model=model,record=record,distance=distance,
                                priority=U.espRepairPriority(record,distance)
                            }
                        end
                    end
                end
            end
            table.sort(candidates,function(a,b)
                if a.priority~=b.priority then return a.priority>b.priority end
                return a.distance<b.distance
            end)
            local batch=math.min(#candidates,U.deferBroadWorldScan() and 12 or 40)
            if batch<#candidates then hub.streamingGuard.reconcileBackoffs+=1 end
            for i=1,batch do
                local item=candidates[i]
                local model=item.model
                espNextRepair[model]=t+0.75
                local aliveOk,isAlive=U.safeSubsystemCall("reconcileAlive",U.alive,model)
                if aliveOk and isAlive and model.Parent then
                    stats.attempts+=1
                    if item.record.userId then
                        local player=Players:GetPlayerByUserId(item.record.userId)
                        if player and player.Character==model then
                            U.safeSubsystemCall("reconcilePlayer",updatePlayerVisual,player,own)
                        end
                    else
                        hub.trackedWorld[model]=item.record.category
                        U.safeSubsystemCall("reconcileWorld",updateWorldVisual,
                            model,item.record.category,own)
                    end
                    if hasAnyThreatVisual(model) then stats.repaired+=1 end
                end
            end
            stats.skipped+=math.max(0,#candidates-batch)
        end
        stats.scanned=scanned
        stats.missing=missing
        task.wait(0.60)
    end
end)
-- Plan a bounded visual frame without sorting every distant/decorative
-- object. Reserve a fifth of each busy frame for far progress so nearby
-- hostiles cannot indefinitely starve full-sector ESP.
function U.planWorldVisualJobs(due,budget,cursor)
    budget=math.max(0,math.floor(tonumber(budget) or 0))
    local close,ordinary={},{}
    for _,job in ipairs(due or {}) do
        if job.hostile and job.distance<240 then
            close[#close+1]=job
        else
            ordinary[#ordinary+1]=job
        end
    end
    table.sort(close,function(a,b) return a.distance<b.distance end)
    local selected={}
    local keepOrdinary=(#ordinary>0 and #close>0)
        and math.max(1,math.floor(budget*0.20)) or 0
    local priorityCount=math.min(#close,math.max(0,budget-keepOrdinary))
    for i=1,priorityCount do selected[#selected+1]=close[i] end
    local newCursor=1
    if #ordinary>0 then
        local index=(math.floor(tonumber(cursor) or 1)-1)%#ordinary+1
        local take=math.min(#ordinary,math.max(0,budget-#selected))
        for _=1,take do
            selected[#selected+1]=ordinary[index]
            index=(index%#ordinary)+1
        end
        newCursor=index
    end
    -- If the frame had fewer distant items, use remaining slots for other
    -- close threats rather than wasting the time budget.
    for i=priorityCount+1,#close do
        if #selected>=budget then break end
        selected[#selected+1]=close[i]
    end
    return selected,newCursor,#close,#ordinary
end

local visualNextUpdate=setmetatable({}, {__mode="k"})
local combatRefreshDue=setmetatable({}, {__mode="k"})
local combatVisualRetryDue=setmetatable({}, {__mode="k"})
task.spawn(function()
    local nextPlayerRefresh=0
    local nextCombatRefresh=0
    local nextNameRefresh=0
    while hub.active do
        local visualStartedAt=now()
        local t=now()
        local char=LocalPlayer.Character
        local ownRoot=char and U.getRoot(char)
        local sharedObserver=U.espObserverPosition()
        if t>=nextPlayerRefresh then
            nextPlayerRefresh=t+0.18
            for _,p in ipairs(Players:GetPlayers()) do
                if p~=LocalPlayer then
                    U.safeSubsystemCall("playerVisual",updatePlayerVisual,p,ownRoot)
                end
            end
        end
        -- In the previous loop, every due world model could request a
        -- Highlight/label refresh in one tick. Prioritise near threats, cap
        -- expensive work, and leave deferred entries eligible next tick.
        local due={}
        for obj,cat in pairs(hub.trackedWorld) do
            if obj and obj.Parent and t>=(visualNextUpdate[obj] or 0) then
                local hostile=cat=="Boss" or cat=="Elite" or cat=="Mob"
                local root=tagAnchor(obj)
                local distance=(root and sharedObserver)
                    and (root.Position-sharedObserver).Magnitude or math.huge
                due[#due+1]={obj=obj,cat=cat,hostile=hostile,distance=distance}
            end
        end
        local budget=U.worldVisualBatchBudget(hub.performance.avgFrameMs)
        local planned,nextCursor,nearCount,otherCount=U.planWorldVisualJobs(
            due,budget,hub.runtime.worldVisualCursor or 1)
        hub.runtime.worldVisualCursor=nextCursor
        hub.runtime.worldVisualScheduler=hub.runtime.worldVisualScheduler
            or {processed=0,deferred=0,failures=0,combatRefresh=0}
        local scheduler=hub.runtime.worldVisualScheduler
        scheduler.due=#due
        scheduler.nearDue=nearCount
        scheduler.distantDue=otherCount
        scheduler.lastSelected=#planned
        scheduler.deferred+=math.max(0,#due-#planned)
        for _,job in ipairs(planned) do
            local obj,cat,dist=job.obj,job.cat,job.distance
            local alive=true
            if job.hostile then
                local ok,result=U.safeSubsystemCall("hostileAlive",U.alive,obj)
                alive=ok and result==true
            end
            if job.hostile and not alive then
                U.safeSubsystemCall("worldTargetDeath",hub.onTargetDeath,
                    obj,"visual refresh dead")
                visualNextUpdate[obj]=nil
            else
                local ok=U.safeSubsystemCall("worldVisual",updateWorldVisual,obj,cat,ownRoot)
                if not ok then scheduler.failures+=1 end
                local delay=not ok and 0.8
                    or (job.hostile and dist<190 and 0.14
                        or (dist>1800 and 0.72 or dist>900 and 0.44 or 0.26))
                visualNextUpdate[obj]=t+delay
            end
            scheduler.processed+=1
        end
        if t>=nextCombatRefresh then
            nextCombatRefresh=t+0.75
            local dueCombat={}
            for model,_ in pairs(hub.combatCandidates) do
                if model and model.Parent and t>=(combatRefreshDue[model] or 0) then
                    local root=U.getRoot(model)
                    local distance=(root and sharedObserver)
                        and (root.Position-sharedObserver).Magnitude or math.huge
                    dueCombat[#dueCombat+1]={model=model,distance=distance}
                end
            end
            table.sort(dueCombat,function(a,b) return a.distance<b.distance end)
            local combatBudget=U.combatRefreshBatchBudget(hub.performance.avgFrameMs)
            local scheduler=hub.runtime.worldVisualScheduler
            scheduler.combatDeferred=(scheduler.combatDeferred or 0)
                +math.max(0,#dueCombat-combatBudget)
            for i=1,math.min(#dueCombat,combatBudget) do
                local model=dueCombat[i].model
                -- A completed batch becomes temporarily ineligible so the
                -- next refresh reaches later streamed actors (no first-N starvation).
                combatRefreshDue[model]=t+2.35
                U.safeSubsystemCall("combatRefresh",U.refreshCombatModel,model)
                scheduler.combatRefresh+=1
            end

            -- A distant rig whose outline can never allocate must not take
            -- all twenty-four zombie repair slots ahead of a close attacker.
            local missing={}
            for model,category in pairs(hub.combatTargets) do
                if model and model.Parent and (category=="Mob" or category=="Elite"
                    or category=="Boss") and t>=(combatVisualRetryDue[model] or 0)
                    and not (hub.highlights[model] and hub.highlights[model].Parent) then
                    local root=U.getRoot(model)
                    local distance=(root and sharedObserver)
                        and (root.Position-sharedObserver).Magnitude or math.huge
                    missing[#missing+1]={model=model,category=category,distance=distance}
                end
            end
            table.sort(missing,function(a,b) return a.distance<b.distance end)
            local retries=0
            for i=1,math.min(24,#missing) do
                local item=missing[i]
                local model=item.model
                combatVisualRetryDue[model]=t+2.1
                local ok,alive=U.safeSubsystemCall("retryAlive",U.alive,model)
                if ok and alive and model.Parent then
                    hub.trackedWorld[model]=item.category
                    U.safeSubsystemCall("hostileVisualRetry",updateWorldVisual,
                        model,item.category,ownRoot)
                    retries+=1
                end
            end
            hub.streamingGuard.zombieVisualRetryCount=
                (hub.streamingGuard.zombieVisualRetryCount or 0)+retries
        end
        if t>=nextNameRefresh then
            nextNameRefresh=t+2.5
            U.safeSubsystemCall("pinnedNames",U.refreshPinnedDisplayNames)
        end
        U.profileWork("worldVisual",visualStartedAt)
        task.wait(0.12)
    end
end)
-- Public adapters for ore visuals, UI and cleanup after the ESP scope ends.
U.colours=colours
U.visualContainer=visualContainer
U.MAX_HUB_OUTLINES=MAX_HUB_OUTLINES
U.MAX_WORLD_OUTLINES=MAX_WORLD_OUTLINES
U.MAX_ORE_OUTLINES=MAX_ORE_OUTLINES
U.addHighlight=addHighlight
U.tagAnchor=tagAnchor
U.removeEmergencyMarker=removeEmergencyMarker
U.addTag=addTag
U.removeTag=removeTag
U.clearVisual=clearVisual
U.pendingWorldModels=pendingWorldModels
U.pendingCombatModels=pendingCombatModels
U.actorAttributeConnections=actorAttributeConnections
U.actorValueConnections=actorValueConnections
U.threatRescueStats=threatRescueStats
U.setWorldESP=setWorldESP
U.updateWorldVisual=updateWorldVisual
end -- ESP scope
-- Limit the top-level Luau register footprint. Ore functions exported via
-- hub and U remain available after this block; 20+ private locals do not.
do
-- ---------- Opt-in ore and drill-deposit finder ----------
-- Purely local visuals; no mining, placement, remotes or terrain mutation.
-- Initial discovery runs only when enabled so join-time terrain streaming
-- retains priority over a potentially large map-wide resource traversal.
local oreFinder={
    records=setmetatable({}, {__mode="k"}),
    pending=setmetatable({}, {__mode="k"}),
    pendingDeposits=setmetatable({}, {__mode="k"}),
    materialCache=setmetatable({}, {__mode="k"}),
    sourceOwners=setmetatable({}, {__mode="k"}),
    visualOwners=setmetatable({}, {__mode="k"}),
    anchorCache=setmetatable({}, {__mode="k"}),
    validationRemaining=0,
    lastSectorJump=-1e9,
    lastSectorSweep=-1e9,
    lastTaggedScanAt=0,
    tagScanActive=false,
    nextVisual=setmetatable({}, {__mode="k"}),
    generation=0,
    activeScan=false,
    recordCount=0,
    stats={scanned=0,confirmed=0,deposits=0,nodes=0,shown=0,scanCompleted=false,
        lastScanAt=0,unknown=0,filterRefreshes=0,broadRefreshes=0,
        suppressedBroadScans=0,hiddenVisualUpdates=0},
}
hub.oreFinder=oreFinder

local ORE_KINDS={
    {"bogiron","Bog Iron"},{"froststone","Frost Stone"},
    {"sunstone","Sunstone"},{"amberite","Amberite"},
    {"titanium","Titanium"},{"sulfur","Sulfur"},
    {"copper","Copper"},{"silver","Silver"},{"gold","Gold"},
    {"coal","Coal"},{"iron","Iron"},{"frost","Frost"}
}
local ORE_MARKERS={"ore","mineral","deposit","seam","vein","mining","mineable",
    "drillspot","drillsite","rocknode","rockore"}
local ORE_ATTRIBUTE_NAMES={"OreType","OreName","MineralType","MineralName","ResourceType",
    "ResourceName","DepositType","DepositName","NodeType","MaterialType","RockType",
    "Drillable","IsDrillable","Mineable","IsMineable","Harvestable","IsHarvestable"}
local function oreCompact(v)
    return tostring(v or ""):lower():gsub("[^%w]","")
end
local function oreContainsAny(s,tokens)
    for _,token in ipairs(tokens) do
        if s:find(token,1,true) then return true end
    end
    return false
end

-- This predicate intentionally uses only strings. The same production
-- function is executed in CI with deposit, node and false-positive fixtures.
function U.oreClassifySignals(name,tags,attributes,parentName)
    local n=oreCompact(name)
    local tag=oreCompact(tags)
    local attr=oreCompact(attributes)
    local parent=oreCompact(parentName)
    if n=="" or n=="ores" or n=="orenodes" or n=="oredeposits"
        or n=="resources" or n=="mineraldeposits" or n=="minerals"
        or n=="deposits" or n=="miningnodes" then return nil,nil end
    -- A placed drill or bore rig is NOT a deposit; only an explicit drill
    -- spot/deposit/seam qualifies.
    if (n:find("drill",1,true) or n:find("borerig",1,true))
        and not oreContainsAny(n,{"deposit","spot","site","seam","vein"}) then
        return nil,nil
    end
    local signal=n..tag..attr
    local subtype=nil
    for _,entry in ipairs(ORE_KINDS) do
        if signal:find(entry[1],1,true) then subtype=entry[2] break end
    end
    local namedOre=n:find("ore",1,true) or n:find("mineral",1,true)
        or n:find("seam",1,true) or n:find("vein",1,true)
    local taggedOre=oreContainsAny(tag,{"ore","mineral","mining","mineable","resource","drillable"})
    local typedOre=oreContainsAny(attr,{"oretype","mineraltype","resourcetype","deposittype","nodetype"})
    local containerOre=oreContainsAny(parent,{"orenodes","oredeposits","mineralnodes",
        "mineraldeposits","resourcedeposits","resources","miningnodes","rocknodes",
        "miningrocks","mineables","harvestables","oreveins","oreseams"})
    local explicitDrill=oreContainsAny(attr,{"isdrillabletrue","drillabletrue"})
    local explicitSite=oreContainsAny(n,{"drillspot","drillsite","drilldeposit",
        "oredeposit","mineraldeposit","oreseam","orevein"})
    local deposit=oreContainsAny(n,{"deposit","seam","vein","drillsite","drillspot"})
        or oreContainsAny(tag,{"drilldeposit","oredeposit","mineraldeposit",
            "drillabledeposit","oreseam","orevein"})
        or explicitDrill or (containerOre and subtype~=nil
            and oreContainsAny(parent,{"deposits","seams","veins"}))
    if deposit and (namedOre or taggedOre or typedOre or subtype or explicitDrill or explicitSite) then
        return "DrillDeposit",subtype or "Ore"
    end
    local materialRock=false
    if subtype then
        for _,entry in ipairs(ORE_KINDS) do
            local token=entry[1]
            if n==token or n==token.."rock" or n==token.."node" or n==token.."ore"
                or n==token.."boulder" or n==token.."stone"
                or n==token.."cluster" or n==token.."orechunk" then
                materialRock=true break
            end
        end
    end
    -- A material-looking decorative rock, generic "ResourceNode", generic
    -- "Mineable"/"Harvestable" tag or vague Resources folder is NOT proof
    -- that a physical, mineable ore node exists. RC43 promoted all of those.
    local explicitOreName=oreContainsAny(n,{"orenode","orerock","orechunk",
        "mineralnode","mineralrock","mineablerock","rocknode"})
    local explicitOreTag=oreContainsAny(tag,{"orenode","orevein","oreseam",
        "mineralnode","mineralore","miningnode","miningrock","oreprompt"})
    local mineableTagged=oreContainsAny(tag,{"mineable","harvestable","mining"})
    local oreSpecificContainer=oreContainsAny(parent,{"orenodes","mineralnodes",
        "oreveins","oreseams","rocknodes","miningrocks","mineralrocks",
        "miningnodes"})
    local typedMaterial=typedOre and (subtype~=nil or namedOre)
    local node=explicitOreName or explicitOreTag
        or typedMaterial
        or (oreSpecificContainer and (subtype~=nil or namedOre))
        or (materialRock and (mineableTagged or oreSpecificContainer))
        or (namedOre and subtype~=nil)
    if node then return "OreNode",subtype or "Ore" end
    return nil,nil
end

-- Only names/tags/evidence observed on the client are presented.
-- Never infer a high-value material from the biome or a visual colour.
function U.oreDisplayName(instanceName,kind,category,promptText)
    local function good(v)
        local s=tostring(v or ""):gsub("(%l)(%u)","%1 %2")
            :gsub("(%a)(%d)","%1 %2"):gsub("_"," "):gsub("%s+"," ")
            :gsub("^%s+",""):gsub("%s+$","")
        local k=oreCompact(s)
        if k=="" or k=="model" or k=="meshpart" or k=="part"
            or k=="ore" or k=="deposit" or k=="oredeposit"
            or k=="drilldeposit" or k=="drillspot" or k=="drillsite"
            or k=="node" or k=="orenode" or k=="resource"
            or k=="mine" or k=="rock" or k=="mining"
            or k=="mineore" or k=="rockdeposit"
            or k=="minedeposit" or k=="mineables" or k=="vein" or k=="orevein"
            or k=="mineralvein" or k=="seam" or k=="oreseam"
            or k=="rockvein" or k=="mineraldeposit" then return nil end
        if #s>45 then s=s:sub(1,45) end
        return s
    end
    local identified=kind and kind~="Ore" and kind or nil
    local prompt=good(promptText)
    -- Preserve a valid explicit material-bearing model name. Earlier builds
    -- simplified IronOreDeposit to Iron Deposit even when the full, correctly
    -- spelled "Iron Ore Deposit" was available from the actual model.
    local ownName=good(instanceName)
    if identified and not prompt and ownName then
        local normalized=oreCompact(ownName)
        local material=oreCompact(identified)
        local appropriate=(category=="DrillDeposit"
            and normalized:find("deposit",1,true))
            or (category=="OreNode" and normalized:find("ore",1,true))
        if appropriate and normalized:find(material,1,true) then
            return ownName
        end
    end
    -- Action labels describe how to interact, not the resource identity.
    -- Prefer the explicit OreType/ResourceType whenever the prompt is generic.
    if prompt and oreContainsAny(oreCompact(prompt),{"drilldeposit","drillore","startdrilling","interact","mineore","minedeposit","pressetomine","pressetodrill"}) then
        prompt=nil
    end
    if identified and (not prompt or oreCompact(prompt)=="rock"
        or oreCompact(prompt)=="oredeposit") then
        return tostring(identified)..(category=="DrillDeposit" and " Deposit" or " Ore")
    end
    if prompt then return prompt end
    local own=good(instanceName)
    -- "Deposit_d3", "Deposit 12", etc. are opaque engine instance IDs,
    -- never genuine mineral names. Hide them if metadata is unavailable.
    if own and (oreCompact(own):match("^deposit[a-z]?%d+$")
        or oreCompact(own):match("^oredeposit[a-z]?%d+$")
        or oreCompact(own):match("^drilldeposit[a-z]?%d+$")) then
        own=nil
    end
    if identified then
        -- A generic numbered deposit model should display the actual material
        -- from OreType/ResourceType instead of its internal instance ID.
        if not own or oreCompact(own):match("^deposit%d+$")
            or oreCompact(own):match("^orenode%d+$") then
            own=identified..(category=="DrillDeposit" and " Deposit" or " Ore")
        end
    end
    return own or (identified and
        (identified..(category=="DrillDeposit" and " Deposit" or " Ore")))
        or (category=="DrillDeposit" and "Ore Deposit" or "Ore Node")
end

local function parentOreContext(obj)
    local parent=obj and obj.Parent
    local n=oreCompact(parent and parent.Name or "")
    return oreContainsAny(n,{"orenodes","oredeposits","mineralnodes","mineraldeposits",
        "rocknodes","resources","mineables","miningrocks","harvestables",
        "drillsite","drillspot","oreseams"})
end
local function exactMaterialRock(n)
    for _,entry in ipairs(ORE_KINDS) do
        local key=entry[1]
        if n==key or n==key.."rock" or n==key.."node" or n==key.."ore"
            or n==key.."boulder" or n==key.."stone"
            or n==key.."cluster" or n==key.."orechunk" then return true end
    end
    return false
end
local function promptIndicatesOre(obj)
    if not obj or not obj:IsA("ProximityPrompt") or not obj.Enabled then return false end
    local phrase=tostring(obj.ActionText or "").." "..tostring(obj.ObjectText or "")
    local words=phrase:lower()
    local compact=oreCompact(phrase)
    -- "Store", "Explore" and similar ordinary UI prompts must not pass
    -- because their names contain the substring "ore".
    local wordOre=words:find("%f[%a]ore%f[%A]")~=nil
    local materialOre=false
    for _,material in ipairs(ORE_KINDS) do
        if compact:find(material[1].."ore",1,true) then
            materialOre=true break
        end
    end
    -- "Harvest" alone also describes trees, crops, loot props and furniture.
    return wordOre or materialOre or oreContainsAny(compact,
        {"mineral","extract","drill","mine","mining"})
        or (compact:find("harvest",1,true) and
            oreContainsAny(compact,{"copper","gold","silver","coal","iron",
                "sulfur","titanium","froststone","sunstone","amberite"}))
end

local function oreCandidateFast(obj)
    if not obj or not obj.Parent then return false end
    if obj:IsA("ProximityPrompt") then return promptIndicatesOre(obj) end
    if not (obj:IsA("Model") or obj:IsA("BasePart")) then return false end
    local n=oreCompact(obj.Name)
    if oreContainsAny(n,ORE_MARKERS) then return true end
    -- Resource nodes may be named "Iron", "GoldRock" or "Copper"
    -- rather than "OreNode". Exact matching avoids buildings such as IronWall.
    if exactMaterialRock(n) then return true end
    -- Merely living under a generic "Resources" or "Harvestables" folder
    -- is insufficient; those folders include non-ore world props.
    if parentOreContext(obj) and oreContainsAny(n,{"ore","mineral",
        "deposit","seam","vein","node"}) then return true end
    for _,key in ipairs(ORE_ATTRIBUTE_NAMES) do
        if obj:GetAttribute(key)~=nil then return true end
    end
    return CollectionService:HasTag(obj,"OreDeposit")
        or CollectionService:HasTag(obj,"OreNode")
        or CollectionService:HasTag(obj,"DrillDeposit")
        or CollectionService:HasTag(obj,"MiningNode")
        or CollectionService:HasTag(obj,"Mineable")
end

local function oreSignals(obj,inspectPrompts)
    local tags={}
    pcall(function() tags=CollectionService:GetTags(obj) end)
    local attrs={}
    local explicitKind=nil
    for _,key in ipairs(ORE_ATTRIBUTE_NAMES) do
        local value=obj:GetAttribute(key)
        if value~=nil then
            attrs[#attrs+1]=key.."="..tostring(value)
            if key=="OreType" or key=="MineralType" or key=="ResourceType"
                or key=="DepositType" or key=="DepositName" or key=="NodeType"
                or key=="ResourceName" or key=="MineralName" or key=="OreName"
                or key=="MaterialType" or key=="RockType" then
                local candidate=oreCompact(value)
                if candidate~="" and candidate~="ore" and candidate~="deposit"
                    and candidate~="vein" and candidate~="seam"
                    and candidate~="rock" and candidate~="node" then
                    explicitKind=tostring(value)
                end
            end
        end
    end
    local promptName=nil
    if inspectPrompts then
        local visit={obj}
        local count=0
        while #visit>0 and count<90 do
            local cur=visit[#visit]
            visit[#visit]=nil
            count+=1
            if cur:IsA("ProximityPrompt") then
                if promptIndicatesOre(cur) then
                    -- The mining prompt is verified evidence, not the broad
                    -- CollectionService Mineable tag shared by other props.
                    tags[#tags+1]="OrePrompt"
                    local label=tostring(cur.ObjectText or "")
                    if label~="" then promptName=label end
                end
            elseif cur:IsA("StringValue") and
                oreContainsAny(oreCompact(cur.Name),{"oretype","resourcetype",
                    "mineraltype","depositname","orekind","resourcename"}) then
                local v=tostring(cur.Value or "")
                if v~="" and v~="Ore" then
                    attrs[#attrs+1]=cur.Name.."="..v
                    local compact=oreCompact(v)
                    if not explicitKind and compact~="vein" and compact~="deposit"
                        and compact~="ore" and compact~="seam" then
                        explicitKind=v
                    end
                end
            end
            if cur==obj or cur:IsA("Model") or cur:IsA("Folder") then
                local children=cur:GetChildren()
                for i=#children,1,-1 do visit[#visit+1]=children[i] end
            end
        end
    end
    return table.concat(tags,","),table.concat(attrs,","),promptName,explicitKind
end

-- Depletion signals must be explicit. In particular, ordinary Humanoid.Health
-- or generic inventory Amount=0 do not prove an ore node has been mined.
local oreSpentFlags={"Depleted","IsDepleted","Mined","IsMined","Exhausted",
    "IsExhausted","Harvested","IsHarvested","Collected","IsCollected",
    "Destroyed","IsDestroyed","Broken","IsBroken","OreEmpty","ResourceEmpty",
    "IsEmpty"}
local oreAvailabilityFlags={"IsMineable","Mineable","IsAvailable","Available",
    "OreAvailable","ResourceAvailable"}
local oreYieldFlags={"OreRemaining","RemainingOre","RemainingOreAmount",
    "ResourceRemaining","RemainingYield","OreAmountRemaining",
    "RemainingOreCount"}
local oreStateNames={"OreState","ResourceState","NodeState","State","Status"}
local oreExhaustedStates={
    mined=true,depleted=true,empty=true,spent=true,harvested=true,
    exhausted=true,collected=true,destroyed=true,broken=true,removed=true
}
function U.oreNodeStateAllows(signals)
    if type(signals)~="table" then return true end
    for _,key in ipairs(oreSpentFlags) do
        local value=signals[key]
        if value==true or value==1 or value=="true" then return false end
    end
    for _,key in ipairs(oreAvailabilityFlags) do
        local value=signals[key]
        if value==false or value==0 or value=="false" then return false end
    end
    for _,key in ipairs(oreYieldFlags) do
        local n=tonumber(signals[key])
        if n and n<=0 then return false end
    end
    for _,key in ipairs(oreStateNames) do
        local value=signals[key]
        if value~=nil then
            local compact=oreCompact(value)
            if oreExhaustedStates[compact] then return false end
        end
    end
    return true
end
local oreStateSignalNames={}
for _,key in ipairs(oreSpentFlags) do oreStateSignalNames[key]=true end
for _,key in ipairs(oreAvailabilityFlags) do oreStateSignalNames[key]=true end
for _,key in ipairs(oreYieldFlags) do oreStateSignalNames[key]=true end
for _,key in ipairs(oreStateNames) do oreStateSignalNames[key]=true end
local function oreNodeStateAllows(obj)
    if not obj or not obj.Parent then return false end
    local signals=obj:GetAttributes()
    for _,child in ipairs(obj:GetChildren()) do
        if oreStateSignalNames[child.Name] and (child:IsA("BoolValue")
            or child:IsA("NumberValue") or child:IsA("IntValue")
            or child:IsA("StringValue")) then
            signals[child.Name]=child.Value
        end
    end
    return U.oreNodeStateAllows(signals)
end
-- A marker is only a resource indicator when there is still physical,
-- rendered ore geometry. Hidden placeholder parts and empty wrappers are not.
local function usableOrePart(part)
    return part and part.Parent and part:IsA("BasePart")
        and (tonumber(part.Transparency) or 1)<0.97
        and (tonumber(part.LocalTransparencyModifier) or 0)<0.97
        and part.Size.Magnitude>0.13
end
function U.oreVisiblePartAnchor(root)
    if not root or not root.Parent then return nil end
    local t=now()
    local memo=oreFinder.anchorCache[root]
    if memo and memo.expires>t and usableOrePart(memo.part)
        and (memo.part==root or memo.part:IsDescendantOf(root)) then
        return memo.part
    end
    local best,bestScore=nil,-math.huge
    local queue={root}
    local cursor,inspected=1,0
    while cursor<=#queue and inspected<180 do
        local node=queue[cursor]
        cursor+=1
        inspected+=1
        if usableOrePart(node) then
            local n=oreCompact(node.Name)
            local namedMaterial=oreContainsAny(n,{"ore","rock","vein",
                "mineral","crystal","copper","gold","silver","iron",
                "coal","sulfur","titanium","stone"})
            local score=(namedMaterial and 70 or 0)
                +math.min(node.Size.Magnitude,28)
            if score>bestScore then best,bestScore=node,score end
        end
        if node:IsA("Model") or node:IsA("Folder")
            or node:IsA("BasePart") then
            for _,child in ipairs(node:GetChildren()) do
                if child:IsA("Model") or child:IsA("Folder")
                    or child:IsA("BasePart") then
                    queue[#queue+1]=child
                end
            end
        end
    end
    if best then
        oreFinder.anchorCache[root]={part=best,expires=t+1.5}
    else
        oreFinder.anchorCache[root]=nil
    end
    return best
end
function U.oreHasVisibleGeometry(root)
    return U.oreVisiblePartAnchor(root)~=nil
end

-- A drill deposit such as Deposit_d3 is an opaque model ID, not a
-- resource type. Check the deposit's own attributes, values and contained
-- ore meshes before assigning a material. Never assume D3 means Copper.
function U.oreMaterialFromText(value)
    if type(value)~="string" then return nil end
    local n=oreCompact(value)
    if n=="" or #n>55 then return nil end
    for _,entry in ipairs(ORE_KINDS) do
        local key=entry[1]
        if n==key or n==key.."ore" or n==key.."deposit"
            or n==key.."vein" or n==key.."seam"
            or n==key.."rock" or n==key.."node"
            or n==key.."mineral" or n==key.."stone"
            or n=="ore"..key or n=="deposit"..key
            or n=="resource"..key or n=="mineral"..key then
            return entry[2]
        end
    end
    return nil
end
function U.oreMaterialFromOwner(owner)
    if not owner or not owner.Parent then return nil end
    local t=now()
    local memo=oreFinder.materialCache[owner]
    if memo and t<memo.expires then return memo.kind end
    local kind,score=nil,0
    local function consider(value,priority)
        local material=U.oreMaterialFromText(value)
        if material and priority>score then kind=material score=priority end
    end
    local stack={owner}
    local inspected=0
    while #stack>0 and inspected<180 do
        local obj=stack[#stack]
        stack[#stack]=nil
        inspected+=1
        if obj and (obj==owner or obj.Parent) then
            for key,value in pairs(obj:GetAttributes()) do
                if type(value)=="string" then
                    local attr=oreCompact(key)
                    if oreContainsAny(attr,{"oretype","orename","resourcetype",
                        "resourcename","mineraltype","mineralname","deposittype",
                        "depositname","materialtype","orekind","resourcekind",
                        "material","yieldtype","contentstype"}) then
                        consider(value,100)
                    end
                end
            end
            if obj:IsA("StringValue") then
                local key=oreCompact(obj.Name)
                if oreContainsAny(key,{"ore","resource","mineral","deposit",
                    "material","content","yield","kind","type"}) then
                    consider(obj.Value,95)
                end
            elseif obj:IsA("ObjectValue") and obj.Value then
                local key=oreCompact(obj.Name)
                if oreContainsAny(key,{"ore","resource","mineral","material"}) then
                    consider(obj.Value.Name,90)
                end
            elseif obj:IsA("ProximityPrompt") then
                consider(obj.ObjectText,85)
            elseif obj:IsA("TextLabel") then
                consider(obj.Text,80)
            elseif obj~=owner and (obj:IsA("Model") or obj:IsA("BasePart")) then
                consider(obj.Name,obj:IsA("Model") and 70 or 55)
            end
            if score>=100 then break end
            if obj:IsA("Model") or obj:IsA("Folder") or obj:IsA("BasePart")
                or obj:IsA("BillboardGui") then
                local children=obj:GetChildren()
                for i=#children,1,-1 do
                    local child=children[i]
                    if child:IsA("Model") or child:IsA("Folder")
                        or child:IsA("BasePart") or child:IsA("StringValue")
                        or child:IsA("ObjectValue") or child:IsA("ProximityPrompt")
                        or child:IsA("BillboardGui") or child:IsA("TextLabel") then
                        stack[#stack+1]=child
                    end
                end
            end
        end
    end
    oreFinder.materialCache[owner]={kind=kind,expires=t+(kind and 8 or 1.4)}
    return kind
end

local function isOreCollectionName(n)
    return n=="ores" or n=="orenodes" or n=="oredeposits"
        or n=="minerals" or n=="resources" or n=="deposits"
        or n=="mineables" or n=="miningnodes" or n=="rocknodes"
        or n=="mine" or n=="mines" or n=="map" or n=="world"
        or n=="terrain" or n=="decorations" or n=="rocks"
end

-- Find the entire model containing all visible meshes of a deposit. The
-- candidate child is not assigned an independent outline if it belongs to a
-- semantic ore ancestor. Never merge an entire ore collection or biome.
local function oreOwner(obj,category)
    local candidate=obj
    local node=obj
    local best=nil
    local depth=0
    while node and node~=Workspace and depth<7 do
        if node:IsA("Model") or node:IsA("Folder") then
            local n=oreCompact(node.Name)
            if isOreCollectionName(n) then break end
            local parent=node.Parent
            local t,a=oreSignals(node,false)
            local cat=U.oreClassifySignals(node.Name,t,a,
                parent and parent.Name or "")
            local semanticDeposit=oreContainsAny(n,{"vein","deposit","seam"})
            if (cat and (cat==category or (category=="OreNode" and cat=="DrillDeposit"))
                or (category=="DrillDeposit" and semanticDeposit))
                and (node:IsA("Model") or semanticDeposit
                    or n:find("node",1,true)) then
                best=node
            elseif not best and node:IsA("Model") and (n=="model"
                or n=="orecluster" or n=="rockcluster" or n=="parts") then
                -- Generic wrapper, but only if the immediate candidate is
                -- actually inside it; never hoist to a whole-map model.
                best=node
            end
        end
        node=node.Parent
        depth+=1
    end
    return best or candidate
end

local function oreSnapshot(obj)
    if not obj or not obj:IsDescendantOf(Workspace) then return nil end
    if obj:IsA("ProximityPrompt") then obj=obj.Parent end
    if not obj or not obj:IsDescendantOf(Workspace)
        or not (obj:IsA("Model") or obj:IsA("BasePart")) then return nil end
    local camera=Workspace.CurrentCamera
    if camera and obj:IsDescendantOf(camera) then return nil end
    if obj:FindFirstAncestorOfClass("Tool") or obj:FindFirstAncestorOfClass("Accessory")
        or U.playerCharacterAncestor(obj) then return nil end
    local tags,attributes,promptName,kindAttr=oreSignals(obj,true)
    local parentName=obj.Parent and obj.Parent.Name or ""
    local category,kind=U.oreClassifySignals(obj.Name,tags,attributes,parentName)
    if not category then return nil end
    local canonical=oreOwner(obj,category)
    local visual=canonical
    if canonical:IsA("Folder") then
        -- Folder instances cannot host Highlight adornee geometry. Prefer
        -- the single nested assembly Model, otherwise one stable anchor.
        visual=canonical:FindFirstChildWhichIsA("Model")
        if not visual or not visual:FindFirstChildWhichIsA("BasePart",true) then
            visual=canonical:FindFirstChildWhichIsA("BasePart",true)
        end
        if not visual then return nil end
    end
    if not canonical:IsDescendantOf(Workspace)
        or not visual:IsDescendantOf(Workspace) then return nil end
    if visual:IsA("Model") and not visual:FindFirstChildWhichIsA("BasePart",true) then
        return nil
    end
    -- Prefer ancestor material identity to a generic child name like Rock.
    local ownerTags,ownerAttrs,ownerPrompt,ownerKind=oreSignals(canonical,true)
    local ownerCat,ownerMaterial=U.oreClassifySignals(canonical.Name,ownerTags,
        ownerAttrs,canonical.Parent and canonical.Parent.Name or "")
    -- A generic model inside an explicitly named deposit collection is a
    -- single drill site, not a loose node, even if child rocks are mineable.
    local parentKey=oreCompact(canonical.Parent and canonical.Parent.Name or "")
    if ownerCat=="DrillDeposit" or parentKey=="oredeposits"
        or parentKey=="mineraldeposits" or parentKey=="drilldeposits"
        or (parentKey=="deposits" and
            oreCompact(canonical.Name):match("^deposit[a-z]?%d+$")) then
        category="DrillDeposit"
    end
    if category=="OreNode" and (
        not oreNodeStateAllows(canonical)
        or not oreNodeStateAllows(obj)
        or not U.oreHasVisibleGeometry(visual)) then
        return nil
    end
    if ownerMaterial and ownerMaterial~="Ore" then kind=ownerMaterial end
    if kindAttr and kind=="Ore" then kind=kindAttr end
    if ownerKind and kind=="Ore" then kind=ownerKind end
    -- A generic Deposit_d3 may have its real mineral in a nested ore part,
    -- prompt, or late-replicated StringValue/attribute.
    if kind=="Ore" then kind=U.oreMaterialFromOwner(canonical) or kind end
    -- Child material data can live beneath a generic Vein wrapper.
    if kind=="Ore" or oreCompact(kind)=="vein" then
        local stack={canonical}
        local inspected=0
        while #stack>0 and inspected<100 do
            local current=stack[#stack]
            stack[#stack]=nil
            inspected+=1
            if current:IsA("Model") or current:IsA("BasePart") then
                local _,_,_,childKind=oreSignals(current,false)
                if childKind then kind=childKind break end
            end
            if current:IsA("Model") or current:IsA("Folder") then
                for _,child in ipairs(current:GetChildren()) do
                    if child:IsA("Model") or child:IsA("Folder") or child:IsA("BasePart") then
                        stack[#stack+1]=child
                    end
                end
            end
        end
    end
    local displayName=U.oreDisplayName(canonical.Name,kind,category,ownerPrompt or promptName)
    return canonical,category,kind,displayName,visual
end

-- Prioritise section deposits above loose ore nodes. This is an indexing
-- policy, not a distance threshold; only replicated Instances are registered.
function U.oreLikelyDeposit(obj)
    if not obj then return false end
    local n=oreCompact(obj.Name)
    local parent=oreCompact(obj.Parent and obj.Parent.Name or "")
    if oreContainsAny(n,{"deposit","vein","seam","drillspot","drillsite"})
        or oreContainsAny(parent,{"oredeposits","mineraldeposits","drilldeposits",
            "oreveins","oreseams"}) then return true end
    return CollectionService:HasTag(obj,"DrillDeposit")
        or CollectionService:HasTag(obj,"OreDeposit")
        or CollectionService:HasTag(obj,"OreVein")
end
local function enqueueOre(obj)
    if cfg.visuals.ores and oreCandidateFast(obj) then
        if U.oreLikelyDeposit(obj) then
            oreFinder.pendingDeposits[obj]=true
            oreFinder.pending[obj]=nil
        elseif not oreFinder.pendingDeposits[obj] then
            oreFinder.pending[obj]=true
        end
    end
end
-- Collection tags reveal deposits already replicated to the client without
-- traversing all decorative models. No server requests or fabricated sites.
local function scanTaggedOre(generation)
    if not hub.active or not cfg.visuals.ores
        or generation~=oreFinder.generation or oreFinder.tagScanActive then return end
    oreFinder.tagScanActive=true
    local safe=U.safeSubsystemCall("oreTaggedScan",function()
    for _,tag in ipairs({"DrillDeposit","OreDeposit","OreVein","MineralDeposit",
        "DrillableDeposit","OreNode","MiningNode","Mineable"}) do
        local ok,items=pcall(function() return CollectionService:GetTagged(tag) end)
        if ok and type(items)=="table" then
            local inspected=0
            for _,obj in ipairs(items) do
                inspected+=1
                if inspected>2800 then break end
                if inspected%160==0 then task.wait() end
                if not hub.active or generation~=oreFinder.generation then
                    oreFinder.tagScanActive=false
                    return
                end
                if obj and obj:IsDescendantOf(Workspace) then
                    if obj:IsA("Model") or obj:IsA("BasePart")
                        or obj:IsA("ProximityPrompt") then
                        enqueueOre(obj)
                    elseif obj.Parent then
                        enqueueOre(obj.Parent)
                    end
                end
            end
        end
    end
    oreFinder.lastTaggedScanAt=now()
    end)
    -- A single malformed streamed instance must not permanently lock the
    -- tag-scanner and prevent later mineable-resource discovery.
    oreFinder.tagScanActive=false
    if not safe then
        oreFinder.stats.tagScanFailures=(oreFinder.stats.tagScanFailures or 0)+1
    end
end

local function registerOre(obj)
    if not cfg.visuals.ores or not obj or not obj:IsDescendantOf(Workspace) then return end
    local target,category,kind,displayName,visual=oreSnapshot(obj)
    if not target or not visual then return end
    local entry=oreFinder.records[target]
    -- Reconcile child records only when first establishing an owner. Doing a
    -- full records scan for every mesh of the same deposit caused quadratic
    -- work and sporadic frame spikes in dense sections.
    if category=="DrillDeposit" and not entry then
        for old,oldEntry in pairs(oreFinder.records) do
            if old~=target and old:IsDescendantOf(target) then
                U.clearVisual(oldEntry.visual or old)
                oreFinder.records[old]=nil
                oreFinder.recordCount=math.max(0,oreFinder.recordCount-1)
            end
        end
    end
    if not entry and oreFinder.recordCount>=1400 then return end
    if not entry then
        oreFinder.recordCount+=1
        oreFinder.stats.confirmed+=1
    elseif entry.visual and entry.visual~=visual then
        U.clearVisual(entry.visual)
    end
    -- A drillable seam may expose mineable child parts. Preserve the most
    -- specific classification across subsequent discoveries of that seam.
    if entry and (entry.category=="DrillDeposit" or category=="DrillDeposit") then
        category="DrillDeposit"
    end
    if entry and entry.kind and entry.kind~="Ore" and kind=="Ore" then
        kind=entry.kind
    end
    local name=U.oreDisplayName(target.Name,kind,category,displayName)
    if entry and entry.name and (not displayName or oreCompact(displayName)=="ore")
        and oreCompact(entry.name)~="oredeposit" then name=entry.name end
    if entry then
        if entry.source and oreFinder.sourceOwners[entry.source]==target then
            oreFinder.sourceOwners[entry.source]=nil
        end
        if entry.visual and oreFinder.visualOwners[entry.visual]==target then
            oreFinder.visualOwners[entry.visual]=nil
        end
    end
    local evidence=(obj:IsA("ProximityPrompt") and obj.Parent or obj)
    oreFinder.records[target]={category=category,kind=kind,name=name,
        source=evidence,visual=visual,nextAt=0,lastObserved=now(),
        nextVerifyAt=0,verifiedAt=0}
    oreFinder.sourceOwners[evidence]=target
    oreFinder.visualOwners[visual]=target
end

local function clearOreRecord(owner,reason)
    local entry=oreFinder.records[owner]
    if not entry then return false end
    oreFinder.records[owner]=nil
    oreFinder.recordCount=math.max(0,oreFinder.recordCount-1)
    if entry.source and oreFinder.sourceOwners[entry.source]==owner then
        oreFinder.sourceOwners[entry.source]=nil
    end
    if entry.visual and oreFinder.visualOwners[entry.visual]==owner then
        oreFinder.visualOwners[entry.visual]=nil
    end
    local visual=entry.visual or owner
    local shared=false
    for other,otherEntry in pairs(oreFinder.records) do
        if other~=owner and (otherEntry.visual or other)==visual then
            shared=true break
        end
    end
    if not shared then U.clearVisual(visual) end
    local key=tostring(reason or "unknown"):sub(1,32)
    oreFinder.stats.invalidated=(oreFinder.stats.invalidated or 0)+1
    oreFinder.stats.invalidatedByReason=oreFinder.stats.invalidatedByReason or {}
    oreFinder.stats.invalidatedByReason[key]=
        (oreFinder.stats.invalidatedByReason[key] or 0)+1
    return true
end

local function restoreOreSource(owner,existingSource)
    local candidate=existingSource
    if candidate and candidate:IsDescendantOf(Workspace) then
        local target,category,kind,name,visual=oreSnapshot(candidate)
        if target==owner and visual and category then
            return candidate,category,kind,name,visual
        end
    end
    local target,category,kind,name,visual=oreSnapshot(owner)
    if target==owner and visual and category then
        return owner,category,kind,name,visual
    end
    -- A canonical cluster may still contain another valid ore piece after
    -- the original mined sub-part is removed. Try only a bounded subset.
    local queue={owner}
    local index,inspected=1,0
    while index<=#queue and inspected<70 do
        local current=queue[index]
        index+=1
        inspected+=1
        if current~=owner and oreCandidateFast(current) then
            local key,cat,material,label,drawable=oreSnapshot(current)
            if key==owner and cat and drawable then
                return current,cat,material,label,drawable
            end
        end
        if current:IsA("Model") or current:IsA("Folder") then
            for _,child in ipairs(current:GetChildren()) do
                if child:IsA("Model") or child:IsA("Folder")
                    or child:IsA("BasePart") then
                    queue[#queue+1]=child
                end
            end
        end
    end
    return nil
end

local function oreVisible(entry)
    return cfg.visuals.ores and
        ((entry.category=="DrillDeposit" and cfg.visuals.oreDeposits)
            or (entry.category=="OreNode" and cfg.visuals.oreNodes))
end

local function updateOreVisual(obj,entry)
    local visual=entry and entry.visual or obj
    if not obj or not obj:IsDescendantOf(Workspace) or not visual
        or not visual:IsDescendantOf(Workspace) then
        clearOreRecord(obj,"left-world")
        return false
    end
    if not oreVisible(entry) then
        U.clearVisual(visual)
        return false
    end
    -- OreNode records are not permanent declarations. Mining can exhaust a
    -- node without unparenting its meshes; the rendered anchor might remain
    -- and a stale OreNode tag can outlive its interaction prompt.
    if entry.category=="OreNode" then
        local source=entry.source
        if not oreNodeStateAllows(obj)
            or (source and source:IsDescendantOf(Workspace)
                and not oreNodeStateAllows(source)) then
            -- Some servers temporarily disable mining during cooldown. Hide,
            -- but retain this owner so a later reactivation is discovered
            -- without requiring a new spawn event or full broad-world scan.
            if not entry.stateSuppressed then
                oreFinder.stats.stateSuppressed=(oreFinder.stats.stateSuppressed or 0)+1
            end
            entry.stateSuppressed=true
            entry.nextVerifyAt=0
            U.clearVisual(visual)
            return false
        end
        entry.stateSuppressed=false
        local t=now()
        if t>=(entry.nextVerifyAt or 0)
            and (oreFinder.validationRemaining or 0)>0 then
            oreFinder.validationRemaining-=1
            local found,cat,kind,name,newVisual=restoreOreSource(obj,source)
            oreFinder.stats.revalidated=(oreFinder.stats.revalidated or 0)+1
            if not found or not newVisual
                or not newVisual:IsDescendantOf(Workspace)
                or not U.oreHasVisibleGeometry(newVisual) then
                clearOreRecord(obj,"unverified-node")
                return false
            end
            -- A streamed node may resolve to a canonical drill deposit.
            -- Promote instead of leaving a stale node outline/tag.
            if cat=="DrillDeposit" then
                entry.category="DrillDeposit"
                entry.kind=kind
                entry.name=name
            elseif cat~="OreNode" then
                clearOreRecord(obj,"lost-ore-evidence")
                return false
            end
            if newVisual~=visual then
                if oreFinder.visualOwners[visual]==obj then
                    oreFinder.visualOwners[visual]=nil
                end
                U.clearVisual(visual)
                entry.visual=newVisual
                oreFinder.visualOwners[newVisual]=obj
                visual=newVisual
            end
            if entry.source and oreFinder.sourceOwners[entry.source]==obj then
                oreFinder.sourceOwners[entry.source]=nil
            end
            entry.source=found
            oreFinder.sourceOwners[found]=obj
            entry.verifiedAt=t
            entry.nextVerifyAt=t+((entry.distance or math.huge)<500 and 1.8 or 3.8)
            if not oreVisible(entry) then
                U.clearVisual(visual)
                return false
            end
        end
    end
    local category=entry.category
    local root=category=="OreNode" and U.oreVisiblePartAnchor(visual)
        or U.tagAnchor(visual)
    local observer=U.espObserverPosition()
    if not root or not root.Parent or not observer then
        U.clearVisual(visual)
        return false
    end
    local distance=(root.Position-observer).Magnitude
    entry.distance=distance
    if not U.playerEspWithinRange(distance,cfg.visuals.oreRange) then
        U.clearVisual(visual)
        return false
    end
    if category=="DrillDeposit" and (not entry.kind or entry.kind=="Ore")
        and now()>=(entry.nextMaterialAt or 0) then
        entry.nextMaterialAt=now()+1.7
        local material=U.oreMaterialFromOwner(obj)
        if material then
            entry.kind=material
            entry.name=U.oreDisplayName(obj.Name,material,category,nil)
        end
    end
    local h=U.addHighlight(visual,category,distance)
    if h then h.OutlineColor=U.colours[category] end
    if cfg.visuals.oreLabels then
        local isDeposit=category=="DrillDeposit"
        local labelDistance=isDeposit and cfg.visuals.oreRange
            or U.visualLabelRange(cfg.visuals.oreRange,6000)
        if labelDistance==0 or distance<=labelDistance then
            local dist=math.floor(distance+0.5)
            local label=string.upper(tostring(entry.name or
                U.oreDisplayName(obj.Name,entry.kind,category,nil)))
                ..(dist<=3000 and ("  •  "..tostring(dist)) or "")
            U.addTag(visual,category,label,labelDistance,10,
                category=="OreNode" and root or nil)
        else
            U.removeTag(visual)
        end
    else
        U.removeTag(visual)
    end
    return h~=nil or hub.tags[visual]~=nil
end

local function waitForInitialStreaming(generation)
    local started=now()
    while hub.active and cfg.visuals.ores and generation==oreFinder.generation
        and not hub.streamingGuard.fullScanCompleted
        and now()-started<1.35 do
        task.wait(0.15)
    end
    return hub.active and cfg.visuals.ores and generation==oreFinder.generation
end

local function scanOreWorld(generation)
    if oreFinder.activeScan then return end
    oreFinder.activeScan=true
    local ok=U.safeSubsystemCall("oreBroadScan",function()
    oreFinder.stats.scanCompleted=false
    scanTaggedOre(generation)
    local stack=Workspace:GetChildren()
    local visited=0
    while hub.active and cfg.visuals.ores and generation==oreFinder.generation and #stack>0 do
        local node=stack[#stack]
        stack[#stack]=nil
        if node and node.Parent then
            if oreCandidateFast(node) then enqueueOre(node) end
            local children=node:GetChildren()
            for i=#children,1,-1 do stack[#stack+1]=children[i] end
        end
        visited+=1
        if visited%220==0 then
            task.wait(U.deferBroadWorldScan() and 0.028 or 0.008)
        end
    end
    oreFinder.stats.scanned+=visited
    oreFinder.stats.scanCompleted=hub.active and cfg.visuals.ores
        and generation==oreFinder.generation and #stack==0
    oreFinder.stats.lastScanAt=now()
    end)
    if not ok then
        oreFinder.stats.scanCompleted=false
        oreFinder.stats.scanFailures=(oreFinder.stats.scanFailures or 0)+1
    end
    -- A failed scan must never leave an active flag blocking later retries.
    oreFinder.activeScan=false
end

function hub:setOreFinder(enabled)
    enabled=enabled==true
    if cfg.visuals.ores==enabled then return end
    cfg.visuals.ores=enabled
    oreFinder.generation+=1
    local generation=oreFinder.generation
    if enabled then
        task.spawn(function() scanTaggedOre(generation) end)
        task.spawn(function()
            -- Briefly defer only the broad scan, not tagged deposit discovery.
            if not waitForInitialStreaming(generation) then return end
            while oreFinder.activeScan and hub.active and cfg.visuals.ores
                and generation==oreFinder.generation do task.wait(0.08) end
            if hub.active and cfg.visuals.ores and generation==oreFinder.generation then
                scanOreWorld(generation)
            end
        end)
    else
        table.clear(oreFinder.pending)
        table.clear(oreFinder.pendingDeposits)
        task.spawn(function()
            local visited=0
            for obj,entry in pairs(oreFinder.records) do
                if not hub.active or cfg.visuals.ores or generation~=oreFinder.generation then return end
                U.clearVisual(entry.visual or obj)
                visited+=1
                if visited%65==0 then task.wait() end
            end
        end)
    end
end

function hub:refreshOreFinder(filterOnly)
    -- Filter OFF means clear old markers promptly rather than waiting for
    -- every stale mineable node to reach the round-robin visual budget.
    for _,entry in pairs(oreFinder.records) do entry.nextAt=0 end
    if not cfg.visuals.ores then return end
    oreFinder.stats.filterRefreshes+=1
    if filterOnly==true then
        oreFinder.stats.suppressedBroadScans+=1
        local generation=oreFinder.generation
        if not cfg.visuals.oreNodes or not cfg.visuals.oreDeposits then
            task.spawn(function()
                local visited=0
                for owner,entry in pairs(oreFinder.records) do
                    if generation~=oreFinder.generation or not hub.active
                        or not cfg.visuals.ores then return end
                    if not oreVisible(entry) then
                        U.clearVisual(entry.visual or owner)
                        visited+=1
                        if visited%90==0 then task.wait() end
                    end
                end
            end)
        end
        if now()-oreFinder.lastTaggedScanAt>=1.6 then
            task.spawn(function() scanTaggedOre(generation) end)
        end
        return
    end
    task.spawn(function() scanTaggedOre(oreFinder.generation) end)
    if not oreFinder.activeScan then
        oreFinder.stats.broadRefreshes+=1
        local generation=oreFinder.generation
        task.spawn(function()
            if hub.active and cfg.visuals.ores and generation==oreFinder.generation then
                scanOreWorld(generation)
            end
        end)
    end
end

function hub:debugOreFinder()
    local nodes,deposits,outlined,tagged,tracked=0,0,0,0,0
    local suppressed,orphaned,unverified=0,0,0
    for obj,entry in pairs(oreFinder.records) do
        if obj and obj.Parent then
            tracked+=1
            if entry.category=="DrillDeposit" then deposits+=1 else nodes+=1 end
            if entry.stateSuppressed then suppressed+=1 end
            if entry.category=="OreNode" and (entry.verifiedAt or 0)<=0 then unverified+=1 end
            local visual=entry.visual or obj
            if not obj:IsDescendantOf(Workspace) or not visual
                or not visual:IsDescendantOf(Workspace) then orphaned+=1 end
            if hub.highlights[visual] and hub.highlights[visual].Parent then outlined+=1 end
            if hub.tags[visual] and hub.tags[visual].Parent then tagged+=1 end
        end
    end
    return {enabled=cfg.visuals.ores,range=cfg.visuals.oreRange,
        deposits=deposits,nodes=nodes,tracked=tracked,outlined=outlined,tagged=tagged,
        suppressedNow=suppressed,orphaned=orphaned,unverified=unverified,
        scanned=oreFinder.stats.scanned,scanCompleted=oreFinder.stats.scanCompleted,
        pending=oreFinder.stats.pending or 0,
        filterRefreshes=oreFinder.stats.filterRefreshes,
        broadRefreshes=oreFinder.stats.broadRefreshes,
        suppressedBroadScans=oreFinder.stats.suppressedBroadScans,
        hiddenVisualUpdates=oreFinder.stats.hiddenVisualUpdates,
        lastTaggedScanAt=oreFinder.lastTaggedScanAt,
        streamingEnabled=hub.streamingGuard.streamingEnabled,
        revalidated=oreFinder.stats.revalidated or 0,
        invalidated=oreFinder.stats.invalidated or 0,
        stateSuppressed=oreFinder.stats.stateSuppressed or 0,
        invalidatedByReason=deepCopy(oreFinder.stats.invalidatedByReason or {}),
        validationRemaining=oreFinder.validationRemaining or 0,
        scanFailures=oreFinder.stats.scanFailures or 0,
        tagScanFailures=oreFinder.stats.tagScanFailures or 0,
        activeScan=oreFinder.activeScan==true,
        tagScanActive=oreFinder.tagScanActive==true}
end

-- Saved enabled setting must still perform the initial scan on first load.
if cfg.visuals.ores then
    task.spawn(function() scanTaggedOre(oreFinder.generation) end)
    task.spawn(function()
        local generation=oreFinder.generation
        if waitForInitialStreaming(generation) then scanOreWorld(generation) end
    end)
end
connect(Workspace.DescendantAdded,enqueueOre)
for _,tag in ipairs({"DrillDeposit","OreDeposit","OreVein","MineralDeposit",
    "DrillableDeposit","OreNode","MiningNode","Mineable"}) do
    connect(CollectionService:GetInstanceAddedSignal(tag),enqueueOre)
end
connect(Workspace.DescendantRemoving,function(obj)
    -- Events can describe a removed mesh/prompt rather than its canonical
    -- owner. Invalidate that owner's evidence without scanning all records
    -- on every DescendantRemoving event.
    local dependent=oreFinder.sourceOwners[obj] or oreFinder.visualOwners[obj]
    if oreFinder.records[obj] then clearOreRecord(obj,"removed") end
    if dependent and oreFinder.records[dependent] then
        oreFinder.records[dependent].nextVerifyAt=0
        oreFinder.records[dependent].nextAt=0
    end
    oreFinder.pending[obj]=nil
    oreFinder.pendingDeposits[obj]=nil
end)
task.spawn(function()
    while hub.active do
        if cfg.visuals.ores then
            local oreStartedAt=now()
            local processed=0
            for obj,_ in pairs(oreFinder.pendingDeposits) do
                oreFinder.pendingDeposits[obj]=nil
                if obj and obj.Parent then U.safeSubsystemCall("oreRegister",registerOre,obj) end
                processed+=1
                if processed>=90 then break end
            end
            if processed<90 then
                for obj,_ in pairs(oreFinder.pending) do
                    oreFinder.pending[obj]=nil
                    if obj and obj.Parent then U.safeSubsystemCall("oreRegister",registerOre,obj) end
                    processed+=1
                    if processed>=90 then break end
                end
            end
            local t=now()
            -- Bound expensive source reconstruction. Cheap presence/depletion
            -- checks still happen on each displayed node refresh.
            oreFinder.validationRemaining=16
            local jumpAt=hub.streamingGuard.lastJumpAt or -1e9
            if jumpAt>oreFinder.lastSectorJump and t-jumpAt>=0.70 then
                oreFinder.lastSectorJump=jumpAt
                if t-oreFinder.lastSectorSweep>=7 then
                    oreFinder.lastSectorSweep=t
                    hub:refreshOreFinder()
                end
            end
            local viewed=0
            for obj,entry in pairs(oreFinder.records) do
                if not obj or not obj:IsDescendantOf(Workspace)
                    or not entry.visual or not entry.visual:IsDescendantOf(Workspace) then
                    clearOreRecord(obj,"unparented")
                elseif t>=(entry.nextAt or 0) then
                    local showing=oreVisible(entry)
                    entry.nextAt=t+(showing and 0.65 or 2.4)
                    if not showing then
                        oreFinder.stats.hiddenVisualUpdates+=1
                    end
                    U.safeSubsystemCall("oreVisual",updateOreVisual,obj,entry)
                    viewed+=1
                    if viewed>=65 then break end
                end
            end
            oreFinder.stats.pending=processed
            U.profileWork("oreVisual",oreStartedAt)
            task.wait(U.deferBroadWorldScan() and 0.22 or 0.10)
        else
            task.wait(0.50)
        end
    end
end)
end -- isolated ore-finder module locals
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

-- ---------- UI ----------
-- ---------- Context-safe E Ore Finder toggle ----------
-- Proximity prompts and native E interactions must always take precedence.
-- Keep private listeners in a block so the merged Luau bundle does not
-- regress into the 200-local-register limit repaired in v5.0.7.
do
    local prompts=game:GetService("ProximityPromptService")
    local shownE=setmetatable({}, {__mode="k"})
    local suppressUntil=0
    local function isE(prompt)
        return prompt and prompt:IsA("ProximityPrompt")
            and prompt.KeyboardKeyCode==Enum.KeyCode.E
    end
    local function seenActionText(value)
        local text=tostring(value or ""):lower():gsub("%s+"," ")
        if #text>120 then return false end
        local mentionsE=text:find("[e]",1,true) or text:find("(e)",1,true)
            or text:find("press e",1,true) or text:find("hold e",1,true)
            or text:find("e to ",1,true) or text:find("e - ",1,true)
        if not mentionsE then return false end
        return text:find("interact",1,true) or text:find("open",1,true)
            or text:find("use",1,true) or text:find("pick",1,true)
            or text:find("collect",1,true) or text:find("loot",1,true)
            or text:find("mine",1,true) or text:find("drill",1,true)
            or text:find("repair",1,true) or text:find("talk",1,true)
            or text:find("harvest",1,true) or text:find("trade",1,true)
            or text:find("build",1,true) or text:find("place",1,true)
            or text:find("claim",1,true) or text:find("enter",1,true)
            or text:find("exit",1,true) or text:find("mount",1,true)
            or text:find("ride",1,true)
    end
    local function visibleGui(obj)
        local ancestor=obj
        for _=1,10 do
            if not ancestor then return false end
            if ancestor:IsA("GuiObject") and ancestor.Visible==false then
                return false
            end
            if ancestor:IsA("LayerCollector") then
                return ancestor.Enabled==true
            end
            ancestor=ancestor.Parent
        end
        return false
    end
    -- Read a bounded number of visible custom prompts on E only; never scan
    -- the 3D world or perform per-frame GUI walks.
    local function visibleCustomEAction()
        local pg=LocalPlayer:FindFirstChildOfClass("PlayerGui")
        if not pg then return false end
        local seen=0
        for _,obj in ipairs(pg:GetDescendants()) do
            seen+=1
            if seen>500 then break end
            if (obj:IsA("TextLabel") or obj:IsA("TextButton"))
                and seenActionText(obj.Text) and visibleGui(obj) then
                return true
            end
        end
        return false
    end
    function U.oreInteractionActive()
        if cfg.menuVisible or mouseOwnedByGameUi() then return true end
        if now()<suppressUntil then return true end
        for prompt in pairs(shownE) do
            if not prompt.Parent or not prompt.Enabled then
                shownE[prompt]=nil
            else
                return true
            end
        end
        return visibleCustomEAction()==true
    end
    function U.oreTapShouldToggle(armed,duration,interacting,gameProcessed)
        return armed==true and type(duration)=="number"
            and duration>=0 and duration<=0.4
            and not interacting and not gameProcessed
    end
    connect(prompts.PromptShown,function(prompt)
        if isE(prompt) then shownE[prompt]=true end
    end)
    connect(prompts.PromptHidden,function(prompt)
        if isE(prompt) then
            shownE[prompt]=nil
            suppressUntil=math.max(suppressUntil,now()+0.35)
        end
    end)
    connect(prompts.PromptTriggered,function(prompt,player)
        if isE(prompt) and (player==nil or player==LocalPlayer) then
            suppressUntil=math.max(suppressUntil,now()+0.55)
        end
    end)
    connect(prompts.PromptTriggerEnded,function(prompt,player)
        if isE(prompt) and (player==nil or player==LocalPlayer) then
            suppressUntil=math.max(suppressUntil,now()+0.35)
        end
    end)
    connect(prompts.PromptButtonHoldBegan,function(prompt,player)
        if isE(prompt) and (player==nil or player==LocalPlayer) then
            suppressUntil=math.max(suppressUntil,now()+0.45)
        end
    end)
end


-- ---------- live sector compass (read-only replicated Chunk metadata) ----------
-- The server advertises only the four current neighbours. Never invent a
-- complete map or rely on a route across unknown/shuffled sectors.
do
    local cachedChunk,cachedRaw,cachedProfile,cachedCode,cachedEpoch,cachedReport
    function U.sectorBiomeName(profile)
        local raw=type(profile)=="string" and profile or ""
        local key=string.lower(raw):gsub("[^%w]","")
        if key=="" then return "UNKNOWN",false end
        if key:find("ash",1,true) or key:find("volcan",1,true)
            or key:find("cinder",1,true) or key:find("lava",1,true)
            or key:find("ember",1,true) then return "ASHLANDS",true end
        if key:find("wetland",1,true) or key:find("marsh",1,true)
            or key:find("swamp",1,true) or key:find("bog",1,true) then
            return "WETLANDS",true
        end
        if key:find("frost",1,true) or key:find("frozen",1,true)
            or key:find("snow",1,true) or key:find("glacier",1,true)
            or key:find("winter",1,true) then return "HIGHLANDS",true end
        if key:find("desert",1,true) or key:find("dryland",1,true)
            or key:find("arid",1,true) or key:find("dune",1,true) then
            return "DRYLANDS",true
        end
        if key:find("greatwood",1,true) then return "GREATWOOD",true end
        if key:find("starttemperate",1,true) or key=="homelands" then
            return "HOMELANDS",true
        end
        -- Show exact unknown profile IDs so a new biome cannot be mislabelled.
        return "?"..raw:sub(1,30),false
    end
    function hub:debugSectorCompass()
        local chunk=ReplicatedStorage:FindFirstChild("Chunk")
        if not chunk then return {available=false,reason="CHUNK NOT REPLICATED"} end
        local raw=chunk:GetAttribute("Neighbours")
        local profile=chunk:GetAttribute("Profile")
        local code=chunk:GetAttribute("DisplayCode")
        local epoch=chunk:GetAttribute("LayoutEpoch")
        if chunk==cachedChunk and raw==cachedRaw and profile==cachedProfile
            and code==cachedCode and epoch==cachedEpoch and cachedReport then
            return cachedReport
        end
        local decoded=nil
        if type(raw)=="string" then
            local ok,result=pcall(function() return HttpService:JSONDecode(raw) end)
            if ok and type(result)=="table" then decoded=result end
        end
        local currentName=U.sectorBiomeName(profile)
        local report={available=type(decoded)=="table",
            version=VERSION,code=type(code)=="string" and code or "?",
            profile=type(profile)=="string" and profile or "?",
            currentName=currentName,epoch=epoch,
            neighbours={},ashDirections={},unknown=0,
            source="ReplicatedStorage.Chunk.Neighbours",
            scope="DIRECT_NEIGHBOURS_ONLY"}
        if decoded then
            for _,dir in ipairs({"N","E","S","W"}) do
                local entry=type(decoded[dir])=="table" and decoded[dir] or {}
                local name,known=U.sectorBiomeName(entry.profile)
                local row={direction=dir,name=name,
                    profile=entry.profile,code=entry.code,
                    online=entry.online,sealed=entry.sealed,
                    settled=entry.settled,known=known}
                report.neighbours[dir]=row
                if name=="ASHLANDS" then
                    report.ashDirections[#report.ashDirections+1]=dir
                elseif not known then
                    report.unknown+=1
                end
            end
            if #report.ashDirections>0 then
                report.status="ASHLANDS: "..table.concat(report.ashDirections,", ")
            elseif report.unknown>0 then
                report.status="ASHLANDS NOT CONFIRMED ("..report.unknown.." UNKNOWN)"
            else
                report.status="ASHLANDS NOT ADJACENT"
            end
        else
            report.status="NEIGHBOUR DATA UNAVAILABLE"
        end
        cachedChunk,cachedRaw,cachedProfile,cachedCode,cachedEpoch,cachedReport=
            chunk,raw,profile,code,epoch,report
        return report
    end
end

local function buildUi()
local function parentForGui()
    if type(gethui)=="function" then local ok,v=pcall(gethui) if ok and typeof(v)=="Instance" then return v end end
    return CoreGui
end
local oldGui=parentForGui():FindFirstChild("VexedWallsHub")
if oldGui then oldGui:Destroy() end
local oldAimGui=parentForGui():FindFirstChild("VexedWallsAimGuide")
if oldAimGui then oldAimGui:Destroy() end
local gui=Instance.new("ScreenGui")
gui.Name="VexedWallsHub"
gui.ResetOnSpawn=false
gui.DisplayOrder=10000
gui.IgnoreGuiInset=false
gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
gui.Parent=parentForGui()
hub.gui=gui

-- Independent inset-free overlay for the predicted aim point. Keeping this separate
-- from the menu prevents HUD scaling/dragging from shifting the guide.
local aimGui=Instance.new("ScreenGui")
aimGui.Name="VexedWallsAimGuide"
aimGui.ResetOnSpawn=false
aimGui.DisplayOrder=9999
aimGui.IgnoreGuiInset=true
aimGui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
aimGui.Parent=parentForGui()
hub.aimGui=aimGui

aimGuide=Instance.new("Frame")
aimGuide.Name="PredictedAimPoint"
aimGuide.AnchorPoint=Vector2.new(0.5,0.5)
aimGuide.Size=UDim2.fromOffset(12,12)
aimGuide.BackgroundTransparency=1
aimGuide.BorderSizePixel=0
aimGuide.Visible=false
aimGuide.ZIndex=20
aimGuide.Parent=aimGui
local guideCorner=Instance.new("UICorner")
guideCorner.CornerRadius=UDim.new(1,0)
guideCorner.Parent=aimGuide
local guideStroke=Instance.new("UIStroke")
guideStroke.Thickness=1.5
guideStroke.Transparency=0.08
guideStroke.Color=Color3.fromRGB(255,220,120)
guideStroke.Parent=aimGuide
local guideDot=Instance.new("Frame")
guideDot.Name="Center"
guideDot.AnchorPoint=Vector2.new(0.5,0.5)
guideDot.Position=UDim2.fromScale(0.5,0.5)
guideDot.Size=UDim2.fromOffset(2,2)
guideDot.BorderSizePixel=0
guideDot.BackgroundColor3=Color3.fromRGB(255,240,190)
guideDot.ZIndex=21
guideDot.Parent=aimGuide
local guideDotCorner=Instance.new("UICorner")
guideDotCorner.CornerRadius=UDim.new(1,0)
guideDotCorner.Parent=guideDot

-- Persistent lower HUD: the old diagnostic only lived inside the menu, which
-- made it impossible to tell READY / NO TARGET / PULL / LOCK during real play.
aimHudFrame=Instance.new("Frame")
aimHudFrame.Name="AimStatusHUD"
aimHudFrame.AnchorPoint=Vector2.new(0.5,1)
aimHudFrame.Position=UDim2.new(0.5,0,1,-10)
aimHudFrame.Size=UDim2.fromOffset(370,26)
aimHudFrame.BackgroundColor3=Color3.fromRGB(13,16,21)
aimHudFrame.BackgroundTransparency=0.20
aimHudFrame.BorderSizePixel=0
aimHudFrame.Visible=false
aimHudFrame.ZIndex=30
aimHudFrame.Parent=aimGui
hub.aimHud=aimHudFrame
local aimHudCorner=Instance.new("UICorner")
aimHudCorner.CornerRadius=UDim.new(0,8)
aimHudCorner.Parent=aimHudFrame
local aimHudStroke=Instance.new("UIStroke")
aimHudStroke.Thickness=1
aimHudStroke.Transparency=0.25
aimHudStroke.Color=Color3.fromRGB(69,78,94)
aimHudStroke.Parent=aimHudFrame
aimHudDot=Instance.new("Frame")
aimHudDot.Name="StateDot"
aimHudDot.AnchorPoint=Vector2.new(0.5,0.5)
aimHudDot.Position=UDim2.fromOffset(14,13)
aimHudDot.Size=UDim2.fromOffset(7,7)
aimHudDot.BackgroundColor3=Color3.fromRGB(116,165,230)
aimHudDot.BorderSizePixel=0
aimHudDot.ZIndex=31
aimHudDot.Parent=aimHudFrame
local aimHudDotCorner=Instance.new("UICorner")
aimHudDotCorner.CornerRadius=UDim.new(1,0)
aimHudDotCorner.Parent=aimHudDot
aimHudText=Instance.new("TextLabel")
aimHudText.Name="Status"
aimHudText.BackgroundTransparency=1
aimHudText.Position=UDim2.fromOffset(26,0)
aimHudText.Size=UDim2.fromOffset(334,26)
aimHudText.Font=Enum.Font.GothamMedium
aimHudText.TextSize=10
aimHudText.TextColor3=Color3.fromRGB(228,233,241)
aimHudText.TextXAlignment=Enum.TextXAlignment.Left
aimHudText.TextTruncate=Enum.TextTruncate.AtEnd
aimHudText.Text="READY  •  RMB TO LOCK"
aimHudText.ZIndex=31
aimHudText.Parent=aimHudFrame

local C={
    bg=Color3.fromRGB(15,17,21),
    panel=Color3.fromRGB(22,25,31),
    row=Color3.fromRGB(28,32,39),
    rowHover=Color3.fromRGB(33,38,46),
    line=Color3.fromRGB(48,54,65),
    text=Color3.fromRGB(240,243,248),
    dim=Color3.fromRGB(148,155,169),
    accent=Color3.fromRGB(99,166,255),
    danger=Color3.fromRGB(255,110,110),
    on=Color3.fromRGB(49,112,78),
    off=Color3.fromRGB(52,57,67)
}
local function corner(obj,r)
    local c=Instance.new("UICorner")
    c.CornerRadius=UDim.new(0,r or 7)
    c.Parent=obj
    return obj
end
local function stroke(obj,col,t)
    local st=Instance.new("UIStroke")
    st.Color=col or C.line
    st.Transparency=t or 0
    st.Thickness=1
    st.Parent=obj
    return obj
end
local function label(parent,text,x,y,w,h,size,col)
    local l=Instance.new("TextLabel")
    l.BackgroundTransparency=1
    l.Text=tostring(text or "")
    l.TextColor3=col or C.text
    l.Font=Enum.Font.GothamMedium
    l.TextSize=size or 12
    l.TextXAlignment=Enum.TextXAlignment.Left
    l.TextYAlignment=Enum.TextYAlignment.Center
    l.TextWrapped=false
    l.TextTruncate=Enum.TextTruncate.AtEnd
    l.Position=UDim2.fromOffset(x,y)
    l.Size=UDim2.fromOffset(w,h)
    l.Parent=parent
    return l
end
local function button(parent,text,x,y,w,h)
    local b=Instance.new("TextButton")
    b.AutoButtonColor=false
    b.Text=tostring(text or "")
    b.TextColor3=C.text
    b.Font=Enum.Font.GothamMedium
    b.TextSize=11
    b.BackgroundColor3=C.off
    b.BorderSizePixel=0
    b.Position=UDim2.fromOffset(x,y)
    b.Size=UDim2.fromOffset(w,h)
    b.TextTruncate=Enum.TextTruncate.AtEnd
    b.Parent=parent
    corner(b,6)
    stroke(b,C.line,0.15)
    connect(b.MouseEnter,function() if b.BackgroundColor3==C.off then b.BackgroundColor3=C.rowHover end end)
    connect(b.MouseLeave,function() if b.BackgroundColor3==C.rowHover then b.BackgroundColor3=C.off end end)
    return b
end
local function panel(parent,x,y,w,h,r)
    local f=corner(Instance.new("Frame"),r or 8)
    f.BackgroundColor3=C.panel
    f.BorderSizePixel=0
    f.Position=UDim2.fromOffset(x,y)
    f.Size=UDim2.fromOffset(w,h)
    f.Parent=parent
    stroke(f,C.line,0.25)
    return f
end


-- Floating sector HUD removed; the same biome data remains in Utility.

local window=corner(Instance.new("Frame"),11)
window.Name="Window"
window.Size=UDim2.fromOffset(500,462)
window.AnchorPoint=Vector2.new(.5,.5)
window.Position=UDim2.fromScale(.5,.5)
window.BackgroundColor3=C.bg
window.BorderSizePixel=0
window.Parent=gui
window.Active=true
stroke(window,C.line,0)
local uiScale=Instance.new("UIScale")
uiScale.Name="ResponsiveScale"
uiScale.Scale=1
uiScale.Parent=window
local scaleCamera=nil
local function refreshUiScale()
    Camera=Workspace.CurrentCamera or Camera
    if Camera~=scaleCamera then
        if hub._scaleCameraConnection then
            pcall(function() hub._scaleCameraConnection:Disconnect() end)
            hub._scaleCameraConnection=nil
        end
        scaleCamera=Camera
        if scaleCamera then
            hub._scaleCameraConnection=scaleCamera:GetPropertyChangedSignal("ViewportSize"):Connect(refreshUiScale)
        end
    end
    local viewport=Camera and Camera.ViewportSize or Vector2.new(1920,1080)
    uiScale.Scale=math.clamp(math.min(1,viewport.X/620,viewport.Y/600),0.76,1)
end
refreshUiScale()
connect(Workspace:GetPropertyChangedSignal("CurrentCamera"),refreshUiScale)

local title=label(window,"VEXED  /  WALLS",18,13,260,24,16,C.text)
local versionLabel=label(window,"v"..VERSION,18,37,90,16,10,C.dim)
local saveLabel=label(window,"AUTO-SAVE",108,37,76,16,9,C.dim)
local close=button(window,"X",452,14,30,28)

local tabs={}
local tabNames={"Visuals","Combat","Camera","Utility"}
for i,name in ipairs(tabNames) do
    local x=14+(i-1)*118
    local b=button(window,name,x,68,110,28)
    tabs[name]=b
end

local bodyPanel=panel(window,14,106,472,302,9)
bodyPanel.ClipsDescendants=true
local body=Instance.new("Frame")
body.Name="Body"
body.BackgroundTransparency=1
body.Position=UDim2.fromOffset(10,10)
body.Size=UDim2.fromOffset(452,282)
body.ClipsDescendants=true
body.Parent=bodyPanel

local statusPanel=panel(window,14,420,472,28,7)
local status=label(statusPanel,"",10,4,452,20,10,C.dim)
status.TextXAlignment=Enum.TextXAlignment.Center
status.TextTruncate=Enum.TextTruncate.AtEnd
local toastText=""
local toastUntil=0
local function announce(text)
    toastText=tostring(text or "")
    toastUntil=now()+1.5
end

local pageFrames={}
for _,name in ipairs(tabNames) do
    local f=Instance.new("Frame")
    f.Name=name
    f.BackgroundTransparency=1
    f.Size=UDim2.fromScale(1,1)
    f.Visible=false
    f.ClipsDescendants=true
    f.Parent=body
    pageFrames[name]=f
end

local rows={}
local function refreshRow(row)
    local value=row.get()
    if row.kind=="toggle" then
        row.button.Text=value and "ON" or "OFF"
        row.button.BackgroundColor3=value and C.on or C.off
    elseif row.kind=="choice" then
        row.button.Text=tostring(value)
        row.button.BackgroundColor3=C.off
    elseif row.kind=="number" then
        row.button.Text=tostring(math.floor(value+0.5))..(row.suffix or "")
        row.button.BackgroundColor3=C.off
    end
end
local function rowFrame(parent,y)
    local f=corner(Instance.new("Frame"),7)
    f.BackgroundColor3=C.row
    f.BorderSizePixel=0
    f.Position=UDim2.fromOffset(0,y)
    f.Size=UDim2.fromOffset(452,32)
    f.ClipsDescendants=true
    f.Parent=parent
    return f
end
local function addToggle(parent,y,name,get,set)
    local f=rowFrame(parent,y)
    label(f,name,12,6,320,20,11,C.text)
    local b=button(f,"OFF",362,4,78,24)
    local row={kind="toggle",button=b,get=get}
    rows[#rows+1]=row
    refreshRow(row)
    connect(b.Activated,function()
        set(not get())
        refreshRow(row)
        saveSettings()
    end)
    return y+37
end
local function addChoice(parent,y,name,get,set,values)
    local f=rowFrame(parent,y)
    label(f,name,12,6,286,20,11,C.text)
    local b=button(f,tostring(get()),320,4,120,24)
    local row={kind="choice",button=b,get=get}
    rows[#rows+1]=row
    refreshRow(row)
    connect(b.Activated,function()
        local cur=get()
        local idx=table.find(values,cur) or 1
        idx=idx%#values+1
        set(values[idx])
        for _,other in ipairs(rows) do refreshRow(other) end
        saveSettings()
    end)
    return y+37
end
local function addNumber(parent,y,name,get,set,lo,hi,step,suffix)
    local f=rowFrame(parent,y)
    label(f,name,12,6,285,20,11,C.text)
    local minus=button(f,"-",314,4,30,24)
    local value=button(f,"",348,4,66,24)
    local plus=button(f,"+",418,4,30,24)
    local row={kind="number",button=value,get=get,suffix=suffix}
    rows[#rows+1]=row
    refreshRow(row)
    local function change(delta)
        set(math.clamp(get()+delta,lo,hi))
        refreshRow(row)
        saveSettings()
    end
    connect(minus.Activated,function() change(-step) end)
    connect(plus.Activated,function() change(step) end)
    return y+37
end
local function addAction(parent,y,name,actionText,callback)
    local f=rowFrame(parent,y)
    label(f,name,12,6,286,20,11,C.text)
    local b=button(f,actionText,320,4,120,24)
    connect(b.Activated,function()
        callback(b)
    end)
    return y+37,b
end
local function pageHint(parent,text)
    local l=label(parent,text,2,0,448,20,9,C.dim)
    l.TextXAlignment=Enum.TextXAlignment.Left
    return 27
end

local worldUiRefreshGeneration=0
local function refreshWorldVisualsNow()
    -- Preset changes on large maps must not block the menu for a whole scan.
    worldUiRefreshGeneration+=1
    local generation=worldUiRefreshGeneration
    task.defer(function()
        local handled=0
        for obj,cat in pairs(hub.trackedWorld) do
            if not hub.active or generation~=worldUiRefreshGeneration then return end
            U.updateWorldVisual(obj,cat)
            handled+=1
            if handled%72==0 then task.wait() end
        end
    end)
end

local function applyVisualPreset(name)
    cfg.visuals.preset=name
    if name=="Clean" then
        cfg.visuals.players=true
        cfg.visuals.playerTags=true
        cfg.visuals.sleepingBags=true
        cfg.visuals.hostiles=true
        cfg.visuals.hostileTags=false
        cfg.visuals.airdrops=true
        cfg.visuals.worldTags=true
        cfg.visuals.maxDistance=0 -- ALL REPLICATED; presets alter visibility, never range
    elseif name=="Explore" then
        cfg.visuals.players=true
        cfg.visuals.playerTags=true
        cfg.visuals.sleepingBags=true
        cfg.visuals.hostiles=true
        cfg.visuals.hostileTags=true
        cfg.visuals.airdrops=true
        cfg.visuals.worldTags=true
        cfg.visuals.maxDistance=0 -- ALL REPLICATED; presets alter visibility, never range
    elseif name=="Raid" then
        cfg.visuals.players=true
        cfg.visuals.playerTags=true
        cfg.visuals.sleepingBags=true
        cfg.visuals.hostiles=true
        cfg.visuals.hostileTags=false
        cfg.visuals.airdrops=false
        cfg.visuals.worldTags=true
        cfg.visuals.maxDistance=0 -- ALL REPLICATED; presets alter visibility, never range
    end
end

local vf=pageFrames.Visuals
local y=pageHint(vf,"Z: Loot/world objects  •  E: Ore Finder  •  ` / RCtrl / RShift: Menu.")
y=addChoice(vf,y,"Visual preset",function()return cfg.visuals.preset end,function(v)applyVisualPreset(v) refreshWorldVisualsNow() end,{"Clean","Explore","Raid"})

local worldRowY=y
local worldRow=rowFrame(vf,worldRowY)
label(worldRow,"World objects / loot",12,6,235,20,11,C.text)
local worldDropButton=button(worldRow,"CATEGORIES",258,4,94,24)
local worldMasterButton=button(worldRow,"OFF",362,4,78,24)
local worldMasterRow={kind="toggle",button=worldMasterButton,get=function()return cfg.visuals.worldESP~=false end}
rows[#rows+1]=worldMasterRow
refreshRow(worldMasterRow)
connect(worldMasterButton.Activated,function()
    local value=not (cfg.visuals.worldESP~=false)
    U.setWorldESP(value)
    refreshRow(worldMasterRow)
    refreshWorldVisualsNow()
    announce("World objects "..(value and "ON" or "OFF"))
    saveSettings()
end)
y=worldRowY+37
y=addToggle(vf,y,"Player ESP",function()return cfg.visuals.players end,function(v)cfg.visuals.players=v end)
y=addToggle(vf,y,"Player names",function()return cfg.visuals.playerTags end,function(v)cfg.visuals.playerTags=v end)
-- All object classes share one unlimited policy: no misleading range sliders.
local worldRangeRow=rowFrame(vf,y)
label(worldRangeRow,"HOSTILES INDEPENDENT  •  ALL REPLICATED",12,6,427,20,10,C.dim)
y+=37
local playerRangeRow=rowFrame(vf,y)
label(playerRangeRow,"PLAYERS  •  ALL REPLICATED  /  NO LIMIT",12,6,425,20,10,C.dim)
y+=37

-- Ore Finder is independent of the World ESP master switch. Its controls fit
-- on the existing Visuals page without adding scrolling or clipping.
local oreRow=rowFrame(vf,y)
label(oreRow,"Ore finder  •  E (when free)",12,6,245,20,11,C.text)
local oreDropButton=button(oreRow,"FILTERS",258,4,94,24)
local oreMasterButton=button(oreRow,"OFF",362,4,78,24)
local oreMasterRow={kind="toggle",button=oreMasterButton,get=function()return cfg.visuals.ores end}
rows[#rows+1]=oreMasterRow
refreshRow(oreMasterRow)
local function setOreEnabled(value)
    hub:setOreFinder(value)
    refreshRow(oreMasterRow)
    announce("Ore Finder "..(value and "ON" or "OFF"))
    saveSettings()
end
connect(oreMasterButton.Activated,function() setOreEnabled(not cfg.visuals.ores) end)

local worldDropdown=panel(vf,190,63,252,174,8)
worldDropdown.Name="WorldESPDropdown"
worldDropdown.Visible=false
worldDropdown.ZIndex=40
worldDropdown.ClipsDescendants=true
local ddTitle=label(worldDropdown,"WORLD / HOSTILE OPTIONS",10,7,170,18,10,C.dim)
ddTitle.ZIndex=41
local ddClose=button(worldDropdown,"X",216,6,26,22)
ddClose.ZIndex=41
local function addDropToggle(yPos,name,get,set)
    local l=label(worldDropdown,name,10,yPos,145,22,10,C.text)
    l.ZIndex=41
    local b=button(worldDropdown,"OFF",166,yPos,74,24)
    b.ZIndex=41
    local row={kind="toggle",button=b,get=get}
    rows[#rows+1]=row
    refreshRow(row)
    connect(b.Activated,function()
        set(not get())
        refreshRow(row)
        refreshWorldVisualsNow()
        saveSettings()
    end)
end
addDropToggle(31,"Sleeping bags",function()return cfg.visuals.sleepingBags end,function(v)cfg.visuals.sleepingBags=v end)
addDropToggle(58,"Hostiles (independent)",function()return cfg.visuals.hostiles end,function(v)cfg.visuals.hostiles=v end)
addDropToggle(85,"Airdrops",function()return cfg.visuals.airdrops end,function(v)cfg.visuals.airdrops=v end)
addDropToggle(112,"World labels",function()return cfg.visuals.worldTags end,function(v)cfg.visuals.worldTags=v end)
addDropToggle(139,"Hostile labels",function()return cfg.visuals.hostileTags end,function(v)cfg.visuals.hostileTags=v end)
local oreDropdown=nil
local function setWorldDropdown(value)
    if value and oreDropdown then oreDropdown.Visible=false end
    worldDropdown.Visible=value==true
    worldDropButton.BackgroundColor3=worldDropdown.Visible and C.accent or C.off
end
connect(worldDropButton.Activated,function() setWorldDropdown(not worldDropdown.Visible) end)
connect(ddClose.Activated,function() setWorldDropdown(false) end)

oreDropdown=panel(vf,170,66,274,184,8)
oreDropdown.Name="OreFinderDropdown"
oreDropdown.Visible=false
oreDropdown.ZIndex=44
oreDropdown.ClipsDescendants=true
local oreTitle=label(oreDropdown,"ORE FINDER FILTERS",10,7,185,20,10,C.dim)
oreTitle.ZIndex=45
local oreClose=button(oreDropdown,"X",235,6,27,23)
oreClose.ZIndex=45
local function addOreDropToggle(yPos,name,key)
    local t=label(oreDropdown,name,10,yPos,158,22,10,C.text)
    t.ZIndex=45
    local b=button(oreDropdown,"OFF",178,yPos,84,24)
    b.ZIndex=45
    local row={kind="toggle",button=b,get=function()return cfg.visuals[key] end}
    rows[#rows+1]=row
    refreshRow(row)
    connect(b.Activated,function()
        cfg.visuals[key]=not cfg.visuals[key]
        refreshRow(row)
        hub:refreshOreFinder(true)
        saveSettings()
    end)
end
addOreDropToggle(33,"Drillable deposits","oreDeposits")
addOreDropToggle(63,"Mineable ore nodes","oreNodes")
addOreDropToggle(93,"Ore labels","oreLabels")
local rangeLabel=label(oreDropdown,"Coverage",10,131,113,24,10,C.text)
rangeLabel.ZIndex=45
local oreCoverage=label(oreDropdown,"CHECKING",126,131,136,24,10,C.dim)
oreCoverage.ZIndex=45
local oreNote=label(oreDropdown,"Only streamed sites can be confirmed.",10,163,254,17,9,C.dim)
oreNote.ZIndex=45
-- Count confirmed sites, not every child mesh. No site visible does not
-- prove that Walls has streamed an entire section to this client.
task.spawn(function()
    while hub.active do
        if oreDropdown.Visible then
            if cfg.visuals.ores then
                local info=hub:debugOreFinder()
                oreCoverage.Text="FOUND "..tostring(info.deposits or 0)
                oreNote.Text=info.streamingEnabled==false
                    and (info.scanCompleted and "Client scan complete • replicated map." or "Scanning available world models...")
                    or "Streaming: unseen sites are unknown."
            else
                oreCoverage.Text="OFF"
                oreNote.Text="Enable Ore Finder to scan this section."
            end
        end
        task.wait(1.1)
    end
end)
local function setOreDropdown(value)
    if value then setWorldDropdown(false) end
    oreDropdown.Visible=value==true
    oreDropButton.BackgroundColor3=oreDropdown.Visible and C.accent or C.off
end
connect(oreDropButton.Activated,function() setOreDropdown(not oreDropdown.Visible) end)
connect(oreClose.Activated,function() setOreDropdown(false) end)

local cf=pageFrames.Combat
y=pageHint(cf,"Hold RMB: automatic response locks to head/intercept; no strength tuning needed.")
y=addToggle(cf,y,"Aim helper",function()return cfg.combat.aimAssist end,function(v)cfg.combat.aimAssist=v end)
cfg.combat.aimWhileFiring=false
y=addChoice(cf,y,"Target mode",function()return cfg.combat.targetMode end,function(v)cfg.combat.targetMode=v end,{"Smart","Players","PvE"})
y=addToggle(cf,y,"Head lock",function()return cfg.combat.headPriority end,function(v)cfg.combat.headPriority=v end)
y=addToggle(cf,y,"Sticky target",function()return cfg.combat.stickiness end,function(v)cfg.combat.stickiness=v end)
y=addToggle(cf,y,"Prefire through cover (players)",function()return cfg.combat.prefireCover end,
    function(v)cfg.combat.prefireCover=v end)
y=addToggle(cf,y,"Projectile prediction",function()return cfg.combat.prediction end,function(v)cfg.combat.prediction=v end)
y=addNumber(cf,y,"Selection radius",function()return cfg.combat.radius end,function(v)cfg.combat.radius=v end,120,1400,40," px")

local uf=pageFrames.Utility
local uy=pageHint(uf,"Summon through Walls' own WolfPaw. Hub makes no extra server requests.")
uy=addAction(uf,uy,"Sector neighbours","COPY",function()
    local info=hub:debugSectorCompass()
    local lines={"CURRENT  "..tostring(info.currentName or "UNKNOWN").."  "..tostring(info.code or "?")}
    for _,dir in ipairs({"N","E","S","W"}) do
        local row=info.neighbours and info.neighbours[dir] or nil
        lines[#lines+1]=dir.."  "..tostring(row and row.name or "UNKNOWN")
            .."  "..tostring(row and row.code or "?")
    end
    lines[#lines+1]=tostring(info.status or info.reason or "UNKNOWN")
    local setter=resolveExecutorFunction({"setclipboard","toclipboard","set_clipboard"})
    if not setter then announce("CLIPBOARD UNAVAILABLE") return end
    local ok=pcall(setter,table.concat(lines,"\n"))
    announce(ok and "SECTOR DIRECTIONS COPIED" or "CLIPBOARD FAILED")
end)
local mountStateLabel=label(uf,"",2,103,448,17,9,C.dim)
mountStateLabel.TextXAlignment=Enum.TextXAlignment.Left
local mountNote=label(uf,"Native cooldown and eligibility are controlled by Walls.",2,121,448,16,9,C.dim)
mountNote.TextXAlignment=Enum.TextXAlignment.Left
hub._menuBindButton=button(uf,"BIND MENU KEY",2,244,164,27)
hub._menuBindLabel=label(uf,"MENU: "..tostring(cfg.input.menuKeyCode).." / Right Ctrl / Shift",
    181,244,265,27,10,C.dim)
connect(hub._menuBindButton.Activated,function()
    hub.runtime.menuRebindActive=not (hub.runtime.menuRebindActive==true)
    hub._menuBindButton.Text=hub.runtime.menuRebindActive and "PRESS KEY ABOVE TAB" or "BIND MENU KEY"
    announce(hub.runtime.menuRebindActive and "PRESS YOUR MENU KEY" or "MENU BIND CANCELLED")
end)
local utilityStatus=label(uf,"PERFORMANCE  •  initializing",2,139,448,17,9,C.dim)
utilityStatus.TextXAlignment=Enum.TextXAlignment.Left
local utilityEsp=label(uf,"ESP  •  initializing",2,157,448,17,9,C.dim)
utilityEsp.TextXAlignment=Enum.TextXAlignment.Left
local terrainStatus=label(uf,"TERRAIN  •  observing streaming",2,175,448,16,9,C.dim)
terrainStatus.TextXAlignment=Enum.TextXAlignment.Left
local copyReportButton=button(uf,"COPY DIAGNOSTICS",2,202,172,27)
connect(copyReportButton.MouseButton1Click,function()
    -- The old button invoked two overlapping uncapped near-threat queries
    -- and a giant recursive registry snapshot. Never freeze a fight merely
    -- because a player wants diagnostics. Full physical scans remain
    -- available separately through debugNearbyThreatGaps(radius).
    local ok,result=pcall(function()
        return HttpService:JSONEncode({
            version=VERSION,
            system=hub:debugSystemAudit(),
            aim=hub:debugAimReliability(),
            ore=hub:debugOreFinder(),
            sector=hub:debugSectorCompass(),
            hotkeys={bound=cfg.input.menuKeyCode,
                last=hub.runtime.lastKeyboardKey,
                glyph=hub.runtime.lastKeyboardGlyph,
                candidate=hub.runtime.lastMenuCandidate,
                lastMenu=hub.runtime.lastMenuKey,
                lastGroup=hub.runtime.lastMenuGroup,
                fallback=hub.runtime.lastMenuFallback,
                toggles=hub.runtime.menuToggleCount,
                bindOk=hub.runtime.menuBindOk,
                held=hub.runtime.menuKeyHeld}
        })
    end)
    if not ok then announce("DIAGNOSTICS UNAVAILABLE") return end
    local setter=resolveExecutorFunction({"setclipboard","toclipboard","set_clipboard"})
    if not setter then announce("CLIPBOARD NOT SUPPORTED") return end
    local wrote=pcall(setter,result)
    announce(wrote and "SYSTEM DIAGNOSTICS COPIED" or "CLIPBOARD FAILED")
end)

local camf=pageFrames.Camera
y=pageHint(camf,"Tap Left Alt: freecam. Alt+click still splits inventory items.")
y=addToggle(camf,y,"Zoom unlocker",function()return cfg.camera.zoom end,function(v)
    cfg.camera.zoom=v
    if not v then
        LocalPlayer.CameraMinZoomDistance=originalZoomMin
        LocalPlayer.CameraMaxZoomDistance=originalZoomMax
    end
end)
y=addNumber(camf,y,"Maximum zoom",function()return cfg.camera.zoomDistance end,function(v)cfg.camera.zoomDistance=v end,50,5000,50,"")
y=addToggle(camf,y,"Custom FOV",function()return cfg.camera.fov end,function(v)
    cfg.camera.fov=v
    if not v and Camera then Camera.FieldOfView=hub._cameraNativeFov or originalFov end
end)
y=addNumber(camf,y,"Field of view",function()return cfg.camera.fovValue end,function(v)cfg.camera.fovValue=v end,50,120,5,"°")
y=addToggle(camf,y,"Freecam",function()return cfg.camera.freeView end,function(v)setFreecam(v) end)
y=addNumber(camf,y,"Freecam speed",function()return cfg.camera.freecamSpeed end,function(v)cfg.camera.freecamSpeed=v end,20,300,10,"")
local cameraNote=label(camf,"Freecam movement: WASD • Space/Ctrl vertical • Shift boost",2,258,448,14,9,C.dim)

local function showPage(name)
    if not pageFrames[name] then name="Visuals" end
    cfg.page=name
    setWorldDropdown(false)
    setOreDropdown(false)
    for page,frame in pairs(pageFrames) do
        frame.Visible=page==name
        tabs[page].BackgroundColor3=page==name and C.accent or C.off
    end
    saveSettings()
end
for name,b in pairs(tabs) do
    connect(b.Activated,function() showPage(name) end)
end
showPage(cfg.page)

-- drag window
local dragging,dragAt,windowAt
connect(window.InputBegan,function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton1 and input.Position.Y-window.AbsolutePosition.Y<58 then
        dragging=true dragAt=Vector2.new(input.Position.X,input.Position.Y) windowAt=window.Position
    end
end)
connect(UserInputService.InputChanged,function(input)
    if dragging and input.UserInputType==Enum.UserInputType.MouseMovement then
        local delta=Vector2.new(input.Position.X,input.Position.Y)-dragAt
        Camera=Workspace.CurrentCamera or Camera
        local viewport=Camera and Camera.ViewportSize or Vector2.new(1920,1080)
        local centre=Vector2.new(windowAt.X.Scale*viewport.X+windowAt.X.Offset,windowAt.Y.Scale*viewport.Y+windowAt.Y.Offset)+delta
        local half=window.AbsoluteSize*0.5
        centre=Vector2.new(
            math.clamp(centre.X,half.X+8,math.max(half.X+8,viewport.X-half.X-8)),
            math.clamp(centre.Y,half.Y+8,math.max(half.Y+8,viewport.Y-half.Y-8))
        )
        window.Position=UDim2.fromOffset(centre.X,centre.Y)
    end
end)
connect(UserInputService.InputEnded,function(input) if input.UserInputType==Enum.UserInputType.MouseButton1 then dragging=false end end)

hub._priorMouseIcon=UserInputService.MouseIconEnabled
hub._priorMouseBehavior=UserInputService.MouseBehavior
local cameraHold=false
local lastMenuToggleAt=0
local menuRestore={captured=false,mouseIcon=false,mouseBehavior=Enum.MouseBehavior.Default}
local function applyCursor()
    if not hub.active then return end
    if cfg.menuVisible then
        -- Menu owns a free cursor except while its RMB-look override is held.
        if not cameraHold then
            if UserInputService.MouseBehavior~=Enum.MouseBehavior.Default then
                UserInputService.MouseBehavior=Enum.MouseBehavior.Default
            end
            if not UserInputService.MouseIconEnabled then UserInputService.MouseIconEnabled=true end
        end
    elseif freecamActive then
        UserInputService.MouseIconEnabled=false
        UserInputService.MouseBehavior=Enum.MouseBehavior.LockCenter
    else
        -- Never restore a captured LockCenter after RMB has been released.
        -- The captured value may have come from scoped ADS or a transient
        -- Roblox camera frame and is NOT a stable gameplay preference.
        if mouseOwnedByGameUi() then
            UserInputService.MouseBehavior=Enum.MouseBehavior.Default
            UserInputService.MouseIconEnabled=true
        else
            UserInputService.MouseIconEnabled=false
            if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
                and LocalPlayer.CameraMode~=Enum.CameraMode.LockFirstPerson then
                UserInputService.MouseBehavior=Enum.MouseBehavior.Default
            end
        end
    end
end
local function setMenu(value)
    value=value==true
    local wasVisible=cfg.menuVisible==true
    if value and not wasVisible then
        menuRestore.captured=true
        menuRestore.mouseIcon=UserInputService.MouseIconEnabled
        menuRestore.mouseBehavior=UserInputService.MouseBehavior
    end
    cfg.menuVisible=value
    window.Visible=value
    if not value and worldDropdown then setWorldDropdown(false) setOreDropdown(false) end
    if value then
        cameraHold=false
        applyCursor()
    else
        cameraHold=false
        -- Restore by current game state, not by the old menu-opening snapshot:
        -- that snapshot could be LockCenter from a just-finished sniper scope.
        applyCursor()
        menuRestore.captured=false
    end
end
connect(close.Activated,function() setMenu(false) saveSettings() end)

local function toggleMenu()
    local t=now()
    if t-lastMenuToggleAt<0.12 then return end
    lastMenuToggleAt=t
    hub.runtime.lastMenuToggleAt=t
    hub.runtime.menuToggleCount=(hub.runtime.menuToggleCount or 0)+1
    setMenu(not cfg.menuVisible)
    saveSettings()
end

-- Some UK layouts report the physical key above Tab as Tilde rather than
-- Backquote; both map to the same ` label in this client's Roblox layout.
function U.wallsIsMenuKey(keyCode)
    if keyCode and cfg.input and type(cfg.input.menuKeyCode)=="string"
        and ((typeof(keyCode)=="EnumItem" and keyCode.Name==cfg.input.menuKeyCode)
            or (type(keyCode)=="string" and keyCode==cfg.input.menuKeyCode)) then
        return true
    end
    if keyCode==Enum.KeyCode.Backquote or keyCode==Enum.KeyCode.Tilde
        or keyCode==Enum.KeyCode.RightShift
        or keyCode==Enum.KeyCode.RightControl
        or keyCode==Enum.KeyCode.World0 or keyCode==Enum.KeyCode.World1 then
        return true
    end
    -- Non-US keyboard layouts can emit a different KeyCode for the physical
    -- key above Tab; inspect Roblox's keyboard-layout translation too.
    -- The physical key left of 1 can be Unknown on non-US layouts.
    -- Unknown can be the UK key above Tab; event routes filter to keyboard.
    if keyCode==Enum.KeyCode.Unknown then
        -- Windows UK physical keys occasionally arrive as Unknown. Only
        -- keyboard events reach this function from the event handlers.
        -- Support the default backquote binding without a manual rebind.
        return cfg.input.menuKeyCode=="Unknown"
            or cfg.input.menuKeyCode=="Backquote"
    end
    local ok,glyph=pcall(function()
        return UserInputService:GetStringForKeyCode(keyCode)
    end)
    return ok and (glyph=="`" or glyph=="~" or glyph=="¬")
end
-- Both Right Ctrl and the UK key above Tab are permanent menu shortcuts.
-- Group physical aliases so CAS, InputBegan, and polling count one keypress once.
local menuHeldGroups={}
local menuPressedAt={}
local menuReleasedAt={}
function U.wallsMenuGroup(keyCode)
    if keyCode==Enum.KeyCode.RightControl then return "RIGHT_CTRL" end
    if keyCode==Enum.KeyCode.RightShift then return "RIGHT_SHIFT" end
    if keyCode==Enum.KeyCode.Backquote or keyCode==Enum.KeyCode.Tilde
        or keyCode==Enum.KeyCode.World0 or keyCode==Enum.KeyCode.World1
        or keyCode==Enum.KeyCode.Unknown then return "BACKQUOTE" end
    if U.wallsIsMenuKey(keyCode) then
        local ok,glyph=pcall(function()
            return UserInputService:GetStringForKeyCode(keyCode)
        end)
        if ok and (glyph=="`" or glyph=="~" or glyph=="¬") then
            return "BACKQUOTE"
        end
    end
    return tostring(keyCode)
end
function U.wallsResetMenuHolds()
    table.clear(menuHeldGroups)
    hub.runtime.menuKeyHeld=false
end
local function menuHeldSummary()
    local any=false
    for _,held in pairs(menuHeldGroups) do
        if held then any=true break end
    end
    hub.runtime.menuKeyHeld=any
end
function U.wallsMenuKeyDown(keyCode)
    if hub.runtime.menuRebindActive or not U.wallsIsMenuKey(keyCode) then return end
    local group=U.wallsMenuGroup(keyCode)
    local t=now()
    if menuHeldGroups[group] then
        -- In rare cases the game consumes InputEnded. A second genuine press
        -- may recover after 0.6 s; never toggle from duplicate same-frame calls.
        if t-(menuPressedAt[group] or t)<0.6 then return end
        local ok,physicallyDown=pcall(function()
            return UserInputService:IsKeyDown(keyCode)
        end)
        if ok and physicallyDown
            and t-(menuPressedAt[group] or t)<1.4 then return end
    end
    menuHeldGroups[group]=true
    menuPressedAt[group]=t
    menuHeldSummary()
    hub.runtime.menuHeldAt=t
    hub.runtime.lastMenuKey=tostring(keyCode)
    hub.runtime.lastMenuGroup=group
    hub.runtime.lastMenuFallback=nil
    toggleMenu()
end
function U.wallsMenuKeyUp(keyCode,allowFallback)
    if not U.wallsIsMenuKey(keyCode) then return end
    local t=now()
    local group=U.wallsMenuGroup(keyCode)
    local hadBegin=menuHeldGroups[group]==true
    if hadBegin then
        menuHeldGroups[group]=nil
        menuHeldSummary()
        menuReleasedAt[group]=t
        hub.runtime.lastMenuKeyUpCode=tostring(keyCode)
        hub.runtime.lastMenuKeyUpAt=t
        return
    end
    -- Prevent duplicate alias release events (CAS + InputEnded + polling)
    -- from immediately reopening a menu that was just closed.
    if t-(menuReleasedAt[group] or -math.huge)<0.24 then return end
    menuReleasedAt[group]=t
    hub.runtime.lastMenuKeyUpAt=t
    hub.runtime.lastMenuKeyUpCode=tostring(keyCode)
    if allowFallback~=false and not hub.runtime.menuRebindActive
        and not UserInputService:GetFocusedTextBox()
        and t-(hub.runtime.lastMenuToggleAt or -math.huge)>0.28 then
        hub.runtime.lastMenuFallback="RELEASE"
        toggleMenu()
    end
end
connect(UserInputService.WindowFocusReleased,U.wallsResetMenuHolds)
-- Menu and ore shortcuts are mutually exclusive. An E press only arms the
-- toggle; it can complete on release if no game interaction used that press.
function U.wallsHotkeyIntent(keyCode,gameProcessed,textFocused,interacting)
    if textFocused then return nil end
    if U.wallsIsMenuKey(keyCode) then
        return "MENU"
    end
    if keyCode==Enum.KeyCode.E and not gameProcessed and not interacting then
        return "ORE"
    end
    return nil
end
-- Bind both conventional keys and a separately saved physical code.
-- This makes the UK key above Tab reliable even if Roblox reports Caret,
-- Quote, Hash or a World code instead of Backquote on that keyboard.
hub._menuHotkeyAction="VexedWallsMenuTilde"
function U.bindMenuHotkeys()
    local keys={Enum.KeyCode.Backquote,Enum.KeyCode.Tilde,
        Enum.KeyCode.World0,Enum.KeyCode.World1,Enum.KeyCode.RightShift,
        Enum.KeyCode.RightControl}
    local okCode,code=pcall(function()
        return Enum.KeyCode[cfg.input.menuKeyCode]
    end)
    if okCode and code and code~=Enum.KeyCode.Unknown and not table.find(keys,code) then
        keys[#keys+1]=code
    end
    local ok=pcall(function()
        ContextActionService:UnbindAction(hub._menuHotkeyAction)
        ContextActionService:BindActionAtPriority(
            hub._menuHotkeyAction,
            function(_,state,input)
                if not input or input.UserInputType~=Enum.UserInputType.Keyboard
                    or hub.runtime.menuRebindActive
                    or not U.wallsIsMenuKey(input.KeyCode) then
                    return Enum.ContextActionResult.Pass
                end
                if state==Enum.UserInputState.End or state==Enum.UserInputState.Cancel then
                    U.wallsMenuKeyUp(input.KeyCode,state~=Enum.UserInputState.Cancel)
                    return Enum.ContextActionResult.Pass
                end
                if state==Enum.UserInputState.Begin
                    and not UserInputService:GetFocusedTextBox() then
                    U.wallsMenuKeyDown(input.KeyCode)
                    return Enum.ContextActionResult.Sink
                end
                return Enum.ContextActionResult.Pass
            end,false,5000,table.unpack(keys)
        )
    end)
    hub.runtime.menuBindOk=ok
    return ok
end
U.bindMenuHotkeys()
-- Poll real keyboard state as a safety net for both permanent shortcuts.
-- Uses per-key-family state so CAS/InputBegan/poll don't double-toggle.
do
    local pollAt=0
    local heldPhysical={}
    local keys={Enum.KeyCode.Backquote,Enum.KeyCode.Tilde,
        Enum.KeyCode.World0,Enum.KeyCode.World1,
        Enum.KeyCode.RightControl,Enum.KeyCode.RightShift}
    connect(RunService.Heartbeat,function()
        if not hub.active then return end
        local t=now()
        if t<pollAt then return end
        pollAt=t+0.04
        local current={}
        for _,code in ipairs(keys) do
            local ok,down=pcall(function()
                return UserInputService:IsKeyDown(code)
            end)
            if ok and down then
                local group=U.wallsMenuGroup(code)
                if not current[group] then current[group]=code end
            end
        end
        for group,code in pairs(current) do
            if not heldPhysical[group] then
                heldPhysical[group]=code
                if not hub.runtime.menuRebindActive
                    and not UserInputService:GetFocusedTextBox() then
                    hub.runtime.lastMenuFallback="PHYSICAL"
                    U.wallsMenuKeyDown(code)
                end
            end
        end
        for group,code in pairs(heldPhysical) do
            if not current[group] then
                heldPhysical[group]=nil
                U.wallsMenuKeyUp(code)
            end
        end
    end)
end
local lastOreHotkeyAt=-math.huge
local oreEPressAt=nil
local oreEArmed=false
connect(UserInputService.InputBegan,function(input,gp)
    if input.UserInputType==Enum.UserInputType.Keyboard then
        hub.runtime.lastKeyboardKey=input.KeyCode.Name
        hub.runtime.lastKeyboardProcessed=gp==true
        local okGlyph,glyph=pcall(function()
            return UserInputService:GetStringForKeyCode(input.KeyCode)
        end)
        hub.runtime.lastKeyboardGlyph=okGlyph and tostring(glyph) or ""
        if input.KeyCode==Enum.KeyCode.RightControl
            or input.KeyCode==Enum.KeyCode.Unknown
            or input.KeyCode==Enum.KeyCode.Backquote
            or input.KeyCode==Enum.KeyCode.Tilde
            or input.KeyCode==Enum.KeyCode.World0
            or input.KeyCode==Enum.KeyCode.World1
            or hub.runtime.lastKeyboardGlyph=="`"
            or hub.runtime.lastKeyboardGlyph=="¬"
            or hub.runtime.lastKeyboardGlyph=="~" then
            hub.runtime.lastMenuCandidate=tostring(input.KeyCode)
            hub.runtime.lastMenuCandidateGlyph=hub.runtime.lastKeyboardGlyph
            hub.runtime.lastMenuCandidateProcessed=gp==true
        end
    end
    if hub.runtime.menuRebindActive and
        input.UserInputType==Enum.UserInputType.Keyboard then
        local keyName=input.KeyCode.Name
        if keyName=="Escape" then
            hub.runtime.menuRebindActive=false
            hub._menuBindButton.Text="BIND MENU KEY"
            announce("BIND CANCELLED")
        elseif keyName=="E" or keyName=="Z"
            or keyName=="LeftAlt" or keyName=="RightControl"
            or keyName=="RightAlt" then
            hub.runtime.menuRebindActive=false
            hub._menuBindButton.Text="BIND MENU KEY"
            announce("KEY RESERVED - BIND CANCELLED")
        else
            cfg.input.menuKeyCode=keyName
            hub.runtime.menuRebindActive=false
            hub.runtime.menuKeyHeld=true
            hub.runtime.menuHeldAt=now()
            hub._menuBindButton.Text="BIND MENU KEY"
            hub._menuBindLabel.Text="MENU: "..keyName.." / Right Ctrl / Shift"
            U.bindMenuHotkeys()
            announce("MENU KEY SAVED: "..keyName)
            saveSettings()
        end
        return
    end
    local isOreKey=input.KeyCode==Enum.KeyCode.E
    -- Unknown is a valid explicit UK keyboard binding, but mouse inputs also
    -- have KeyCode.Unknown. Never let a mouse click open or close the menu.
    local intent=input.UserInputType==Enum.UserInputType.Keyboard
        and U.wallsHotkeyIntent(input.KeyCode,gp,
            UserInputService:GetFocusedTextBox()~=nil,
            isOreKey and U.oreInteractionActive() or false) or nil
    if intent=="MENU" then
        U.wallsMenuKeyDown(input.KeyCode)
        return
    end
    if isOreKey then
        oreEPressAt=now()
        oreEArmed=intent=="ORE"
        return
    end
    if gp then return end
    if input.KeyCode==Enum.KeyCode.Z then
        local value=not (cfg.visuals.worldESP~=false)
        U.setWorldESP(value)
        for _,row in ipairs(rows) do refreshRow(row) end
        announce("World objects "..(value and "ON" or "OFF"))
        saveSettings()
    elseif input.UserInputType==Enum.UserInputType.MouseButton2 and cfg.menuVisible then
        cameraHold=true UserInputService.MouseIconEnabled=false UserInputService.MouseBehavior=Enum.MouseBehavior.LockCenter
    end
end)
connect(UserInputService.InputEnded,function(input,gp)
    if input.UserInputType==Enum.UserInputType.Keyboard
        and U.wallsIsMenuKey(input.KeyCode) then
        U.wallsMenuKeyUp(input.KeyCode)
        return
    end
    if input.KeyCode==Enum.KeyCode.E then
        local duration=oreEPressAt and (now()-oreEPressAt) or math.huge
        local armed=oreEArmed
        oreEPressAt=nil
        oreEArmed=false
        if U.oreTapShouldToggle(armed,duration,
            UserInputService:GetFocusedTextBox()~=nil
                or U.oreInteractionActive(),gp)
            and now()-lastOreHotkeyAt>=0.18 then
            lastOreHotkeyAt=now()
            setOreEnabled(not cfg.visuals.ores)
        end
        return
    end
    if input.UserInputType==Enum.UserInputType.MouseButton2 then
        -- Release the menu/free-look cursor ownership even if the menu was
        -- closed while RMB was held; never leave LockCenter stranded.
        cameraHold=false
        applyCursor()
        -- Native camera input can reclaim the state on the same frame.
        task.defer(function()
            if hub.active and not cfg.menuVisible and not freecamActive
                and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
                applyCursor()
            end
        end)
    end
end)
local nextStatusAt=0
local lastStatusText=""
connect(RunService.RenderStepped,function()
    if cfg.menuVisible and not cameraHold then
        applyCursor()
    elseif not cfg.menuVisible and not freecamActive
        and UserInputService.MouseIconEnabled
        and UserInputService.MouseBehavior==Enum.MouseBehavior.LockCenter
        and not UserInputService:GetFocusedTextBox() then
        -- Repair only the abnormal visible-and-centred pointer combination.
        -- Do not disturb hidden native first-person or scoped mouse lock.
        applyCursor()
    end
    local t=now()
    if t<nextStatusAt then return end
    nextStatusAt=t+0.18
    local value
    if hub.saveState=="ERROR" then
        saveLabel.Text="SAVE ERROR"
        saveLabel.TextColor3=C.danger or Color3.fromRGB(255,110,110)
    elseif hub.saveState=="UNAVAILABLE" then
        saveLabel.Text="NO SAVE"
        saveLabel.TextColor3=C.dim
    elseif hub.saveState=="SESSION" then
        saveLabel.Text="SECTION SAVE"
        saveLabel.TextColor3=C.dim
    elseif hub.saveState=="SAVED" and t-hub.lastSaveAt<1.8 then
        saveLabel.Text="SAVED"
        saveLabel.TextColor3=C.on
    else
        saveLabel.Text="AUTO-SAVE"
        saveLabel.TextColor3=C.dim
    end
    if t<toastUntil then
        value=toastText
    else
        local diag=hub.aimDiagnostics or {}
        local aimState=cfg.combat.aimAssist and tostring(hub.aimState or diag.reason or "IDLE") or "OFF"
        local world=(cfg.visuals.worldESP~=false and "LOOT ON" or "LOOT OFF")
            ..(cfg.visuals.hostiles~=false and " • HOSTILES ON" or " • HOSTILES OFF")
        if cfg.visuals.ores then world=world.."  •  ORES ON" end
        local tracking=hub.aimState=="LOCK" or hub.aimState=="PULL" or hub.aimState=="HOLD"
        local targetName=tracking and tostring(hub.aimTargetName or "target") or "-"
        local weapon=tostring(diag.weapon or "UNKNOWN")
        value=string.format("AIM %s  •  %s  •  %s  •  %s",aimState,weapon,world,targetName)
    end
    if mountStateLabel and cfg.menuVisible and cfg.page=="Utility" then
        mountStateLabel.Text="WOLF  •  "..passiveWolfMountStatus()
        local perf=hub.performance
        local fps=math.floor(1000/math.max(perf.avgFrameMs,1)+0.5)
        utilityStatus.Text=string.format("PERFORMANCE  •  %d FPS  •  %d spikes  •  %d errors",
            fps,perf.spikes,hub.runtime.subsystemErrors and hub.runtime.subsystemErrors.total or 0)
        utilityEsp.Text=string.format("ESP  •  %d missing  •  %d fixed  •  %d budget denials",
            hub.espReconcile.missing,hub.espReconcile.repaired,
            hub.highlightStats.denied)
        terrainStatus.Text="TERRAIN/STREAMING  •  "..hub.streamingGuard.mode
    end
    if aimHudFrame and aimHudText and aimHudDot then
        local diag=hub.aimDiagnostics or {}
        local held=aimRmbHeld or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
        local committing=hub.aimReleaseCommit==true
        local uiPaused=mouseOwnedByGameUi()
        local mode=tostring(cfg.combat.targetMode or "Smart")
        local target=tostring(hub.aimTargetName or "TARGET"):upper()
        local idleWeapon,idleProfile,idleUtility
        if not held and not committing and not uiPaused and not freecamActive and not cfg.menuVisible then
            idleUtility=heldNonRangedUseObject()
            if not idleUtility then
                idleWeapon=equippedAimObject()
                if idleWeapon then
                    idleProfile=weaponProfile(idleWeapon)
                    if idleProfile.firearm or idleProfile.projectile then
                        hub.runtime.lastVerifiedRangedWeapon={
                            object=idleWeapon,character=LocalPlayer.Character,seenAt=now()
                        }
                    end
                end
            end
        end
        local learned=diag.projectile and learnedProfileFor(lastAimWeapon,diag.weaponKind) or nil
        local pointMode
        if diag.firearm then
            pointMode="DIRECT HEAD"
        elseif diag.projectile then
            local samples=learned and tonumber(learned.samples) or 0
            local gravitySamples=learned and tonumber(learned.gravitySamples) or 0
            local measured=diag.gravityMeasured==true and samples>=2 and gravitySamples>=2
            if diag.weaponKind=="spear" then
                pointMode=diag.spearNativeGuide and "NATIVE SPEAR GUIDE"
                    or (measured and "SPEAR ARC LEARNED" or "SPEAR ARC LEARNING")
            else
                pointMode=measured and "CALIBRATED INTERCEPT" or "HEAD-ANCHORED INTERCEPT"
            end
        else
            pointMode=tostring(hub.aimPart or "HEAD"):upper()
        end
        local hudValue
        local hudColour
        if committing and (hub.aimState=="LOCK" or hub.aimState=="PULL") then
            hudValue="RELEASE  •  "..target.."  •  "..pointMode
            hudColour=Color3.fromRGB(189,126,255)
        elseif not held then
            if not hub.capability.aimInput then
                hudValue="AIM INPUT UNAVAILABLE"
                hudColour=Color3.fromRGB(255,113,126)
            elseif idleUtility then
                hudValue="AIM PAUSED  •  ITEM USE SAFE"
                hudColour=Color3.fromRGB(167,157,196)
            elseif idleWeapon then
                hudValue="READY  •  "..weaponDisplayName(idleWeapon,idleProfile).."  •  RMB TO LOCK"
                hudColour=Color3.fromRGB(105,169,255)
            else
                hudValue="READY  •  EQUIP RANGED WEAPON  •  "..mode:upper()
                hudColour=Color3.fromRGB(105,169,255)
            end
        elseif hub.aimState=="HOLD" then
            hudValue="HOLD  •  "..target.."  •  OCCLUDED"
            hudColour=Color3.fromRGB(167,157,196)
        elseif hub.aimState=="LOCK" then
            hudValue=(diag.mountedThirdPerson and "MOUNT LOCK" or "LOCK").."  •  "..target.."  •  "..pointMode
            hudColour=Color3.fromRGB(83,216,151)
        elseif hub.aimState=="PULL" then
            hudValue=(diag.mountedThirdPerson and "MOUNT TRACK" or "TRACK").."  •  "..target.."  •  "..pointMode
            hudColour=Color3.fromRGB(255,199,92)
        else
            hudValue="SEARCH  •  "..mode:upper().."  •  "..tostring(diag.reason or "NO TARGET"):upper()
            hudColour=Color3.fromRGB(255,113,126)
        end
        -- No extra aiming indicator for firearms. Projectiles keep the small
        -- feedback HUD; guns use their normal reticle and no overlay.
        local gunContext=diag.firearm==true
            or (idleProfile and U.isGunVisualContext(idleProfile))
        hub.aimDiagnostics.gunHudSuppressed=gunContext==true
        local kind=tostring(diag.weaponKind or ""):lower()
        local projectileHUD=diag.projectile==true
            and (kind=="spear" or U.isBowProjectileKind(kind))
        local heldObject=equippedAimObject()
        local meleeHeld=heldObject and isObviousMelee(heldObject)
        aimHudFrame.Visible=cfg.combat.aimAssist and held and projectileHUD
            and not meleeHeld and not gunContext
            and not cfg.menuVisible and not freecamActive and not uiPaused
        aimHudText.Text=hudValue
        aimHudDot.BackgroundColor3=hudColour
    end
    if value~=lastStatusText then status.Text=value lastStatusText=value end
end)
setMenu(cfg.menuVisible)
hub.health.gui=gui.Parent~=nil
hub.health.input=true
end
buildUi()
hub.health.camera=true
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


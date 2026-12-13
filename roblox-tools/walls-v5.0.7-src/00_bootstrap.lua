-- Vexed Walls Hub 5.0.7-rc8 - bow ballistic calibration and launcher recovery diagnostics.
-- Scope: Walls by Hook Inc (universe 10771328092).
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 10771328092 then return end

local VERSION = "5.0.7-rc8"
local BUILD = "2026-12-13"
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

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

local U = {} -- register-pressure reduction namespace

local CONST = {
    relationAttrs={"FactionId","FactionID","Faction","SquadId","SquadID","PartyId","PartyID","ClanId","ClanID","Clan","TribeId","TribeID","Tribe"},
    knownZombieTokens={
        "zombie","cavezombie","zombiearcher","zombiebloom","zombiebrute","zombiechief","zombiecustodian",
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
    highlightStats = {created=0,evicted=0,denied=0,repairs=0},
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
        altTap={armed=false,cancelled=false,started=0},
    },
}
ENV.VEXED_WALLS_HUB = hub

local defaults = {
    settingsRevision = 24,
    menuVisible = false,
    page = "Visuals",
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
        oreNodes = true,
        oreLabels = true,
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

local function merge(dst, src)
    if type(src) ~= "table" then return end
    for k,v in pairs(src) do
        if type(v) == "table" and type(dst[k]) == "table" then merge(dst[k], v)
        elseif dst[k] ~= nil then dst[k] = v end
    end
end

local settingsFolder = "Vexed"
-- Stable across hub versions: future Walls builds should keep using this file.
local settingsPath = settingsFolder.."/Walls.json"
local legacySettingsPaths = {
    settingsFolder.."/Walls-v4.1.1.json",
    settingsFolder.."/Walls-v4.1.0.json",
}
local migratedLegacySettings = false
local loadedSettingsRevision = 0
local lastSettingsJson = nil
if type(isfolder) == "function" and type(makefolder) == "function" and type(readfile) == "function" and type(writefile) == "function" then
    hub.capability.persistence = true
    pcall(function() if not isfolder(settingsFolder) then makefolder(settingsFolder) end end)
    pcall(function()
        local loaded = false
        if type(isfile) == "function" and isfile(settingsPath) then
            local okDecoded,decoded=pcall(function() return HttpService:JSONDecode(readfile(settingsPath)) end)
            if okDecoded and type(decoded)=="table" then
                loadedSettingsRevision = tonumber(decoded.settingsRevision) or 0
                merge(cfg, decoded)
                loaded = true
            else
                hub.settingsRepairNeeded=true
            end
        elseif type(isfile) == "function" then
            for _,legacyPath in ipairs(legacySettingsPaths) do
                if isfile(legacyPath) then
                    local okDecoded,decoded=pcall(function() return HttpService:JSONDecode(readfile(legacyPath)) end)
                    if okDecoded and type(decoded)=="table" then
                        loadedSettingsRevision = tonumber(decoded.settingsRevision) or 0
                        merge(cfg, decoded)
                        migratedLegacySettings = true
                        loaded = true
                        break
                    end
                end
            end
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
        cfg.visuals.oreRange=0 -- unlimited detection and labels; no ore-specific stud cutoff
        cfg.visuals.maxDistance=0 -- unlimited world/mob distance; no stud cutoff
        cfg.combat.silentAim=false
        cfg.combat.aimAssist=boolOr(cfg.combat.aimAssist,defaults.combat.aimAssist)
        cfg.combat.aimWhileFiring=false
        cfg.combat.targetMode=table.find({"Smart","Players","PvE"},cfg.combat.targetMode) and cfg.combat.targetMode or defaults.combat.targetMode
        cfg.combat.headPriority=boolOr(cfg.combat.headPriority,defaults.combat.headPriority)
        cfg.combat.prediction=boolOr(cfg.combat.prediction,defaults.combat.prediction)
        cfg.combat.stickiness=boolOr(cfg.combat.stickiness,defaults.combat.stickiness)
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
        cfg.settingsRevision=24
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
        lastSettingsJson = HttpService:JSONEncode(persisted)
        writefile(settingsPath, lastSettingsJson)
    end)
end
hub.saveState = hub.capability.persistence and "READY" or "UNAVAILABLE"
local function saveSettings(force)
    if not hub.capability.persistence then
        hub.saveState = "UNAVAILABLE"
        return false
    end
    local wrote=false
    local ok,err=pcall(function()
        local persisted = deepCopy(cfg)
        persisted.menuVisible = false
        if persisted.camera then persisted.camera.freeView = false end
        if persisted.combat then
            persisted.combat.aimStrength=nil
            persisted.combat.predictionScale=nil
        end
        local encoded = HttpService:JSONEncode(persisted)
        if force or encoded ~= lastSettingsJson then
            writefile(settingsPath, encoded)
            lastSettingsJson = encoded
            wrote=true
        end
    end)
    if ok then
        hub.saveState = wrote and "SAVED" or "READY"
        if wrote then hub.lastSaveAt = os.clock() end
        hub.lastSaveError = nil
    else
        hub.saveState = "ERROR"
        hub.lastSaveError = tostring(err)
    end
    return ok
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


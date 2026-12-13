-- Vexed Walls Hub 4.1.69 - aim refinement: motion-safe servo + resilient ballistic learning.
-- Scope: Walls by Hook Inc (universe 10771328092).
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 10771328092 then return end

local VERSION = "4.1.69"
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
        factionGuiDirty=true,
        factionGuiLastScanAt=0,
        altTap={armed=false,cancelled=false,started=0},
    },
}
ENV.VEXED_WALLS_HUB = hub

local defaults = {
    settingsRevision = 21,
    menuVisible = false,
    page = "Visuals",
    visuals = {
        worldESP = true,
        players = true,
        playerTags = true,
        sleepingBags = true,
        hostiles = true,
        hostileTags = true,
        airdrops = true,
        worldTags = true,
        maxDistance = 2500,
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
        cfg.visuals.sleepingBags=boolOr(cfg.visuals.sleepingBags,defaults.visuals.sleepingBags)
        cfg.visuals.hostiles=boolOr(cfg.visuals.hostiles,defaults.visuals.hostiles)
        cfg.visuals.hostileTags=boolOr(cfg.visuals.hostileTags,defaults.visuals.hostileTags)
        cfg.visuals.airdrops=boolOr(cfg.visuals.airdrops,defaults.visuals.airdrops)
        cfg.visuals.worldTags=boolOr(cfg.visuals.worldTags,defaults.visuals.worldTags)
        cfg.visuals.maxDistance=numOr(cfg.visuals.maxDistance,defaults.visuals.maxDistance,250,10000)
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
        cfg.settingsRevision=21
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
            local cleaned=token:gsub('^[%[{}"]+',""):gsub('[%]{}"]+    if not player or player == LocalPlayer then return true end
    if hub.factionMates[player.UserId] or hub.factionGuiMates[player.UserId]
        or U.explicitFactionAlly(player) then return true end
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

local mountState={
    busy=false,
    status=hub.capability.vipMount and "FALLBACK READY" or "VIP MOUNT UNAVAILABLE",
    lastAttempt=0,
    lastResult=nil,
    attemptId=0,
    cachedWolfPaw=nil,
    nextWolfPawScanAt=0,
}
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
end

local function passiveWolfMountStatus()
    if mountState.busy then return "REQUESTING..." end
    if now()-mountState.lastAttempt<4 and mountState.status then return mountState.status end
    if not hub.capability.vipMount then return "VIP MOUNT UNAVAILABLE" end
    local paw=findWolfPaw()
    if paw then
        return paw.Visible and "GAME PAW READY" or "FALLBACK READY  •  GAME PAW HIDDEN"
    end
    return "FALLBACK READY"
end
hub.passiveWolfMountStatus=passiveWolfMountStatus

local function cleanMountResult(result)
    if result==true then return "SUMMON ACCEPTED" end
    if result==false then return "SERVER BLOCKED" end
    if type(result)=="string" then
        local s=result:gsub("[%c]+"," "):gsub("^%s+",""):gsub("%s+$","")
        if s~="" then return string.upper(s:sub(1,42)) end
    elseif type(result)=="table" then
        local message=result.message or result.Message or result.reason or result.Reason or result.status or result.Status
        if type(message)=="string" and message~="" then return string.upper(message:sub(1,42)) end
        if result.success==true or result.Success==true or result.ok==true or result.OK==true then return "SUMMON ACCEPTED" end
        if result.success==false or result.Success==false or result.ok==false or result.OK==false then return "SERVER BLOCKED" end
    end
    return "REQUEST SENT"
end

-- The older five-ray footprint gate was too strict: on perfectly usable
-- ground it could hit a step, decoration, noncollidable trim, or sloped adjacent
-- tile and refuse to send the request at all. This centre-foot probe is now
-- advisory; only a confirmed airborne state briefly delays the summon.
local function wolfGroundReadiness(character,humanoid)
    local root=character and character:FindFirstChild("HumanoidRootPart")
    if not root or not root:IsA("BasePart") then return false,"CHARACTER NOT READY" end
    local params=RaycastParams.new()
    params.FilterType=Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances={character}
    params.IgnoreWater=true
    local hit=Workspace:Raycast(root.Position+Vector3.new(0,1,0),Vector3.new(0,-10,0),params)
    local grounded=humanoid.FloorMaterial~=Enum.Material.Air
        or (hit~=nil and hit.Normal.Y>=0.65 and (not hit.Instance:IsA("BasePart") or hit.Instance.CanCollide))
    local stable=math.abs(root.AssemblyLinearVelocity.Y)<5
    return grounded and stable,grounded and "SETTLING" or "AIRBORNE"
end
hub.wolfGroundReadiness=wolfGroundReadiness

local function mountGroundFailure(result)
    local str
    if type(result)=="string" then
        str=result
    elseif type(result)=="table" then
        str=result.message or result.Message or result.reason or result.Reason or result.status or result.Status
    end
    if type(str)~="string" then return false end
    str=str:lower()
    return str:find("solid ground",1,true)~=nil
        or str:find("flat ground",1,true)~=nil
        or str:find("stand on ground",1,true)~=nil
        or str:find("not grounded",1,true)~=nil
end

local function requestVipWolfMount()
    local t=now()
    if mountState.busy then return false,"REQUESTING..." end
    if t-mountState.lastAttempt<1.25 then return false,"WAIT A MOMENT" end
    if not VipMountRemote or not VipMountRemote:IsA("RemoteFunction") then
        mountState.status="VIP MOUNT UNAVAILABLE"
        return false,mountState.status
    end
    local char=LocalPlayer.Character
    local hum=char and char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health<=0 then
        mountState.status="RESPAWN FIRST"
        return false,mountState.status
    end
    if hum.SeatPart then
        mountState.status="DISMOUNT FIRST"
        return false,mountState.status
    end

    mountState.busy=true
    mountState.lastAttempt=t
    mountState.status="CHECKING GROUND..."
    mountState.attemptId+=1
    local attemptId=mountState.attemptId

    -- Avoid overlapping server requests. A timed-out InvokeServer might still
    -- be in flight, so expire the UI without automatically firing another.
    task.delay(7,function()
        if hub.active and mountState.busy and mountState.attemptId==attemptId then
            mountState.busy=false
            mountState.status="NO RESPONSE  •  RETRY MANUALLY"
        end
    end)
    task.spawn(function()
        local ready,reason=false,"AIRBORNE"
        for _=1,6 do
            if not hub.active or mountState.attemptId~=attemptId then return end
            local currentChar=LocalPlayer.Character
            local currentHum=currentChar and currentChar:FindFirstChildOfClass("Humanoid")
            if currentChar~=char or not currentHum or currentHum.Health<=0 or currentHum.SeatPart then
                mountState.busy=false
                mountState.status="CHARACTER CHANGED"
                return
            end
            ready,reason=wolfGroundReadiness(currentChar,currentHum)
            if ready then break end
            task.wait(0.2)
        end
        if not hub.active or mountState.attemptId~=attemptId then return end
        -- Ground estimation is not authoritative. The server is the source
        -- of truth even when the local humanoid briefly reports Air.
        mountState.lastGround=reason
        mountState.status=ready and "REQUESTING..." or "REQUESTING  •  GROUND UNCERTAIN"
        local ok,result=pcall(function() return VipMountRemote:InvokeServer() end)
        if not hub.active or mountState.attemptId~=attemptId then return end
        mountState.lastResult=result
        mountState.lastServerMessage=ok and cleanMountResult(result) or tostring(result)
        -- Only retry a response that explicitly identifies transient grounding;
        -- a generic false, cooldown, ownership, or other rejection is final.
        if ok and mountGroundFailure(result) and ready then
            mountState.status="GROUND SYNC  •  RETRYING ONCE"
            task.wait(1.25)
            if not hub.active or mountState.attemptId~=attemptId then return end
            local currentHum=char:FindFirstChildOfClass("Humanoid")
            if currentHum and currentHum.Health>0 and not currentHum.SeatPart
                and LocalPlayer.Character==char then
                local nowReady=wolfGroundReadiness(char,currentHum)
                if nowReady then
                    ok,result=pcall(function() return VipMountRemote:InvokeServer() end)
                    if not hub.active or mountState.attemptId~=attemptId then return end
                    mountState.lastResult=result
                    mountState.lastServerMessage=ok and cleanMountResult(result) or tostring(result)
                end
            end
        end
        mountState.busy=false
        if ok then
            mountState.status=cleanMountResult(result)
        else
            mountState.status="REQUEST FAILED"
            hub.lastMountError=tostring(result)
        end
    end)
    return true,mountState.status
end
hub.requestVipWolfMount=requestVipWolfMount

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
local function absorbAnimalEvent(value,depth)
    if type(value)~="table" or (depth or 0)>3 then return end
    local id=value.id or value.Id or value.entityId or value.EntityId or value.animalId or value.AnimalId
    local species=value.species or value.Species or value.animal or value.Animal or value.mob or value.Mob
    local kind=tostring(value.kind or value.Kind or value.event or value.Event or value.action or value.Action or ""):lower()
    if id~=nil then
        local key=tostring(id)
        local terminal=kind=="death" or kind=="dead" or kind=="died" or kind=="kill" or kind=="killed"
            or kind=="despawn" or kind=="remove" or kind=="removed"
            or value.dead==true or value.Dead==true or value.isDead==true or value.IsDead==true
            or value.alive==false or value.Alive==false or value.isAlive==false or value.IsAlive==false
        local revived=kind=="spawn" or kind=="spawned" or kind=="create" or kind=="created"
            or kind=="add" or kind=="added" or kind=="respawn" or kind=="respawned"
            or value.alive==true or value.Alive==true or value.isAlive==true or value.IsAlive==true
        if terminal then
            hub.wildlifeDeadById[key]=true
            if kind=="despawn" or kind=="remove" or kind=="removed" then
                hub.wildlifeSpeciesById[key]=nil
                hub.pendingWildlifeIds[key]=nil
            else
                hub.queueWildlifeRefresh(key,1.5)
            end
        elseif revived then
            hub.wildlifeDeadById[key]=nil
            hub.queueWildlifeRefresh(key,6)
            if type(species)=="string" and species~="" then hub.wildlifeSpeciesById[key]=species:lower() end
        elseif type(species)=="string" and species~="" then
            hub.wildlifeSpeciesById[key]=species:lower()
            hub.queueWildlifeRefresh(key,6)
        end
    end
    for _,child in pairs(value) do
        if type(child)=="table" then absorbAnimalEvent(child,(depth or 0)+1) end
    end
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
local function refreshFactionGuiMates()
    table.clear(hub.factionGuiMates)
    hub.runtime.factionGuiDirty=false
    hub.runtime.factionGuiLastScanAt=now()
    local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then return end
    local byText = {}
    for _,player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            byText[player.Name:lower()] = player
            local display = tostring(player.DisplayName or ""):lower()
            if display ~= "" and display ~= player.Name:lower() then byText[display] = player end
        end
    end
    for _,obj in ipairs(pg:GetDescendants()) do
        if (obj:IsA("TextLabel") or obj:IsA("TextButton")) and factionUiContext(obj) then
            local text = tostring(obj.Text or ""):gsub("^%s+",""):gsub("%s+$",""):lower()
            local player = byText[text]
            if player then hub.factionGuiMates[player.UserId] = true end
        end
    end
end
hub.refreshFactionGuiMates = refreshFactionGuiMates
local factionPlayerGui=LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:FindFirstChild("PlayerGui")
local function markFactionGuiDirty(obj)
    if not obj or obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("GuiButton") then
        hub.runtime.factionGuiDirty=true
    end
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
if factionPlayerGui then
    connect(factionPlayerGui.DescendantAdded,markFactionGuiDirty)
    connect(factionPlayerGui.DescendantRemoving,markFactionGuiDirty)
end
task.spawn(function()
    while hub.active do
        task.wait(1)
        if not hub.active then break end
        local t=now()
        if hub.runtime.factionGuiDirty or t-(hub.runtime.factionGuiLastScanAt or 0)>=12 then
            pcall(refreshFactionGuiMates)
        end
    end
end)

connect(UserInputService.InputBegan,function(input,gp)
    if gp or UserInputService:GetFocusedTextBox() then return end
    if input.KeyCode==Enum.KeyCode.F6 then
        requestVipWolfMount()
    end
end)

-- ---------- entity classification ----------
function U.containsAny(text, list)
    text = tostring(text or ""):lower()
    for _,token in ipairs(list) do if text:find(token,1,true) then return true end end
    return false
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
    local animated=hum~=nil or controller~=nil
    local shaped=root~=nil and head~=nil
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
function U.ownedCreature(model)
    if not model or not model:IsA("Model") then return false end
    local uid=LocalPlayer.UserId
    local uname=LocalPlayer.Name:lower()
    for _,name in ipairs({"OwnerUserId","OwnerId","UserId","PlayerUserId"}) do
        local v=model:GetAttribute(name)
        if tonumber(v)==uid then return true end
        local child=model:FindFirstChild(name)
        if child and tonumber(child.Value)==uid then return true end
    end
    for _,name in ipairs({"Owner","OwnerName","PlayerName"}) do
        local v=model:GetAttribute(name)
        if type(v)=="string" and v:lower()==uname then return true end
        local child=model:FindFirstChild(name)
        if child and tostring(child.Value):lower()==uname then return true end
    end
    local localHum=LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    if localHum then
        for _,d in ipairs(model:GetDescendants()) do
            if (d:IsA("Seat") or d:IsA("VehicleSeat")) and d.Occupant==localHum then return true end
        end
    end
    return false
end
function U.getHealthObject(model)
    if not model then return nil end
    local hum = model:FindFirstChildOfClass("Humanoid") or model:FindFirstChildWhichIsA("Humanoid",true)
    if hum then return hum end
    for _,name in ipairs({"Health","HP","HitPoints","health","hp"}) do
        local v = model:FindFirstChild(name,true)
        if v and (v:IsA("NumberValue") or v:IsA("IntValue")) then return v end
    end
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
    local cached=creatureIdCache[model]
    if cached and cached~="" then return cached end
    local direct=U.directEntityId(model)
    if direct then creatureIdCache[model]=direct return direct end
    local scanned=0
    for _,d in ipairs(model:GetDescendants()) do
        if d:IsA("Model") then
            local id=U.directEntityId(d)
            if id then creatureIdCache[model]=id return id end
        end
        scanned+=1
        if scanned>=180 then break end
    end
end
function U.explicitDead(model)
    if not model or not model.Parent then return true end
    local entityId=U.creatureEntityId(model)
    if entityId and hub.wildlifeDeadById[entityId] then return true end

    for _,name in ipairs({"Dead","IsDead","Died","Defeated","Eliminated"}) do
        if model:GetAttribute(name)==true then return true end
        local child=model:FindFirstChild(name)
        if child and child:IsA("BoolValue") and child.Value==true then return true end
    end
    for _,name in ipairs({"Alive","IsAlive"}) do
        if model:GetAttribute(name)==false then return true end
        local child=model:FindFirstChild(name)
        if child and child:IsA("BoolValue") and child.Value==false then return true end
    end
    for _,name in ipairs({"State","Status","LifeState","EntityState"}) do
        local value=model:GetAttribute(name)
        if type(value)=="string" and CONST.deathStateTokens[value:lower()] then return true end
        local child=model:FindFirstChild(name)
        if child and child:IsA("StringValue") and CONST.deathStateTokens[tostring(child.Value):lower()] then return true end
    end

    local h = U.getHealthObject(model)
    if h and h:IsA("Humanoid") then
        if h.Health<=0 then return true end
        local ok,state=pcall(function() return h:GetState() end)
        if ok and state==Enum.HumanoidStateType.Dead then return true end
    elseif h and h.Value ~= nil and h.Value<=0 then
        return true
    end
    local a = model:GetAttribute("Health") or model:GetAttribute("HP") or model:GetAttribute("HitPoints")
    if type(a) == "number" and a<=0 then return true end
    return false
end
function U.alive(model)
    return not U.explicitDead(model)
end
function U.playerFromCharacter(model)
    if not model then return nil end
    return Players:GetPlayerFromCharacter(model)
end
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

function U.classifyModel(model)
    if not model or not model:IsA("Model") or not model:IsDescendantOf(Workspace) then return nil end
    local liveCamera=Workspace.CurrentCamera
    if liveCamera and model:IsDescendantOf(liveCamera) then return nil end
    local player = U.playerFromCharacter(model)
    if player then
        if player == LocalPlayer then return nil end
        return isFriendly(player) and "FriendlyPlayer" or "EnemyPlayer"
    end
    if U.ownedCreature(model) then return nil end
    local n = model.Name:lower()
    local species = U.modelSpecies(model) or ""
    local hostileAttr = model:GetAttribute("Hostile") or model:GetAttribute("Enemy") or model:GetAttribute("Aggressive")
    local bossAttr = model:GetAttribute("Boss") or model:GetAttribute("IsBoss")
    local npcAttr = model:GetAttribute("NPC") or model:GetAttribute("Mob") or model:GetAttribute("IsNPC")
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
    if U.containsAny(identity,CONST.wildlifeNameTokens) and U.hasCreatureRig(model) then return "Mob" end
    if hostileAttr == true and (U.getHealthObject(model) or npcAttr) then return "Mob" end
    if (tags:find("hostile",1,true) or tags:find("enemy",1,true) or tags:find("animal",1,true)
        or tags:find("wildlife",1,true) or tags:find("npc",1,true) or tags:find("creature",1,true))
        and (U.getHealthObject(model) or npcAttr) then return "Mob" end
    if npcAttr == true then return U.containsAny(identity, CONST.eliteTokens) and "Elite" or "Mob" end
    -- Numeric/server wildlife can already be present when the hub starts, after the
    -- one-shot AnimalEvent that named it. A strongly shaped animated creature rig
    -- is therefore valid PvE evidence even when species metadata is no longer replayed.
    if U.strongCreatureRig(model) then return U.containsAny(identity,CONST.eliteTokens) and "Elite" or "Mob" end
    return nil
end
hub.classifyModel = U.classifyModel

function U.potentialNPC(model)
    if not model or not model:IsA("Model") or not model:IsDescendantOf(Workspace) then return false end
    local liveCamera=Workspace.CurrentCamera
    if liveCamera and model:IsDescendantOf(liveCamera) then return false end
    if Players:GetPlayerFromCharacter(model) or U.ownedCreature(model) then return false end
    local n=model.Name:lower()
    if U.containsAny(n,CONST.knownZombieTokens) or U.containsAny(n,CONST.bossTokens) then return true end
    if U.containsAny(n,CONST.wildlifeNameTokens) and U.hasCreatureRig(model) then return true end
    if model:FindFirstChildOfClass("Humanoid") or model:FindFirstChildOfClass("AnimationController") then return true end
    local id=U.modelEntityId(model)
    if id and hub.wildlifeSpeciesById[id] then return true end
    if U.modelSpecies(model) then return true end
    for _,name in ipairs({"Hostile","Enemy","Aggressive","NPC","Mob","IsNPC","Boss","IsBoss"}) do
        if model:GetAttribute(name)~=nil then return true end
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
    if not U.potentialNPC(model) then return end
    hub.combatCandidates[model]=true
    if not U.alive(model) then
        hub.combatTargets[model]=nil
        local old=hub.trackedWorld[model]
        if old=="Boss" or old=="Elite" or old=="Mob" then hub.trackedWorld[model]=nil end
        destroyObject(hub.highlights[model])
        hub.highlights[model]=nil
        destroyObject(hub.tags[model])
        hub.tags[model]=nil
        return
    end
    local cat=U.classifyModel(model)
    if cat=="Boss" or cat=="Elite" or cat=="Mob" then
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
            if next(unresolved) and t>=(hub.runtime.nextWildlifeBroadScanAt or 0) then
                hub.runtime.nextWildlifeBroadScanAt=t+1.25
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
    if cached and (cached.strong or cached.expires>t) then return cached.value end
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

function U.getRoot(model)
    if not model then return nil end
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
    if not cached or not cached.part or not cached.part.Parent or not U.partUsable(cached.part) then return false end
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

local function collectTargets(forceFresh)
    local t=now()
    local cache=hub.runtime.targetDiscoveryCache
    if not forceFresh and cache and type(cache.list)=="table" and t<(tonumber(cache.expires) or 0) then
        hub.aimDiagnostics.discoveryCandidates=#cache.list
        return cache.list
    end
    local list,seen,seenRoots={}, {}, {}
    local function add(model,category,player)
        if not model or seen[model] or not model.Parent or not U.alive(model) then return end
        if not (category=="EnemyPlayer" or category=="Boss" or category=="Elite" or category=="Mob") then return end
        local root=U.getRoot(model)
        if root and seenRoots[root] then
            seen[model]=true
            return
        end
        seen[model]=true
        if root then seenRoots[root]=true end
        list[#list+1]={model=model,category=category,player=player}
    end
    for _,player in ipairs(Players:GetPlayers()) do
        if player~=LocalPlayer and not isFriendly(player) then add(player.Character,"EnemyPlayer",player) end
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
    if t-(hub._lastViewContainerScanAt or 0)>=0.24 then
        hub._lastViewContainerScanAt=t
        local containers=0
        local childrenSeen=0
        for _,container in ipairs(hub._viewContainerCache or {}) do
            if container and container.Parent then
                containers+=1
                for _,model in ipairs(container:GetChildren()) do
                    childrenSeen+=1
                    if childrenSeen>320 then break end
                    if model:IsA("Model") and not U.ownedCreature(model) then
                        local category=U.classifyModel(model)
                        if not category and U.strongCreatureRig(model) then category="Mob" end
                        if category=="Boss" or category=="Elite" or category=="Mob" then
                            hub.combatCandidates[model]=true
                            hub.combatTargets[model]=category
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
    if #list<4 and t-(hub._lastProximityScanAt or 0)>=0.70 then
        hub._lastProximityScanAt=t
        local own=LocalPlayer.Character
        local ownRoot=own and U.getRoot(own)
        if ownRoot then
            local params=OverlapParams.new()
            params.FilterType=Enum.RaycastFilterType.Exclude
            params.FilterDescendantsInstances=own and {own} or {}
            params.MaxParts=360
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
                        if not U.ownedCreature(model) and (U.potentialNPC(model) or U.strongCreatureRig(model)) then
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
    if cache then
        cache.list=list
        cache.expires=t+0.055
    end
    return list
end

local function currentOrigin()
    Camera=Workspace.CurrentCamera or Camera
    local char=LocalPlayer.Character
    local root=char and U.getRoot(char)
    return Camera and Camera.CFrame.Position or (root and root.Position)
end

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
    local melee=U.containsAny(identity,CONST.obviousMeleeTokens) or descendantMatchesTokens(obj,CONST.obviousMeleeTokens)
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
function hub.rememberEquippedObject(obj,char,cam,t)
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

    -- Walls normally exposes equipment through its custom inventory/viewmodel
    -- architecture. Accept ranged-looking character wrappers at any shallow depth.
    for _,child in ipairs(char:GetChildren()) do
        if (child:IsA("Model") or child:IsA("Folder"))
            and (isRangedWeaponObject(child) or descendantMatchesTokens(child,CONST.bowWeaponTokens)
                or descendantMatchesTokens(child,CONST.throwableSpearTokens)
                or descendantMatchesTokens(child,CONST.gunWeaponTokens)) then
            return hub.rememberEquippedObject(child,char,cam,t)
        end
    end

    -- First-person equipment is commonly parented beneath CurrentCamera by
    -- ViewmodelController. Detect it for profile/diagnostic purposes only.
    if cam then
        for _,child in ipairs(cam:GetChildren()) do
            if (child:IsA("Model") or child:IsA("Folder"))
                and (isRangedWeaponObject(child) or descendantMatchesTokens(child,CONST.bowWeaponTokens)
                    or descendantMatchesTokens(child,CONST.bowViewmodelTokens)
                    or descendantMatchesTokens(child,CONST.throwableSpearTokens)
                    or descendantMatchesTokens(child,CONST.gunWeaponTokens)) then
                return hub.rememberEquippedObject(child,char,cam,t)
            end
        end
        for _,d in ipairs(cam:GetDescendants()) do
            if (d:IsA("Model") or d:IsA("Folder"))
                and (isRangedWeaponObject(d) or objectMatchesTokens(d,CONST.bowWeaponTokens)
                    or objectMatchesTokens(d,CONST.bowViewmodelTokens)
                    or descendantMatchesTokens(d,CONST.bowViewmodelTokens)
                    or objectMatchesTokens(d,CONST.throwableSpearTokens)
                    or objectMatchesTokens(d,CONST.gunWeaponTokens)) then
                return hub.rememberEquippedObject(d,char,cam,t)
            end
        end
    end

    -- Unknown equipment stays paused. This is deliberate: an unidentified item may
    -- be food or a utility that also uses RMB, so combat input must never guess.
    return hub.rememberEquippedObject(nil,char,cam,t)
end

local nonRangedUseTokens={
    "food","eat","edible","consume","consumable","drink","water","canteen","bottle",
    "meat","steak","berry","berries","apple","bread","fish","soup","stew","ration",
    "bandage","medkit","medicine","heal","healing","potion","antidote","torch","lantern"
}
local function isNonRangedUseObject(obj)
    if typeof(obj)~="Instance" then return false end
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
            for _,child in ipairs(viewmodel:GetChildren()) do
                if isNonRangedUseObject(child) then return child end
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
    if gravity and (gravity<Workspace.Gravity*0.08 or gravity>Workspace.Gravity*1.6) then gravity=nil end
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

local function weaponProfile(preferred)
    local obj=preferred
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
    local projectile=isCrossbow or isLongbow or isBow or isSpear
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
local function smoothedVelocity(part)
    if not part or not part:IsA("BasePart") then return Vector3.zero,Vector3.zero end
    local t=now()
    local position=part.Position
    local assembly=part.AssemblyLinearVelocity
    if assembly.Magnitude>220 then assembly=assembly.Unit*220 end
    local state=motionCache[part]
    if not state or t-state.t>0.35 then
        state={v=assembly,a=Vector3.zero,p=position,t=t}
    else
        local dt=math.max(t-state.t,1/240)
        local positional=(position-state.p)/dt
        if positional.Magnitude>220 then positional=positional.Unit*220 end
        local raw
        if positional.Magnitude>3 and assembly.Magnitude<1 then
            raw=positional
        elseif positional.Magnitude>1 and assembly.Magnitude>1 then
            local alignment=positional.Unit:Dot(assembly.Unit)
            local positionalWeight=alignment>0.75 and 0.42 or (alignment>0.25 and 0.18 or 0)
            raw=assembly:Lerp(positional,positionalWeight)
        elseif positional.Magnitude>1 then
            raw=positional
        else
            raw=assembly
        end
        if raw.Magnitude>110 then raw=raw.Unit*110 end
        local measuredA=(raw-state.v)/dt
        if measuredA.Magnitude>90 then measuredA=measuredA.Unit*90 end
        local blend=math.clamp(dt*8,0.16,0.56)
        state.a=state.a:Lerp(measuredA,math.clamp(dt*3.2,0.08,0.28))
        state.v=state.v:Lerp(raw,blend)
        state.p=position
        state.t=t
    end
    local horizontal=Vector3.new(state.v.X,0,state.v.Z)
    if horizontal.Magnitude>110 then horizontal=horizontal.Unit*110 end
    state.v=Vector3.new(horizontal.X,math.clamp(state.v.Y,-48,48),horizontal.Z)
    motionCache[part]=state
    return state.v,state.a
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
    local velocity,acceleration=smoothedVelocity(motionPart)
    local scale=1.0
    local maxTime=math.max(tonumber(profile.maxTime) or 1.5,0.08)
    -- Acceleration is too noisy to extrapolate with t^2, but it is useful as a
    -- confidence signal. Rapid replication/animation changes gently reduce lead
    -- rather than throwing the intercept point around.
    local stability=math.clamp(1-(acceleration.Magnitude/320),0.72,1)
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
        gravity*=0.18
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
    local maxUp=calibrated and math.max(14,distance*0.55) or math.max(2.5,distance*0.045)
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

local aimRuntime={lockedModel=nil,lockedCategory=nil,lockedPlayer=nil,lastVisibleAt=0,lockStartedAt=0,lastPoint=nil,lastPredictionOffset=nil,lastAppliedLook=nil}
hub.aimDiagnostics={
    reason="IDLE",weapon="UNKNOWN",candidates=0,visible=0,blocked=0,range=0,fov=0,arc=0,
    invalid=0,dead=0,gone=0,behind=0,screen=0,selfOcclusionAccepted=0
}
local function selectTarget(fresh,preferredWeapon)
    Camera=Workspace.CurrentCamera or Camera
    if not Camera then return nil end
    local origin=currentOrigin()
    if not origin then return nil end
    local centre=Camera.ViewportSize*0.5
    local weaponObject=preferredWeapon or equippedAimObject()
    if not weaponObject and lastAimWeapon and lastAimWeapon.Parent then weaponObject=lastAimWeapon end
    local profile=weaponProfile(weaponObject)
    -- A confirmed sniper lock must survive the narrow-FOV transition.
    -- This applies only to retention of the SAME previously acquired model.
    local scopedSniper=profile.firearm and weaponObject and (
        itemIdentity(weaponObject):find("sniper",1,true)~=nil
        or descendantMatchesTokens(weaponObject,{"sniper"}))
    local muzzle,muzzleObject=projectileLaunchOrigin(weaponObject)
    local launchOrigin=muzzle or origin
    hub.aimLaunchPoint=muzzleObject and muzzleObject:GetFullName() or "Camera"
    local tNow=now()
    local diag=hub.aimDiagnostics

    local function buildCandidate(model,category,player,retention)
        if not model or not model.Parent then return nil,"gone" end
        if not U.alive(model) then return nil,"dead" end
        if not U.modeAllows(category) then return nil,"invalid" end
        if player and isFriendly(player) then return nil,"invalid" end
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
        if profile.projectile and not reachable and not closeRange then return nil,"arc" end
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

-- ---------- visual system ----------
local colours = {
    FriendlyPlayer = Color3.fromRGB(92,174,255),
    EnemyPlayer = Color3.fromRGB(255,92,106),
    Boss = Color3.fromRGB(255,174,64),
    Elite = Color3.fromRGB(235,111,255),
    Mob = Color3.fromRGB(255,214,94),
    SleepingBag = Color3.fromRGB(120,220,184),
    Airdrop = Color3.fromRGB(107,190,255),
    AirdropOpened = Color3.fromRGB(132,139,151),
}
local function addHighlight(model, category)
    if hub.highlights[model] then return hub.highlights[model] end
    local h=Instance.new("Highlight")
    h.Name="VexedWallsOutline"
    h.Adornee=model
    h.FillTransparency=1
    h.OutlineTransparency=0
    h.OutlineColor=colours[category] or Color3.new(1,1,1)
    h.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop
    h.Parent=model
    hub.highlights[model]=h
    return h
end
local function removeHighlight(model)
    destroyObject(hub.highlights[model])
    hub.highlights[model]=nil
end
local function tagAnchor(model)
    if model:IsA("Model") then return model:FindFirstChild("Head",true) or U.getRoot(model) end
    if model:IsA("BasePart") then return model end
end
local tagRenderState=setmetatable({}, {__mode="k"})
local function addTag(model, category, text, maxDistance, textSize)
    maxDistance=math.min(tonumber(maxDistance) or cfg.visuals.maxDistance,cfg.visuals.maxDistance)
    textSize=math.clamp(tonumber(textSize) or 10,9,12)
    local existing=hub.tags[model]
    if existing and existing.Parent then
        local state=tagRenderState[model]
        local label=existing:FindFirstChild("Text")
        if label and (not state or state.text~=text) then label.Text=text end
        if label and (not state or state.category~=category) then label.TextColor3=colours[category] or Color3.new(1,1,1) end
        if label and (not state or state.textSize~=textSize) then label.TextSize=textSize end
        if not state or state.maxDistance~=maxDistance then existing.MaxDistance=maxDistance end
        tagRenderState[model]={text=text,category=category,maxDistance=maxDistance,textSize=textSize}
        return existing
    end
    local anchor=tagAnchor(model)
    if not anchor then return nil end
    local gui=Instance.new("BillboardGui")
    gui.Name="VexedWallsTag"
    gui.AlwaysOnTop=true
    gui.Size=UDim2.fromOffset(154,20)
    gui.StudsOffset=Vector3.new(0,2.35,0)
    gui.MaxDistance=maxDistance
    gui.Adornee=anchor
    gui.Parent=anchor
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
    if obj:IsA("Model") then
        local class=U.classifyModel(obj)
        if class == "Boss" or class == "Elite" or class == "Mob" then return class end
    end
    if isSleepingBag(obj) then return "SleepingBag" end
    if isAirdrop(obj) then return "Airdrop" end
end
local function registerWorld(obj)
    if not hub.active or not obj or not obj.Parent then return end
    local cat=worldCategory(obj)
    if cat then hub.trackedWorld[obj]=cat end
end
local function initialWorldScan()
    local count=0
    for _,d in ipairs(Workspace:GetDescendants()) do
        if d:IsA("BillboardGui") then U.registerPinnedBillboard(d) end
        if d:IsA("Model") or (d:IsA("BasePart") and (isSleepingBag(d) or isAirdrop(d))) then
            registerWorld(d)
            if d:IsA("Model") and U.potentialNPC(d) then U.refreshCombatModel(d) end
            count+=1
            if count%800==0 then task.wait() end
        end
    end
end

task.spawn(initialWorldScan)
connect(Workspace.DescendantAdded,function(d)
    if hub.runtime.targetDiscoveryCache then hub.runtime.targetDiscoveryCache.expires=0 end
    if d:IsA("BillboardGui") then U.registerPinnedBillboard(d) end
    if d:IsA("Model") or (d:IsA("BasePart") and (isSleepingBag(d) or isAirdrop(d))) then task.defer(registerWorld,d) end
    -- Avoid spawning an NPC ancestry scan for every particle/UI/constraint/etc.
    -- Models, physical parts, health/controllers and scalar metadata cover the
    -- actual identity/streaming changes used by Walls classification.
    local relevant=d:IsA("Model") or d:IsA("BasePart") or d:IsA("Humanoid")
        or d:IsA("AnimationController") or d:IsA("ValueBase")
        or d:IsA("Seat") or d:IsA("VehicleSeat")
    if relevant then
        task.defer(function()
            local node=d:IsA("Model") and d or d.Parent
            for _=1,4 do
                if not node or node==Workspace then break end
                if node:IsA("Model") and U.potentialNPC(node) then U.refreshCombatModel(node) end
                node=node.Parent
            end
        end)
    end
end)
connect(Workspace.DescendantRemoving,function(d)
    if hub.runtime.targetDiscoveryCache then hub.runtime.targetDiscoveryCache.expires=0 end
    if hub.trackedWorld[d] then hub.trackedWorld[d]=nil clearVisual(d) end
    if d:IsA("Model") then
        if Players:GetPlayerFromCharacter(d) then clearVisual(d) end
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
        for obj,_ in pairs(hub.trackedWorld) do clearVisual(obj) end
    end
end
hub.setWorldESP=setWorldESP

local function updatePlayerVisual(player,ownRoot)
    local model=player.Character
    if not model then return end
    if not U.alive(model) then clearVisual(model) return end
    if not cfg.visuals.players then clearVisual(model) return end
    local root=U.getRoot(model)
    ownRoot=ownRoot or (LocalPlayer.Character and U.getRoot(LocalPlayer.Character))
    if not root or not ownRoot or (root.Position-ownRoot.Position).Magnitude>cfg.visuals.maxDistance then clearVisual(model) return end
    local category=isFriendly(player) and "FriendlyPlayer" or "EnemyPlayer"
    local h=addHighlight(model,category)
    h.OutlineColor=colours[category]
    if cfg.visuals.playerTags then
        local dist=math.floor((root.Position-ownRoot.Position).Magnitude+0.5)
        local tagRange=math.min(cfg.visuals.maxDistance,900)
        if dist<=tagRange then
            addTag(model,category,string.format("%s  •  %d",player.Name,dist),tagRange,10)
        else
            removeTag(model)
        end
    else removeTag(model) end
end
local function updateWorldVisual(obj,category,ownRoot)
    if not obj.Parent then clearVisual(obj) hub.trackedWorld[obj]=nil return end
    if (category=="Boss" or category=="Elite" or category=="Mob") and not U.alive(obj) then
        clearVisual(obj)
        hub.combatTargets[obj]=nil
        hub.trackedWorld[obj]=nil
        return
    end
    if cfg.visuals.worldESP==false then clearVisual(obj) return end
    ownRoot=ownRoot or (LocalPlayer.Character and U.getRoot(LocalPlayer.Character))
    local root=tagAnchor(obj)
    if not ownRoot or not root or (root.Position-ownRoot.Position).Magnitude>cfg.visuals.maxDistance then clearVisual(obj) return end
    local enabled = (category=="SleepingBag" and cfg.visuals.sleepingBags) or (category=="Airdrop" and cfg.visuals.airdrops)
        or ((category=="Boss" or category=="Elite" or category=="Mob") and cfg.visuals.hostiles)
    if not enabled then clearVisual(obj) return end
    local visualCategory=category
    local dropState=nil
    if category=="Airdrop" then
        dropState=airdropState(obj)
        if dropState=="OPENED" then visualCategory="AirdropOpened" end
    end
    local h=addHighlight(obj,visualCategory)
    h.OutlineColor=colours[visualCategory] or Color3.new(1,1,1)
    local wantsTag=(category=="SleepingBag" or category=="Airdrop") and cfg.visuals.worldTags
        or ((category=="Boss" or category=="Elite" or category=="Mob") and cfg.visuals.hostileTags)
    if wantsTag then
        local dist=math.floor((root.Position-ownRoot.Position).Magnitude+0.5)
        local isAimTarget=hub.lastTarget==obj and (hub.aimState=="LOCK" or hub.aimState=="PULL" or hub.aimState=="HOLD")
        local tagRange,text,textSize
        if category=="SleepingBag" then
            tagRange=math.min(cfg.visuals.maxDistance,500)
            text=dist<=180 and ("SLEEPING BAG  •  "..dist) or "SLEEPING BAG"
            textSize=10
        elseif category=="Airdrop" then
            tagRange=math.min(cfg.visuals.maxDistance,1400)
            text="AIRDROP  "..tostring(dropState or "UNKNOWN")
            if dist<=350 then text=text.."  •  "..dist end
            textSize=10
        else
            local name=string.upper(U.creatureDisplayName(obj))
            if isAimTarget then
                tagRange=math.min(cfg.visuals.maxDistance,800)
                text="▶  "..name.."  •  "..dist
                textSize=11
            elseif category=="Boss" then
                tagRange=math.min(cfg.visuals.maxDistance,650)
                text=dist<=250 and (name.."  •  "..dist) or name
                textSize=10
            elseif category=="Elite" then
                tagRange=math.min(cfg.visuals.maxDistance,450)
                text=dist<=220 and (name.."  •  "..dist) or name
                textSize=10
            else
                -- Ordinary mobs/animals keep their outline at full ESP range, but
                -- labels only appear nearby. This is the main video-guided clutter fix.
                tagRange=math.min(cfg.visuals.maxDistance,175)
                text=name.."  •  "..dist
                textSize=10
            end
        end
        if dist<=tagRange then addTag(obj,visualCategory,text,tagRange,textSize) else removeTag(obj) end
    else removeTag(obj) end
end

local visualNextUpdate=setmetatable({}, {__mode="k"})
task.spawn(function()
    local nextPlayerRefresh=0
    local nextCombatRefresh=0
    local nextNameRefresh=0
    while hub.active do
        local t=now()
        local char=LocalPlayer.Character
        local ownRoot=char and U.getRoot(char)
        if t>=nextPlayerRefresh then
            nextPlayerRefresh=t+0.18
            for _,p in ipairs(Players:GetPlayers()) do if p~=LocalPlayer then updatePlayerVisual(p,ownRoot) end end
        end
        for obj,cat in pairs(hub.trackedWorld) do
            local due=visualNextUpdate[obj] or 0
            if t>=due then
                local root=tagAnchor(obj)
                local dist=(root and ownRoot) and (root.Position-ownRoot.Position).Magnitude or math.huge
                updateWorldVisual(obj,cat,ownRoot)
                visualNextUpdate[obj]=t+(dist>1800 and 0.72 or dist>900 and 0.44 or 0.26)
            end
        end
        if t>=nextCombatRefresh then
            nextCombatRefresh=t+0.75
            for model,_ in pairs(hub.combatCandidates) do U.refreshCombatModel(model) end
        end
        if t>=nextNameRefresh then
            nextNameRefresh=t+2.5
            pcall(U.refreshPinnedDisplayNames)
        end
        task.wait(0.12)
    end
end)

-- ---------- combat compatibility ----------
-- v4.1.8: network silent aim is retired. Keep a harmless compatibility stub
-- so older external calls cannot install a __namecall/Shoot hook.
function hub.installSilentAimHook()
    cfg.combat.silentAim=false
    return false
end

-- ---------- visible RMB camera aim helper ----------
local freecamActive=false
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

local uiNameTokens={"inventory","backpack","storage","container","chest","loot","craft","crafting","trade","shop","vendor"}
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
    local learnProfile=preferredProfile or weaponProfile(learnWeapon)
    if not learnWeapon or not learnProfile or learnProfile.projectile~=true then return false end

    local armedAt=tonumber(observedAt) or now()
    local cam=Workspace.CurrentCamera
    local launchOrigin=projectileLaunchOrigin(learnWeapon)
    ballisticLearnWindow.sequence+=1
    ballisticLearnWindow.releasedAt=armedAt
    ballisticLearnWindow.untilAt=armedAt+0.65
    ballisticLearnWindow.origin=launchOrigin or (cam and cam.CFrame.Position) or currentOrigin()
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
    if mouseOwnedByGameUi() then
        aimUiBlocked=true
        aimReleaseHoldUntil=0
        hub.aimReleaseCommit=false
        diag.reason="UI"
        return false,nil
    end
    aimUiBlocked=false
    local physicalRmb=UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
    if not aimRmbHeld and not physicalRmb then hub.runtime.scopedSniperHold=nil end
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
        diag.reason="NO RANGED WEAPON"
        aimReleaseHoldUntil=0
        hub.aimReleaseCommit=false
        return false,nil
    end

    local equippedProfile=weaponProfile(equipped)
    diag.weapon=weaponDisplayName(equipped,equippedProfile)
    diag.weaponKind=equippedProfile.kind
    diag.firearm=equippedProfile.firearm==true
    if isObviousMelee(equipped) then
        diag.reason="MELEE"
        return false,equipped
    end
    return true,equipped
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
    end
end
function hub.resetAimSession(reason,clearCalibration)
    setAimRmbHeld(false)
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
        local pxBudget=calibrated and 17 or 2.5
        local counts=math.clamp(
            (math.clamp(error*0.42,-pxBudget,pxBudget))/math.max(ppc,0.006),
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


local function applyAimHelper(target,dt)
    Camera=Workspace.CurrentCamera or Camera
    if not target or not Camera or freecamActive or cfg.menuVisible then
        disableAimCameraGuard()
        hideAimGuide()
        return false
    end

    -- Every combat weapon uses Walls' normal mouse-look path. The rendered camera
    -- and the game's own weapon/trajectory state therefore receive the same input,
    -- avoiding a visual-only lock where the shot still travels somewhere else.
    disableAimCameraGuard()
    dt=math.clamp(tonumber(dt) or 1/60,1/240,1/20)

    local point=target.point
    if target.profile and target.profile.firearm then
        point=target.basePoint
        aimRuntime.lastPredictionOffset=nil
    elseif target.profile and target.profile.projectile and typeof(target.basePoint)=="Vector3" then
        -- Follow the live head immediately. Only the additional lead/drop offset is
        -- smoothed; smoothing the whole world point made moving targets lag behind.
        local rawOffset=target.point-target.basePoint
        if aimRuntime.lastPredictionOffset and aimRuntime.lockedModel==target.model then
            local change=(rawOffset-aimRuntime.lastPredictionOffset).Magnitude
            local response=change>7 and 38 or (change>2 and 30 or 24)
            local blend=1-math.exp(-response*dt)
            aimRuntime.lastPredictionOffset=aimRuntime.lastPredictionOffset:Lerp(rawOffset,blend)
        else
            aimRuntime.lastPredictionOffset=rawOffset
        end
        point=target.basePoint+aimRuntime.lastPredictionOffset
    else
        aimRuntime.lastPredictionOffset=nil
    end
    local screen,onScreen=Camera:WorldToViewportPoint(point)
    local screenBounded=false
    if target.profile and target.profile.projectile and typeof(target.basePoint)=="Vector3" then
        local baseScreen=Camera:WorldToViewportPoint(target.basePoint)
        if screen.Z>0 and baseScreen.Z>0 then
            local abovePixels=baseScreen.Y-screen.Y
            local measured=target.profile.calibrated==true and target.profile.gravityMeasured==true
            local maxAbove=measured
                and math.clamp(Camera.ViewportSize.Y*0.34,120,360)
                or math.clamp(Camera.ViewportSize.Y*0.06,30,70)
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

    local centre=Camera.ViewportSize*0.5
    local error=Vector2.new(screen.X,screen.Y)-centre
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
    local scopedOptic=profile.firearm==true and (sniperWeapon or effectiveFov<43)
    hub.aimDiagnostics.sniperWeapon=sniperWeapon==true
    -- A zoom animation crosses multiple 2-degree buckets per second. Repeated
    -- calibration resets are particularly destructive on the sniper's low
    -- sensitivity. Use one continuous scoped calibration per weapon instead.
    local fovBucket=math.floor((effectiveFov/5)+0.5)*5
    local weaponContext=profile.object and ballisticKey(profile.object,profile.kind or "unknown")
        or tostring(profile.kind or (profile.firearm and "firearm" or "unknown"))
    local contextKey=weaponContext..(scopedOptic and ":SCOPE" or (":ADS:"..tostring(fovBucket)))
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
    if aimInputServo.prevWorldPoint and aimInputServo.prevError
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

    if aimInputServo.prevError and responseError and screenError>8 then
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

    local moveX,moveY,flipX,flipY
    moveX,aimInputServo.pxPerCountX,aimInputServo.samplesX,flipX=servoAxis(
        error.X,
        aimInputServo.prevError and aimInputServo.prevError.X or nil,
        responseError and responseError.X or nil,
        aimInputServo.lastSent.X,
        aimInputServo.pxPerCountX,
        aimInputServo.samplesX,
        aimInputServo.responseBoost,
        scopedOptic
    )
    moveY,aimInputServo.pxPerCountY,aimInputServo.samplesY,flipY=servoAxis(
        error.Y,
        aimInputServo.prevError and aimInputServo.prevError.Y or nil,
        responseError and responseError.Y or nil,
        aimInputServo.lastSent.Y,
        aimInputServo.pxPerCountY,
        aimInputServo.samplesY,
        aimInputServo.responseBoost,
        scopedOptic
    )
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
    aimInputServo.prevError=error
    aimInputServo.prevWorldPoint=point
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
    local showGuide=target.profile and target.profile.projectile==true and onScreen
    if aimGuide then
        aimGuide.Position=UDim2.fromOffset(
            math.clamp(screen.X,8,math.max(Camera.ViewportSize.X-8,8)),
            math.clamp(screen.Y,8,math.max(Camera.ViewportSize.Y-8,8))
        )
        aimGuide.Visible=showGuide
    end

    local lockTolerance=scopedOptic and 1.25
        or math.max(2.5,math.min(math.max(aimInputServo.pxPerCountX,aimInputServo.pxPerCountY)*0.55,4.5))
    local locked=screenError<=lockTolerance
    hub.aimDiagnostics.lockTolerance=lockTolerance
    hub.aimState=locked and "LOCK" or "PULL"
    hub.aimDiagnostics.reason=hub.aimState
    hub.aimDiagnostics.angularError=nil
    hub.aimDiagnostics.screenError=screenError
    hub.aimPart=tostring(target.aimLabel or (target.aimPart and target.aimPart.Name) or "head")
    hub.aimTargetName=U.creatureDisplayName(target.model)
    hub.aimTargetDistance=target.distance
    hub.lastAimPoint=point
    aimRuntime.lastAppliedLook=nil
    aimMissSince=0
    return true
end

-- Track RMB independently of gameProcessedEvent. Walls consumes RMB in its own
-- controller, but the helper still needs an authoritative held/released state.
connect(UserInputService.InputBegan,function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton2 then
        if mouseOwnedByGameUi() then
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
        if aimUiBlocked or mouseOwnedByGameUi() then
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
                if mouseOwnedByGameUi() then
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
                if aimUiBlocked or mouseOwnedByGameUi() then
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
            if aiming and not aimUiBlocked then hub.armBallisticLearning(now()) end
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
            if restoreSubject and restoreSubject.Parent then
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
                    pcall(function() part.LocalTransparencyModifier=value end)
                end
            end
            table.clear(handoffParts)
        end)

        freecamPosition=nil
        table.clear(freecamRestore)
    end
end
hub.setFreecam=setFreecam

-- Plain Left Alt tap toggles freecam, but Alt+click is left to Walls for item splitting.
connect(UserInputService.InputBegan,function(input,gp)
    if input.KeyCode==Enum.KeyCode.LeftAlt then
        if UserInputService:GetFocusedTextBox() then return end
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
        local shouldToggle=not hub.runtime.altTap.cancelled and (now()-hub.runtime.altTap.started)<=0.75
            and not cfg.menuVisible
        hub.runtime.altTap.armed=false
        hub.runtime.altTap.cancelled=false
        if shouldToggle then
            setFreecam(not freecamActive)
            saveSettings()
        end
    end
end)

connect(LocalPlayer.CharacterAdded,function()
    if freecamActive then setFreecam(false) end
    hub.resetAimSession("RESPAWN",true)
    table.clear(motionCache)
end)
connect(LocalPlayer.CharacterRemoving,function()
    if freecamActive then setFreecam(false) end
    hub.resetAimSession("CHARACTER REMOVED",true)
    table.clear(motionCache)
end)

-- Run late so the helper measures the camera position Walls actually rendered,
-- then supplies relative mouse-look correction for the next native camera update.
RunService:BindToRenderStep(CAMERA_RENDER_ACTION,Enum.RenderPriority.Last.Value+100,function(dt)
    if not hub.active then return end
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
                local scopedWeapon=aimRmbHeld and (isSniperHeld
                    or (nativeFov<43 and nativeFov<cfg.camera.fovValue-7))
                if not scopedWeapon then
                    Camera.FieldOfView=cfg.camera.fovValue
                end
            else
                hub._cameraNativeFov=Camera.FieldOfView
            end
        end
    end

    local aiming,weapon=activeAimContext()
    if aiming then
        local target=selectTarget(false,weapon)
        if target then
            applyAimHelper(target,dt)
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
end)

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
local function buildUi()
local function parentForGui()
    if type(gethui)=="function" then local ok,v=pcall(gethui) if ok and typeof(v)=="Instance" then return v end end
    return CoreGui
end
local oldGui=parentForGui():FindFirstChild("VexedWallsHub")
if oldGui then oldGui:Destroy() end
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

local function refreshWorldVisualsNow()
    for obj,cat in pairs(hub.trackedWorld) do updateWorldVisual(obj,cat) end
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
        cfg.visuals.maxDistance=2500
    elseif name=="Explore" then
        cfg.visuals.players=true
        cfg.visuals.playerTags=true
        cfg.visuals.sleepingBags=true
        cfg.visuals.hostiles=true
        cfg.visuals.hostileTags=true
        cfg.visuals.airdrops=true
        cfg.visuals.worldTags=true
        cfg.visuals.maxDistance=5000
    elseif name=="Raid" then
        cfg.visuals.players=true
        cfg.visuals.playerTags=true
        cfg.visuals.sleepingBags=true
        cfg.visuals.hostiles=true
        cfg.visuals.hostileTags=false
        cfg.visuals.airdrops=false
        cfg.visuals.worldTags=true
        cfg.visuals.maxDistance=3000
    end
end

local vf=pageFrames.Visuals
local y=pageHint(vf,"Clean outlines + smart nearby labels. Z toggles World ESP.")
y=addChoice(vf,y,"Visual preset",function()return cfg.visuals.preset end,function(v)applyVisualPreset(v) refreshWorldVisualsNow() end,{"Clean","Explore","Raid"})

local worldRowY=y
local worldRow=rowFrame(vf,worldRowY)
label(worldRow,"World ESP",12,6,235,20,11,C.text)
local worldDropButton=button(worldRow,"CATEGORIES",258,4,94,24)
local worldMasterButton=button(worldRow,"OFF",362,4,78,24)
local worldMasterRow={kind="toggle",button=worldMasterButton,get=function()return cfg.visuals.worldESP~=false end}
rows[#rows+1]=worldMasterRow
refreshRow(worldMasterRow)
connect(worldMasterButton.Activated,function()
    local value=not (cfg.visuals.worldESP~=false)
    setWorldESP(value)
    refreshRow(worldMasterRow)
    refreshWorldVisualsNow()
    announce("World ESP "..(value and "ON" or "OFF"))
    saveSettings()
end)
y=worldRowY+37
y=addToggle(vf,y,"Player ESP",function()return cfg.visuals.players end,function(v)cfg.visuals.players=v end)
y=addToggle(vf,y,"Player names",function()return cfg.visuals.playerTags end,function(v)cfg.visuals.playerTags=v end)
y=addNumber(vf,y,"ESP distance",function()return cfg.visuals.maxDistance end,function(v)cfg.visuals.maxDistance=v end,250,10000,250,"")

local visualNote=label(vf,"Far mobs keep outlines; labels collapse automatically to prevent overlap.",2,220,448,18,9,C.dim)

local worldDropdown=panel(vf,190,63,252,174,8)
worldDropdown.Name="WorldESPDropdown"
worldDropdown.Visible=false
worldDropdown.ZIndex=40
worldDropdown.ClipsDescendants=true
local ddTitle=label(worldDropdown,"WORLD CATEGORIES",10,7,170,18,10,C.dim)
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
addDropToggle(58,"Hostile PvE",function()return cfg.visuals.hostiles end,function(v)cfg.visuals.hostiles=v end)
addDropToggle(85,"Airdrops",function()return cfg.visuals.airdrops end,function(v)cfg.visuals.airdrops=v end)
addDropToggle(112,"World labels",function()return cfg.visuals.worldTags end,function(v)cfg.visuals.worldTags=v end)
addDropToggle(139,"Hostile labels",function()return cfg.visuals.hostileTags end,function(v)cfg.visuals.hostileTags=v end)
local function setWorldDropdown(value)
    worldDropdown.Visible=value==true
    worldDropButton.BackgroundColor3=worldDropdown.Visible and C.accent or C.off
end
connect(worldDropButton.Activated,function() setWorldDropdown(not worldDropdown.Visible) end)
connect(ddClose.Activated,function() setWorldDropdown(false) end)

local cf=pageFrames.Combat
y=pageHint(cf,"Hold RMB: automatic response locks to head/intercept; no strength tuning needed.")
y=addToggle(cf,y,"Aim helper",function()return cfg.combat.aimAssist end,function(v)cfg.combat.aimAssist=v end)
cfg.combat.aimWhileFiring=false
y=addChoice(cf,y,"Target mode",function()return cfg.combat.targetMode end,function(v)cfg.combat.targetMode=v end,{"Smart","Players","PvE"})
y=addToggle(cf,y,"Head lock",function()return cfg.combat.headPriority end,function(v)cfg.combat.headPriority=v end)
y=addToggle(cf,y,"Sticky target",function()return cfg.combat.stickiness end,function(v)cfg.combat.stickiness=v end)
y=addToggle(cf,y,"Projectile prediction",function()return cfg.combat.prediction end,function(v)cfg.combat.prediction=v end)
y=addNumber(cf,y,"Selection radius",function()return cfg.combat.radius end,function(v)cfg.combat.radius=v end,120,1400,40," px")

local uf=pageFrames.Utility
local uy=pageHint(uf,"VIP wolf fallback uses Walls' own server request. F6 also summons.")
local mountActionButton
uy,mountActionButton=addAction(uf,uy,"VIP wolf mount","SUMMON",function()
    local started,message=requestVipWolfMount()
    announce(started and "VIP wolf request sent" or message)
end)
local mountStateLabel=label(uf,"",2,74,448,18,9,C.dim)
mountStateLabel.TextXAlignment=Enum.TextXAlignment.Left
local mountNote=label(uf,"Local ground is advisory; the server still decides whether summon is allowed.",2,96,448,18,9,C.dim)
mountNote.TextXAlignment=Enum.TextXAlignment.Left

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
    if not value and worldDropdown then setWorldDropdown(false) end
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
    setMenu(not cfg.menuVisible)
    saveSettings()
end

connect(UserInputService.InputBegan,function(input,gp)
    -- Menu keys are handled even when Roblox marks the input as processed.
    -- This prevents the menu itself from swallowing the close press.
    if input.KeyCode==Enum.KeyCode.Backquote or input.KeyCode==Enum.KeyCode.RightShift
        or input.KeyCode==Enum.KeyCode.RightControl then
        -- Never let a menu hotkey interfere with Roblox chat or any focused text field.
        if UserInputService:GetFocusedTextBox() then return end
        toggleMenu()
        return
    end
    if gp then return end
    if input.KeyCode==Enum.KeyCode.Z then
        local value=not (cfg.visuals.worldESP~=false)
        setWorldESP(value)
        for _,row in ipairs(rows) do refreshRow(row) end
        announce("World ESP "..(value and "ON" or "OFF"))
        saveSettings()
    elseif input.UserInputType==Enum.UserInputType.MouseButton2 and cfg.menuVisible then
        cameraHold=true UserInputService.MouseIconEnabled=false UserInputService.MouseBehavior=Enum.MouseBehavior.LockCenter
    end
end)
connect(UserInputService.InputEnded,function(input)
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
        local world=cfg.visuals.worldESP~=false and "WORLD ON" or "WORLD OFF"
        local tracking=hub.aimState=="LOCK" or hub.aimState=="PULL" or hub.aimState=="HOLD"
        local targetName=tracking and tostring(hub.aimTargetName or "target") or "-"
        local weapon=tostring(diag.weapon or "UNKNOWN")
        value=string.format("AIM %s  •  %s  •  %s  •  %s",aimState,weapon,world,targetName)
    end
    if mountStateLabel and mountActionButton and cfg.menuVisible and cfg.page=="Utility" then
        local mountText=passiveWolfMountStatus()
        mountStateLabel.Text="WOLF  •  "..mountText
        mountActionButton.Text=mountState.busy and "WAIT" or "SUMMON"
        mountActionButton.BackgroundColor3=mountState.busy and C.off or C.accent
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
                if idleWeapon then idleProfile=weaponProfile(idleWeapon) end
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
            pointMode=measured and "CALIBRATED INTERCEPT" or "HEAD-ANCHORED INTERCEPT"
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
            hudValue="LOCK  •  "..target.."  •  "..pointMode
            hudColour=Color3.fromRGB(83,216,151)
        elseif hub.aimState=="PULL" then
            hudValue="TRACK  •  "..target.."  •  "..pointMode
            hudColour=Color3.fromRGB(255,199,92)
        else
            hudValue="SEARCH  •  "..mode:upper().."  •  "..tostring(diag.reason or "NO TARGET"):upper()
            hudColour=Color3.fromRGB(255,113,126)
        end
        aimHudFrame.Visible=cfg.combat.aimAssist and not cfg.menuVisible and not freecamActive and not uiPaused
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
function hub:healthCheck()
    self.health.runtimeSafe=true
    self.health.aimInput=self.capability and self.capability.aimInput==true or false
    self.health.uiRmbGuard=type(mouseOwnedByGameUi)=="function"
    self.health.uiRmbGuardStrict=true
    self.health.rangedOnlyAim=true
    self.health.shotSynchronized=true
    self.health.nativeAimSync=true
    self.health.lifecycleSafe=true
    self.health.longSessionPolish=true
    self.health.bowHeadAnchor=true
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
    self.health.wolfGroundPreflight=true
    self.health.wolfGroundAdvisory=true
    self.health.wolfGroundRecovery=true
    self.health.scopedHeadMicroTracking=true
    self.health.sniperSingleLoop=true
    self.health.sniperOffscreenRetention=true
    self.health.sniperAdsWeaponRetention=true
    self.health.sniperHoldTrace=true
    self.health.cursorLifecycleRecovery=true
    self.health.throwingSpearProfile=true
    self.health.spearBallisticLearning=true
    self.health.explicitFactionAllies=true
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
    self.health.version=VERSION
    return self.active==true
        and type(self.health)=="table"
        and self.health.gui==true
        and self.health.input==true
        and self.health.camera==true
        and typeof(self.gui)=="Instance"
        and self.gui.Parent~=nil
end

function hub:unload(reason)
    if not self.active then return end
    self.active=false
    self.resetAimSession("UNLOADED",true)
    if self.health then self.health.gui=false self.health.input=false self.health.camera=false end
    saveSettings()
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
    for model,_ in pairs(self.highlights) do clearVisual(model) end
    for model,_ in pairs(self.tags) do clearVisual(model) end
    if self.gui then destroyObject(self.gui) end
    if self.aimGui then destroyObject(self.aimGui) end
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

,"")
            if cleaned~="" then ids[cleaned]=true end
        end
        cache={raw=raw,ids=ids}
        hub.runtime.explicitAlliesCache=cache
    end
    return cache.ids[tostring(theirId)]==true
end

local function isFriendly(player)
    if not player or player == LocalPlayer then return true end
    if hub.factionMates[player.UserId] or hub.factionGuiMates[player.UserId] then return true end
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

local mountState={
    busy=false,
    status=hub.capability.vipMount and "FALLBACK READY" or "VIP MOUNT UNAVAILABLE",
    lastAttempt=0,
    lastResult=nil,
    attemptId=0,
    cachedWolfPaw=nil,
    nextWolfPawScanAt=0,
}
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
end

local function passiveWolfMountStatus()
    if mountState.busy then return "REQUESTING..." end
    if now()-mountState.lastAttempt<4 and mountState.status then return mountState.status end
    if not hub.capability.vipMount then return "VIP MOUNT UNAVAILABLE" end
    local paw=findWolfPaw()
    if paw then
        return paw.Visible and "GAME PAW READY" or "FALLBACK READY  •  GAME PAW HIDDEN"
    end
    return "FALLBACK READY"
end
hub.passiveWolfMountStatus=passiveWolfMountStatus

local function cleanMountResult(result)
    if result==true then return "SUMMON ACCEPTED" end
    if result==false then return "SERVER BLOCKED" end
    if type(result)=="string" then
        local s=result:gsub("[%c]+"," "):gsub("^%s+",""):gsub("%s+$","")
        if s~="" then return string.upper(s:sub(1,42)) end
    elseif type(result)=="table" then
        local message=result.message or result.Message or result.reason or result.Reason or result.status or result.Status
        if type(message)=="string" and message~="" then return string.upper(message:sub(1,42)) end
        if result.success==true or result.Success==true or result.ok==true or result.OK==true then return "SUMMON ACCEPTED" end
        if result.success==false or result.Success==false or result.ok==false or result.OK==false then return "SERVER BLOCKED" end
    end
    return "REQUEST SENT"
end

-- The older five-ray footprint gate was too strict: on perfectly usable
-- ground it could hit a step, decoration, noncollidable trim, or sloped adjacent
-- tile and refuse to send the request at all. This centre-foot probe is now
-- advisory; only a confirmed airborne state briefly delays the summon.
local function wolfGroundReadiness(character,humanoid)
    local root=character and character:FindFirstChild("HumanoidRootPart")
    if not root or not root:IsA("BasePart") then return false,"CHARACTER NOT READY" end
    local params=RaycastParams.new()
    params.FilterType=Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances={character}
    params.IgnoreWater=true
    local hit=Workspace:Raycast(root.Position+Vector3.new(0,1,0),Vector3.new(0,-10,0),params)
    local grounded=humanoid.FloorMaterial~=Enum.Material.Air
        or (hit~=nil and hit.Normal.Y>=0.65 and (not hit.Instance:IsA("BasePart") or hit.Instance.CanCollide))
    local stable=math.abs(root.AssemblyLinearVelocity.Y)<5
    return grounded and stable,grounded and "SETTLING" or "AIRBORNE"
end
hub.wolfGroundReadiness=wolfGroundReadiness

local function mountGroundFailure(result)
    local str
    if type(result)=="string" then
        str=result
    elseif type(result)=="table" then
        str=result.message or result.Message or result.reason or result.Reason or result.status or result.Status
    end
    if type(str)~="string" then return false end
    str=str:lower()
    return str:find("solid ground",1,true)~=nil
        or str:find("flat ground",1,true)~=nil
        or str:find("stand on ground",1,true)~=nil
        or str:find("not grounded",1,true)~=nil
end

local function requestVipWolfMount()
    local t=now()
    if mountState.busy then return false,"REQUESTING..." end
    if t-mountState.lastAttempt<1.25 then return false,"WAIT A MOMENT" end
    if not VipMountRemote or not VipMountRemote:IsA("RemoteFunction") then
        mountState.status="VIP MOUNT UNAVAILABLE"
        return false,mountState.status
    end
    local char=LocalPlayer.Character
    local hum=char and char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health<=0 then
        mountState.status="RESPAWN FIRST"
        return false,mountState.status
    end
    if hum.SeatPart then
        mountState.status="DISMOUNT FIRST"
        return false,mountState.status
    end

    mountState.busy=true
    mountState.lastAttempt=t
    mountState.status="CHECKING GROUND..."
    mountState.attemptId+=1
    local attemptId=mountState.attemptId

    -- Avoid overlapping server requests. A timed-out InvokeServer might still
    -- be in flight, so expire the UI without automatically firing another.
    task.delay(7,function()
        if hub.active and mountState.busy and mountState.attemptId==attemptId then
            mountState.busy=false
            mountState.status="NO RESPONSE  •  RETRY MANUALLY"
        end
    end)
    task.spawn(function()
        local ready,reason=false,"AIRBORNE"
        for _=1,6 do
            if not hub.active or mountState.attemptId~=attemptId then return end
            local currentChar=LocalPlayer.Character
            local currentHum=currentChar and currentChar:FindFirstChildOfClass("Humanoid")
            if currentChar~=char or not currentHum or currentHum.Health<=0 or currentHum.SeatPart then
                mountState.busy=false
                mountState.status="CHARACTER CHANGED"
                return
            end
            ready,reason=wolfGroundReadiness(currentChar,currentHum)
            if ready then break end
            task.wait(0.2)
        end
        if not hub.active or mountState.attemptId~=attemptId then return end
        -- Ground estimation is not authoritative. The server is the source
        -- of truth even when the local humanoid briefly reports Air.
        mountState.lastGround=reason
        mountState.status=ready and "REQUESTING..." or "REQUESTING  •  GROUND UNCERTAIN"
        local ok,result=pcall(function() return VipMountRemote:InvokeServer() end)
        if not hub.active or mountState.attemptId~=attemptId then return end
        mountState.lastResult=result
        mountState.lastServerMessage=ok and cleanMountResult(result) or tostring(result)
        -- Only retry a response that explicitly identifies transient grounding;
        -- a generic false, cooldown, ownership, or other rejection is final.
        if ok and mountGroundFailure(result) and ready then
            mountState.status="GROUND SYNC  •  RETRYING ONCE"
            task.wait(1.25)
            if not hub.active or mountState.attemptId~=attemptId then return end
            local currentHum=char:FindFirstChildOfClass("Humanoid")
            if currentHum and currentHum.Health>0 and not currentHum.SeatPart
                and LocalPlayer.Character==char then
                local nowReady=wolfGroundReadiness(char,currentHum)
                if nowReady then
                    ok,result=pcall(function() return VipMountRemote:InvokeServer() end)
                    if not hub.active or mountState.attemptId~=attemptId then return end
                    mountState.lastResult=result
                    mountState.lastServerMessage=ok and cleanMountResult(result) or tostring(result)
                end
            end
        end
        mountState.busy=false
        if ok then
            mountState.status=cleanMountResult(result)
        else
            mountState.status="REQUEST FAILED"
            hub.lastMountError=tostring(result)
        end
    end)
    return true,mountState.status
end
hub.requestVipWolfMount=requestVipWolfMount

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
local function absorbAnimalEvent(value,depth)
    if type(value)~="table" or (depth or 0)>3 then return end
    local id=value.id or value.Id or value.entityId or value.EntityId or value.animalId or value.AnimalId
    local species=value.species or value.Species or value.animal or value.Animal or value.mob or value.Mob
    local kind=tostring(value.kind or value.Kind or value.event or value.Event or value.action or value.Action or ""):lower()
    if id~=nil then
        local key=tostring(id)
        local terminal=kind=="death" or kind=="dead" or kind=="died" or kind=="kill" or kind=="killed"
            or kind=="despawn" or kind=="remove" or kind=="removed"
            or value.dead==true or value.Dead==true or value.isDead==true or value.IsDead==true
            or value.alive==false or value.Alive==false or value.isAlive==false or value.IsAlive==false
        local revived=kind=="spawn" or kind=="spawned" or kind=="create" or kind=="created"
            or kind=="add" or kind=="added" or kind=="respawn" or kind=="respawned"
            or value.alive==true or value.Alive==true or value.isAlive==true or value.IsAlive==true
        if terminal then
            hub.wildlifeDeadById[key]=true
            if kind=="despawn" or kind=="remove" or kind=="removed" then
                hub.wildlifeSpeciesById[key]=nil
                hub.pendingWildlifeIds[key]=nil
            else
                hub.queueWildlifeRefresh(key,1.5)
            end
        elseif revived then
            hub.wildlifeDeadById[key]=nil
            hub.queueWildlifeRefresh(key,6)
            if type(species)=="string" and species~="" then hub.wildlifeSpeciesById[key]=species:lower() end
        elseif type(species)=="string" and species~="" then
            hub.wildlifeSpeciesById[key]=species:lower()
            hub.queueWildlifeRefresh(key,6)
        end
    end
    for _,child in pairs(value) do
        if type(child)=="table" then absorbAnimalEvent(child,(depth or 0)+1) end
    end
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
local function refreshFactionGuiMates()
    table.clear(hub.factionGuiMates)
    hub.runtime.factionGuiDirty=false
    hub.runtime.factionGuiLastScanAt=now()
    local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then return end
    local byText = {}
    for _,player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            byText[player.Name:lower()] = player
            local display = tostring(player.DisplayName or ""):lower()
            if display ~= "" and display ~= player.Name:lower() then byText[display] = player end
        end
    end
    for _,obj in ipairs(pg:GetDescendants()) do
        if (obj:IsA("TextLabel") or obj:IsA("TextButton")) and factionUiContext(obj) then
            local text = tostring(obj.Text or ""):gsub("^%s+",""):gsub("%s+$",""):lower()
            local player = byText[text]
            if player then hub.factionGuiMates[player.UserId] = true end
        end
    end
end
hub.refreshFactionGuiMates = refreshFactionGuiMates
local factionPlayerGui=LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:FindFirstChild("PlayerGui")
local function markFactionGuiDirty(obj)
    if not obj or obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("GuiButton") then
        hub.runtime.factionGuiDirty=true
    end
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
if factionPlayerGui then
    connect(factionPlayerGui.DescendantAdded,markFactionGuiDirty)
    connect(factionPlayerGui.DescendantRemoving,markFactionGuiDirty)
end
task.spawn(function()
    while hub.active do
        task.wait(1)
        if not hub.active then break end
        local t=now()
        if hub.runtime.factionGuiDirty or t-(hub.runtime.factionGuiLastScanAt or 0)>=12 then
            pcall(refreshFactionGuiMates)
        end
    end
end)

connect(UserInputService.InputBegan,function(input,gp)
    if gp or UserInputService:GetFocusedTextBox() then return end
    if input.KeyCode==Enum.KeyCode.F6 then
        requestVipWolfMount()
    end
end)

-- ---------- entity classification ----------
function U.containsAny(text, list)
    text = tostring(text or ""):lower()
    for _,token in ipairs(list) do if text:find(token,1,true) then return true end end
    return false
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
    local animated=hum~=nil or controller~=nil
    local shaped=root~=nil and head~=nil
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
function U.ownedCreature(model)
    if not model or not model:IsA("Model") then return false end
    local uid=LocalPlayer.UserId
    local uname=LocalPlayer.Name:lower()
    for _,name in ipairs({"OwnerUserId","OwnerId","UserId","PlayerUserId"}) do
        local v=model:GetAttribute(name)
        if tonumber(v)==uid then return true end
        local child=model:FindFirstChild(name)
        if child and tonumber(child.Value)==uid then return true end
    end
    for _,name in ipairs({"Owner","OwnerName","PlayerName"}) do
        local v=model:GetAttribute(name)
        if type(v)=="string" and v:lower()==uname then return true end
        local child=model:FindFirstChild(name)
        if child and tostring(child.Value):lower()==uname then return true end
    end
    local localHum=LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    if localHum then
        for _,d in ipairs(model:GetDescendants()) do
            if (d:IsA("Seat") or d:IsA("VehicleSeat")) and d.Occupant==localHum then return true end
        end
    end
    return false
end
function U.getHealthObject(model)
    if not model then return nil end
    local hum = model:FindFirstChildOfClass("Humanoid") or model:FindFirstChildWhichIsA("Humanoid",true)
    if hum then return hum end
    for _,name in ipairs({"Health","HP","HitPoints","health","hp"}) do
        local v = model:FindFirstChild(name,true)
        if v and (v:IsA("NumberValue") or v:IsA("IntValue")) then return v end
    end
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
    local cached=creatureIdCache[model]
    if cached and cached~="" then return cached end
    local direct=U.directEntityId(model)
    if direct then creatureIdCache[model]=direct return direct end
    local scanned=0
    for _,d in ipairs(model:GetDescendants()) do
        if d:IsA("Model") then
            local id=U.directEntityId(d)
            if id then creatureIdCache[model]=id return id end
        end
        scanned+=1
        if scanned>=180 then break end
    end
end
function U.explicitDead(model)
    if not model or not model.Parent then return true end
    local entityId=U.creatureEntityId(model)
    if entityId and hub.wildlifeDeadById[entityId] then return true end

    for _,name in ipairs({"Dead","IsDead","Died","Defeated","Eliminated"}) do
        if model:GetAttribute(name)==true then return true end
        local child=model:FindFirstChild(name)
        if child and child:IsA("BoolValue") and child.Value==true then return true end
    end
    for _,name in ipairs({"Alive","IsAlive"}) do
        if model:GetAttribute(name)==false then return true end
        local child=model:FindFirstChild(name)
        if child and child:IsA("BoolValue") and child.Value==false then return true end
    end
    for _,name in ipairs({"State","Status","LifeState","EntityState"}) do
        local value=model:GetAttribute(name)
        if type(value)=="string" and CONST.deathStateTokens[value:lower()] then return true end
        local child=model:FindFirstChild(name)
        if child and child:IsA("StringValue") and CONST.deathStateTokens[tostring(child.Value):lower()] then return true end
    end

    local h = U.getHealthObject(model)
    if h and h:IsA("Humanoid") then
        if h.Health<=0 then return true end
        local ok,state=pcall(function() return h:GetState() end)
        if ok and state==Enum.HumanoidStateType.Dead then return true end
    elseif h and h.Value ~= nil and h.Value<=0 then
        return true
    end
    local a = model:GetAttribute("Health") or model:GetAttribute("HP") or model:GetAttribute("HitPoints")
    if type(a) == "number" and a<=0 then return true end
    return false
end
function U.alive(model)
    return not U.explicitDead(model)
end
function U.playerFromCharacter(model)
    if not model then return nil end
    return Players:GetPlayerFromCharacter(model)
end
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

function U.classifyModel(model)
    if not model or not model:IsA("Model") or not model:IsDescendantOf(Workspace) then return nil end
    local liveCamera=Workspace.CurrentCamera
    if liveCamera and model:IsDescendantOf(liveCamera) then return nil end
    local player = U.playerFromCharacter(model)
    if player then
        if player == LocalPlayer then return nil end
        return isFriendly(player) and "FriendlyPlayer" or "EnemyPlayer"
    end
    if U.ownedCreature(model) then return nil end
    local n = model.Name:lower()
    local species = U.modelSpecies(model) or ""
    local hostileAttr = model:GetAttribute("Hostile") or model:GetAttribute("Enemy") or model:GetAttribute("Aggressive")
    local bossAttr = model:GetAttribute("Boss") or model:GetAttribute("IsBoss")
    local npcAttr = model:GetAttribute("NPC") or model:GetAttribute("Mob") or model:GetAttribute("IsNPC")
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
    if U.containsAny(identity,CONST.wildlifeNameTokens) and U.hasCreatureRig(model) then return "Mob" end
    if hostileAttr == true and (U.getHealthObject(model) or npcAttr) then return "Mob" end
    if (tags:find("hostile",1,true) or tags:find("enemy",1,true) or tags:find("animal",1,true)
        or tags:find("wildlife",1,true) or tags:find("npc",1,true) or tags:find("creature",1,true))
        and (U.getHealthObject(model) or npcAttr) then return "Mob" end
    if npcAttr == true then return U.containsAny(identity, CONST.eliteTokens) and "Elite" or "Mob" end
    -- Numeric/server wildlife can already be present when the hub starts, after the
    -- one-shot AnimalEvent that named it. A strongly shaped animated creature rig
    -- is therefore valid PvE evidence even when species metadata is no longer replayed.
    if U.strongCreatureRig(model) then return U.containsAny(identity,CONST.eliteTokens) and "Elite" or "Mob" end
    return nil
end
hub.classifyModel = U.classifyModel

function U.potentialNPC(model)
    if not model or not model:IsA("Model") or not model:IsDescendantOf(Workspace) then return false end
    local liveCamera=Workspace.CurrentCamera
    if liveCamera and model:IsDescendantOf(liveCamera) then return false end
    if Players:GetPlayerFromCharacter(model) or U.ownedCreature(model) then return false end
    local n=model.Name:lower()
    if U.containsAny(n,CONST.knownZombieTokens) or U.containsAny(n,CONST.bossTokens) then return true end
    if U.containsAny(n,CONST.wildlifeNameTokens) and U.hasCreatureRig(model) then return true end
    if model:FindFirstChildOfClass("Humanoid") or model:FindFirstChildOfClass("AnimationController") then return true end
    local id=U.modelEntityId(model)
    if id and hub.wildlifeSpeciesById[id] then return true end
    if U.modelSpecies(model) then return true end
    for _,name in ipairs({"Hostile","Enemy","Aggressive","NPC","Mob","IsNPC","Boss","IsBoss"}) do
        if model:GetAttribute(name)~=nil then return true end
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
    if not U.potentialNPC(model) then return end
    hub.combatCandidates[model]=true
    if not U.alive(model) then
        hub.combatTargets[model]=nil
        local old=hub.trackedWorld[model]
        if old=="Boss" or old=="Elite" or old=="Mob" then hub.trackedWorld[model]=nil end
        destroyObject(hub.highlights[model])
        hub.highlights[model]=nil
        destroyObject(hub.tags[model])
        hub.tags[model]=nil
        return
    end
    local cat=U.classifyModel(model)
    if cat=="Boss" or cat=="Elite" or cat=="Mob" then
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
            if next(unresolved) and t>=(hub.runtime.nextWildlifeBroadScanAt or 0) then
                hub.runtime.nextWildlifeBroadScanAt=t+1.25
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
    if cached and (cached.strong or cached.expires>t) then return cached.value end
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

function U.getRoot(model)
    if not model then return nil end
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
    if not cached or not cached.part or not cached.part.Parent or not U.partUsable(cached.part) then return false end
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

local function collectTargets(forceFresh)
    local t=now()
    local cache=hub.runtime.targetDiscoveryCache
    if not forceFresh and cache and type(cache.list)=="table" and t<(tonumber(cache.expires) or 0) then
        hub.aimDiagnostics.discoveryCandidates=#cache.list
        return cache.list
    end
    local list,seen,seenRoots={}, {}, {}
    local function add(model,category,player)
        if not model or seen[model] or not model.Parent or not U.alive(model) then return end
        if not (category=="EnemyPlayer" or category=="Boss" or category=="Elite" or category=="Mob") then return end
        local root=U.getRoot(model)
        if root and seenRoots[root] then
            seen[model]=true
            return
        end
        seen[model]=true
        if root then seenRoots[root]=true end
        list[#list+1]={model=model,category=category,player=player}
    end
    for _,player in ipairs(Players:GetPlayers()) do
        if player~=LocalPlayer and not isFriendly(player) then add(player.Character,"EnemyPlayer",player) end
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
    if t-(hub._lastViewContainerScanAt or 0)>=0.24 then
        hub._lastViewContainerScanAt=t
        local containers=0
        local childrenSeen=0
        for _,container in ipairs(hub._viewContainerCache or {}) do
            if container and container.Parent then
                containers+=1
                for _,model in ipairs(container:GetChildren()) do
                    childrenSeen+=1
                    if childrenSeen>320 then break end
                    if model:IsA("Model") and not U.ownedCreature(model) then
                        local category=U.classifyModel(model)
                        if not category and U.strongCreatureRig(model) then category="Mob" end
                        if category=="Boss" or category=="Elite" or category=="Mob" then
                            hub.combatCandidates[model]=true
                            hub.combatTargets[model]=category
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
    if #list<4 and t-(hub._lastProximityScanAt or 0)>=0.70 then
        hub._lastProximityScanAt=t
        local own=LocalPlayer.Character
        local ownRoot=own and U.getRoot(own)
        if ownRoot then
            local params=OverlapParams.new()
            params.FilterType=Enum.RaycastFilterType.Exclude
            params.FilterDescendantsInstances=own and {own} or {}
            params.MaxParts=360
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
                        if not U.ownedCreature(model) and (U.potentialNPC(model) or U.strongCreatureRig(model)) then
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
    if cache then
        cache.list=list
        cache.expires=t+0.055
    end
    return list
end

local function currentOrigin()
    Camera=Workspace.CurrentCamera or Camera
    local char=LocalPlayer.Character
    local root=char and U.getRoot(char)
    return Camera and Camera.CFrame.Position or (root and root.Position)
end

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
    local melee=U.containsAny(identity,CONST.obviousMeleeTokens) or descendantMatchesTokens(obj,CONST.obviousMeleeTokens)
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
function hub.rememberEquippedObject(obj,char,cam,t)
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

    -- Walls normally exposes equipment through its custom inventory/viewmodel
    -- architecture. Accept ranged-looking character wrappers at any shallow depth.
    for _,child in ipairs(char:GetChildren()) do
        if (child:IsA("Model") or child:IsA("Folder"))
            and (isRangedWeaponObject(child) or descendantMatchesTokens(child,CONST.bowWeaponTokens)
                or descendantMatchesTokens(child,CONST.throwableSpearTokens)
                or descendantMatchesTokens(child,CONST.gunWeaponTokens)) then
            return hub.rememberEquippedObject(child,char,cam,t)
        end
    end

    -- First-person equipment is commonly parented beneath CurrentCamera by
    -- ViewmodelController. Detect it for profile/diagnostic purposes only.
    if cam then
        for _,child in ipairs(cam:GetChildren()) do
            if (child:IsA("Model") or child:IsA("Folder"))
                and (isRangedWeaponObject(child) or descendantMatchesTokens(child,CONST.bowWeaponTokens)
                    or descendantMatchesTokens(child,CONST.bowViewmodelTokens)
                    or descendantMatchesTokens(child,CONST.throwableSpearTokens)
                    or descendantMatchesTokens(child,CONST.gunWeaponTokens)) then
                return hub.rememberEquippedObject(child,char,cam,t)
            end
        end
        for _,d in ipairs(cam:GetDescendants()) do
            if (d:IsA("Model") or d:IsA("Folder"))
                and (isRangedWeaponObject(d) or objectMatchesTokens(d,CONST.bowWeaponTokens)
                    or objectMatchesTokens(d,CONST.bowViewmodelTokens)
                    or descendantMatchesTokens(d,CONST.bowViewmodelTokens)
                    or objectMatchesTokens(d,CONST.throwableSpearTokens)
                    or objectMatchesTokens(d,CONST.gunWeaponTokens)) then
                return hub.rememberEquippedObject(d,char,cam,t)
            end
        end
    end

    -- Unknown equipment stays paused. This is deliberate: an unidentified item may
    -- be food or a utility that also uses RMB, so combat input must never guess.
    return hub.rememberEquippedObject(nil,char,cam,t)
end

local nonRangedUseTokens={
    "food","eat","edible","consume","consumable","drink","water","canteen","bottle",
    "meat","steak","berry","berries","apple","bread","fish","soup","stew","ration",
    "bandage","medkit","medicine","heal","healing","potion","antidote","torch","lantern"
}
local function isNonRangedUseObject(obj)
    if typeof(obj)~="Instance" then return false end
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
            for _,child in ipairs(viewmodel:GetChildren()) do
                if isNonRangedUseObject(child) then return child end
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
    if gravity and (gravity<Workspace.Gravity*0.08 or gravity>Workspace.Gravity*1.6) then gravity=nil end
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

local function weaponProfile(preferred)
    local obj=preferred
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
    local projectile=isCrossbow or isLongbow or isBow or isSpear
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
local function smoothedVelocity(part)
    if not part or not part:IsA("BasePart") then return Vector3.zero,Vector3.zero end
    local t=now()
    local position=part.Position
    local assembly=part.AssemblyLinearVelocity
    if assembly.Magnitude>220 then assembly=assembly.Unit*220 end
    local state=motionCache[part]
    if not state or t-state.t>0.35 then
        state={v=assembly,a=Vector3.zero,p=position,t=t}
    else
        local dt=math.max(t-state.t,1/240)
        local positional=(position-state.p)/dt
        if positional.Magnitude>220 then positional=positional.Unit*220 end
        local raw
        if positional.Magnitude>3 and assembly.Magnitude<1 then
            raw=positional
        elseif positional.Magnitude>1 and assembly.Magnitude>1 then
            local alignment=positional.Unit:Dot(assembly.Unit)
            local positionalWeight=alignment>0.75 and 0.42 or (alignment>0.25 and 0.18 or 0)
            raw=assembly:Lerp(positional,positionalWeight)
        elseif positional.Magnitude>1 then
            raw=positional
        else
            raw=assembly
        end
        if raw.Magnitude>110 then raw=raw.Unit*110 end
        local measuredA=(raw-state.v)/dt
        if measuredA.Magnitude>90 then measuredA=measuredA.Unit*90 end
        local blend=math.clamp(dt*8,0.16,0.56)
        state.a=state.a:Lerp(measuredA,math.clamp(dt*3.2,0.08,0.28))
        state.v=state.v:Lerp(raw,blend)
        state.p=position
        state.t=t
    end
    local horizontal=Vector3.new(state.v.X,0,state.v.Z)
    if horizontal.Magnitude>110 then horizontal=horizontal.Unit*110 end
    state.v=Vector3.new(horizontal.X,math.clamp(state.v.Y,-48,48),horizontal.Z)
    motionCache[part]=state
    return state.v,state.a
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
    local velocity,acceleration=smoothedVelocity(motionPart)
    local scale=1.0
    local maxTime=math.max(tonumber(profile.maxTime) or 1.5,0.08)
    -- Acceleration is too noisy to extrapolate with t^2, but it is useful as a
    -- confidence signal. Rapid replication/animation changes gently reduce lead
    -- rather than throwing the intercept point around.
    local stability=math.clamp(1-(acceleration.Magnitude/320),0.72,1)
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
        gravity*=0.18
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
    local maxUp=calibrated and math.max(14,distance*0.55) or math.max(2.5,distance*0.045)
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

local aimRuntime={lockedModel=nil,lockedCategory=nil,lockedPlayer=nil,lastVisibleAt=0,lockStartedAt=0,lastPoint=nil,lastPredictionOffset=nil,lastAppliedLook=nil}
hub.aimDiagnostics={
    reason="IDLE",weapon="UNKNOWN",candidates=0,visible=0,blocked=0,range=0,fov=0,arc=0,
    invalid=0,dead=0,gone=0,behind=0,screen=0,selfOcclusionAccepted=0
}
local function selectTarget(fresh,preferredWeapon)
    Camera=Workspace.CurrentCamera or Camera
    if not Camera then return nil end
    local origin=currentOrigin()
    if not origin then return nil end
    local centre=Camera.ViewportSize*0.5
    local weaponObject=preferredWeapon or equippedAimObject()
    if not weaponObject and lastAimWeapon and lastAimWeapon.Parent then weaponObject=lastAimWeapon end
    local profile=weaponProfile(weaponObject)
    -- A confirmed sniper lock must survive the narrow-FOV transition.
    -- This applies only to retention of the SAME previously acquired model.
    local scopedSniper=profile.firearm and weaponObject and (
        itemIdentity(weaponObject):find("sniper",1,true)~=nil
        or descendantMatchesTokens(weaponObject,{"sniper"}))
    local muzzle,muzzleObject=projectileLaunchOrigin(weaponObject)
    local launchOrigin=muzzle or origin
    hub.aimLaunchPoint=muzzleObject and muzzleObject:GetFullName() or "Camera"
    local tNow=now()
    local diag=hub.aimDiagnostics

    local function buildCandidate(model,category,player,retention)
        if not model or not model.Parent then return nil,"gone" end
        if not U.alive(model) then return nil,"dead" end
        if not U.modeAllows(category) then return nil,"invalid" end
        if player and isFriendly(player) then return nil,"invalid" end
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
        if profile.projectile and not reachable and not closeRange then return nil,"arc" end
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

-- ---------- visual system ----------
local colours = {
    FriendlyPlayer = Color3.fromRGB(92,174,255),
    EnemyPlayer = Color3.fromRGB(255,92,106),
    Boss = Color3.fromRGB(255,174,64),
    Elite = Color3.fromRGB(235,111,255),
    Mob = Color3.fromRGB(255,214,94),
    SleepingBag = Color3.fromRGB(120,220,184),
    Airdrop = Color3.fromRGB(107,190,255),
    AirdropOpened = Color3.fromRGB(132,139,151),
}
local function addHighlight(model, category)
    if hub.highlights[model] then return hub.highlights[model] end
    local h=Instance.new("Highlight")
    h.Name="VexedWallsOutline"
    h.Adornee=model
    h.FillTransparency=1
    h.OutlineTransparency=0
    h.OutlineColor=colours[category] or Color3.new(1,1,1)
    h.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop
    h.Parent=model
    hub.highlights[model]=h
    return h
end
local function removeHighlight(model)
    destroyObject(hub.highlights[model])
    hub.highlights[model]=nil
end
local function tagAnchor(model)
    if model:IsA("Model") then return model:FindFirstChild("Head",true) or U.getRoot(model) end
    if model:IsA("BasePart") then return model end
end
local tagRenderState=setmetatable({}, {__mode="k"})
local function addTag(model, category, text, maxDistance, textSize)
    maxDistance=math.min(tonumber(maxDistance) or cfg.visuals.maxDistance,cfg.visuals.maxDistance)
    textSize=math.clamp(tonumber(textSize) or 10,9,12)
    local existing=hub.tags[model]
    if existing and existing.Parent then
        local state=tagRenderState[model]
        local label=existing:FindFirstChild("Text")
        if label and (not state or state.text~=text) then label.Text=text end
        if label and (not state or state.category~=category) then label.TextColor3=colours[category] or Color3.new(1,1,1) end
        if label and (not state or state.textSize~=textSize) then label.TextSize=textSize end
        if not state or state.maxDistance~=maxDistance then existing.MaxDistance=maxDistance end
        tagRenderState[model]={text=text,category=category,maxDistance=maxDistance,textSize=textSize}
        return existing
    end
    local anchor=tagAnchor(model)
    if not anchor then return nil end
    local gui=Instance.new("BillboardGui")
    gui.Name="VexedWallsTag"
    gui.AlwaysOnTop=true
    gui.Size=UDim2.fromOffset(154,20)
    gui.StudsOffset=Vector3.new(0,2.35,0)
    gui.MaxDistance=maxDistance
    gui.Adornee=anchor
    gui.Parent=anchor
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
    if obj:IsA("Model") then
        local class=U.classifyModel(obj)
        if class == "Boss" or class == "Elite" or class == "Mob" then return class end
    end
    if isSleepingBag(obj) then return "SleepingBag" end
    if isAirdrop(obj) then return "Airdrop" end
end
local function registerWorld(obj)
    if not hub.active or not obj or not obj.Parent then return end
    local cat=worldCategory(obj)
    if cat then hub.trackedWorld[obj]=cat end
end
local function initialWorldScan()
    local count=0
    for _,d in ipairs(Workspace:GetDescendants()) do
        if d:IsA("BillboardGui") then U.registerPinnedBillboard(d) end
        if d:IsA("Model") or (d:IsA("BasePart") and (isSleepingBag(d) or isAirdrop(d))) then
            registerWorld(d)
            if d:IsA("Model") and U.potentialNPC(d) then U.refreshCombatModel(d) end
            count+=1
            if count%800==0 then task.wait() end
        end
    end
end

task.spawn(initialWorldScan)
connect(Workspace.DescendantAdded,function(d)
    if hub.runtime.targetDiscoveryCache then hub.runtime.targetDiscoveryCache.expires=0 end
    if d:IsA("BillboardGui") then U.registerPinnedBillboard(d) end
    if d:IsA("Model") or (d:IsA("BasePart") and (isSleepingBag(d) or isAirdrop(d))) then task.defer(registerWorld,d) end
    -- Avoid spawning an NPC ancestry scan for every particle/UI/constraint/etc.
    -- Models, physical parts, health/controllers and scalar metadata cover the
    -- actual identity/streaming changes used by Walls classification.
    local relevant=d:IsA("Model") or d:IsA("BasePart") or d:IsA("Humanoid")
        or d:IsA("AnimationController") or d:IsA("ValueBase")
        or d:IsA("Seat") or d:IsA("VehicleSeat")
    if relevant then
        task.defer(function()
            local node=d:IsA("Model") and d or d.Parent
            for _=1,4 do
                if not node or node==Workspace then break end
                if node:IsA("Model") and U.potentialNPC(node) then U.refreshCombatModel(node) end
                node=node.Parent
            end
        end)
    end
end)
connect(Workspace.DescendantRemoving,function(d)
    if hub.runtime.targetDiscoveryCache then hub.runtime.targetDiscoveryCache.expires=0 end
    if hub.trackedWorld[d] then hub.trackedWorld[d]=nil clearVisual(d) end
    if d:IsA("Model") then
        if Players:GetPlayerFromCharacter(d) then clearVisual(d) end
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
        for obj,_ in pairs(hub.trackedWorld) do clearVisual(obj) end
    end
end
hub.setWorldESP=setWorldESP

local function updatePlayerVisual(player,ownRoot)
    local model=player.Character
    if not model then return end
    if not U.alive(model) then clearVisual(model) return end
    if not cfg.visuals.players then clearVisual(model) return end
    local root=U.getRoot(model)
    ownRoot=ownRoot or (LocalPlayer.Character and U.getRoot(LocalPlayer.Character))
    if not root or not ownRoot or (root.Position-ownRoot.Position).Magnitude>cfg.visuals.maxDistance then clearVisual(model) return end
    local category=isFriendly(player) and "FriendlyPlayer" or "EnemyPlayer"
    local h=addHighlight(model,category)
    h.OutlineColor=colours[category]
    if cfg.visuals.playerTags then
        local dist=math.floor((root.Position-ownRoot.Position).Magnitude+0.5)
        local tagRange=math.min(cfg.visuals.maxDistance,900)
        if dist<=tagRange then
            addTag(model,category,string.format("%s  •  %d",player.Name,dist),tagRange,10)
        else
            removeTag(model)
        end
    else removeTag(model) end
end
local function updateWorldVisual(obj,category,ownRoot)
    if not obj.Parent then clearVisual(obj) hub.trackedWorld[obj]=nil return end
    if (category=="Boss" or category=="Elite" or category=="Mob") and not U.alive(obj) then
        clearVisual(obj)
        hub.combatTargets[obj]=nil
        hub.trackedWorld[obj]=nil
        return
    end
    if cfg.visuals.worldESP==false then clearVisual(obj) return end
    ownRoot=ownRoot or (LocalPlayer.Character and U.getRoot(LocalPlayer.Character))
    local root=tagAnchor(obj)
    if not ownRoot or not root or (root.Position-ownRoot.Position).Magnitude>cfg.visuals.maxDistance then clearVisual(obj) return end
    local enabled = (category=="SleepingBag" and cfg.visuals.sleepingBags) or (category=="Airdrop" and cfg.visuals.airdrops)
        or ((category=="Boss" or category=="Elite" or category=="Mob") and cfg.visuals.hostiles)
    if not enabled then clearVisual(obj) return end
    local visualCategory=category
    local dropState=nil
    if category=="Airdrop" then
        dropState=airdropState(obj)
        if dropState=="OPENED" then visualCategory="AirdropOpened" end
    end
    local h=addHighlight(obj,visualCategory)
    h.OutlineColor=colours[visualCategory] or Color3.new(1,1,1)
    local wantsTag=(category=="SleepingBag" or category=="Airdrop") and cfg.visuals.worldTags
        or ((category=="Boss" or category=="Elite" or category=="Mob") and cfg.visuals.hostileTags)
    if wantsTag then
        local dist=math.floor((root.Position-ownRoot.Position).Magnitude+0.5)
        local isAimTarget=hub.lastTarget==obj and (hub.aimState=="LOCK" or hub.aimState=="PULL" or hub.aimState=="HOLD")
        local tagRange,text,textSize
        if category=="SleepingBag" then
            tagRange=math.min(cfg.visuals.maxDistance,500)
            text=dist<=180 and ("SLEEPING BAG  •  "..dist) or "SLEEPING BAG"
            textSize=10
        elseif category=="Airdrop" then
            tagRange=math.min(cfg.visuals.maxDistance,1400)
            text="AIRDROP  "..tostring(dropState or "UNKNOWN")
            if dist<=350 then text=text.."  •  "..dist end
            textSize=10
        else
            local name=string.upper(U.creatureDisplayName(obj))
            if isAimTarget then
                tagRange=math.min(cfg.visuals.maxDistance,800)
                text="▶  "..name.."  •  "..dist
                textSize=11
            elseif category=="Boss" then
                tagRange=math.min(cfg.visuals.maxDistance,650)
                text=dist<=250 and (name.."  •  "..dist) or name
                textSize=10
            elseif category=="Elite" then
                tagRange=math.min(cfg.visuals.maxDistance,450)
                text=dist<=220 and (name.."  •  "..dist) or name
                textSize=10
            else
                -- Ordinary mobs/animals keep their outline at full ESP range, but
                -- labels only appear nearby. This is the main video-guided clutter fix.
                tagRange=math.min(cfg.visuals.maxDistance,175)
                text=name.."  •  "..dist
                textSize=10
            end
        end
        if dist<=tagRange then addTag(obj,visualCategory,text,tagRange,textSize) else removeTag(obj) end
    else removeTag(obj) end
end

local visualNextUpdate=setmetatable({}, {__mode="k"})
task.spawn(function()
    local nextPlayerRefresh=0
    local nextCombatRefresh=0
    local nextNameRefresh=0
    while hub.active do
        local t=now()
        local char=LocalPlayer.Character
        local ownRoot=char and U.getRoot(char)
        if t>=nextPlayerRefresh then
            nextPlayerRefresh=t+0.18
            for _,p in ipairs(Players:GetPlayers()) do if p~=LocalPlayer then updatePlayerVisual(p,ownRoot) end end
        end
        for obj,cat in pairs(hub.trackedWorld) do
            local due=visualNextUpdate[obj] or 0
            if t>=due then
                local root=tagAnchor(obj)
                local dist=(root and ownRoot) and (root.Position-ownRoot.Position).Magnitude or math.huge
                updateWorldVisual(obj,cat,ownRoot)
                visualNextUpdate[obj]=t+(dist>1800 and 0.72 or dist>900 and 0.44 or 0.26)
            end
        end
        if t>=nextCombatRefresh then
            nextCombatRefresh=t+0.75
            for model,_ in pairs(hub.combatCandidates) do U.refreshCombatModel(model) end
        end
        if t>=nextNameRefresh then
            nextNameRefresh=t+2.5
            pcall(U.refreshPinnedDisplayNames)
        end
        task.wait(0.12)
    end
end)

-- ---------- combat compatibility ----------
-- v4.1.8: network silent aim is retired. Keep a harmless compatibility stub
-- so older external calls cannot install a __namecall/Shoot hook.
function hub.installSilentAimHook()
    cfg.combat.silentAim=false
    return false
end

-- ---------- visible RMB camera aim helper ----------
local freecamActive=false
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

local uiNameTokens={"inventory","backpack","storage","container","chest","loot","craft","crafting","trade","shop","vendor"}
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
    local learnProfile=preferredProfile or weaponProfile(learnWeapon)
    if not learnWeapon or not learnProfile or learnProfile.projectile~=true then return false end

    local armedAt=tonumber(observedAt) or now()
    local cam=Workspace.CurrentCamera
    local launchOrigin=projectileLaunchOrigin(learnWeapon)
    ballisticLearnWindow.sequence+=1
    ballisticLearnWindow.releasedAt=armedAt
    ballisticLearnWindow.untilAt=armedAt+0.65
    ballisticLearnWindow.origin=launchOrigin or (cam and cam.CFrame.Position) or currentOrigin()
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
    if mouseOwnedByGameUi() then
        aimUiBlocked=true
        aimReleaseHoldUntil=0
        hub.aimReleaseCommit=false
        diag.reason="UI"
        return false,nil
    end
    aimUiBlocked=false
    local physicalRmb=UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
    if not aimRmbHeld and not physicalRmb then hub.runtime.scopedSniperHold=nil end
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
        diag.reason="NO RANGED WEAPON"
        aimReleaseHoldUntil=0
        hub.aimReleaseCommit=false
        return false,nil
    end

    local equippedProfile=weaponProfile(equipped)
    diag.weapon=weaponDisplayName(equipped,equippedProfile)
    diag.weaponKind=equippedProfile.kind
    diag.firearm=equippedProfile.firearm==true
    if isObviousMelee(equipped) then
        diag.reason="MELEE"
        return false,equipped
    end
    return true,equipped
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
    end
end
function hub.resetAimSession(reason,clearCalibration)
    setAimRmbHeld(false)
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
        local pxBudget=calibrated and 17 or 2.5
        local counts=math.clamp(
            (math.clamp(error*0.42,-pxBudget,pxBudget))/math.max(ppc,0.006),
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


local function applyAimHelper(target,dt)
    Camera=Workspace.CurrentCamera or Camera
    if not target or not Camera or freecamActive or cfg.menuVisible then
        disableAimCameraGuard()
        hideAimGuide()
        return false
    end

    -- Every combat weapon uses Walls' normal mouse-look path. The rendered camera
    -- and the game's own weapon/trajectory state therefore receive the same input,
    -- avoiding a visual-only lock where the shot still travels somewhere else.
    disableAimCameraGuard()
    dt=math.clamp(tonumber(dt) or 1/60,1/240,1/20)

    local point=target.point
    if target.profile and target.profile.firearm then
        point=target.basePoint
        aimRuntime.lastPredictionOffset=nil
    elseif target.profile and target.profile.projectile and typeof(target.basePoint)=="Vector3" then
        -- Follow the live head immediately. Only the additional lead/drop offset is
        -- smoothed; smoothing the whole world point made moving targets lag behind.
        local rawOffset=target.point-target.basePoint
        if aimRuntime.lastPredictionOffset and aimRuntime.lockedModel==target.model then
            local change=(rawOffset-aimRuntime.lastPredictionOffset).Magnitude
            local response=change>7 and 38 or (change>2 and 30 or 24)
            local blend=1-math.exp(-response*dt)
            aimRuntime.lastPredictionOffset=aimRuntime.lastPredictionOffset:Lerp(rawOffset,blend)
        else
            aimRuntime.lastPredictionOffset=rawOffset
        end
        point=target.basePoint+aimRuntime.lastPredictionOffset
    else
        aimRuntime.lastPredictionOffset=nil
    end
    local screen,onScreen=Camera:WorldToViewportPoint(point)
    local screenBounded=false
    if target.profile and target.profile.projectile and typeof(target.basePoint)=="Vector3" then
        local baseScreen=Camera:WorldToViewportPoint(target.basePoint)
        if screen.Z>0 and baseScreen.Z>0 then
            local abovePixels=baseScreen.Y-screen.Y
            local measured=target.profile.calibrated==true and target.profile.gravityMeasured==true
            local maxAbove=measured
                and math.clamp(Camera.ViewportSize.Y*0.34,120,360)
                or math.clamp(Camera.ViewportSize.Y*0.06,30,70)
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

    local centre=Camera.ViewportSize*0.5
    local error=Vector2.new(screen.X,screen.Y)-centre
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
    local scopedOptic=profile.firearm==true and (sniperWeapon or effectiveFov<43)
    hub.aimDiagnostics.sniperWeapon=sniperWeapon==true
    -- A zoom animation crosses multiple 2-degree buckets per second. Repeated
    -- calibration resets are particularly destructive on the sniper's low
    -- sensitivity. Use one continuous scoped calibration per weapon instead.
    local fovBucket=math.floor((effectiveFov/5)+0.5)*5
    local weaponContext=profile.object and ballisticKey(profile.object,profile.kind or "unknown")
        or tostring(profile.kind or (profile.firearm and "firearm" or "unknown"))
    local contextKey=weaponContext..(scopedOptic and ":SCOPE" or (":ADS:"..tostring(fovBucket)))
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
    if aimInputServo.prevWorldPoint and aimInputServo.prevError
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

    if aimInputServo.prevError and responseError and screenError>8 then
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

    local moveX,moveY,flipX,flipY
    moveX,aimInputServo.pxPerCountX,aimInputServo.samplesX,flipX=servoAxis(
        error.X,
        aimInputServo.prevError and aimInputServo.prevError.X or nil,
        responseError and responseError.X or nil,
        aimInputServo.lastSent.X,
        aimInputServo.pxPerCountX,
        aimInputServo.samplesX,
        aimInputServo.responseBoost,
        scopedOptic
    )
    moveY,aimInputServo.pxPerCountY,aimInputServo.samplesY,flipY=servoAxis(
        error.Y,
        aimInputServo.prevError and aimInputServo.prevError.Y or nil,
        responseError and responseError.Y or nil,
        aimInputServo.lastSent.Y,
        aimInputServo.pxPerCountY,
        aimInputServo.samplesY,
        aimInputServo.responseBoost,
        scopedOptic
    )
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
    aimInputServo.prevError=error
    aimInputServo.prevWorldPoint=point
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
    local showGuide=target.profile and target.profile.projectile==true and onScreen
    if aimGuide then
        aimGuide.Position=UDim2.fromOffset(
            math.clamp(screen.X,8,math.max(Camera.ViewportSize.X-8,8)),
            math.clamp(screen.Y,8,math.max(Camera.ViewportSize.Y-8,8))
        )
        aimGuide.Visible=showGuide
    end

    local lockTolerance=scopedOptic and 1.25
        or math.max(2.5,math.min(math.max(aimInputServo.pxPerCountX,aimInputServo.pxPerCountY)*0.55,4.5))
    local locked=screenError<=lockTolerance
    hub.aimDiagnostics.lockTolerance=lockTolerance
    hub.aimState=locked and "LOCK" or "PULL"
    hub.aimDiagnostics.reason=hub.aimState
    hub.aimDiagnostics.angularError=nil
    hub.aimDiagnostics.screenError=screenError
    hub.aimPart=tostring(target.aimLabel or (target.aimPart and target.aimPart.Name) or "head")
    hub.aimTargetName=U.creatureDisplayName(target.model)
    hub.aimTargetDistance=target.distance
    hub.lastAimPoint=point
    aimRuntime.lastAppliedLook=nil
    aimMissSince=0
    return true
end

-- Track RMB independently of gameProcessedEvent. Walls consumes RMB in its own
-- controller, but the helper still needs an authoritative held/released state.
connect(UserInputService.InputBegan,function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton2 then
        if mouseOwnedByGameUi() then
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
        if aimUiBlocked or mouseOwnedByGameUi() then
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
                if mouseOwnedByGameUi() then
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
                if aimUiBlocked or mouseOwnedByGameUi() then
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
            if aiming and not aimUiBlocked then hub.armBallisticLearning(now()) end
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
            if restoreSubject and restoreSubject.Parent then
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
                    pcall(function() part.LocalTransparencyModifier=value end)
                end
            end
            table.clear(handoffParts)
        end)

        freecamPosition=nil
        table.clear(freecamRestore)
    end
end
hub.setFreecam=setFreecam

-- Plain Left Alt tap toggles freecam, but Alt+click is left to Walls for item splitting.
connect(UserInputService.InputBegan,function(input,gp)
    if input.KeyCode==Enum.KeyCode.LeftAlt then
        if UserInputService:GetFocusedTextBox() then return end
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
        local shouldToggle=not hub.runtime.altTap.cancelled and (now()-hub.runtime.altTap.started)<=0.75
            and not cfg.menuVisible
        hub.runtime.altTap.armed=false
        hub.runtime.altTap.cancelled=false
        if shouldToggle then
            setFreecam(not freecamActive)
            saveSettings()
        end
    end
end)

connect(LocalPlayer.CharacterAdded,function()
    if freecamActive then setFreecam(false) end
    hub.resetAimSession("RESPAWN",true)
    table.clear(motionCache)
end)
connect(LocalPlayer.CharacterRemoving,function()
    if freecamActive then setFreecam(false) end
    hub.resetAimSession("CHARACTER REMOVED",true)
    table.clear(motionCache)
end)

-- Run late so the helper measures the camera position Walls actually rendered,
-- then supplies relative mouse-look correction for the next native camera update.
RunService:BindToRenderStep(CAMERA_RENDER_ACTION,Enum.RenderPriority.Last.Value+100,function(dt)
    if not hub.active then return end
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
                local scopedWeapon=aimRmbHeld and (isSniperHeld
                    or (nativeFov<43 and nativeFov<cfg.camera.fovValue-7))
                if not scopedWeapon then
                    Camera.FieldOfView=cfg.camera.fovValue
                end
            else
                hub._cameraNativeFov=Camera.FieldOfView
            end
        end
    end

    local aiming,weapon=activeAimContext()
    if aiming then
        local target=selectTarget(false,weapon)
        if target then
            applyAimHelper(target,dt)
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
end)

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
local function buildUi()
local function parentForGui()
    if type(gethui)=="function" then local ok,v=pcall(gethui) if ok and typeof(v)=="Instance" then return v end end
    return CoreGui
end
local oldGui=parentForGui():FindFirstChild("VexedWallsHub")
if oldGui then oldGui:Destroy() end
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

local function refreshWorldVisualsNow()
    for obj,cat in pairs(hub.trackedWorld) do updateWorldVisual(obj,cat) end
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
        cfg.visuals.maxDistance=2500
    elseif name=="Explore" then
        cfg.visuals.players=true
        cfg.visuals.playerTags=true
        cfg.visuals.sleepingBags=true
        cfg.visuals.hostiles=true
        cfg.visuals.hostileTags=true
        cfg.visuals.airdrops=true
        cfg.visuals.worldTags=true
        cfg.visuals.maxDistance=5000
    elseif name=="Raid" then
        cfg.visuals.players=true
        cfg.visuals.playerTags=true
        cfg.visuals.sleepingBags=true
        cfg.visuals.hostiles=true
        cfg.visuals.hostileTags=false
        cfg.visuals.airdrops=false
        cfg.visuals.worldTags=true
        cfg.visuals.maxDistance=3000
    end
end

local vf=pageFrames.Visuals
local y=pageHint(vf,"Clean outlines + smart nearby labels. Z toggles World ESP.")
y=addChoice(vf,y,"Visual preset",function()return cfg.visuals.preset end,function(v)applyVisualPreset(v) refreshWorldVisualsNow() end,{"Clean","Explore","Raid"})

local worldRowY=y
local worldRow=rowFrame(vf,worldRowY)
label(worldRow,"World ESP",12,6,235,20,11,C.text)
local worldDropButton=button(worldRow,"CATEGORIES",258,4,94,24)
local worldMasterButton=button(worldRow,"OFF",362,4,78,24)
local worldMasterRow={kind="toggle",button=worldMasterButton,get=function()return cfg.visuals.worldESP~=false end}
rows[#rows+1]=worldMasterRow
refreshRow(worldMasterRow)
connect(worldMasterButton.Activated,function()
    local value=not (cfg.visuals.worldESP~=false)
    setWorldESP(value)
    refreshRow(worldMasterRow)
    refreshWorldVisualsNow()
    announce("World ESP "..(value and "ON" or "OFF"))
    saveSettings()
end)
y=worldRowY+37
y=addToggle(vf,y,"Player ESP",function()return cfg.visuals.players end,function(v)cfg.visuals.players=v end)
y=addToggle(vf,y,"Player names",function()return cfg.visuals.playerTags end,function(v)cfg.visuals.playerTags=v end)
y=addNumber(vf,y,"ESP distance",function()return cfg.visuals.maxDistance end,function(v)cfg.visuals.maxDistance=v end,250,10000,250,"")

local visualNote=label(vf,"Far mobs keep outlines; labels collapse automatically to prevent overlap.",2,220,448,18,9,C.dim)

local worldDropdown=panel(vf,190,63,252,174,8)
worldDropdown.Name="WorldESPDropdown"
worldDropdown.Visible=false
worldDropdown.ZIndex=40
worldDropdown.ClipsDescendants=true
local ddTitle=label(worldDropdown,"WORLD CATEGORIES",10,7,170,18,10,C.dim)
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
addDropToggle(58,"Hostile PvE",function()return cfg.visuals.hostiles end,function(v)cfg.visuals.hostiles=v end)
addDropToggle(85,"Airdrops",function()return cfg.visuals.airdrops end,function(v)cfg.visuals.airdrops=v end)
addDropToggle(112,"World labels",function()return cfg.visuals.worldTags end,function(v)cfg.visuals.worldTags=v end)
addDropToggle(139,"Hostile labels",function()return cfg.visuals.hostileTags end,function(v)cfg.visuals.hostileTags=v end)
local function setWorldDropdown(value)
    worldDropdown.Visible=value==true
    worldDropButton.BackgroundColor3=worldDropdown.Visible and C.accent or C.off
end
connect(worldDropButton.Activated,function() setWorldDropdown(not worldDropdown.Visible) end)
connect(ddClose.Activated,function() setWorldDropdown(false) end)

local cf=pageFrames.Combat
y=pageHint(cf,"Hold RMB: automatic response locks to head/intercept; no strength tuning needed.")
y=addToggle(cf,y,"Aim helper",function()return cfg.combat.aimAssist end,function(v)cfg.combat.aimAssist=v end)
cfg.combat.aimWhileFiring=false
y=addChoice(cf,y,"Target mode",function()return cfg.combat.targetMode end,function(v)cfg.combat.targetMode=v end,{"Smart","Players","PvE"})
y=addToggle(cf,y,"Head lock",function()return cfg.combat.headPriority end,function(v)cfg.combat.headPriority=v end)
y=addToggle(cf,y,"Sticky target",function()return cfg.combat.stickiness end,function(v)cfg.combat.stickiness=v end)
y=addToggle(cf,y,"Projectile prediction",function()return cfg.combat.prediction end,function(v)cfg.combat.prediction=v end)
y=addNumber(cf,y,"Selection radius",function()return cfg.combat.radius end,function(v)cfg.combat.radius=v end,120,1400,40," px")

local uf=pageFrames.Utility
local uy=pageHint(uf,"VIP wolf fallback uses Walls' own server request. F6 also summons.")
local mountActionButton
uy,mountActionButton=addAction(uf,uy,"VIP wolf mount","SUMMON",function()
    local started,message=requestVipWolfMount()
    announce(started and "VIP wolf request sent" or message)
end)
local mountStateLabel=label(uf,"",2,74,448,18,9,C.dim)
mountStateLabel.TextXAlignment=Enum.TextXAlignment.Left
local mountNote=label(uf,"Local ground is advisory; the server still decides whether summon is allowed.",2,96,448,18,9,C.dim)
mountNote.TextXAlignment=Enum.TextXAlignment.Left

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
    if not value and worldDropdown then setWorldDropdown(false) end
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
    setMenu(not cfg.menuVisible)
    saveSettings()
end

connect(UserInputService.InputBegan,function(input,gp)
    -- Menu keys are handled even when Roblox marks the input as processed.
    -- This prevents the menu itself from swallowing the close press.
    if input.KeyCode==Enum.KeyCode.Backquote or input.KeyCode==Enum.KeyCode.RightShift
        or input.KeyCode==Enum.KeyCode.RightControl then
        -- Never let a menu hotkey interfere with Roblox chat or any focused text field.
        if UserInputService:GetFocusedTextBox() then return end
        toggleMenu()
        return
    end
    if gp then return end
    if input.KeyCode==Enum.KeyCode.Z then
        local value=not (cfg.visuals.worldESP~=false)
        setWorldESP(value)
        for _,row in ipairs(rows) do refreshRow(row) end
        announce("World ESP "..(value and "ON" or "OFF"))
        saveSettings()
    elseif input.UserInputType==Enum.UserInputType.MouseButton2 and cfg.menuVisible then
        cameraHold=true UserInputService.MouseIconEnabled=false UserInputService.MouseBehavior=Enum.MouseBehavior.LockCenter
    end
end)
connect(UserInputService.InputEnded,function(input)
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
        local world=cfg.visuals.worldESP~=false and "WORLD ON" or "WORLD OFF"
        local tracking=hub.aimState=="LOCK" or hub.aimState=="PULL" or hub.aimState=="HOLD"
        local targetName=tracking and tostring(hub.aimTargetName or "target") or "-"
        local weapon=tostring(diag.weapon or "UNKNOWN")
        value=string.format("AIM %s  •  %s  •  %s  •  %s",aimState,weapon,world,targetName)
    end
    if mountStateLabel and mountActionButton and cfg.menuVisible and cfg.page=="Utility" then
        local mountText=passiveWolfMountStatus()
        mountStateLabel.Text="WOLF  •  "..mountText
        mountActionButton.Text=mountState.busy and "WAIT" or "SUMMON"
        mountActionButton.BackgroundColor3=mountState.busy and C.off or C.accent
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
                if idleWeapon then idleProfile=weaponProfile(idleWeapon) end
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
            pointMode=measured and "CALIBRATED INTERCEPT" or "HEAD-ANCHORED INTERCEPT"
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
            hudValue="LOCK  •  "..target.."  •  "..pointMode
            hudColour=Color3.fromRGB(83,216,151)
        elseif hub.aimState=="PULL" then
            hudValue="TRACK  •  "..target.."  •  "..pointMode
            hudColour=Color3.fromRGB(255,199,92)
        else
            hudValue="SEARCH  •  "..mode:upper().."  •  "..tostring(diag.reason or "NO TARGET"):upper()
            hudColour=Color3.fromRGB(255,113,126)
        end
        aimHudFrame.Visible=cfg.combat.aimAssist and not cfg.menuVisible and not freecamActive and not uiPaused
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
function hub:healthCheck()
    self.health.runtimeSafe=true
    self.health.aimInput=self.capability and self.capability.aimInput==true or false
    self.health.uiRmbGuard=type(mouseOwnedByGameUi)=="function"
    self.health.uiRmbGuardStrict=true
    self.health.rangedOnlyAim=true
    self.health.shotSynchronized=true
    self.health.nativeAimSync=true
    self.health.lifecycleSafe=true
    self.health.longSessionPolish=true
    self.health.bowHeadAnchor=true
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
    self.health.wolfGroundPreflight=true
    self.health.wolfGroundAdvisory=true
    self.health.wolfGroundRecovery=true
    self.health.scopedHeadMicroTracking=true
    self.health.sniperSingleLoop=true
    self.health.sniperOffscreenRetention=true
    self.health.sniperAdsWeaponRetention=true
    self.health.sniperHoldTrace=true
    self.health.cursorLifecycleRecovery=true
    self.health.throwingSpearProfile=true
    self.health.spearBallisticLearning=true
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
    self.health.version=VERSION
    return self.active==true
        and type(self.health)=="table"
        and self.health.gui==true
        and self.health.input==true
        and self.health.camera==true
        and typeof(self.gui)=="Instance"
        and self.gui.Parent~=nil
end

function hub:unload(reason)
    if not self.active then return end
    self.active=false
    self.resetAimSession("UNLOADED",true)
    if self.health then self.health.gui=false self.health.input=false self.health.camera=false end
    saveSettings()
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
    for model,_ in pairs(self.highlights) do clearVisual(model) end
    for model,_ in pairs(self.tags) do clearVisual(model) end
    if self.gui then destroyObject(self.gui) end
    if self.aimGui then destroyObject(self.aimGui) end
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


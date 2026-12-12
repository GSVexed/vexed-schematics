-- VEXED Walls Hub v3.1.0
-- Major awareness/ESP/diagnostics upgrade built from the 2026-12-12 Walls capture.
-- Visual/QoL only: no remote firing, no anti-cheat bypass, no in-game decompilation.
-- Hotkeys:
--   RightShift / Backquote = toggle hub + cursor
--   RightControl           = open/focus hub + cursor
--   Z                      = toggle WORLD ESP only
-- Player ESP is always independent from the Z world-ESP hotkey.

if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 10771328092 then
    warn("[VEXED WALLS] Wrong experience")
    return
end

local ENV = (getgenv and getgenv()) or _G
if ENV.VEXED_WALLS_HUB and type(ENV.VEXED_WALLS_HUB.Unload) == "function" then
    pcall(ENV.VEXED_WALLS_HUB.Unload)
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local StarterGui = game:GetService("StarterGui")
local CoreGui = game:GetService("CoreGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")

local LP = Players.LocalPlayer
if not LP then return end
local PG = LP:WaitForChild("PlayerGui")

local VERSION = "3.1.0"
local CURSOR_BIND = "VEXED_WALLS_CURSOR_V31"
local SETTINGS_DIR = "VexedWalls"
local SETTINGS_FILE = SETTINGS_DIR.."/hub-v3-settings.json"

local DEFAULTS = {
    PlayerESP = true,
    PlayerNames = true,
    PlayerDistance = true,
    PlayerHealth = false,
    PlayerMaxDistance = 3500,
    PlayerTagDistance = 1200,
    PlayerFactionAware = true,
    PlayerFade = true,

    WorldESP = true,
    WorldDistance = 2000,
    OtherSleepingBagsOnly = true,
    WorldOutlines = true,
    WorldTags = true,
    SmartDeclutter = true,
    FadeDistantESP = true,
    RareResourcesOnly = false,
    StatusChip = false,

    WindowX = 26,
    WindowY = -238,
    LastTab = "Visuals",

    AlertsEnabled = true,
    RaidAlerts = true,
    AirDropAlerts = true,
    SurvivalAlerts = true,
    ShuffleAlerts = true,

    ZoomUnlock = false,
    FOVOverride = false,
    FOVValue = 100,
    AutoReloadOnTeleport = true,

    Categories = {
        SleepingBags = true,
        Zombies = true,
        Raiders = true,
        Animals = false,
        AirDrops = true,
        Loot = true,
        Resources = false,
        Safes = false,
        Structures = false,
        Vehicles = false,
        Projectiles = false,
    },
}

local function deepCopy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k,x in pairs(v) do out[k] = deepCopy(x) end
    return out
end

local function merge(dst, src)
    if type(dst) ~= "table" or type(src) ~= "table" then return dst end
    for k,v in pairs(src) do
        if type(v) == "table" and type(dst[k]) == "table" then
            merge(dst[k], v)
        elseif dst[k] ~= nil and type(v) == type(dst[k]) then
            dst[k] = v
        end
    end
    return dst
end

local function envFunction(name)
    local v = ENV[name]
    if type(v) == "function" then return v end
    local ok,g = pcall(function() return _G[name] end)
    if ok and type(g) == "function" then return g end
    return nil
end

local function loadSettings()
    local settings = deepCopy(DEFAULTS)
    local readfile = envFunction("readfile")
    local isfile = envFunction("isfile")
    if readfile and isfile then
        local ok, exists = pcall(isfile, SETTINGS_FILE)
        if ok and exists then
            local good, raw = pcall(readfile, SETTINGS_FILE)
            if good and type(raw) == "string" then
                local decodedOk, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
                if decodedOk and type(decoded) == "table" then
                    merge(settings, decoded)
                end
            end
        end
    end
    return settings
end

local Settings = loadSettings()

local function saveSettings()
    local writefile = envFunction("writefile")
    if not writefile then return end
    local makefolder = envFunction("makefolder")
    if makefolder then pcall(makefolder, SETTINGS_DIR) end
    local ok, raw = pcall(HttpService.JSONEncode, HttpService, Settings)
    if ok then pcall(writefile, SETTINGS_FILE, raw) end
end

local S = {
    Version = VERSION,
    Running = true,
    MenuOpen = false,
    Connections = {},
    PlayerEntries = {},
    PlayerPending = {},
    WorldEntries = {},
    FriendCache = {},
    FactionCache = {},
    ScanGeneration = {},
    UI = {},
    Counts = {},
    AlertCooldowns = {},
    AlertState = {},
    ShuffleMarks = {},
    TeleportQueued = false,
    Settings = Settings,
}
ENV.VEXED_WALLS_HUB = S

local PALETTE = {
    bg = Color3.fromRGB(16,19,23),
    panel = Color3.fromRGB(23,27,32),
    panel2 = Color3.fromRGB(29,34,40),
    panel3 = Color3.fromRGB(34,40,47),
    text = Color3.fromRGB(234,239,241),
    muted = Color3.fromRGB(147,160,168),
    line = Color3.fromRGB(64,74,83),
    on = Color3.fromRGB(142,226,171),
    off = Color3.fromRGB(171,178,184),
    accent = Color3.fromRGB(113,194,255),
    danger = Color3.fromRGB(246,103,103),
}

local CATEGORY = {
    SleepingBags = {color=Color3.fromRGB(255,102,124), priority=110, label="Sleeping Bags", tagDistance=2200, outlineDistance=3200, cap=12},
    Zombies = {color=Color3.fromRGB(238,77,77), priority=90, label="Zombies", tagDistance=700, outlineDistance=1100, cap=12},
    Raiders = {color=Color3.fromRGB(255,126,72), priority=98, label="Raiders / Elites", tagDistance=1200, outlineDistance=1800, cap=12},
    Animals = {color=Color3.fromRGB(104,216,143), priority=60, label="Animals", tagDistance=500, outlineDistance=900, cap=8},
    AirDrops = {color=Color3.fromRGB(255,226,104), priority=105, label="Air Drops", tagDistance=5000, outlineDistance=5000, cap=4},
    Loot = {color=Color3.fromRGB(255,205,84), priority=50, label="Loot / Crates", tagDistance=450, outlineDistance=700, cap=8},
    Resources = {color=Color3.fromRGB(103,193,255), priority=55, label="Resources", tagDistance=750, outlineDistance=1100, cap=10},
    Safes = {color=Color3.fromRGB(183,193,205), priority=82, label="Safes", tagDistance=900, outlineDistance=1400, cap=8},
    Structures = {color=Color3.fromRGB(192,162,255), priority=30, label="Structures", tagDistance=350, outlineDistance=600, cap=6},
    Vehicles = {color=Color3.fromRGB(91,211,231), priority=65, label="Vehicles", tagDistance=900, outlineDistance=1500, cap=8},
    Projectiles = {color=Color3.fromRGB(255,160,72), priority=70, label="Projectiles", tagDistance=180, outlineDistance=300, cap=8},
}

local function connect(signal, fn)
    if not signal then return nil end
    local ok,c = pcall(function() return signal:Connect(fn) end)
    if ok and c then
        table.insert(S.Connections, c)
        return c
    end
    return nil
end

local function safeText(v, limit)
    local str = tostring(v or ""):gsub("[%c\r\n\t]", " ")
    limit = limit or 54
    if #str > limit then str = str:sub(1,limit) end
    return str
end

local function safeLower(v)
    return string.lower(tostring(v or ""))
end

local function overlayParent()
    local gethui = envFunction("gethui")
    if gethui then
        local ok, target = pcall(gethui)
        if ok and target then return target end
    end
    local ok = pcall(function()
        local probe = Instance.new("Folder")
        probe.Name = "VexedWallsProbe"
        probe.Parent = CoreGui
        probe:Destroy()
    end)
    if ok then return CoreGui end
    return PG
end

local OverlayParent = overlayParent()
local AdornerParent = PG

local function rounded(obj, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius or 8)
    c.Parent = obj
    return c
end

local function stroked(obj, transparency)
    local s = Instance.new("UIStroke")
    s.Thickness = 1
    s.Transparency = transparency or 0.62
    s.Color = PALETTE.line
    s.Parent = obj
    return s
end

local function getCharacterParts(char)
    if not char or not char.Parent then return nil end
    local hum = char:FindFirstChildOfClass("Humanoid") or char:FindFirstChildWhichIsA("Humanoid", true)
    local root = char:FindFirstChild("HumanoidRootPart")
        or char:FindFirstChild("UpperTorso")
        or char:FindFirstChild("Torso")
        or char:FindFirstChildWhichIsA("BasePart", true)
    local head = char:FindFirstChild("Head") or root
    if not hum or not root or not head then return nil end
    return hum, root, head
end

local function localRoot()
    local char = LP.Character
    if not char then return nil end
    local _,root = getCharacterParts(char)
    return root
end

local function rootPart(obj)
    if not obj then return nil end
    if obj:IsA("BasePart") then return obj end
    if obj:IsA("Model") then
        return obj.PrimaryPart
            or obj:FindFirstChild("HumanoidRootPart")
            or obj:FindFirstChildWhichIsA("BasePart", true)
    end
    return obj:FindFirstChildWhichIsA("BasePart", true)
end

local function distanceFromLocal(obj)
    local a = localRoot()
    local b = rootPart(obj)
    if not a or not b then return math.huge end
    return (a.Position - b.Position).Magnitude
end

local function notify(title,text,key,cooldown)
    if not Settings.AlertsEnabled then return end
    local now=os.clock()
    key=key or (title..":"..text)
    cooldown=cooldown or 4
    if (S.AlertCooldowns[key] or 0)>now then return end
    S.AlertCooldowns[key]=now+cooldown
    pcall(function()
        StarterGui:SetCore("SendNotification",{Title=title,Text=text,Duration=4})
    end)
end

local function factionToken(p)
    if not p then return nil end
    local now=os.clock()
    local cached=S.FactionCache[p]
    if cached and now-cached.at<1.5 then return cached.value end
    local function inspect(o)
        if not o then return nil end
        local ok,attrs=pcall(o.GetAttributes,o)
        if not ok or type(attrs)~="table" then return nil end
        for k,v in pairs(attrs) do
            local key=safeLower(k)
            if key:find("faction",1,true) or key:find("townid",1,true) or key=="town" then
                if type(v)=="string" or type(v)=="number" then
                    local token=tostring(v)
                    if token~="" and token~="0" then return token end
                end
            end
        end
        return nil
    end
    local value=inspect(p) or inspect(p.Character)
    S.FactionCache[p]={at=now,value=value}
    return value
end

local function sameFaction(p)
    if not Settings.PlayerFactionAware then return false end
    local a,b=factionToken(LP),factionToken(p)
    return a~=nil and b~=nil and a==b
end

local function relationColour(p)
    if not p or p == LP then return PALETTE.accent end
    if sameFaction(p) then return Color3.fromRGB(82,190,255) end
    if p.Team and LP.Team and p.Team == LP.Team then return Color3.fromRGB(90,205,255) end
    if S.FriendCache[p] == true then return Color3.fromRGB(93,220,151) end
    return Color3.fromRGB(255,92,92)
end

local function removePlayerEntry(p)
    local e = S.PlayerEntries[p]
    if not e then return end
    S.PlayerEntries[p] = nil
    if e.Highlight then pcall(e.Highlight.Destroy, e.Highlight) end
    if e.Tag then pcall(e.Tag.Destroy, e.Tag) end
end

local function requestFriendState(p)
    if S.FriendCache[p] ~= nil then return end
    S.FriendCache[p] = false
    task.spawn(function()
        local ok,v = pcall(function() return LP:IsFriendsWith(p.UserId) end)
        if ok then S.FriendCache[p] = v == true end
    end)
end

local function ensurePlayerEntry(p)
    if not S.Running or not p or p == LP or not p.Parent then return end
    local char = p.Character
    if not char or not char.Parent then return end
    local hum,root,head = getCharacterParts(char)
    if not hum or not root or not head then return end

    requestFriendState(p)

    local old = S.PlayerEntries[p]
    if old and old.Character == char and old.Highlight and old.Highlight.Parent and old.Tag and old.Tag.Parent then
        old.Humanoid,old.Root,old.Head = hum,root,head
        if old.Tag.Adornee ~= head then old.Tag.Adornee = head end
        return
    end
    removePlayerEntry(p)

    local h = Instance.new("Highlight")
    h.Name = "VexedPlayerOutline"
    h.Adornee = char
    h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    h.FillTransparency = 1
    h.OutlineTransparency = 0
    h.Parent = AdornerParent

    local tag = Instance.new("BillboardGui")
    tag.Name = "VexedPlayerTag"
    tag.Adornee = head
    tag.AlwaysOnTop = true
    tag.MaxDistance = 10000
    tag.Size = UDim2.fromOffset(240, 24)
    tag.StudsOffset = Vector3.new(0, 2.85, 0)
    tag.Parent = AdornerParent

    local text = Instance.new("TextLabel")
    text.Name = "Text"
    text.BackgroundTransparency = 1
    text.Size = UDim2.fromScale(1,1)
    text.Font = Enum.Font.GothamSemibold
    text.TextSize = 12
    text.TextStrokeTransparency = 0.42
    text.TextStrokeColor3 = Color3.new(0,0,0)
    text.Parent = tag

    S.PlayerEntries[p] = {
        Character=char,
        Humanoid=hum,
        Root=root,
        Head=head,
        Highlight=h,
        Tag=tag,
        Text=text,
    }
end

local function schedulePlayer(p)
    if not p or p == LP or S.PlayerPending[p] then return end
    S.PlayerPending[p] = true
    task.spawn(function()
        for _=1,40 do
            if not S.Running or not p.Parent then break end
            ensurePlayerEntry(p)
            if S.PlayerEntries[p] then break end
            task.wait(0.15)
        end
        S.PlayerPending[p] = nil
    end)
end

local function signatureFor(obj)
    local parts = {}
    local cur = obj
    for _=1,5 do
        if not cur or cur == Workspace then break end
        parts[#parts+1] = safeLower(cur.Name)
        local ok,attrs = pcall(cur.GetAttributes, cur)
        if ok and type(attrs) == "table" then
            for k,v in pairs(attrs) do
                local lk = safeLower(k)
                if lk:find("item",1,true) or lk:find("type",1,true) or lk:find("kind",1,true)
                    or lk:find("prefab",1,true) or lk:find("deploy",1,true)
                    or lk:find("owner",1,true) or lk:find("species",1,true) then
                    parts[#parts+1] = safeLower(v)
                end
            end
        end
        local okTags,tags = pcall(CollectionService.GetTags, CollectionService, cur)
        if okTags and type(tags) == "table" then
            for _,tag in ipairs(tags) do parts[#parts+1] = safeLower(tag) end
        end
        cur = cur.Parent
    end
    return table.concat(parts, " ")
end

local animalTokens = {"horse","cow","wolf","boar","deer","bear","goat","sheep","pig","chicken"}
local function classify(obj)
    if not obj or not obj.Parent or not obj:IsDescendantOf(Workspace) then return nil end
    local sig = signatureFor(obj)
    local direct = safeLower(obj.Name)
    local parent = obj.Parent and safeLower(obj.Parent.Name) or ""
    local grand = obj.Parent and obj.Parent.Parent and safeLower(obj.Parent.Parent.Name) or ""
    local localSig = direct.." "..parent.." "..grand

    if sig:find("sleepingbag",1,true) or sig:find("sleeping bag",1,true) then
        return "SleepingBags"
    end
    if localSig:find("airdrop",1,true) or localSig:find("air drop",1,true)
        or direct=="airmark" or direct=="beacon" and parent:find("airdrop",1,true)
        or direct=="chute" and parent:find("airdrop",1,true) then
        return "AirDrops"
    end
    if sig:find("raider",1,true) or sig:find("zombiechief",1,true)
        or sig:find("zombieforeman",1,true) or sig:find("elite",1,true)
        or sig:find("colossus",1,true) or sig:find("lamplighter",1,true) then
        return "Raiders"
    end
    if sig:find("zombie_spear",1,true) or sig:find("zombie",1,true) then
        return "Zombies"
    end
    for _,token in ipairs(animalTokens) do
        if sig:find(token,1,true) then return "Animals" end
    end
    if direct=="safemilitary" or localSig:find("safe military",1,true)
        or parent=="safes" and direct:find("safe",1,true) then
        return "Safes"
    end
    if sig:find("supplycrate",1,true) or sig:find("supply crate",1,true)
        or sig:find("lootbag",1,true) or sig:find("loot bag",1,true)
        or sig:find("crate",1,true) or sig:find("groundloot",1,true) then
        return "Loot"
    end
    if sig:find("ore",1,true) or sig:find("deposit",1,true)
        or sig:find("resource node",1,true) or sig:find("resource_node",1,true)
        or direct:find("node",1,true) and (direct:find("copper",1,true) or direct:find("gold",1,true)
        or direct:find("sulfur",1,true) or direct:find("titanium",1,true) or direct:find("tungsten",1,true)
        or direct:find("froststone",1,true) or direct:find("sunstone",1,true) or direct:find("emberite",1,true)
        or direct:find("coal",1,true) or direct:find("metal",1,true) or direct:find("bogiron",1,true)) then
        return "Resources"
    end
    if localSig:find("vehicle",1,true) or localSig:find("truck",1,true)
        or localSig:find("boat",1,true) or direct:find("car",1,true) then
        return "Vehicles"
    end
    if localSig:find("projectile",1,true) or localSig:find("arrow",1,true) or localSig:find("crossbowbolt",1,true) then
        return "Projectiles"
    end
    if direct:find("wall",1,true) or direct:find("fence",1,true)
        or direct:find("buildpiece",1,true) or parent:find("construct",1,true) then
        return "Structures"
    end
    return nil
end

local function nearestRenderableAncestor(obj)
    local cur = obj
    for _=1,5 do
        if not cur or cur == Workspace then break end
        if cur:IsA("Model") and rootPart(cur) then return cur end
        cur = cur.Parent
    end
    if obj:IsA("BasePart") then return obj end
    return nil
end

local function resolveWorldTarget(obj)
    local cur = obj
    for _=1,5 do
        if not cur or cur == Workspace then break end
        local cat = classify(cur)
        if cat then
            local target = nearestRenderableAncestor(cur) or nearestRenderableAncestor(obj)
            if target then return target,cat end
        end
        cur = cur.Parent
    end
    local cat = classify(obj)
    if cat then
        local target = nearestRenderableAncestor(obj)
        if target then return target,cat end
    end
    return nil
end

local function ownerInfo(obj)
    local cur = obj
    for _=1,5 do
        if not cur or cur == Workspace then break end
        local attrsOk,attrs = pcall(cur.GetAttributes, cur)
        if attrsOk and type(attrs) == "table" then
            for _,key in ipairs({"OwnerName","Owner","PlacedBy","PlayerName","Username","CreatorName"}) do
                local v = attrs[key]
                if v ~= nil and tostring(v) ~= "" then
                    return safeText(v), nil
                end
            end
            for _,key in ipairs({"OwnerUserId","OwnerId","UserId","PlayerId","PlacedByUserId"}) do
                local id = tonumber(attrs[key])
                if id and id > 0 then
                    local p = Players:GetPlayerByUserId(id)
                    return p and p.Name or ("uid "..math.floor(id)), id
                end
            end
        end
        for _,child in ipairs(cur:GetChildren()) do
            if child:IsA("StringValue") and (child.Name=="Owner" or child.Name=="PlacedBy" or child.Name=="OwnerName") then
                if child.Value ~= "" then return safeText(child.Value),nil end
            elseif child:IsA("IntValue") and (child.Name=="OwnerId" or child.Name=="OwnerUserId" or child.Name=="UserId") then
                local id = tonumber(child.Value)
                if id and id > 0 then
                    local p = Players:GetPlayerByUserId(id)
                    return p and p.Name or ("uid "..math.floor(id)),id
                end
            end
        end
        cur = cur.Parent
    end
    return nil,nil
end

local function removeWorldEntry(obj)
    local e = S.WorldEntries[obj]
    if not e then return end
    S.WorldEntries[obj] = nil
    if e.Highlight then pcall(e.Highlight.Destroy, e.Highlight) end
    if e.Tag then pcall(e.Tag.Destroy, e.Tag) end
end

local function createWorldEntry(obj, category)
    if not S.Running or not obj or not obj.Parent or not Settings.Categories[category] then return end
    local part = rootPart(obj)
    if not part then return end

    local old = S.WorldEntries[obj]
    if old then
        old.Category = category
        old.Part = part
        return
    end

    local cfg = CATEGORY[category]
    if not cfg then return end

    local h = Instance.new("Highlight")
    h.Name = "VexedWorldOutline"
    h.Adornee = obj
    h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    h.FillTransparency = 1
    h.OutlineTransparency = 1
    h.OutlineColor = cfg.color
    h.Enabled = false
    h.Parent = AdornerParent

    local tag = Instance.new("BillboardGui")
    tag.Name = "VexedWorldTag"
    tag.Adornee = part
    tag.AlwaysOnTop = true
    tag.MaxDistance = 10000
    tag.Size = UDim2.fromOffset(220,24)
    tag.StudsOffset = Vector3.new(0,2.5,0)
    tag.Enabled = false
    tag.Parent = AdornerParent

    local text = Instance.new("TextLabel")
    text.Name = "Text"
    text.BackgroundTransparency = 1
    text.Size = UDim2.fromScale(1,1)
    text.Font = Enum.Font.GothamSemibold
    text.TextSize = 11
    text.TextStrokeTransparency = 0.45
    text.TextStrokeColor3 = Color3.new(0,0,0)
    text.TextColor3 = cfg.color
    text.Parent = tag

    S.WorldEntries[obj] = {
        Object=obj,
        Part=part,
        Category=category,
        Highlight=h,
        Tag=tag,
        Text=text,
        LastOwnerCheck=0,
        OwnerName=nil,
        OwnerId=nil,
    }
end

local function scanCategory(category)
    S.ScanGeneration[category] = (S.ScanGeneration[category] or 0) + 1
    local generation = S.ScanGeneration[category]
    task.spawn(function()
        local list = Workspace:GetDescendants()
        for i,obj in ipairs(list) do
            if not S.Running or S.ScanGeneration[category] ~= generation or not Settings.Categories[category] then return end
            local target,cat = resolveWorldTarget(obj)
            if target and cat == category then createWorldEntry(target,cat) end
            if i % 180 == 0 then task.wait() end
        end
    end)
end

local function clearCategory(category)
    S.ScanGeneration[category] = (S.ScanGeneration[category] or 0) + 1
    local doomed = {}
    for obj,e in pairs(S.WorldEntries) do
        if e.Category == category then doomed[#doomed+1] = obj end
    end
    for _,obj in ipairs(doomed) do removeWorldEntry(obj) end
end

local fullScanGeneration = 0
local function refreshAllCategories()
    fullScanGeneration = fullScanGeneration + 1
    local generation = fullScanGeneration

    for category,on in pairs(Settings.Categories) do
        if not on then clearCategory(category) end
    end

    task.spawn(function()
        local list = Workspace:GetDescendants()
        for i,obj in ipairs(list) do
            if not S.Running or generation ~= fullScanGeneration then return end
            local target,category = resolveWorldTarget(obj)
            if target and category and Settings.Categories[category] then
                createWorldEntry(target,category)
            end
            if i % 180 == 0 then task.wait() end
        end
    end)
end

local function isOwnSleepingBag(entry)
    if entry.Category ~= "SleepingBags" or not Settings.OtherSleepingBagsOnly then return false end
    local name,id = entry.OwnerName,entry.OwnerId
    if id and id == LP.UserId then return true end
    if name and safeLower(name) == safeLower(LP.Name) then return true end
    if name and safeLower(name) == safeLower(LP.DisplayName) then return true end
    return false
end

local function updatePlayers()
    for _,p in ipairs(Players:GetPlayers()) do
        if p ~= LP then
            local e = S.PlayerEntries[p]
            if not e or e.Character ~= p.Character or not e.Highlight or not e.Highlight.Parent or not e.Tag or not e.Tag.Parent then
                schedulePlayer(p)
            end
        end
    end

    local me = localRoot()
    for p,e in pairs(S.PlayerEntries) do
        if not p.Parent or not e.Character or not e.Character.Parent then
            removePlayerEntry(p)
        else
            local hum,root,head = getCharacterParts(e.Character)
            if not hum or not root or not head then
                removePlayerEntry(p)
                schedulePlayer(p)
            else
                e.Humanoid,e.Root,e.Head = hum,root,head
                if e.Highlight.Adornee ~= e.Character then e.Highlight.Adornee = e.Character end
                if e.Tag.Adornee ~= head then e.Tag.Adornee = head end

                local distance = me and (me.Position-root.Position).Magnitude or math.huge
                local visible = Settings.PlayerESP and distance <= Settings.PlayerMaxDistance
                local tagVisible = visible and Settings.PlayerNames and distance <= Settings.PlayerTagDistance
                local colour = relationColour(p)
                e.Highlight.Enabled = visible
                e.Highlight.OutlineColor = colour
                e.Highlight.FillTransparency = 1
                local fade = Settings.PlayerFade and math.clamp(distance / math.max(Settings.PlayerMaxDistance,1),0,1) or 0
                e.Highlight.OutlineTransparency = visible and (0.05 + fade*0.45) or 1
                e.Tag.Enabled = tagVisible

                if tagVisible then
                    e.Text.TextColor3 = colour
                    e.Text.TextTransparency = Settings.PlayerFade and math.clamp(fade*0.35,0,0.35) or 0
                    e.Text.TextStrokeTransparency = 0.42 + (Settings.PlayerFade and fade*0.25 or 0)
                    local name = p.DisplayName ~= p.Name and (p.DisplayName.."  @"..p.Name) or p.Name
                    local pieces = {name}
                    if Settings.PlayerDistance then pieces[#pieces+1] = string.format("%.0f",distance) end
                    if Settings.PlayerHealth then pieces[#pieces+1] = string.format("%.0fHP",hum.Health) end
                    e.Text.Text = table.concat(pieces,"  ·  ")
                end
            end
        end
    end
end

local RESOURCE_NAMES={
    {"tungsten","TUNGSTEN"},{"titanium","TITANIUM"},{"froststone","FROSTSTONE"},
    {"sunstone","SUNSTONE"},{"emberite","EMBERITE"},{"sulfur","SULFUR"},
    {"gold","GOLD"},{"bogiron","BOG IRON"},{"copper","COPPER"},{"coal","COAL"},{"metal","METAL"},
}
local RARE_RESOURCE={TUNGSTEN=true,TITANIUM=true,FROSTSTONE=true,SUNSTONE=true,EMBERITE=true,GOLD=true}

local function resourceName(obj)
    local sig=signatureFor(obj)
    for _,pair in ipairs(RESOURCE_NAMES) do
        if sig:find(pair[1],1,true) then return pair[2] end
    end
    return "RESOURCE"
end

local function worldLabel(e)
    if e.Category=="SleepingBags" then return "SLEEPING BAG" end
    if e.Category=="Resources" then
        e.ResourceName=e.ResourceName or resourceName(e.Object)
        return e.ResourceName
    end
    if e.Category=="AirDrops" then return "AIR DROP" end
    if e.Category=="Safes" then return "SAFE" end
    if e.Category=="Raiders" then return safeText(e.Object.Name:upper(),28) end
    local cfg=CATEGORY[e.Category]
    return cfg and cfg.label or e.Category
end

local WORLD_OUTLINE_LIMIT = 24
local WORLD_TAG_LIMIT = 30

local function screenPoint(e)
    local camera=Workspace.CurrentCamera
    if not camera or not e.Part then return nil end
    local pos,onScreen=camera:WorldToViewportPoint(e.Part.Position)
    if not onScreen or pos.Z<=0 then return nil end
    return Vector2.new(pos.X,pos.Y)
end

local function tagSlotFree(point,occupied,important)
    if not Settings.SmartDeclutter or not point then return true end
    local radius=important and 44 or 68
    for _,other in ipairs(occupied) do
        if (other-point).Magnitude<radius then return false end
    end
    return true
end

local function updateWorld()
    local now = os.clock()
    local candidates = {}
    local counts = {}
    for obj,e in pairs(S.WorldEntries) do
        if not obj.Parent or not e.Part or not e.Part.Parent then
            removeWorldEntry(obj)
        else
            if e.Category == "SleepingBags" and now - e.LastOwnerCheck > 2 then
                e.LastOwnerCheck = now
                e.OwnerName,e.OwnerId = ownerInfo(obj)
            end

            local cfg=CATEGORY[e.Category]
            local distance = distanceFromLocal(obj)
            local outlineLimit=math.min(Settings.WorldDistance,(cfg and cfg.outlineDistance) or Settings.WorldDistance)
            local enabled = Settings.WorldESP and Settings.Categories[e.Category] and distance <= outlineLimit
            if enabled and isOwnSleepingBag(e) then enabled = false end
            if enabled and e.Category=="Resources" and Settings.RareResourcesOnly then
                e.ResourceName=e.ResourceName or resourceName(e.Object)
                enabled=RARE_RESOURCE[e.ResourceName]==true
            end

            e.Distance = distance
            e.Eligible = enabled
            e.Highlight.Enabled = false
            e.Highlight.OutlineTransparency = 1
            e.Tag.Enabled = false

            if enabled then
                counts[e.Category] = (counts[e.Category] or 0) + 1
                candidates[#candidates+1] = e
            end
        end
    end
    S.Counts = counts

    table.sort(candidates,function(a,b)
        local pa = (CATEGORY[a.Category] and CATEGORY[a.Category].priority or 0)
        local pb = (CATEGORY[b.Category] and CATEGORY[b.Category].priority or 0)
        if pa ~= pb then return pa > pb end
        return (a.Distance or math.huge) < (b.Distance or math.huge)
    end)

    local tags,outlines=0,0
    local perCategory={}
    local occupied={}
    for _,e in ipairs(candidates) do
        local cfg = CATEGORY[e.Category]
        local used=perCategory[e.Category] or 0
        local cap=(cfg and cfg.cap) or 8
        local important=e.Category=="SleepingBags" or e.Category=="AirDrops" or e.Category=="Raiders"
        local tagLimit=math.min(Settings.WorldDistance,(cfg and cfg.tagDistance) or Settings.WorldDistance)
        local point=screenPoint(e)

        if Settings.WorldTags and tags<WORLD_TAG_LIMIT and used<cap and e.Distance<=tagLimit
            and tagSlotFree(point,occupied,important) then
            tags=tags+1
            perCategory[e.Category]=used+1
            if point then occupied[#occupied+1]=point end
            e.Tag.Enabled=true
            local fade=Settings.FadeDistantESP and math.clamp(e.Distance/math.max(tagLimit,1),0,1) or 0
            e.Text.TextTransparency=0.02+fade*0.48
            e.Text.TextStrokeTransparency=0.45+fade*0.30
            e.Text.TextSize=e.Distance>(tagLimit*0.65) and 10 or 11
            local label=worldLabel(e)
            if e.OwnerName then label=label.." · "..e.OwnerName end
            e.Text.Text=string.format("%s  ·  %.0f",label,e.Distance or 0)
        end

        if Settings.WorldOutlines and outlines<WORLD_OUTLINE_LIMIT then
            outlines=outlines+1
            e.Highlight.Enabled=true
            local outlineLimit=math.min(Settings.WorldDistance,(cfg and cfg.outlineDistance) or Settings.WorldDistance)
            local fade=Settings.FadeDistantESP and math.clamp(e.Distance/math.max(outlineLimit,1),0,1) or 0
            e.Highlight.OutlineTransparency=0.02+fade*0.50
        end
    end
end

local function findPath(root, names)
    local cur = root
    for _,name in ipairs(names) do
        if not cur then return nil end
        cur = cur:FindFirstChild(name)
    end
    return cur
end

local NativeShuffle = nil
local function findShuffle()
    local hud = PG:FindFirstChild("Hud")
    if not hud then return nil end
    for _,obj in ipairs(hud:GetDescendants()) do
        if obj:IsA("TextLabel") and type(obj.Text) == "string" and obj.Text:match("^SHUFFLE%s+%d+:%d+") then
            return obj
        end
    end
    return nil
end

local function vitalValue(name)
    local hud = PG:FindFirstChild("Hud")
    if not hud then return "--" end
    local value = findPath(hud,{"Root","HudRoot","Safe","Vitals","Vitals",name,"Value"})
    if value and value:IsA("TextLabel") then return value.Text end
    return "--"
end

local function getShuffleText()
    if not NativeShuffle or not NativeShuffle.Parent then NativeShuffle = findShuffle() end
    return NativeShuffle and NativeShuffle.Text or "SHUFFLE --:--"
end

local NativeNight=nil
local function getNightText()
    if not NativeNight or not NativeNight.Parent then
        local hud=PG:FindFirstChild("Hud")
        NativeNight=nil
        if hud then
            for _,obj in ipairs(hud:GetDescendants()) do
                if obj:IsA("TextLabel") and type(obj.Text)=="string"
                    and (obj.Text:match("^NIGHT%s") or obj.Text:match("^DAWN%s")) then
                    NativeNight=obj break
                end
            end
        end
    end
    return NativeNight and NativeNight.Text or "DAY/NIGHT --"
end

local function parseNumber(v)
    if type(v)~="string" then return tonumber(v) end
    return tonumber(v:match("[-%d%.]+"))
end

local function shuffleSeconds(text)
    local m,sec=tostring(text):match("SHUFFLE%s+(%d+):(%d+)")
    if not m then return nil end
    return tonumber(m)*60+tonumber(sec)
end

-- UI -------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "VexedWallsHubV2"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = 1500
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = OverlayParent
S.UI.Gui = gui

local modal = Instance.new("TextButton")
modal.Name = "Modal"
modal.BackgroundTransparency = 1
modal.Text = ""
modal.Size = UDim2.fromScale(1,1)
modal.Position = UDim2.fromScale(0,0)
modal.AutoButtonColor = false
modal.Active = true
modal.Modal = true
modal.Visible = false
modal.ZIndex = 1
modal.Parent = gui
S.UI.Modal = modal

local main = Instance.new("Frame")
main.Name = "Main"
main.Size = UDim2.fromOffset(445, 475)
main.Position = UDim2.new(0,Settings.WindowX,0.5,Settings.WindowY)
main.BackgroundColor3 = PALETTE.bg
main.BackgroundTransparency = 0.02
main.BorderSizePixel = 0
main.Visible = false
main.Active = true
main.ZIndex = 10
main.Parent = gui
rounded(main,11)
stroked(main,0.5)
S.UI.Main = main

local chip = Instance.new("TextLabel")
chip.Name = "QuickStatus"
chip.AnchorPoint = Vector2.new(0.5,0)
chip.Position = UDim2.new(0.5,0,0,16)
chip.Size = UDim2.fromOffset(360,28)
chip.BackgroundColor3 = PALETTE.bg
chip.BackgroundTransparency = 0.08
chip.BorderSizePixel = 0
chip.Font = Enum.Font.GothamBold
chip.TextSize = 10
chip.TextColor3 = Color3.fromRGB(220,208,180)
chip.Text = "WORLD ESP "..(Settings.WorldESP and "ON" or "OFF").."  ·  SHUFFLE --:--"
chip.Visible = Settings.StatusChip
chip.ZIndex = 8
chip.Parent = gui
rounded(chip,8)
stroked(chip,0.7)
S.UI.Chip = chip

local header = Instance.new("Frame")
header.BackgroundTransparency = 1
header.Position = UDim2.fromOffset(14,10)
header.Size = UDim2.new(1,-28,0,45)
header.ZIndex = 11
header.Parent = main

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Size = UDim2.new(1,-34,0,23)
title.Font = Enum.Font.GothamBold
title.TextSize = 15
title.TextColor3 = PALETTE.text
title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = "VEXED · WALLS  v"..VERSION
title.ZIndex = 12
title.Parent = header

local subtitle = Instance.new("TextLabel")
subtitle.BackgroundTransparency = 1
subtitle.Position = UDim2.fromOffset(0,23)
subtitle.Size = UDim2.new(1,-34,0,18)
subtitle.Font = Enum.Font.Gotham
subtitle.TextSize = 10
subtitle.TextColor3 = PALETTE.muted
subtitle.TextXAlignment = Enum.TextXAlignment.Left
subtitle.Text = "Right Shift / ` menu  ·  Z world ESP  ·  Player ESP independent"
subtitle.ZIndex = 12
subtitle.Parent = header

local close = Instance.new("TextButton")
close.BackgroundTransparency = 1
close.Size = UDim2.fromOffset(28,28)
close.Position = UDim2.new(1,-28,0,0)
close.Font = Enum.Font.GothamBold
close.TextSize = 18
close.TextColor3 = PALETTE.muted
close.Text = "×"
close.ZIndex = 13
close.Parent = header

local sidebar = Instance.new("Frame")
sidebar.BackgroundTransparency = 1
sidebar.Position = UDim2.fromOffset(12,65)
sidebar.Size = UDim2.fromOffset(104,396)
sidebar.ZIndex = 11
sidebar.Parent = main

local sideList = Instance.new("UIListLayout")
sideList.Padding = UDim.new(0,7)
sideList.Parent = sidebar

local contentHost = Instance.new("Frame")
contentHost.BackgroundColor3 = PALETTE.panel
contentHost.BorderSizePixel = 0
contentHost.Position = UDim2.fromOffset(124,65)
contentHost.Size = UDim2.new(1,-136,1,-79)
contentHost.ZIndex = 11
contentHost.Parent = main
rounded(contentHost,9)

local tabs = {}
local tabButtons = {}
local activeTab = nil

local function createTab(name)
    local page = Instance.new("ScrollingFrame")
    page.Name = name
    page.BackgroundTransparency = 1
    page.BorderSizePixel = 0
    page.Size = UDim2.fromScale(1,1)
    page.ScrollBarThickness = 3
    page.ScrollBarImageColor3 = PALETTE.line
    page.CanvasSize = UDim2.new()
    page.AutomaticCanvasSize = Enum.AutomaticSize.Y
    page.Visible = false
    page.ZIndex = 12
    page.Parent = contentHost

    local pad = Instance.new("UIPadding")
    pad.PaddingLeft = UDim.new(0,10)
    pad.PaddingRight = UDim.new(0,10)
    pad.PaddingTop = UDim.new(0,10)
    pad.PaddingBottom = UDim.new(0,10)
    pad.Parent = page

    local list = Instance.new("UIListLayout")
    list.Padding = UDim.new(0,7)
    list.SortOrder = Enum.SortOrder.LayoutOrder
    list.Parent = page

    local button = Instance.new("TextButton")
    button.Size = UDim2.new(1,0,0,34)
    button.BackgroundColor3 = PALETTE.panel
    button.BorderSizePixel = 0
    button.Font = Enum.Font.GothamMedium
    button.TextSize = 11
    button.TextColor3 = PALETTE.muted
    button.Text = name
    button.ZIndex = 12
    button.Parent = sidebar
    rounded(button,7)

    tabs[name] = page
    tabButtons[name] = button
    return page,button
end

local function selectTab(name)
    if not tabs[name] then name="Visuals" end
    activeTab = name
    Settings.LastTab=name
    for n,page in pairs(tabs) do
        page.Visible = n == name
        local b = tabButtons[n]
        if b then
            b.BackgroundColor3 = n == name and PALETTE.panel3 or PALETTE.panel
            b.TextColor3 = n == name and PALETTE.text or PALETTE.muted
        end
    end
end

local Visuals,visualButton = createTab("Visuals")
local World,worldButton = createTab("World ESP")
local Utility,utilityButton = createTab("Utility")
local Info,infoButton = createTab("Status")

for name,b in pairs(tabButtons) do
    connect(b.MouseButton1Click,function() selectTab(name) end)
end

local function section(page,text)
    local label = Instance.new("TextLabel")
    label.BackgroundTransparency = 1
    label.Size = UDim2.new(1,0,0,20)
    label.Font = Enum.Font.GothamBold
    label.TextSize = 11
    label.TextColor3 = PALETTE.muted
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Text = string.upper(text)
    label.ZIndex = 13
    label.Parent = page
    return label
end

local function rowBase(page,height)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1,0,0,height or 36)
    row.BackgroundColor3 = PALETTE.panel2
    row.BorderSizePixel = 0
    row.ZIndex = 13
    row.Parent = page
    rounded(row,7)
    return row
end

local function toggleRow(page,label,getter,setter,onChange)
    local row = rowBase(page,36)
    local text = Instance.new("TextLabel")
    text.BackgroundTransparency = 1
    text.Position = UDim2.fromOffset(10,0)
    text.Size = UDim2.new(1,-78,1,0)
    text.Font = Enum.Font.GothamMedium
    text.TextSize = 11
    text.TextColor3 = PALETTE.text
    text.TextXAlignment = Enum.TextXAlignment.Left
    text.Text = label
    text.ZIndex = 14
    text.Parent = row

    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(54,24)
    b.Position = UDim2.new(1,-62,0.5,-12)
    b.BackgroundColor3 = PALETTE.panel3
    b.BorderSizePixel = 0
    b.Font = Enum.Font.GothamBold
    b.TextSize = 10
    b.ZIndex = 14
    b.Parent = row
    rounded(b,6)

    local function paint()
        local on = getter()
        b.Text = on and "ON" or "OFF"
        b.TextColor3 = on and PALETTE.on or PALETTE.off
    end
    connect(b.MouseButton1Click,function()
        setter(not getter())
        paint()
        saveSettings()
        if onChange then onChange() end
    end)
    paint()
    return row,paint
end

local function stepRow(page,label,getter,setter,step,minv,maxv,suffix)
    local row = rowBase(page,38)
    local text = Instance.new("TextLabel")
    text.BackgroundTransparency = 1
    text.Position = UDim2.fromOffset(10,0)
    text.Size = UDim2.new(1,-122,1,0)
    text.Font = Enum.Font.GothamMedium
    text.TextSize = 11
    text.TextColor3 = PALETTE.text
    text.TextXAlignment = Enum.TextXAlignment.Left
    text.ZIndex = 14
    text.Parent = row

    local minus = Instance.new("TextButton")
    minus.Size = UDim2.fromOffset(32,24)
    minus.Position = UDim2.new(1,-106,0.5,-12)
    minus.BackgroundColor3 = PALETTE.panel3
    minus.TextColor3 = PALETTE.text
    minus.Font = Enum.Font.GothamBold
    minus.TextSize = 13
    minus.Text = "−"
    minus.BorderSizePixel = 0
    minus.ZIndex = 14
    minus.Parent = row
    rounded(minus,6)

    local plus = minus:Clone()
    plus.Position = UDim2.new(1,-38,0.5,-12)
    plus.Text = "+"
    plus.Parent = row

    local value = Instance.new("TextLabel")
    value.BackgroundTransparency = 1
    value.Size = UDim2.fromOffset(34,24)
    value.Position = UDim2.new(1,-72,0.5,-12)
    value.Font = Enum.Font.GothamBold
    value.TextSize = 10
    value.TextColor3 = PALETTE.accent
    value.ZIndex = 14
    value.Parent = row

    local function paint()
        text.Text = label
        value.Text = tostring(math.floor(getter()))..(suffix or "")
    end
    connect(minus.MouseButton1Click,function()
        setter(math.max(minv,getter()-step))
        paint()
        saveSettings()
    end)
    connect(plus.MouseButton1Click,function()
        setter(math.min(maxv,getter()+step))
        paint()
        saveSettings()
    end)
    paint()
    return row,paint
end

local function actionRow(page,label,action)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1,0,0,36)
    b.BackgroundColor3 = PALETTE.panel2
    b.BorderSizePixel = 0
    b.Font = Enum.Font.GothamMedium
    b.TextSize = 11
    b.TextColor3 = PALETTE.text
    b.Text = label
    b.ZIndex = 13
    b.Parent = page
    rounded(b,7)
    connect(b.MouseButton1Click,action)
    return b
end

section(Visuals,"Player ESP")
toggleRow(Visuals,"Player outlines",function() return Settings.PlayerESP end,function(v) Settings.PlayerESP=v end)
toggleRow(Visuals,"Name tags",function() return Settings.PlayerNames end,function(v) Settings.PlayerNames=v end)
toggleRow(Visuals,"Show distance",function() return Settings.PlayerDistance end,function(v) Settings.PlayerDistance=v end)
toggleRow(Visuals,"Show health",function() return Settings.PlayerHealth end,function(v) Settings.PlayerHealth=v end)
toggleRow(Visuals,"Fade distant player ESP",function() return Settings.PlayerFade end,function(v) Settings.PlayerFade=v end)
toggleRow(Visuals,"Faction-aware colours",function() return Settings.PlayerFactionAware end,function(v) Settings.PlayerFactionAware=v end)
stepRow(Visuals,"Player max distance",function() return Settings.PlayerMaxDistance end,function(v) Settings.PlayerMaxDistance=v end,500,500,10000,"")
stepRow(Visuals,"Player tag distance",function() return Settings.PlayerTagDistance end,function(v) Settings.PlayerTagDistance=v end,250,250,5000,"")

section(Visuals,"World master")
local _,paintWorldMaster = toggleRow(Visuals,"World ESP  [Z]",function() return Settings.WorldESP end,function(v) Settings.WorldESP=v end)
toggleRow(Visuals,"World outlines",function() return Settings.WorldOutlines end,function(v) Settings.WorldOutlines=v end)
toggleRow(Visuals,"World tags",function() return Settings.WorldTags end,function(v) Settings.WorldTags=v end)
toggleRow(Visuals,"Smart declutter",function() return Settings.SmartDeclutter end,function(v) Settings.SmartDeclutter=v end)
toggleRow(Visuals,"Fade distant world ESP",function() return Settings.FadeDistantESP end,function(v) Settings.FadeDistantESP=v end)
toggleRow(Visuals,"Top status chip",function() return Settings.StatusChip end,function(v) Settings.StatusChip=v; chip.Visible=v end)
stepRow(Visuals,"World max distance",function() return Settings.WorldDistance end,function(v) Settings.WorldDistance=v end,250,250,5000,"")

section(World,"Categories")
local drop = rowBase(World,38)
local dropText = Instance.new("TextLabel")
dropText.BackgroundTransparency = 1
dropText.Position = UDim2.fromOffset(10,0)
dropText.Size = UDim2.new(1,-44,1,0)
dropText.Font = Enum.Font.GothamMedium
dropText.TextSize = 11
dropText.TextColor3 = PALETTE.text
dropText.TextXAlignment = Enum.TextXAlignment.Left
dropText.Text = "World ESP categories"
dropText.ZIndex = 14
dropText.Parent = drop
local dropButton = Instance.new("TextButton")
dropButton.Size = UDim2.fromOffset(34,28)
dropButton.Position = UDim2.new(1,-38,0.5,-14)
dropButton.BackgroundTransparency = 1
dropButton.Font = Enum.Font.GothamBold
dropButton.TextSize = 14
dropButton.TextColor3 = PALETTE.muted
dropButton.Text = "▼"
dropButton.ZIndex = 14
dropButton.Parent = drop

local categoryBox = Instance.new("Frame")
categoryBox.Size = UDim2.new(1,0,0,0)
categoryBox.BackgroundTransparency = 1
categoryBox.ClipsDescendants = true
categoryBox.ZIndex = 13
categoryBox.Parent = World
local categoryList = Instance.new("UIListLayout")
categoryList.Padding = UDim.new(0,5)
categoryList.Parent = categoryBox

local categoryOpen = false
local categoryPainters = {}
local function setCategoryOpen(open)
    categoryOpen = open == true
    categoryBox.Size = UDim2.new(1,0,0,categoryOpen and (11*32 + 10*5) or 0)
    dropButton.Text = categoryOpen and "▲" or "▼"
end
connect(dropButton.MouseButton1Click,function() setCategoryOpen(not categoryOpen) end)
connect(drop.InputBegan,function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then setCategoryOpen(not categoryOpen) end
end)

for _,category in ipairs({"SleepingBags","Zombies","Raiders","Animals","AirDrops","Loot","Resources","Safes","Structures","Vehicles","Projectiles"}) do
    local cfg = CATEGORY[category]
    local row = rowBase(categoryBox,32)
    row.BackgroundColor3 = PALETTE.panel3

    local label = Instance.new("TextLabel")
    label.BackgroundTransparency = 1
    label.Position = UDim2.fromOffset(10,0)
    label.Size = UDim2.new(1,-72,1,0)
    label.Font = Enum.Font.Gotham
    label.TextSize = 10
    label.TextColor3 = cfg.color
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Text = cfg.label
    label.ZIndex = 15
    label.Parent = row

    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(50,22)
    b.Position = UDim2.new(1,-58,0.5,-11)
    b.BackgroundColor3 = PALETTE.panel2
    b.BorderSizePixel = 0
    b.Font = Enum.Font.GothamBold
    b.TextSize = 9
    b.ZIndex = 15
    b.Parent = row
    rounded(b,5)

    local function paint()
        local on = Settings.Categories[category]
        b.Text = on and "ON" or "OFF"
        b.TextColor3 = on and cfg.color or PALETTE.off
    end
    connect(b.MouseButton1Click,function()
        Settings.Categories[category] = not Settings.Categories[category]
        paint()
        saveSettings()
        if Settings.Categories[category] then scanCategory(category) else clearCategory(category) end
    end)
    categoryPainters[category] = paint
    paint()
end

toggleRow(World,"Sleeping bags: hide mine when owner known",
    function() return Settings.OtherSleepingBagsOnly end,
    function(v) Settings.OtherSleepingBagsOnly=v end)
toggleRow(World,"Resources: rare only",
    function() return Settings.RareResourcesOnly end,
    function(v) Settings.RareResourcesOnly=v end)

stepRow(World,"World max distance",function() return Settings.WorldDistance end,function(v) Settings.WorldDistance=v end,250,250,5000,"")

local function applyWorldPreset(name)
    local presets={
        Minimal={SleepingBags=true,Zombies=false,Raiders=true,Animals=false,AirDrops=true,Loot=false,Resources=false,Safes=false,Structures=false,Vehicles=false,Projectiles=false},
        Explore={SleepingBags=true,Zombies=true,Raiders=true,Animals=false,AirDrops=true,Loot=true,Resources=true,Safes=true,Structures=false,Vehicles=true,Projectiles=false},
        Raid={SleepingBags=true,Zombies=true,Raiders=true,Animals=false,AirDrops=false,Loot=false,Resources=false,Safes=true,Structures=true,Vehicles=true,Projectiles=false},
    }
    local preset=presets[name]
    if not preset then return end
    for category,on in pairs(preset) do Settings.Categories[category]=on end
    for category,paint in pairs(categoryPainters) do if paint then paint() end end
    saveSettings()
    refreshAllCategories()
    notify("VEXED Walls",name.." ESP preset applied","preset-"..name,1)
end

actionRow(World,"Preset · Minimal",function() applyWorldPreset("Minimal") end)
actionRow(World,"Preset · Explore",function() applyWorldPreset("Explore") end)
actionRow(World,"Preset · Raid",function() applyWorldPreset("Raid") end)
actionRow(World,"Rescan enabled world ESP",refreshAllCategories)

section(Utility,"Awareness")
toggleRow(Utility,"Notifications",function() return Settings.AlertsEnabled end,function(v) Settings.AlertsEnabled=v end)
toggleRow(Utility,"Raid / intruder alerts",function() return Settings.RaidAlerts end,function(v) Settings.RaidAlerts=v end)
toggleRow(Utility,"Air drop alerts",function() return Settings.AirDropAlerts end,function(v) Settings.AirDropAlerts=v end)
toggleRow(Utility,"Survival warnings",function() return Settings.SurvivalAlerts end,function(v) Settings.SurvivalAlerts=v end)
toggleRow(Utility,"Shuffle warnings",function() return Settings.ShuffleAlerts end,function(v) Settings.ShuffleAlerts=v end)

section(Utility,"Camera")
toggleRow(Utility,"Zoom unlock",function() return Settings.ZoomUnlock end,function(v) Settings.ZoomUnlock=v end)
toggleRow(Utility,"FOV override",function() return Settings.FOVOverride end,function(v) Settings.FOVOverride=v end)
stepRow(Utility,"FOV",function() return Settings.FOVValue end,function(v) Settings.FOVValue=v end,5,60,120,"")

section(Utility,"Travel")
toggleRow(Utility,"Reload after sector teleport",function() return Settings.AutoReloadOnTeleport end,function(v) Settings.AutoReloadOnTeleport=v end)
actionRow(Utility,"Reset window position",function()
    Settings.WindowX=26
    Settings.WindowY=-238
    main.Position=UDim2.new(0,Settings.WindowX,0.5,Settings.WindowY)
    saveSettings()
end)

section(Info,"Live game state")
local shuffleLabel = rowBase(Info,38)
local shuffleText = Instance.new("TextLabel")
shuffleText.BackgroundTransparency = 1
shuffleText.Position = UDim2.fromOffset(10,0)
shuffleText.Size = UDim2.new(1,-20,1,0)
shuffleText.Font = Enum.Font.GothamBold
shuffleText.TextSize = 11
shuffleText.TextColor3 = Color3.fromRGB(220,208,180)
shuffleText.TextXAlignment = Enum.TextXAlignment.Left
shuffleText.Text = "SHUFFLE --:--"
shuffleText.ZIndex = 14
shuffleText.Parent = shuffleLabel

local vitalsRow = rowBase(Info,48)
local vitalsText = Instance.new("TextLabel")
vitalsText.BackgroundTransparency = 1
vitalsText.Position = UDim2.fromOffset(10,0)
vitalsText.Size = UDim2.new(1,-20,1,0)
vitalsText.Font = Enum.Font.GothamMedium
vitalsText.TextSize = 10
vitalsText.TextColor3 = PALETTE.text
vitalsText.TextXAlignment = Enum.TextXAlignment.Left
vitalsText.TextWrapped = true
vitalsText.Text = "HP --  ·  Hunger --  ·  Oxygen --"
vitalsText.ZIndex = 14
vitalsText.Parent = vitalsRow

local countsRow = rowBase(Info,78)
local countsText = Instance.new("TextLabel")
countsText.BackgroundTransparency = 1
countsText.Position = UDim2.fromOffset(10,4)
countsText.Size = UDim2.new(1,-20,1,-8)
countsText.Font = Enum.Font.Gotham
countsText.TextSize = 10
countsText.TextColor3 = PALETTE.muted
countsText.TextXAlignment = Enum.TextXAlignment.Left
countsText.TextYAlignment = Enum.TextYAlignment.Top
countsText.TextWrapped = true
countsText.Text = "World ESP: scanning..."
countsText.ZIndex = 14
countsText.Parent = countsRow

local diagRow = rowBase(Info,66)
local diagText = Instance.new("TextLabel")
diagText.BackgroundTransparency=1
diagText.Position=UDim2.fromOffset(10,4)
diagText.Size=UDim2.new(1,-20,1,-8)
diagText.Font=Enum.Font.Gotham
diagText.TextSize=10
diagText.TextColor3=PALETTE.muted
diagText.TextXAlignment=Enum.TextXAlignment.Left
diagText.TextYAlignment=Enum.TextYAlignment.Top
diagText.TextWrapped=true
diagText.Text="Diagnostics loading..."
diagText.ZIndex=14
diagText.Parent=diagRow

section(Info,"Controls")
local controls = rowBase(Info,78)
local controlsText = Instance.new("TextLabel")
controlsText.BackgroundTransparency = 1
controlsText.Position = UDim2.fromOffset(10,4)
controlsText.Size = UDim2.new(1,-20,1,-8)
controlsText.Font = Enum.Font.Gotham
controlsText.TextSize = 10
controlsText.TextColor3 = PALETTE.muted
controlsText.TextXAlignment = Enum.TextXAlignment.Left
controlsText.TextYAlignment = Enum.TextYAlignment.Top
controlsText.Text = "Right Shift / `  ·  toggle menu + cursor\nRight Ctrl  ·  open/focus menu\nZ  ·  toggle WORLD ESP only"
controlsText.ZIndex = 14
controlsText.Parent = controls

actionRow(Info,"Unload VEXED Walls",function()
    if S.Unload then S.Unload() end
end)

-- Dragging -------------------------------------------------------------------

do
    local dragging = false
    local dragStart = nil
    local startPos = nil

    connect(header.InputBegan,function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            dragStart = input.Position
            startPos = main.Position
        end
    end)
    connect(UIS.InputChanged,function(input)
        if dragging and input.UserInputType == Enum.UserInputType.MouseMovement and dragStart and startPos then
            local delta = input.Position - dragStart
            main.Position = UDim2.new(startPos.X.Scale,startPos.X.Offset+delta.X,startPos.Y.Scale,startPos.Y.Offset+delta.Y)
        end
    end)
    connect(UIS.InputEnded,function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            if dragging then
                Settings.WindowX=main.Position.X.Offset
                Settings.WindowY=main.Position.Y.Offset
                saveSettings()
            end
            dragging = false
        end
    end)
end

-- Cursor/menu ----------------------------------------------------------------

local restoreMouseBehavior = UIS.MouseBehavior
local restoreMouseIcon = UIS.MouseIconEnabled

local function enforceCursor()
    if S.MenuOpen then
        UIS.MouseIconEnabled = true
        UIS.MouseBehavior = Enum.MouseBehavior.Default
    end
end

local function setMenu(open)
    open = open == true
    if open and not S.MenuOpen then
        restoreMouseBehavior = UIS.MouseBehavior
        restoreMouseIcon = UIS.MouseIconEnabled
    end
    S.MenuOpen = open
    main.Visible = open
    modal.Visible = open
    if open then
        UIS.MouseIconEnabled = true
        UIS.MouseBehavior = Enum.MouseBehavior.Default
    else
        UIS.MouseIconEnabled = restoreMouseIcon
        UIS.MouseBehavior = restoreMouseBehavior
    end
end

pcall(function() RunService:UnbindFromRenderStep(CURSOR_BIND) end)
RunService:BindToRenderStep(CURSOR_BIND, Enum.RenderPriority.Input.Value + 20, enforceCursor)

connect(close.MouseButton1Click,function() setMenu(false) end)

connect(UIS.InputBegan,function(input,processed)
    if UIS:GetFocusedTextBox() then return end
    local key = input.KeyCode

    if key == Enum.KeyCode.RightShift or key == Enum.KeyCode.Backquote then
        setMenu(not S.MenuOpen)
        return
    end
    if key == Enum.KeyCode.RightControl then
        setMenu(true)
        return
    end
    if not processed and key == Enum.KeyCode.Z then
        Settings.WorldESP = not Settings.WorldESP
        paintWorldMaster()
        chip.Text = "WORLD ESP "..(Settings.WorldESP and "ON" or "OFF").."  ·  "..getShuffleText()
        saveSettings()
        pcall(function()
            StarterGui:SetCore("SendNotification",{
                Title="VEXED Walls",
                Text="World ESP "..(Settings.WorldESP and "ON" or "OFF"),
                Duration=2
            })
        end)
    end
end)

-- Passive event awareness ------------------------------------------------------

local Remotes=ReplicatedStorage:FindFirstChild("Remotes")

local function hookRemote(name,handler)
    if not Remotes then return end
    local remote=Remotes:FindFirstChild(name)
    if remote and (remote:IsA("RemoteEvent") or remote:IsA("UnreliableRemoteEvent")) then
        connect(remote.OnClientEvent,function(...)
            if S.Running then handler(...) end
        end)
    end
end

hookRemote("RaidAlert",function()
    if Settings.RaidAlerts then notify("VEXED Walls","Raid alert received","raid-alert",6) end
end)
hookRemote("IntruderAlert",function()
    if Settings.RaidAlerts then notify("VEXED Walls","Intruder alert","intruder-alert",5) end
end)
hookRemote("PieceCollapse",function()
    if Settings.RaidAlerts then notify("VEXED Walls","Nearby structure collapse","piece-collapse",4) end
end)
hookRemote("NeighbourBoom",function()
    if Settings.RaidAlerts then notify("VEXED Walls","Neighbour explosion / raid event","neighbour-boom",5) end
end)
hookRemote("Explosion",function()
    if Settings.RaidAlerts then notify("VEXED Walls","Explosion detected","explosion",3) end
end)

local initialZoomMax=LP.CameraMaxZoomDistance
local initialZoomMin=LP.CameraMinZoomDistance
local initialFov=(Workspace.CurrentCamera and Workspace.CurrentCamera.FieldOfView) or 100
local fovWasForced=false

local function applyCameraSettings()
    if Settings.ZoomUnlock then
        LP.CameraMaxZoomDistance=1000
    else
        LP.CameraMaxZoomDistance=initialZoomMax
        LP.CameraMinZoomDistance=initialZoomMin
    end
    local camera=Workspace.CurrentCamera
    if camera and Settings.FOVOverride then
        camera.FieldOfView=Settings.FOVValue
        fovWasForced=true
    elseif camera and fovWasForced then
        camera.FieldOfView=initialFov
        fovWasForced=false
    end
end

local STABLE_LOADER='loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/refs/heads/feat/walls-collector-20261212/roblox-tools/walls/walls-hub.lua"))()'
local function queueFunction()
    for _,name in ipairs({"queue_on_teleport","queueonteleport"}) do
        local fn=envFunction(name)
        if fn then return fn end
    end
    local synTable=rawget(ENV,"syn")
    if type(synTable)=="table" and type(synTable.queue_on_teleport)=="function" then
        return synTable.queue_on_teleport
    end
    return nil
end
local function armTeleportReload()
    if S.TeleportQueued or not Settings.AutoReloadOnTeleport then return end
    local q=queueFunction()
    if not q then return end
    local ok=pcall(q,'task.wait(1.5); '..STABLE_LOADER)
    if ok then S.TeleportQueued=true end
end
armTeleportReload()

-- Runtime tracking ------------------------------------------------------------

connect(Workspace.DescendantAdded,function(obj)
    task.defer(function()
        if not S.Running or not obj.Parent then return end
        local target,category = resolveWorldTarget(obj)
        if target and category and Settings.Categories[category] then
            createWorldEntry(target,category)
            if category=="AirDrops" and Settings.AirDropAlerts then
                notify("VEXED Walls","Air drop streamed nearby","airdrop-streamed",8)
            end
        end
    end)
end)

connect(Workspace.DescendantRemoving,function(obj)
    if S.WorldEntries[obj] then removeWorldEntry(obj) end
end)

local function bindPlayer(p)
    if p == LP then return end
    connect(p.CharacterAdded,function() schedulePlayer(p) end)
    connect(p.CharacterRemoving,function() removePlayerEntry(p) end)
    schedulePlayer(p)
end

connect(Players.PlayerAdded,bindPlayer)
connect(Players.PlayerRemoving,function(p)
    removePlayerEntry(p)
    S.PlayerPending[p] = nil
    S.FriendCache[p] = nil
    S.FactionCache[p] = nil
end)
for _,p in ipairs(Players:GetPlayers()) do bindPlayer(p) end

task.spawn(refreshAllCategories)

local playerAccum = 0
local worldAccum = 0
local statusAccum = 0
local fpsAccum,fpsFrames,fpsNow=0,0,0

connect(RunService.Heartbeat,function(dt)
    if not S.Running then return end
    playerAccum = playerAccum + dt
    worldAccum = worldAccum + dt
    statusAccum = statusAccum + dt
    fpsAccum=fpsAccum+dt
    fpsFrames=fpsFrames+1
    if fpsAccum>=1 then
        fpsNow=fpsFrames/math.max(fpsAccum,0.001)
        fpsAccum,fpsFrames=0,0
    end
    applyCameraSettings()
    if Settings.AutoReloadOnTeleport and not S.TeleportQueued then armTeleportReload() end

    if playerAccum >= 0.18 then
        playerAccum = 0
        updatePlayers()
    end
    if worldAccum >= 0.28 then
        worldAccum = 0
        updateWorld()
    end
    if statusAccum >= 0.5 then
        statusAccum = 0
        local shuffleNow = getShuffleText()
        local nightNow = getNightText()
        shuffleText.Text = shuffleNow.."  ·  "..nightNow
        chip.Visible=Settings.StatusChip
        chip.Text = (Settings.WorldESP and "ESP ON" or "ESP OFF").."  ·  "..shuffleNow.."  ·  "..nightNow
        local hpText,hungerText,oxygenText=vitalValue("hp"),vitalValue("hunger"),vitalValue("oxygen")
        vitalsText.Text = "HP "..hpText.."  ·  Hunger "..hungerText.."  ·  Oxygen "..oxygenText

        if Settings.SurvivalAlerts then
            local hunger=parseNumber(hungerText)
            local oxygen=parseNumber(oxygenText)
            if hunger and hunger<=25 and not S.AlertState.lowHunger then
                S.AlertState.lowHunger=true notify("VEXED Walls","Low hunger: "..tostring(hunger),"low-hunger",15)
            elseif hunger and hunger>30 then S.AlertState.lowHunger=false end
            if oxygen and oxygen<=25 and not S.AlertState.lowOxygen then
                S.AlertState.lowOxygen=true notify("VEXED Walls","Low oxygen: "..tostring(oxygen),"low-oxygen",10)
            elseif oxygen and oxygen>30 then S.AlertState.lowOxygen=false end
        end

        if Settings.ShuffleAlerts then
            local left=shuffleSeconds(shuffleNow)
            for _,mark in ipairs({600,300,60,30}) do
                if left and left<=mark and left>mark-2 and not S.ShuffleMarks[mark] then
                    S.ShuffleMarks[mark]=true
                    notify("VEXED Walls","Shuffle in "..(mark>=60 and tostring(math.floor(mark/60)).." minute"..(mark==60 and "" or "s") or tostring(mark).." seconds"),"shuffle-"..mark,10)
                end
            end
            if left and left>610 then S.ShuffleMarks={} end
        end

        local totalPlayers = math.max(0,#Players:GetPlayers()-1)
        local pieces = {"Players "..tostring(totalPlayers)}
        for _,category in ipairs({"SleepingBags","Zombies","Raiders","AirDrops","Animals","Loot","Resources","Safes","Vehicles","Projectiles"}) do
            local count = S.Counts[category] or 0
            if count > 0 then pieces[#pieces+1] = (CATEGORY[category].label..": "..count) end
        end
        countsText.Text = table.concat(pieces,"  ·  ")

        local root=localRoot()
        local hum=LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
        local cam=Workspace.CurrentCamera
        local trackedPlayers=0
        for _ in pairs(S.PlayerEntries) do trackedPlayers=trackedPlayers+1 end
        local trackedWorld=0
        for _ in pairs(S.WorldEntries) do trackedWorld=trackedWorld+1 end
        diagText.Text=string.format("Place %s  ·  FPS %.0f  ·  Players %d  ·  World %d\nWalk %.1f  ·  FOV %.1f  ·  Zoom %.0f",
            tostring(game.PlaceId),fpsNow,trackedPlayers,trackedWorld,
            hum and hum.WalkSpeed or 0,cam and cam.FieldOfView or 0,LP.CameraMaxZoomDistance)
    end
end)

selectTab(Settings.LastTab or "Visuals")

function S.Unload()
    if not S.Running then return end
    S.Running = false
    saveSettings()
    pcall(function() RunService:UnbindFromRenderStep(CURSOR_BIND) end)

    for _,c in ipairs(S.Connections) do pcall(c.Disconnect,c) end
    S.Connections = {}

    local playersToRemove = {}
    for p in pairs(S.PlayerEntries) do playersToRemove[#playersToRemove+1] = p end
    for _,p in ipairs(playersToRemove) do removePlayerEntry(p) end

    local objectsToRemove = {}
    for obj in pairs(S.WorldEntries) do objectsToRemove[#objectsToRemove+1] = obj end
    for _,obj in ipairs(objectsToRemove) do removeWorldEntry(obj) end

    if gui then pcall(gui.Destroy,gui) end
    pcall(function()
        UIS.MouseIconEnabled = restoreMouseIcon
        UIS.MouseBehavior = restoreMouseBehavior
        LP.CameraMaxZoomDistance=initialZoomMax
        LP.CameraMinZoomDistance=initialZoomMin
        local cam=Workspace.CurrentCamera
        if cam and Settings.FOVOverride then cam.FieldOfView=initialFov end
    end)

    if ENV.VEXED_WALLS_HUB == S then ENV.VEXED_WALLS_HUB = nil end
end

pcall(function()
    StarterGui:SetCore("SendNotification",{
        Title="VEXED Walls v"..VERSION,
        Text="Loaded · ` / Right Shift menu · Z world ESP",
        Duration=4
    })
end)

print("[VEXED WALLS] v"..VERSION.." loaded")
return S

-- VEXED Walls Hub v1.0.0
-- Lightweight, event-driven client visual/QoL hub.
-- Z toggles WORLD/OBJECT ESP only. Player ESP is independent.

if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 10771328092 then
    warn("[VEXED WALLS] Wrong experience")
    return
end

local ENV = (getgenv and getgenv()) or _G
if ENV.VEXED_WALLS_HUB and ENV.VEXED_WALLS_HUB.Unload then
    pcall(ENV.VEXED_WALLS_HUB.Unload)
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local StarterGui = game:GetService("StarterGui")

local LP = Players.LocalPlayer
local PG = LP:WaitForChild("PlayerGui")
local VERSION = "1.0.2"

local S = {
    Version = VERSION,
    Running = true,
    MenuOpen = true,
    CursorMode = true,
    WorldEspEnabled = true,
    PlayerEspEnabled = true,
    ShowPlayerDistance = true,
    ShowPlayerHealth = false,
    WorldDistance = 1800,
    OtherSleepingBagsOnly = true,
    Categories = {
        SleepingBags = true,
        Zombies = true,
        Animals = false,
        Loot = true,
        Resources = false,
        Structures = false,
        Vehicles = false,
        Projectiles = false,
    },
    Connections = {},
    WorldEntries = {},
    PlayerEntries = {},
    FriendCache = {},
    Seen = setmetatable({}, {__mode="k"}),
    Gui = nil,
    Toast = nil,
}
ENV.VEXED_WALLS_HUB = S

local COLORS = {
    SleepingBags = Color3.fromRGB(255, 100, 120),
    Zombies = Color3.fromRGB(235, 75, 75),
    Animals = Color3.fromRGB(105, 215, 140),
    Loot = Color3.fromRGB(255, 205, 85),
    Resources = Color3.fromRGB(110, 195, 255),
    Structures = Color3.fromRGB(190, 160, 255),
    Vehicles = Color3.fromRGB(90, 210, 230),
    Projectiles = Color3.fromRGB(255, 160, 70),
    Friendly = Color3.fromRGB(90, 205, 255),
    Enemy = Color3.fromRGB(255, 95, 95),
}

local function connect(sig, fn)
    local c = sig:Connect(fn)
    table.insert(S.Connections, c)
    return c
end

local function safeText(v)
    local s = tostring(v or "")
    s = s:gsub("[%c\r\n\t]", " ")
    if #s > 48 then s = s:sub(1,48) end
    return s
end

local function rootOf(obj)
    if not obj then return nil end
    if obj:IsA("Model") then
        return obj.PrimaryPart or obj:FindFirstChild("HumanoidRootPart") or obj:FindFirstChildWhichIsA("BasePart")
    end
    if obj:IsA("BasePart") then return obj end
    if obj:IsA("Tool") then
        return obj:FindFirstChild("Handle")
    end
    return obj:FindFirstChildWhichIsA("BasePart")
end

local function modelRoot(obj)
    if obj:IsA("Model") then return obj end
    local m = obj:FindFirstAncestorOfClass("Model")
    return m or obj
end

local function distanceTo(obj)
    local char = LP.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local p = rootOf(obj)
    if not hrp or not p then return math.huge end
    return (hrp.Position - p.Position).Magnitude
end

local function getOwner(obj)
    local candidates = {"OwnerName","Owner","PlacedBy","PlayerName","Username","CreatorName"}
    for _,k in ipairs(candidates) do
        local v = obj:GetAttribute(k)
        if v ~= nil and tostring(v) ~= "" then return safeText(v) end
    end
    local idKeys = {"OwnerUserId","OwnerId","UserId","PlayerId","PlacedByUserId"}
    for _,k in ipairs(idKeys) do
        local v = tonumber(obj:GetAttribute(k))
        if v and v > 0 then
            local p = Players:GetPlayerByUserId(v)
            if p then return p.Name end
            return "uid "..tostring(math.floor(v))
        end
    end
    local parent = obj.Parent
    if parent then
        for _,k in ipairs(candidates) do
            local v = parent:GetAttribute(k)
            if v ~= nil and tostring(v) ~= "" then return safeText(v) end
        end
    end
    return nil
end

local function classify(obj)
    if not obj or not obj.Parent then return nil end
    local n = obj.Name:lower()
    local p = obj.Parent and obj.Parent.Name:lower() or ""
    local gp = obj.Parent and obj.Parent.Parent and obj.Parent.Parent.Name:lower() or ""
    local sig = n.." "..p.." "..gp
    for _,k in ipairs({"ItemId","Item","Kind","Type","Head","Prefab","Deployable","Definition"}) do
        local v=obj:GetAttribute(k)
        if v~=nil then sig ..= " "..string.lower(tostring(v)) end
    end
    local ok,tags=pcall(CollectionService.GetTags,CollectionService,obj)
    if ok then
        for _,tag in ipairs(tags) do sig ..= " "..string.lower(tag) end
    end

    if n == "sleepingbag" or sig:find("sleepingbag",1,true) then
        return "SleepingBags"
    end

    if n:find("zombie",1,true) then return "Zombies" end

    local animals = {"horse","cow","wolf","boar","deer","bear","goat","sheep","pig","chicken"}
    for _,a in ipairs(animals) do
        if n == a or n:find(a.."_",1,true) or n:find("_"..a,1,true) then return "Animals" end
    end

    if n:find("supplycrate",1,true) or n:find("lootbag",1,true)
        or n:find("crate",1,true) or n:find("loot",1,true)
        or p:find("loot",1,true) or gp:find("loot",1,true) then
        return "Loot"
    end

    if n:find("ore",1,true) or n:find("node",1,true) or n:find("deposit",1,true)
        or n:find("copper",1,true) or n:find("iron",1,true)
        or n:find("stone",1,true) and (p:find("node",1,true) or p:find("resource",1,true))
        or p:find("resource",1,true) then
        return "Resources"
    end

    if n:find("wall",1,true) or n:find("fence",1,true) or n:find("gate",1,true)
        or p:find("construct",1,true) or p:find("build",1,true) then
        return "Structures"
    end

    if n:find("vehicle",1,true) or n:find("car",1,true) or n:find("truck",1,true)
        or n:find("boat",1,true) or obj:FindFirstChildWhichIsA("VehicleSeat", true) then
        return "Vehicles"
    end

    if n:find("arrow",1,true) or n:find("bolt",1,true) or n:find("projectile",1,true) then
        return "Projectiles"
    end
    return nil
end

local function bestTarget(obj)
    local cur = obj
    for _=1,4 do
        if not cur or cur == Workspace then break end
        if cur:IsA("Model") then
            local cat = classify(cur)
            if cat then return cur, cat end
        end
        cur = cur.Parent
    end
    return obj, classify(obj)
end

local function removeWorldEntry(obj)
    local e = S.WorldEntries[obj]
    if not e then return end
    S.WorldEntries[obj] = nil
    if e.Highlight then pcall(function() e.Highlight:Destroy() end) end
    if e.Billboard then pcall(function() e.Billboard:Destroy() end) end
end

local function makeWorldEntry(obj, category)
    if S.WorldEntries[obj] or not obj.Parent then return end
    local adornee = modelRoot(obj)
    local part = rootOf(adornee)
    if not part then return end

    local h = Instance.new("Highlight")
    h.Name = "VexedWorldOutline"
    h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    h.FillTransparency = 1
    h.OutlineTransparency = 0
    h.OutlineColor = COLORS[category] or Color3.new(1,1,1)
    h.Adornee = adornee
    h.Enabled = S.WorldEspEnabled and S.Categories[category]
    h.Parent = PG

    local b = Instance.new("BillboardGui")
    b.Name = "VexedWorldTag"
    b.AlwaysOnTop = true
    b.Size = UDim2.fromOffset(170, 24)
    b.StudsOffset = Vector3.new(0, 2.6, 0)
    b.Adornee = part
    b.Enabled = h.Enabled
    b.Parent = PG

    local t = Instance.new("TextLabel")
    t.BackgroundTransparency = 1
    t.Size = UDim2.fromScale(1,1)
    t.Font = Enum.Font.GothamSemibold
    t.TextSize = 12
    t.TextStrokeTransparency = 0.55
    t.TextColor3 = COLORS[category] or Color3.new(1,1,1)
    t.Text = ""
    t.Parent = b

    S.WorldEntries[obj] = {Object=obj, Category=category, Highlight=h, Billboard=b, Label=t, Adornee=adornee}
end

local function trackObject(obj)
    if not obj or S.Seen[obj] then return end
    S.Seen[obj] = true
    local target, cat = bestTarget(obj)
    if target and cat and S.Categories[cat] then
        makeWorldEntry(target, cat)
    end
end

local function scanCategory(category)
    task.spawn(function()
        local list = Workspace:GetDescendants()
        for i,obj in ipairs(list) do
            local target,cat = bestTarget(obj)
            if cat == category and target then makeWorldEntry(target,cat) end
            if i % 220 == 0 then task.wait() end
        end
    end)
end

local function clearCategory(category)
    local doomed={}
    for obj,e in pairs(S.WorldEntries) do
        if e.Category==category then table.insert(doomed,obj) end
    end
    for _,obj in ipairs(doomed) do removeWorldEntry(obj) end
end

local function untrackObject(obj)
    removeWorldEntry(obj)
    local m = obj and obj:FindFirstAncestorOfClass("Model")
    if m then removeWorldEntry(m) end
end

local function playerColour(p)
    if p == LP then return COLORS.Friendly end
    if p.Team ~= nil and LP.Team ~= nil and p.Team == LP.Team then return COLORS.Friendly end
    if S.FriendCache[p] == true then return COLORS.Friendly end
    local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
    if hum and hum.MaxHealth > 0 then
        local q = hum.Health / hum.MaxHealth
        if q <= .33 then return Color3.fromRGB(255,80,80)
        elseif q <= .66 then return Color3.fromRGB(255,190,70)
        else return Color3.fromRGB(100,220,120) end
    end
    return COLORS.Enemy
end

local function removePlayerEntry(p)
    local e = S.PlayerEntries[p]
    if not e then return end
    S.PlayerEntries[p] = nil
    if e.Highlight then pcall(function() e.Highlight:Destroy() end) end
    if e.Billboard then pcall(function() e.Billboard:Destroy() end) end
end

local function resolveCharacterParts(char)
    if not char or not char.Parent then return nil end
    local hum = char:FindFirstChildOfClass("Humanoid") or char:FindFirstChildWhichIsA("Humanoid", true)
    local root = char:FindFirstChild("HumanoidRootPart")
        or char:FindFirstChild("UpperTorso")
        or char:FindFirstChild("Torso")
        or char:FindFirstChildWhichIsA("BasePart", true)
    local tagPart = char:FindFirstChild("Head") or root
    return hum, root, tagPart
end

local function makePlayerEntry(p)
    if p == LP then return end
    local char = p.Character
    if not char or not char.Parent then return end

    if S.FriendCache[p] == nil then
        task.spawn(function()
            local ok,v=pcall(function() return p:IsFriendsWith(LP.UserId) end)
            S.FriendCache[p]=ok and v or false
        end)
    end

    local hum,root,tagPart = resolveCharacterParts(char)
    if not hum or not root or not tagPart then return end

    local existing=S.PlayerEntries[p]
    if existing and existing.Character==char and existing.Highlight and existing.Highlight.Parent
        and existing.Billboard and existing.Billboard.Parent then
        return
    end
    removePlayerEntry(p)

    local h = Instance.new("Highlight")
    h.Name = "VexedPlayerOutline"
    h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    h.FillTransparency = 1
    h.OutlineTransparency = 0
    h.Adornee = char
    h.Enabled = S.PlayerEspEnabled
    -- Parenting to the character is more reliable than PlayerGui for streamed characters.
    h.Parent = char

    local b = Instance.new("BillboardGui")
    b.Name = "VexedPlayerTag"
    b.AlwaysOnTop = true
    b.MaxDistance = 10000
    b.Size = UDim2.fromOffset(210,24)
    b.StudsOffset = Vector3.new(0,2.8,0)
    b.Adornee = tagPart
    b.Enabled = S.PlayerEspEnabled
    b.Parent = PG

    local t = Instance.new("TextLabel")
    t.BackgroundTransparency = 1
    t.Size = UDim2.fromScale(1,1)
    t.Font = Enum.Font.GothamSemibold
    t.TextSize = 12
    t.TextStrokeTransparency = .45
    t.TextStrokeColor3 = Color3.fromRGB(0,0,0)
    t.Parent = b

    S.PlayerEntries[p] = {
        Highlight=h,Billboard=b,Label=t,Humanoid=hum,Root=root,TagPart=tagPart,Character=char
    }
end

local function schedulePlayerEntry(p)
    if p==LP then return end
    task.spawn(function()
        for _=1,30 do
            if not S.Running or not p.Parent then return end
            makePlayerEntry(p)
            if S.PlayerEntries[p] then return end
            task.wait(.2)
        end
    end)
end

local function scanPlayers()
    for _,p in ipairs(Players:GetPlayers()) do
        if p ~= LP then schedulePlayerEntry(p) end
    end
end

local function refreshWorld()
    for obj,e in pairs(S.WorldEntries) do
        if not obj.Parent then
            removeWorldEntry(obj)
        else
            local enabled = S.WorldEspEnabled and S.Categories[e.Category]
            local d = distanceTo(e.Adornee)
            if d > S.WorldDistance then enabled = false end
            local owner = e.Category == "SleepingBags" and getOwner(obj) or nil
            if enabled and e.Category=="SleepingBags" and S.OtherSleepingBagsOnly and owner and string.lower(owner)==string.lower(LP.Name) then
                enabled=false
            end
            e.Highlight.Enabled = enabled
            e.Billboard.Enabled = enabled
            if enabled then
                local label = safeText(obj.Name)
                if e.Category == "SleepingBags" then label = "SLEEPING BAG" end
                if owner then label = label.." · "..owner end
                e.Label.Text = string.format("%s  %.0fm", label, d)
            end
        end
    end
end

local nextPlayerRepair=0
local function refreshPlayers()
    local now=os.clock()
    if now>=nextPlayerRepair then
        nextPlayerRepair=now+1
        for _,p in ipairs(Players:GetPlayers()) do
            if p~=LP then
                local e=S.PlayerEntries[p]
                if not e or e.Character~=p.Character or not e.Highlight or not e.Highlight.Parent then
                    schedulePlayerEntry(p)
                end
            end
        end
    end

    for p,e in pairs(S.PlayerEntries) do
        if not p.Parent or not e.Character or not e.Character.Parent then
            removePlayerEntry(p)
        else
            local hum,root,tagPart=resolveCharacterParts(e.Character)
            if not hum or not root or not tagPart then
                removePlayerEntry(p)
                schedulePlayerEntry(p)
            else
                e.Humanoid,e.Root,e.TagPart=hum,root,tagPart
                if e.Billboard.Adornee~=tagPart then e.Billboard.Adornee=tagPart end
                local c = playerColour(p)
                e.Highlight.OutlineColor = c
                e.Label.TextColor3 = c
                e.Highlight.Enabled = S.PlayerEspEnabled
                e.Billboard.Enabled = S.PlayerEspEnabled
                if S.PlayerEspEnabled then
                    local mychar=LP.Character
                    local myroot=mychar and (mychar:FindFirstChild("HumanoidRootPart")
                        or mychar:FindFirstChild("UpperTorso")
                        or mychar:FindFirstChild("Torso")
                        or mychar:FindFirstChildWhichIsA("BasePart",true))
                    local d = myroot and (root.Position-myroot.Position).Magnitude or 0
                    local text = p.DisplayName~=p.Name and (p.DisplayName.."  @"..p.Name) or p.Name
                    if S.ShowPlayerDistance then text ..= string.format("  %.0fm",d) end
                    if S.ShowPlayerHealth then text ..= string.format("  %.0fHP",hum.Health) end
                    e.Label.Text = text
                end
            end
        end
    end
end

local function initialScan()
    local list = Workspace:GetDescendants()
    for i,obj in ipairs(list) do
        local target,cat = bestTarget(obj)
        if target and cat and S.Categories[cat] then makeWorldEntry(target,cat) end
        if i % 220 == 0 then task.wait() end
    end
end

-- UI helpers
local function rounded(o, r)
    local c=Instance.new("UICorner") c.CornerRadius=UDim.new(0,r or 8) c.Parent=o
end
local function stroke(o, tr)
    local s=Instance.new("UIStroke") s.Thickness=1 s.Transparency=tr or .65 s.Parent=o
end

local gui = Instance.new("ScreenGui")
gui.Name = "VexedWallsHub"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = 1000
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = PG
S.Gui = gui

local main = Instance.new("Frame")
main.Size = UDim2.fromOffset(360, 540)
main.Position = UDim2.new(0, 26, .5, -270)
main.BackgroundColor3 = Color3.fromRGB(18,21,25)
main.BackgroundTransparency = .05
main.BorderSizePixel = 0
main.Active = true
main.Draggable = true
main.Parent = gui
rounded(main,10); stroke(main,.55)

local title = Instance.new("TextLabel")
title.BackgroundTransparency=1
title.Position=UDim2.fromOffset(14,10)
title.Size=UDim2.new(1,-28,0,28)
title.Font=Enum.Font.GothamBold
title.TextSize=15
title.TextXAlignment=Enum.TextXAlignment.Left
title.TextColor3=Color3.fromRGB(235,239,241)
title.Text="VEXED · WALLS  "..VERSION
title.Parent=main

local sub=Instance.new("TextLabel")
sub.BackgroundTransparency=1
sub.Position=UDim2.fromOffset(14,37)
sub.Size=UDim2.new(1,-28,0,18)
sub.Font=Enum.Font.Gotham
sub.TextSize=10
sub.TextXAlignment=Enum.TextXAlignment.Left
sub.TextColor3=Color3.fromRGB(145,157,164)
sub.Text="Right Shift / ` menu  ·  Right Ctrl cursor  ·  Z world ESP"
sub.Parent=main

local body=Instance.new("Frame")
body.BackgroundTransparency=1
body.Position=UDim2.fromOffset(12,65)
body.Size=UDim2.new(1,-24,1,-77)
body.Parent=main

local list=Instance.new("UIListLayout")
list.Padding=UDim.new(0,7)
list.Parent=body

local function button(text, callback, height)
    local b=Instance.new("TextButton")
    b.Size=UDim2.new(1,0,0,height or 34)
    b.BackgroundColor3=Color3.fromRGB(28,32,37)
    b.AutoButtonColor=true
    b.BorderSizePixel=0
    b.Font=Enum.Font.GothamMedium
    b.TextSize=12
    b.TextColor3=Color3.fromRGB(224,230,232)
    b.Text=text
    b.Parent=body
    rounded(b,7)
    b.MouseButton1Click:Connect(function() callback(b) end)
    return b
end

local function toggleButton(label, getter, setter)
    local b
    local function paint()
        local on=getter()
        b.Text=label.."   "..(on and "ON" or "OFF")
        b.TextColor3=on and Color3.fromRGB(170,235,190) or Color3.fromRGB(205,210,214)
    end
    b=button("",function()
        setter(not getter())
        paint()
    end)
    paint()
    return b,paint
end

local playerBtn=toggleButton("Player ESP",function() return S.PlayerEspEnabled end,function(v) S.PlayerEspEnabled=v end)
local worldBtn,paintWorld=toggleButton("World ESP  [Z]",function() return S.WorldEspEnabled end,function(v) S.WorldEspEnabled=v end)

local drop=button("World ESP Categories   ▼",function() end)
local catFrame=Instance.new("Frame")
catFrame.Size=UDim2.new(1,0,0,0)
catFrame.BackgroundTransparency=1
catFrame.Visible=false
catFrame.Parent=body
local catLayout=Instance.new("UIListLayout")
catLayout.Padding=UDim.new(0,3)
catLayout.Parent=catFrame

local catButtons={}
local open=false
local function syncCatFrame()
    open=not open
    catFrame.Visible=open
    catFrame.Size=UDim2.new(1,0,0, open and 8*26+7*3 or 0)
    drop.Text="World ESP Categories   "..(open and "▲" or "▼")
end
drop.MouseButton1Click:Connect(syncCatFrame)

for _,cat in ipairs({"SleepingBags","Zombies","Animals","Loot","Resources","Structures","Vehicles","Projectiles"}) do
    local b=Instance.new("TextButton")
    b.Size=UDim2.new(1,0,0,26)
    b.BackgroundColor3=Color3.fromRGB(25,29,33)
    b.BorderSizePixel=0
    b.Font=Enum.Font.Gotham
    b.TextSize=11
    b.Parent=catFrame
    rounded(b,6)
    local function paint()
        b.Text=cat.."   "..(S.Categories[cat] and "ON" or "OFF")
        b.TextColor3=S.Categories[cat] and COLORS[cat] or Color3.fromRGB(165,170,175)
    end
    b.MouseButton1Click:Connect(function()
        S.Categories[cat]=not S.Categories[cat]
        if S.Categories[cat] then scanCategory(cat) else clearCategory(cat) end
        paint()
    end)
    paint()
    catButtons[cat]=paint
end

local bagsBtn=toggleButton("Sleeping bags: others only",function() return S.OtherSleepingBagsOnly end,function(v) S.OtherSleepingBagsOnly=v end)

local distLabel=Instance.new("TextLabel")
distLabel.Size=UDim2.new(1,0,0,26)
distLabel.BackgroundTransparency=1
distLabel.Font=Enum.Font.Gotham
distLabel.TextSize=11
distLabel.TextColor3=Color3.fromRGB(160,170,177)
distLabel.Text="World ESP distance: "..S.WorldDistance.." studs"
distLabel.Parent=body

local minus=button("ESP distance  -250",function()
    S.WorldDistance=math.max(250,S.WorldDistance-250)
    distLabel.Text="World ESP distance: "..S.WorldDistance.." studs"
end,30)
local plus=button("ESP distance  +250",function()
    S.WorldDistance=math.min(5000,S.WorldDistance+250)
    distLabel.Text="World ESP distance: "..S.WorldDistance.." studs"
end,30)

-- Small shuffle display: reads native HUD, no polling of remotes.
local shuffleChip=Instance.new("TextLabel")
shuffleChip.Name="ShuffleChip"
shuffleChip.AnchorPoint=Vector2.new(.5,0)
shuffleChip.Position=UDim2.new(.5,0,0,18)
shuffleChip.Size=UDim2.fromOffset(170,28)
shuffleChip.BackgroundColor3=Color3.fromRGB(20,23,27)
shuffleChip.BackgroundTransparency=.14
shuffleChip.BorderSizePixel=0
shuffleChip.Font=Enum.Font.GothamBold
shuffleChip.TextSize=12
shuffleChip.TextColor3=Color3.fromRGB(220,208,180)
shuffleChip.Text="SHUFFLE --:--"
shuffleChip.Parent=gui
rounded(shuffleChip,8)

local function findNativeShuffle()
    local hud=PG:FindFirstChild("Hud")
    if not hud then return nil end
    for _,o in ipairs(hud:GetDescendants()) do
        if o:IsA("TextLabel") and type(o.Text)=="string" and o.Text:match("^SHUFFLE%s+%d+:%d+") then
            return o
        end
    end
end

local nativeShuffle
task.spawn(function()
    while S.Running do
        if not nativeShuffle or not nativeShuffle.Parent then nativeShuffle=findNativeShuffle() end
        if nativeShuffle then shuffleChip.Text=nativeShuffle.Text end
        task.wait(.5)
    end
end)

connect(Workspace.DescendantAdded, function(obj)
    task.defer(function()
        local target,cat=bestTarget(obj)
        if target and cat and S.Categories[cat] then makeWorldEntry(target,cat) end
    end)
end)
connect(Workspace.DescendantRemoving, function(obj)
    untrackObject(obj)
end)

connect(Players.PlayerAdded,function(p)
    connect(p.CharacterAdded,function() schedulePlayerEntry(p) end)
    schedulePlayerEntry(p)
end)
connect(Players.PlayerRemoving,function(p)
    removePlayerEntry(p)
    S.FriendCache[p]=nil
end)
for _,p in ipairs(Players:GetPlayers()) do
    if p ~= LP then
        connect(p.CharacterAdded,function() schedulePlayerEntry(p) end)
        schedulePlayerEntry(p)
    end
end

local previousMouseBehavior = UIS.MouseBehavior
local previousMouseIcon = UIS.MouseIconEnabled

local function applyCursorMode()
    if S.CursorMode then
        UIS.MouseIconEnabled = true
        UIS.MouseBehavior = Enum.MouseBehavior.Default
    else
        UIS.MouseIconEnabled = previousMouseIcon
        if previousMouseBehavior == Enum.MouseBehavior.Default and not S.MenuOpen then
            UIS.MouseBehavior = Enum.MouseBehavior.LockCenter
        else
            UIS.MouseBehavior = previousMouseBehavior
        end
    end
end

local function setMenuOpen(open)
    S.MenuOpen = open == true
    main.Visible = S.MenuOpen

    -- Menu interaction and cursor state are intentionally coupled.
    -- Opening either menu hotkey always frees the mouse; closing restores gameplay.
    S.CursorMode = S.MenuOpen
    applyCursorMode()
end

connect(UIS.InputBegan,function(input,processed)
    if UIS:GetFocusedTextBox() then return end

    local key=input.KeyCode

    if key==Enum.KeyCode.RightShift or key==Enum.KeyCode.Backquote then
        setMenuOpen(not S.MenuOpen)
        return
    end

    if key==Enum.KeyCode.RightControl then
        S.CursorMode=not S.CursorMode
        if S.CursorMode and not S.MenuOpen then
            S.MenuOpen=true
            main.Visible=true
        end
        applyCursorMode()
        return
    end

    if processed then return end

    if key==Enum.KeyCode.Z then
        S.WorldEspEnabled=not S.WorldEspEnabled
        paintWorld()
    end
end)

-- The hub starts visible, so make it immediately clickable on first load too.
task.defer(applyCursorMode)

local acc=0
connect(RunService.Heartbeat,function(dt)
    if S.CursorMode then
        UIS.MouseIconEnabled = true
        UIS.MouseBehavior = Enum.MouseBehavior.Default
    end
    acc += dt
    if acc < .18 then return end
    acc=0
    refreshWorld()
    refreshPlayers()
end)

task.spawn(function()
    initialScan()
    scanPlayers()
end)

function S.Unload()
    if not S.Running then return end
    S.Running=false
    for _,c in ipairs(S.Connections) do pcall(function() c:Disconnect() end) end
    S.Connections={}
    for obj in pairs(S.WorldEntries) do removeWorldEntry(obj) end
    for p in pairs(S.PlayerEntries) do removePlayerEntry(p) end
    if S.Gui then pcall(function() S.Gui:Destroy() end) end
    pcall(function()
        UIS.MouseIconEnabled = previousMouseIcon
        UIS.MouseBehavior = previousMouseBehavior
    end)
    if ENV.VEXED_WALLS_HUB==S then ENV.VEXED_WALLS_HUB=nil end
end

pcall(function()
    StarterGui:SetCore("SendNotification",{
        Title="VEXED WALLS",
        Text="Loaded. Right Shift / ` = hub + cursor, Right Ctrl = cursor, Z = world ESP.",
        Duration=5
    })
end)

print("[VEXED WALLS] Hub "..VERSION.." loaded")
return S

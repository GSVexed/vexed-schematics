-- Jailbreak Visuals v1.1.1. No menu. Built against the captured v1592 client.
-- Outlines and names use Roblox rendering; there are no per-player frame loops.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 245662005 and game.PlaceId ~= 606849621 then return end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local HttpService = game:GetService("HttpService")
local localPlayer = Players.LocalPlayer
if not localPlayer then return end
local env = type(getgenv) == "function" and getgenv() or _G
local previous = env.VEXED_JAILBREAK_VISUALS
if type(previous) == "table" and type(previous.Destroy) == "function" then previous.Destroy() end

local VERSION = "1.1.1"
local ZOOM_LIMIT = 100000
local NEUTRAL = Color3.fromRGB(222, 226, 235)
local root, bountySource, bountyConnection, playerGui
local bountyMap = {}
local connections, entries = {}, {}
local originalZoom = localPlayer.CameraMaxZoomDistance
local controller = {version = VERSION, running = true, nitroBlocked = 0}
env.VEXED_JAILBREAK_VISUALS = controller

-- Retire only the old add-on's hook. Preserve any later hook installed by another hub.
local legacyHooks = env.VEXED_JAILBREAK_NITRO_HOOKS
if type(legacyHooks) == "table" then
    local hook = type(hookfunction) == "function" and hookfunction or env.hookfunction
    local getUpvalues = debug and debug.getupvalues
    for target, record in pairs(legacyHooks) do
        if type(record) == "table" then
            record.owner, record.boosting = nil, nil
            if type(hook) == "function" and type(getUpvalues) == "function" and type(record.original) == "function" then
                local ok, values = pcall(getUpvalues, target)
                local isOurs = false
                if ok and type(values) == "table" then
                    for _, value in pairs(values) do if value == record then isOurs = true break end end
                end
                if isOurs then
                    local restored = pcall(hook, target, record.original)
                    if restored then legacyHooks[target] = nil end
                end
            end
        end
    end
    if next(legacyHooks) == nil then env.VEXED_JAILBREAK_NITRO_HOOKS = nil end
end

local function disconnect(bucket)
    for _, connection in ipairs(bucket) do connection:Disconnect() end
    table.clear(bucket)
end
local function connect(signal, callback, bucket)
    local connection = signal:Connect(callback)
    table.insert(bucket or connections, connection)
    return connection
end
local function finiteNumber(value)
    local number = tonumber(value)
    if number and number == number and number >= 0 and number < math.huge then
        return math.floor(number)
    end
end
local function money(number)
    local digits = tostring(math.floor(number))
    return "$" .. (digits:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end
local function criminal(player)
    return player.Team ~= nil and string.lower(player.Team.Name) == "criminal"
end
local function teamColor(player)
    if player.Neutral then return NEUTRAL end
    return player.Team and player.Team.TeamColor.Color or player.TeamColor.Color
end
local function bountyFor(player)
    local reported = bountyMap[tostring(player.UserId)]
    if reported ~= nil then return reported end
    local attribute = finiteNumber(player:GetAttribute("Bounty"))
    if attribute ~= nil then return attribute end
    local stats = player:FindFirstChild("leaderstats")
    local value = stats and stats:FindFirstChild("Bounty")
    if value and value:IsA("ValueBase") then return finiteNumber(value.Value) end
    -- Omit an unavailable bounty rather than inventing a value.
    return nil
end
local function updateText(entry)
    if not entry.label then return end
    local player = entry.player
    local name = player.DisplayName ~= "" and player.DisplayName or player.Name
    local value = criminal(player) and bountyFor(player) or nil
    local text = value ~= nil and (name .. "  \194\183  " .. money(value)) or name
    if entry.label.Text ~= text then entry.label.Text = text end
    local color = teamColor(player)
    if entry.label.TextColor3 ~= color then entry.label.TextColor3 = color end
    if entry.highlight and entry.highlight.OutlineColor ~= color then entry.highlight.OutlineColor = color end
end
local function allText()
    for _, entry in pairs(entries) do updateText(entry) end
end
local function parseBounties()
    if not bountySource then return end
    local ok, rows = pcall(HttpService.JSONDecode, HttpService, bountySource.Value)
    if not ok or type(rows) ~= "table" then return end
    local fresh = {}
    for _, row in pairs(rows) do
        if type(row) == "table" then
            local id, amount = finiteNumber(row.UserId), finiteNumber(row.Bounty)
            if id and amount then fresh[tostring(id)] = amount end
        end
    end
    bountyMap = fresh
    allText()
end
local function bindBounties()
    local candidate = ReplicatedStorage:FindFirstChild("BountyData")
    if candidate == bountySource then return end
    if bountyConnection then bountyConnection:Disconnect() bountyConnection = nil end
    bountySource = candidate and candidate:IsA("StringValue") and candidate or nil
    if bountySource then
        bountyConnection = bountySource:GetPropertyChangedSignal("Value"):Connect(parseBounties)
        parseBounties()
    else
        bountyMap = {}
        allText()
    end
end
local function ensureRoot()
    if root and root.Parent == Workspace then return end
    if root then root:Destroy() end
    root = Instance.new("Folder")
    root.Name = "VexedJailbreakOutlines"
    root.Parent = Workspace
end
local function clearVisual(entry)
    if entry.tag then entry.tag:Destroy() entry.tag = nil entry.label = nil end
    if entry.highlight then entry.highlight:Destroy() entry.highlight = nil end
end
local function releaseHumanoid(entry)
    if entry.humanoidConnection then entry.humanoidConnection:Disconnect() entry.humanoidConnection = nil end
    local humanoid = entry.humanoid
    if humanoid and entry.oldDisplay ~= nil then
        pcall(function()
            if humanoid.DisplayDistanceType == Enum.HumanoidDisplayDistanceType.None then
                humanoid.DisplayDistanceType = entry.oldDisplay
            end
        end)
    end
    entry.humanoid, entry.oldDisplay = nil, nil
end
local refresh, queueRefresh, bindCharacter

queueRefresh = function(entry)
    if entry.queued or not controller.running then return end
    entry.queued = true
    task.defer(function()
        entry.queued = false
        if controller.running and entries[entry.player] == entry then refresh(entry) end
    end)
end

bindCharacter = function(entry, character)
    if entry.character == character then return end
    disconnect(entry.characterConnections)
    clearVisual(entry)
    releaseHumanoid(entry)
    entry.character = character
    if character then
        local function changed() queueRefresh(entry) end
        connect(character.ChildAdded, changed, entry.characterConnections)
        connect(character.ChildRemoved, changed, entry.characterConnections)
        connect(character.AncestryChanged, changed, entry.characterConnections)
    end
end

refresh = function(entry)
    if not controller.running then return end
    local player = entry.player
    bindCharacter(entry, player.Character)
    if entry.team ~= player.Team then
        if entry.teamConnection then entry.teamConnection:Disconnect() entry.teamConnection = nil end
        entry.team = player.Team
        if entry.team then
            entry.teamConnection = entry.team:GetPropertyChangedSignal("TeamColor"):Connect(function() updateText(entry) end)
        end
    end
    local character = entry.character
    if not character or not character:IsDescendantOf(Workspace) then clearVisual(entry) return end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if humanoid ~= entry.humanoid then
        releaseHumanoid(entry)
        entry.humanoid = humanoid
        if humanoid then
            entry.oldDisplay = humanoid.DisplayDistanceType
            humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
            entry.humanoidConnection = humanoid.HealthChanged:Connect(function() queueRefresh(entry) end)
        end
    end
    if not humanoid or humanoid.Health <= 0 then clearVisual(entry) return end
    local head = character:FindFirstChild("Head")
    local anchor = head or character:FindFirstChild("HumanoidRootPart")
    if not anchor or not anchor:IsA("BasePart") then clearVisual(entry) return end
    ensureRoot()
    if not entry.highlight or entry.highlight.Parent ~= root then
        if entry.highlight then entry.highlight:Destroy() end
        local highlight = Instance.new("Highlight")
        highlight.Name = "Outline_" .. tostring(player.UserId)
        highlight.Adornee = character
        highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        highlight.FillTransparency = 1
        highlight.OutlineTransparency = 0
        highlight.OutlineColor = teamColor(player)
        highlight.Parent = root
        entry.highlight = highlight
    end
    playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
    if not playerGui then
        if entry.tag then entry.tag:Destroy() entry.tag, entry.label = nil, nil end
        return
    end
    if not entry.tag or entry.tag.Parent ~= playerGui then
        if entry.tag then entry.tag:Destroy() end
        local tag = Instance.new("BillboardGui")
        tag.Name = "VexedJailbreakName_" .. tostring(player.UserId)
        tag.AlwaysOnTop, tag.LightInfluence, tag.MaxDistance = true, 0, math.huge
        tag.ResetOnSpawn, tag.Active = false, false
        tag.Size = UDim2.fromOffset(320, 28)
        tag.SizeOffset = Vector2.new(0, 0.5)
        local label = Instance.new("TextLabel")
        label.Name = "Name"
        label.BackgroundTransparency, label.BorderSizePixel = 1, 0
        label.Size, label.Position = UDim2.new(1, -12, 1, -8), UDim2.fromOffset(6, 0)
        label.Font, label.TextSize = Enum.Font.GothamMedium, 14
        label.TextScaled, label.TextWrapped, label.RichText = false, false, false
        label.TextTruncate = Enum.TextTruncate.AtEnd
        label.TextStrokeColor3, label.TextStrokeTransparency = Color3.fromRGB(9, 12, 18), 0.3
        label.TextColor3 = teamColor(player)
        label.Parent = tag
        tag.Parent = playerGui
        entry.tag, entry.label = tag, label
    end
    entry.tag.Adornee = anchor
    entry.tag.StudsOffsetWorldSpace = Vector3.new(0, head and (head.Size.Y / 2 + 0.55) or 3.2, 0)
    updateText(entry)
end

local function remove(player)
    local entry = entries[player]
    if not entry then return end
    entries[player] = nil
    disconnect(entry.connections)
    disconnect(entry.characterConnections)
    if entry.teamConnection then entry.teamConnection:Disconnect() end
    clearVisual(entry)
    releaseHumanoid(entry)
end
local function add(player)
    if player == localPlayer or entries[player] then return end
    local entry = {player = player, connections = {}, characterConnections = {}}
    entries[player] = entry
    local function changed() queueRefresh(entry) end
    connect(player.CharacterAdded, changed, entry.connections)
    connect(player.CharacterRemoving, function(character)
        if entry.character == character then bindCharacter(entry, nil) end
    end, entry.connections)
    for _, property in ipairs({"Team", "TeamColor", "Neutral", "DisplayName"}) do
        connect(player:GetPropertyChangedSignal(property), changed, entry.connections)
    end
    connect(player:GetAttributeChangedSignal("Bounty"), function() updateText(entry) end, entry.connections)
    refresh(entry)
end

local zoomQueued, zoomWriting, zoomApplied = false, false, nil
local function unlockZoom()
    local target = zoomApplied or ZOOM_LIMIT
    if controller.running and not zoomWriting and localPlayer.CameraMaxZoomDistance < target then
        zoomWriting = true
        local ok = pcall(function() localPlayer.CameraMaxZoomDistance = target end)
        if ok then zoomApplied = math.min(ZOOM_LIMIT, localPlayer.CameraMaxZoomDistance) end
        zoomWriting = false
    end
end
connect(localPlayer:GetPropertyChangedSignal("CameraMaxZoomDistance"), function()
    if zoomQueued or zoomWriting or not controller.running then return end
    zoomQueued = true
    task.defer(function() zoomQueued = false unlockZoom() end)
end)
unlockZoom()

-- Observe only NitroShopGui. Do not replace functions or handle another hub's GUI.
local vehicleUtils, nitroGui, nitroGuiConnection
local nitroClosing = false
local function boosting()
    if not vehicleUtils or type(vehicleUtils.GetLocalVehiclePacket) ~= "function" then return false end
    local ok, packet = pcall(vehicleUtils.GetLocalVehiclePacket)
    return ok and type(packet) == "table" and (packet.Nitro == true or packet._isNitroPressed == true) or false
end
local function dismissNitro()
    if nitroClosing or not controller.running or not nitroGui or not nitroGui.Enabled or not boosting() then return end
    nitroClosing = true
    local closingGui = nitroGui
    nitroGui.Enabled = false
    controller.nitroBlocked = controller.nitroBlocked + 1
    task.defer(function()
        if controller.running and closingGui == nitroGui then
            local container = closingGui:FindFirstChild("Container")
            local button = container and container:FindFirstChild("Close")
            local fire = type(firesignal) == "function" and firesignal or env.firesignal
            local closed = false
            if button and button:IsA("GuiButton") and type(fire) == "function" then
                closed = pcall(fire, button.MouseButton1Down)
            end
            -- This closes the same native nitro window through its existing API.
            if not closed and vehicleUtils and type(vehicleUtils.NitroShopVisible) == "function" then
                pcall(vehicleUtils.NitroShopVisible, false)
            end
        end
        nitroClosing = false
    end)
end
local function bindNitro()
    local guiParent = localPlayer:FindFirstChildOfClass("PlayerGui")
    local candidate = guiParent and guiParent:FindFirstChild("NitroShopGui")
    if not vehicleUtils and candidate then
        local folder = ReplicatedStorage:FindFirstChild("Vehicle")
        local module = folder and folder:FindFirstChild("VehicleUtils")
        if module and module:IsA("ModuleScript") then
            local ok, value = pcall(require, module)
            if ok and type(value) == "table" then vehicleUtils = value end
        end
    end
    if candidate ~= nitroGui then
        if nitroGuiConnection then nitroGuiConnection:Disconnect() nitroGuiConnection = nil end
        nitroGui = candidate and candidate:IsA("ScreenGui") and candidate or nil
        if nitroGui then nitroGuiConnection = nitroGui:GetPropertyChangedSignal("Enabled"):Connect(dismissNitro) end
    end
    dismissNitro()
end

function controller.Destroy()
    if not controller.running then return end
    controller.running = false
    disconnect(connections)
    if bountyConnection then bountyConnection:Disconnect() end
    if nitroGuiConnection then nitroGuiConnection:Disconnect() end
    local players = {}
    for player in pairs(entries) do players[#players + 1] = player end
    for _, player in ipairs(players) do remove(player) end
    if root then root:Destroy() end
    if zoomApplied and localPlayer.CameraMaxZoomDistance == zoomApplied then localPlayer.CameraMaxZoomDistance = originalZoom end
    if env.VEXED_JAILBREAK_VISUALS == controller then env.VEXED_JAILBREAK_VISUALS = nil end
end

connect(Players.PlayerAdded, add)
connect(Players.PlayerRemoving, remove)
connect(ReplicatedStorage.ChildAdded, function(child) if child.Name == "BountyData" then bindBounties() end end)
connect(ReplicatedStorage.ChildRemoved, function(child) if child == bountySource then bindBounties() end end)
bindBounties()
for _, player in ipairs(Players:GetPlayers()) do add(player) end
bindNitro()
task.spawn(function()
    while controller.running do
        task.wait(2)
        if not controller.running then break end
        bindBounties()
        bindNitro()
        unlockZoom()
        for _, entry in pairs(entries) do refresh(entry) end
    end
end)
print("[Jailbreak Visuals " .. VERSION .. "] Team outlines, overhead names/bounties, extended zoom and nitro popup filter active.")
return controller

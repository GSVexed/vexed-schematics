local Visuals = {}
local tags = {Generator = "generators", GeneratorPoint = "generators", pallet = "pallets", PalletPoint = "pallets",
    window = "windows", VaultPoint = "windows", Spike = "hooks", HookPoint = "hooks", UnhookPoint = "hooks",
    Exit = "exits", BearTrap = "traps", Zombie = "zombies"}
local priority = {killer = 1, survivors = 2, traps = 3, zombies = 4, generators = 5, exits = 6, pallets = 7, windows = 8, hooks = 9}
local function part(object)
    if object:IsA("BasePart") then return object end
    if object:IsA("Model") and object.PrimaryPart then return object.PrimaryPart end
    return object:FindFirstChild("Head") or object:FindFirstChild("HookPoint", true)
        or object:FindFirstChild("Main", true) or object:FindFirstChildWhichIsA("BasePart", true)
end
local function owner(services, object)
    local node = object
    while node and node ~= services.Workspace do
        if node:IsA("Model") and services.Players:GetPlayerFromCharacter(node) then return true end
        node = node.Parent
    end
    return false
end
local function logical(services, object, category)
    if not object:IsDescendantOf(services.Workspace) then return nil end
    if category == "traps" and owner(services, object) then return nil end
    local node, closest = object, nil
    while node and node ~= services.Workspace do
        if node:IsA("Model") then
            closest = closest or node
            local name = string.lower(node.Name)
            if category == "generators" and (node:HasTag("Generator") or node:GetAttribute("RepairProgress") ~= nil) then return node end
            if category == "pallets" and (node:HasTag("pallet") or name == "newpallet" or name == "pallet") then return node end
            if category == "windows" and name == "window" then return node end
            if category == "hooks" and (node:HasTag("Spike") or name == "hook") then return node end
            if category == "traps" and (node:HasTag("BearTrap") or name == "beartrap") then return node end
            if category == "zombies" then return node end
            if category == "exits" and (name == "gate" or name == "exitgate") then return node end
        end
        node = node.Parent
    end
    return closest or object
end
function Visuals.mount(hub)
    local S, scope = hub.S, hub.scope:child()
    local self = {entries = {}, scope = scope, next = 0, highlightCount = 0}
    local folder = Instance.new("Folder")
    folder.Name, folder.Parent = "VexedVD_Visuals", S.Workspace
    self.folder = folder
    scope:add(function() folder:Destroy() end)
    local function destroyView(entry)
        if entry.highlight then entry.highlight:Destroy() entry.highlight = nil end
        if entry.billboard then entry.billboard:Destroy() entry.billboard, entry.label = nil, nil end
    end
    local function remove(object)
        local entry = self.entries[object]
        if entry then
            self.entries[object] = nil
            entry.scope:destroy()
            destroyView(entry)
        end
    end
    local function add(object, category, player)
        if not object or not object:IsDescendantOf(S.Workspace) then return end
        if player == hub.player then return end
        local old = self.entries[object]
        if old then old.category, old.player = category, player or old.player return end
        local entry = {object = object, category = category, player = player, scope = scope:child()}
        self.entries[object] = entry
        entry.scope:connect(object.AncestryChanged, function()
            if not object:IsDescendantOf(S.Workspace) then remove(object) end
        end)
        entry.scope:connect(object.AttributeChanged, function() self.next = 0 end)
    end
    self.add, self.remove = add, remove
    local function tagged(object, category)
        local target = logical(S, object, category)
        if target then add(target, category) end
    end
    for tag, category in pairs(tags) do
        for _, object in ipairs(S.Tags:GetTagged(tag)) do tagged(object, category) end
        scope:connect(S.Tags:GetInstanceAddedSignal(tag), function(object) tagged(object, category) self.next = 0 end)
        scope:connect(S.Tags:GetInstanceRemovedSignal(tag), function() self.next = 0 end)
    end
    local players = {}
    local function watchPlayer(player)
        if players[player] then return end
        local own = scope:child()
        players[player] = own
        local function attach(character)
            local category = Rules.role(player)
            if category then add(character, category, player) else remove(character) end
        end
        if player.Character then attach(player.Character) end
        own:connect(player.CharacterAdded, attach)
        own:connect(player.CharacterRemoving, remove)
        own:connect(player:GetPropertyChangedSignal("Team"), function()
            if player.Character then attach(player.Character) end
            self.next = 0
        end)
        own:connect(player.AttributeChanged, function(name)
            if name == "RankedRole" and player.Character then attach(player.Character) end
            self.next = 0
        end)
    end
    for _, player in ipairs(S.Players:GetPlayers()) do watchPlayer(player) end
    scope:connect(S.Players.PlayerAdded, watchPlayer)
    scope:connect(S.Players.PlayerRemoving, function(player)
        if player.Character then remove(player.Character) end
        if players[player] then players[player]:destroy() players[player] = nil end
    end)
    local function npc(object)
        if object:IsA("Humanoid") then object = object.Parent end
        if not object or not object:IsA("Model") or not object:IsDescendantOf(S.Workspace) then return end
        if Rules.zombie(object, S.Players:GetPlayerFromCharacter(object) ~= nil) then add(object, "zombies") end
    end
    scope:connect(S.Workspace.DescendantAdded, npc)
    -- A single startup pass discovers untagged NPCs; world targets use tag signals.
    task.spawn(function()
        local ok, descendants = pcall(S.Workspace.GetDescendants, S.Workspace)
        if not ok then return end
        for i, object in ipairs(descendants) do
            if not scope.alive then return end
            if object:IsA("Humanoid") then npc(object) end
            if i % 300 == 0 then task.wait() end
        end
    end)
    local function colour(entry)
        local cfg, object = hub.cfg, entry.object
        local hex = cfg.colours[entry.category]
        if entry.category == "killer" and cfg.style.carryCue and object:GetAttribute("IsCarrying") then hex = cfg.colours.carrying end
        if cfg.style.states then
            if entry.category == "generators" then
                local progress = object:GetAttribute("RepairProgress")
                if type(progress) == "number" and progress >= 100 then return Color3.fromRGB(118, 223, 165) end
                if object:GetAttribute("ProgressPaused") then return Color3.fromRGB(238, 165, 109) end
                if object:GetAttribute("Regressing") or object:GetAttribute("IsRegressing") then return Color3.fromRGB(255, 113, 133) end
            elseif entry.category == "hooks" then
                local hook = object:FindFirstChild("HookPoint", true)
                if object:GetAttribute("Occupied") or object:GetAttribute("IsHooked") or (hook and hook:HasTag("UnhookPoint")) then
                    return Color3.fromRGB(255, 113, 133)
                end
            elseif entry.category == "windows" and (object:GetAttribute("Blocked") or object:GetAttribute("IsBlocked")) then
                return Color3.fromRGB(255, 113, 133)
            elseif entry.category == "pallets" and (object:GetAttribute("Dropped") or object:GetAttribute("IsDropped")) then
                return Color3.fromRGB(238, 165, 109)
            end
        end
        return Color3.fromHex(hex)
    end
    local function placeTag(entry)
        local anchor, object = entry.anchor, entry.object
        local offset = anchor.Size.Y * .5 + 1
        if object:IsA("Model") then
            local ok, cf, size = pcall(object.GetBoundingBox, object)
            if ok and size.Y == size.Y and size.Y < 500 and math.abs(cf.Position.Y) < math.huge then
                offset = cf.Position.Y + size.Y * .5 - anchor.Position.Y + 1
            end
        end
        if offset ~= offset or math.abs(offset) == math.huge then offset = 3 end
        entry.billboard.StudsOffsetWorldSpace = Vector3.new(0, math.clamp(offset, .8, 500), 0)
    end
    function self:step(now)
        if now < self.next then return end
        self.next = now + .2
        local camera = S.Workspace.CurrentCamera
        if not camera then return end
        local candidates = {}
        for object, entry in pairs(self.entries) do
            if not object:IsDescendantOf(S.Workspace) then remove(object)
            else
                if entry.player then entry.category = Rules.role(entry.player) end
                local anchor = part(object)
                local mode = hub.cfg.modes[entry.category] or 0
                local humanoid = object:FindFirstChildOfClass("Humanoid")
                local dead = entry.player and (entry.player:GetAttribute("IsDead") == true or entry.player:GetAttribute("HasEscaped") == true)
                if humanoid and humanoid.Health <= 0 then dead = true end
                local held = entry.category == "traps" and owner(S, object)
                if mode > 0 and not dead and not held and anchor and anchor:IsA("BasePart") then
                    local distance = (anchor.Position - camera.CFrame.Position).Magnitude
                    if distance <= hub.cfg.style.distance then
                        entry.anchor, entry.distance, entry.mode = anchor, distance, mode
                        candidates[#candidates + 1] = entry
                    else destroyView(entry) end
                else destroyView(entry) end
            end
        end
        table.sort(candidates, function(a, b)
            if priority[a.category] ~= priority[b.category] then return priority[a.category] < priority[b.category] end
            return a.distance < b.distance
        end)
        local active = 0
        for _, entry in ipairs(candidates) do
            local col = colour(entry)
            -- Destroy disabled highlights: even disabled instances use engine slots.
            if active < 96 then
                if not entry.highlight then
                    entry.highlight = Instance.new("Highlight")
                    entry.highlight.Name, entry.highlight.Adornee = "VD_" .. entry.category, entry.object
                    entry.highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                    entry.highlight.Parent = folder
                end
                active = active + 1
                local human = entry.category == "killer" or entry.category == "survivors"
                entry.highlight.FillTransparency = human and 1 or (1 - hub.cfg.style.strength)
                entry.highlight.OutlineTransparency = human and (1 - hub.cfg.style.strength) * .35 or 1
                entry.highlight.FillColor, entry.highlight.OutlineColor = col, col
            elseif entry.highlight then entry.highlight:Destroy() entry.highlight = nil end
            if entry.mode == 2 then
                if not entry.billboard then
                    local gui = Instance.new("BillboardGui")
                    gui.Name, gui.AlwaysOnTop, gui.LightInfluence = "VD_Tag", true, 0
                    gui.Size = UDim2.fromOffset(240, 27)
                    gui.Parent = folder
                    local label = Instance.new("TextLabel")
                    label.Size, label.BackgroundTransparency, label.BorderSizePixel = UDim2.fromScale(1, 1), 1, 0
                    label.Font, label.TextStrokeTransparency = Enum.Font.GothamMedium, .45
                    label.TextTruncate = Enum.TextTruncate.AtEnd
                    label.Parent = gui
                    entry.billboard, entry.label = gui, label
                end
                entry.billboard.Adornee, entry.billboard.MaxDistance = entry.anchor, hub.cfg.style.distance
                entry.label.Text = Rules.text(entry.category, entry.object, entry.player)
                entry.label.TextSize, entry.label.TextColor3 = hub.cfg.style.tagSize, col
                placeTag(entry)
            elseif entry.billboard then
                entry.billboard:Destroy() entry.billboard, entry.label = nil, nil
            end
        end
        self.highlightCount = active
    end
    scope:add(function()
        for object in pairs(self.entries) do remove(object) end
        table.clear(players)
    end)
    return self
end
return Visuals

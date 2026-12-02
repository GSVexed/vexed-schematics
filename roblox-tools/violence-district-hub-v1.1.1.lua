-- Violence District Hub 1.1.1
-- Generated from violence-district-hub/src.

local Config = (function()
local Config = {}
Config.file = "VEXED_VD_HUB_CONFIG_v1.json"
Config.categories = {"killer", "survivors", "generators", "pallets", "windows", "hooks", "exits", "traps", "zombies"}
local function clone(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for k, v in pairs(value) do result[k] = clone(v) end
    return result
end
local defaults = {
    schema = 1, page = "Visuals", menuVisible = true, menuKey = "RightShift", position = {x = .5, y = .5},
    modes = {killer = 2, survivors = 2, generators = 2, pallets = 1, windows = 1, hooks = 1, exits = 2, traps = 1, zombies = 2},
    colours = {killer = "FF687D", survivors = "70BDFF", generators = "F4CD69", pallets = "78DDB8", windows = "AFA4FF",
        hooks = "EEA56D", exits = "83E9C1", traps = "FF9369", zombies = "B3D378", carrying = "FFBD55"},
    style = {strength = .6, tagSize = 14, distance = 3000, states = true, carryCue = true},
    assist = {gun = false, flashlight = false, generator = false, healing = false, special = false,
        fastVault = false, noFall = false, haste = false, radius = 240},
    camera = {zoom = false, zoomDistance = 100000, fov = false, fovValue = 80, preserveAim = true},
}
function Config.defaults() return clone(defaults) end
local function finite(value, fallback, low, high)
    if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then return fallback end
    return math.clamp(value, low, high)
end
function Config.sanitize(raw)
    local result = Config.defaults()
    if type(raw) ~= "table" then return result end
    for _, category in ipairs(Config.categories) do
        result.modes[category] = math.floor(finite(type(raw.modes) == "table" and raw.modes[category], result.modes[category], 0, 2))
    end
    if raw.page == "Visuals" or raw.page == "Assistance" or raw.page == "Camera" then result.page = raw.page end
    if type(raw.menuVisible) == "boolean" then result.menuVisible = raw.menuVisible end
    if type(raw.menuKey) == "string" and #raw.menuKey <= 24 and raw.menuKey:match("^[%a%d]+$") then result.menuKey = raw.menuKey end
    if type(raw.position) == "table" then
        result.position.x = finite(raw.position.x, .5, .05, .95)
        result.position.y = finite(raw.position.y, .5, .05, .95)
    end
    for group, template in pairs({style = defaults.style, assist = defaults.assist, camera = defaults.camera}) do
        local supplied = type(raw[group]) == "table" and raw[group] or {}
        for key, default in pairs(template) do
            if type(default) == "boolean" and type(supplied[key]) == "boolean" then result[group][key] = supplied[key] end
        end
    end
    local s, a, c = type(raw.style) == "table" and raw.style or {}, type(raw.assist) == "table" and raw.assist or {}, type(raw.camera) == "table" and raw.camera or {}
    result.style.strength = finite(s.strength, result.style.strength, .05, 1)
    result.style.tagSize = math.floor(finite(s.tagSize, result.style.tagSize, 10, 24))
    result.style.distance = finite(s.distance, result.style.distance, 50, 1000000)
    result.assist.radius = finite(a.radius, result.assist.radius, 30, 2000)
    result.camera.zoomDistance = finite(c.zoomDistance, result.camera.zoomDistance, 8, 1000000)
    result.camera.fovValue = finite(c.fovValue, result.camera.fovValue, 40, 120)
    if type(raw.colours) == "table" then
        for key in pairs(result.colours) do
            local value = raw.colours[key]
            if type(value) == "string" then
                value = value:gsub("^#", ""):upper()
                if #value == 6 and value:match("^%x+$") then result.colours[key] = value end
            end
        end
    end
    return result
end
function Config.load(io)
    if type(io.read) == "function" and type(io.decode) == "function" then
        for _, path in ipairs({Config.file, Config.file .. ".backup"}) do
            local ok, text = pcall(io.read, path)
            if ok and type(text) == "string" and #text <= 131072 then
                local decoded, value = pcall(io.decode, text)
                if decoded and type(value) == "table" and value.schema == 1 then return Config.sanitize(value), path end
            end
        end
    end
    return Config.defaults(), "defaults"
end
function Config.save(io, value)
    if type(io.write) ~= "function" then return false, "File saving is unavailable" end
    local ok, result = pcall(function()
        local text = io.encode(Config.sanitize(value))
        io.write(Config.file .. ".backup", text)
        io.write(Config.file, text)
    end)
    return ok, result
end
return Config

end)()

local Scope = (function()
local Scope = {}
Scope.__index = Scope
function Scope.new() return setmetatable({alive = true, tasks = {}, children = {}}, Scope) end
function Scope:add(dispose)
    if not self.alive then pcall(dispose) return dispose end
    self.tasks[#self.tasks + 1] = dispose
    return dispose
end
function Scope:connect(signal, callback)
    local connection = signal:Connect(function(...)
        if self.alive then callback(...) end
    end)
    self:add(function() connection:Disconnect() end)
    return connection
end
function Scope:child()
    local child = Scope.new()
    if not self.alive then child:destroy() return child end
    self.children[child] = true
    child.parent = self
    return child
end
function Scope:patch(target, key, wrapper)
    local original = target[key]
    target[key] = wrapper
    self:add(function() if target[key] == wrapper then target[key] = original end end)
    return original
end
function Scope:destroy()
    if not self.alive then return end
    self.alive = false
    local children = {}
    for child in pairs(self.children) do children[#children + 1] = child end
    for _, child in ipairs(children) do child:destroy() end
    if self.parent then self.parent.children[self] = nil self.parent = nil end
    for i = #self.tasks, 1, -1 do pcall(self.tasks[i]) end
    table.clear(self.tasks)
    table.clear(self.children)
end
return Scope

end)()

local Rules = (function()
local Rules = {}
function Rules.mode(current, selected) return current == selected and 0 or selected end
function Rules.role(player)
    local ranked = player:GetAttribute("RankedRole")
    local team = player.Team and player.Team.Name
    if team == "Killer" then return "killer" end
    if team == "Survivors" then return "survivors" end
    if team then return nil end
    if ranked == "Killer" then return "killer" end
    if ranked == "Survivor" then return "survivors" end
end
function Rules.percent(value)
    if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then return nil end
    return tostring(math.floor(math.clamp(value, 0, 100) + .5)) .. "%"
end
function Rules.zombie(model, isPlayer)
    if isPlayer or not model:IsA("Model") or not model:FindFirstChildOfClass("Humanoid") then return false end
    local ancestor = model.Parent
    while ancestor do
        if ancestor:IsA("WorldModel") or ancestor:IsA("ViewportFrame") then return false end
        ancestor = ancestor.Parent
    end
    local name = string.lower(model.Name)
    local kind = string.lower(tostring(model:GetAttribute("NPCType") or model:GetAttribute("CreatureType") or ""))
    return name:match("^zombie[%s%d_%-]*$") ~= nil or model:GetAttribute("IsZombie") == true
        or model:GetAttribute("Zombie") == true or kind == "zombie" or model:HasTag("Zombie")
end
function Rules.skill(offset, previous, delta, speed)
    if type(offset) ~= "number" or offset ~= offset then return false end
    if offset >= 102 and offset <= 116 then return true end
    if offset >= 96 and offset < 102 then
        local advance = math.clamp(delta or 1 / 60, 0, .05) * (speed or 360 / 1.3)
        return offset + advance >= 102
    end
    return previous ~= nil and previous < 102 and offset > 116 and offset < 145
end
function Rules.text(category, object, player)
    if player then return player.Name end
    if category == "generators" then return Rules.percent(object:GetAttribute("RepairProgress")) or "GEN" end
    return ({pallets = "PALLET", windows = "WINDOW", hooks = "HOOK", exits = "EXIT", traps = "TRAP", zombies = "zombie"})[category] or ""
end
return Rules

end)()

local Visuals = (function()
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

end)()

local Assist = (function()
local Assist = {}
local function path(root, names)
    local object = root
    for name in names:gmatch("[^.]+") do object = object and object:FindFirstChild(name) end
    return object
end
local function down(input, key)
    local ok, value = pcall(function()
        if key == "MouseButton1" then return input:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) end
        if key == "MouseButton2" then return input:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) end
        if key == "MouseButton3" then return input:IsMouseButtonPressed(Enum.UserInputType.MouseButton3) end
        return input:IsKeyDown(Enum.KeyCode[key])
    end)
    return ok and value == true
end
local function vkey(name)
    if type(name) ~= "string" then return nil end
    if #name == 1 then return string.byte(name:upper()) end
    local f = name:match("^F(%d+)$")
    if f then return 111 + tonumber(f) end
    return ({Space = 32, LeftShift = 160, RightShift = 161, LeftControl = 162, RightControl = 163,
        LeftAlt = 164, RightAlt = 165, Return = 13, Tab = 9, Backspace = 8,
        Zero = 48, One = 49, Two = 50, Three = 51, Four = 52, Five = 53, Six = 54, Seven = 55, Eight = 56, Nine = 57,
        Minus = 189, Equals = 187, LeftBracket = 219, RightBracket = 221, BackSlash = 220,
        Semicolon = 186, Quote = 222, Comma = 188, Period = 190, Slash = 191, Backquote = 192})[name]
end
function Assist.mount(hub)
    local S, scope = hub.S, hub.scope:child()
    local self = {scope = scope, remotes = {}, bound = {}, modules = {}, capabilities = {},
        flashPart = nil, challenge = nil, lastGui = nil, lastGoal = nil, previousOffset = nil,
        attempted = false, lastPulse = -10, pressed = {}, native = {}, patches = {}, targetCache = {},
        stats = {gun = 0, flashlight = 0, skill = 0, falls = 0}}
    local function enabled(name) return hub.active and hub.cfg.assist[name] == true end
    local function validCharacter()
        local character = hub.player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if not character or not character.Parent or not humanoid or humanoid.Health <= 50 then return nil end
        if Rules.role(hub.player) ~= "survivors" or hub.player:GetAttribute("IsDead") or hub.player:GetAttribute("HasEscaped") then return nil end
        if character:GetAttribute("IsCarried") or character:GetAttribute("IsHooked") or character:GetAttribute("Trapped") or character:GetAttribute("Rooted") then return nil end
        return character
    end
    self.validCharacter = validCharacter
    function self:target(kind, fresh)
        local camera, own = S.Workspace.CurrentCamera, validCharacter()
        local ownRoot = own and own:FindFirstChild("HumanoidRootPart")
        if not camera or not ownRoot then return nil end
        local cached = self.targetCache[kind]
        if not fresh and kind == "flashlight" and cached and os.clock() - cached.at < .025 and cached.own == own
            and cached.radius == hub.cfg.assist.radius and cached.part.Parent and cached.player.Character == cached.character
            and Rules.role(cached.player) == "killer" and not cached.player:GetAttribute("IsDead")
            and cached.humanoid.Health > 0 then
            local origin = self.flashPart and self.flashPart.Parent and self.flashPart.Position
            if origin then
                local delta = cached.part.Position - origin
                if delta.Magnitude > .01 then return {part = cached.part, character = cached.character, direction = delta.Unit} end
            end
        end
        local best, bestScore
        for _, player in ipairs(S.Players:GetPlayers()) do
            if player ~= hub.player and Rules.role(player) == "killer" and not player:GetAttribute("IsDead") then
                local character = player.Character
                local humanoid = character and character:FindFirstChildOfClass("Humanoid")
                local aim = character and (kind == "flashlight" and character:FindFirstChild("Head")
                    or character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso") or character:FindFirstChild("HumanoidRootPart"))
                if aim and humanoid and humanoid.Health > 0 and character:IsDescendantOf(S.Workspace) then
                    local point, onScreen = camera:WorldToViewportPoint(aim.Position)
                    local centre = camera.ViewportSize * .5
                    local score = (Vector2.new(point.X, point.Y) - centre).Magnitude
                    local origin = kind == "flashlight" and self.flashPart and self.flashPart.Position
                        or (ownRoot.CFrame * CFrame.new(.7, 1.373, -2.5)).Position
                    local delta = aim.Position - origin
                    local range = kind == "flashlight" and 80 or 1000
                    if onScreen and point.Z > 0 and score <= hub.cfg.assist.radius and delta.Magnitude > .01 and delta.Magnitude <= range then
                        local params = RaycastParams.new()
                        params.FilterType, params.IgnoreWater = Enum.RaycastFilterType.Exclude, true
                        local ignore = {own}
                        for _, other in ipairs(S.Players:GetPlayers()) do
                            if other ~= player and other.Character then ignore[#ignore + 1] = other.Character end
                        end
                        params.FilterDescendantsInstances = ignore
                        local hit = S.Workspace:Raycast(origin, delta, params)
                        if not hit or hit.Instance:IsDescendantOf(character) then
                            if not bestScore or score < bestScore then
                                best, bestScore = {part = aim, character = character, player = player, humanoid = humanoid, direction = delta.Unit}, score
                            end
                        end
                    end
                end
            end
        end
        if best then
            best.at, best.own, best.radius = os.clock(), own, hub.cfg.assist.radius
            self.targetCache[kind] = best
        else self.targetCache[kind] = nil end
        return best
    end
    function self:flashlightPose(direction)
        local character = validCharacter()
        local torso = character and character:FindFirstChild("Torso")
        local root = character and character:FindFirstChild("HumanoidRootPart")
        local arm = torso and torso:FindFirstChild("Right Shoulder")
        local joint = root and root:FindFirstChild("RootJoint")
        local neutral = arm and arm:GetAttribute("PortraitNeutralC0")
        if not joint or typeof(neutral) ~= "CFrame" then return nil end
        local basis = joint.C0 * joint.Transform * joint.C1:Inverse()
        local rotation = basis - basis.Position
        local _, yaw = rotation:ToEulerAnglesYXZ()
        local unyaw = CFrame.Angles(0, -yaw, 0) * rotation
        local pitch = math.clamp(math.asin(math.clamp(direction.Y, -1, 1)), -math.pi / 3, math.pi * 5 / 12)
        return arm, unyaw:Inverse() * neutral * CFrame.Angles(0, 0, pitch)
    end
    function self:intercept(remote, args)
        if not hub.active then return false, false end
        if remote == self.remotes.fall and enabled("noFall") and validCharacter() then
            self.stats.falls = self.stats.falls + 1
            return true, false
        end
        if remote == self.remotes.flashActivate then
            local character = hub.player.Character
            if typeof(args[1]) == "Instance" and character and args[1]:IsDescendantOf(character) then
                self.flashPart = args[2] == true and args[1] or nil
            end
        elseif remote == self.remotes.gunFire and enabled("gun") then
            local character = validCharacter()
            if character and typeof(args[1]) == "Instance" and args[1]:IsDescendantOf(character) and typeof(args[2]) == "Vector3" then
                local target = self:target("gun")
                if target then
                    local effects = self.modules.effects
                    local direction = target.direction
                    if effects and type(effects.aimDirection) == "function" then
                        local camera = S.Workspace.CurrentCamera
                        local good, nativeDirection = pcall(effects.aimDirection, character, CFrame.lookAt(camera.CFrame.Position, target.part.Position))
                        if good and typeof(nativeDirection) == "Vector3" and nativeDirection.Magnitude > .001
                            and nativeDirection.Magnitude < math.huge then direction = nativeDirection.Unit end
                    end
                    args[2] = direction self.stats.gun = self.stats.gun + 1 return false, true
                end
            end
        elseif remote == self.remotes.look and enabled("flashlight") and self.flashPart and self.flashPart.Parent then
            if (self.flashPart:GetAttribute("remaining") or 0) > 0 and typeof(args[6]) == "Vector3" then
                local target = self:target("flashlight", true)
                if target then
                    args[6] = target.direction
                    local _, pose = self:flashlightPose(target.direction)
                    if pose and typeof(args[5]) == "CFrame" then args[5] = pose end
                    self.stats.flashlight = self.stats.flashlight + 1
                    return false, true
                end
            end
        end
        return false, false
    end
    local function hookNetwork()
        local hook, method = hub:api("hookmetamethod"), hub:api("getnamecallmethod")
        if not hook or not method then return false end
        local function detach(record)
            if record.owner ~= self then return end
            record.owner = nil
            local getmt = hub:api("getrawmetatable")
            if getmt then
                local readable, mt = pcall(getmt, game)
                if readable and mt and mt.__namecall == record.wrapper then
                    local restored = pcall(hook, game, "__namecall", record.original)
                    if restored then record.installed = false end
                end
            end
        end
        local record = hub.env.VEXED_VD_NETWORK_HOOK
        if type(record) == "table" and record.installed then
            record.owner = self
            scope:add(function() detach(record) end)
            return true
        end
        record = {owner = self, installed = true}
        local wrap = hub:api("newcclosure") or function(fn) return fn end
        local old
        local wrapped = wrap(function(remote, ...)
            local current = record.owner
            if current and current.scope.alive and method() == "FireServer" then
                local args = table.pack(...)
                local ok, block, changed = pcall(current.intercept, current, remote, args)
                if ok and block then return end
                if ok and changed then return old(remote, table.unpack(args, 1, args.n)) end
            end
            return old(remote, ...)
        end)
        local ok, original = pcall(hook, game, "__namecall", wrapped)
        if not ok or type(original) ~= "function" then return false end
        old, record.original, record.wrapper = original, original, wrapped
        hub.env.VEXED_VD_NETWORK_HOOK = record
        -- Never replace a later hook belonging to another script.
        scope:add(function() detach(record) end)
        return true
    end
    self.capabilities.network = hookNetwork()
    local paths = {gunFire = "Items.Twist of Fate.Fire", flashActivate = "Items.Flashlight.Activate",
        look = "Game.UpdateCharacterLook", fall = "Mechanics.Fall", generator = "Generator.SkillCheckEvent",
        healing = "Healing.SkillCheckEvent", scourge = "KillerPerks.kingscourge.KingScourgeStart",
        scourgeEnd = "KillerPerks.kingscourge.KingScourgeEnd"}
    local function challenge(kind, token, character)
        if character ~= hub.player.Character then return end
        if self.challenge and self.challenge.kind == kind and self.challenge.token == token then return end
        self.challenge = {kind = kind, token = token, character = character, at = os.clock()}
        self.attempted, self.previousOffset = false, nil
    end
    function self:refreshRemotes()
        local root = S.Replicated:FindFirstChild("Remotes")
        for key, names in pairs(paths) do
            local remote = path(root, names)
            if remote and not remote:IsA("RemoteEvent") then remote = nil end
            local old = self.bound[key]
            if old and old.remote ~= remote then old.scope:destroy() self.bound[key] = nil end
            self.remotes[key] = remote
            if remote and not self.bound[key] then
                local observer = scope:child()
                self.bound[key] = {remote = remote, scope = observer}
                if key == "generator" then observer:connect(remote.OnClientEvent, function(_, _, token, character) challenge("generator", token, character) end)
                elseif key == "healing" then observer:connect(remote.OnClientEvent, function(_, token, character) challenge("healing", token, character) end)
                elseif key == "scourge" then observer:connect(remote.OnClientEvent, function(_, _, _, token, character) challenge("special", token, character) end)
                elseif key == "scourgeEnd" then observer:connect(remote.OnClientEvent, function(_, token, character)
                    if self.challenge and self.challenge.kind == "special" and self.challenge.token == token and character == hub.player.Character then self.challenge = nil end
                end) end
            end
        end
    end
    self:refreshRemotes()
    local function patch(module, key, factory)
        if not module or type(module[key]) ~= "function" then return false end
        local seen = self.patches[module]
        if seen and seen[key] then return true end
        local original = module[key]
        local wrapper = factory(original)
        local ok = pcall(scope.patch, scope, module, key, wrapper)
        if ok then
            if not seen then seen = {} self.patches[module] = seen end
            seen[key] = true
        end
        return ok
    end
    function self:mountModules()
        if self.modulesReady or not scope.alive then return end
        local animations = hub:module("Survivors.SurvivorAnimationsController")
        local vault = hub:module("Survivors.SurvivorVault")
        local fov = hub:module("FOVController")
        local facing = hub:module("Survivors.SurvivorFacing")
        if fov and self.modules.fov ~= fov then
            self.native.override, self.native.tween = fov.IsOverrideActive, fov.IsTweening
            patch(fov, "IsOverrideActive", function(original)
                return function(...)
                    if hub.active and hub.cfg.camera.fov then return true end
                    return original(...)
                end
            end)
        end
        self.modules.fov = fov
        self.modules.effects = hub:module("Items.TwistOfFate.TwistoffateEffects")
        self.capabilities.haste = patch(animations, "_getSpeedBoost", function(original)
            return function(controller, ...)
                local amount = original(controller, ...)
                if enabled("haste") and controller.character == validCharacter() then return amount * 1.03 end
                return amount
            end
        end)
        local validator = patch(vault, "evaluate", function(original)
            return function(samples, snapshot, ...)
                if enabled("fastVault") and validCharacter() and type(snapshot) == "table" and not snapshot.blocked then
                    return true, "ready", 4
                end
                return original(samples, snapshot, ...)
            end
        end)
        local action = patch(animations, "_onVaultAnimation", function(original)
            return function(controller, point, sprinting, ...)
                if enabled("fastVault") and controller.character == validCharacter() then sprinting = true end
                return original(controller, point, sprinting, ...)
            end
        end)
        self.capabilities.fastVault = validator and action
        self.capabilities.flashFacing = patch(facing, "request", function(original)
            return function(root, direction, ...)
                if enabled("flashlight") and self.flashPart and self.flashPart.Parent then
                    local character = validCharacter()
                    if character and root == character:FindFirstChild("HumanoidRootPart") then
                        local target = self:target("flashlight")
                        if target then direction = target.direction end
                    end
                end
                return original(root, direction, ...)
            end
        end)
        self.modulesReady = animations ~= nil and vault ~= nil and fov ~= nil and facing ~= nil
    end
    function self:flashlightStep()
        local target = enabled("flashlight") and self.flashPart and self.flashPart.Parent
            and (self.flashPart:GetAttribute("remaining") or 0) > 0 and self:target("flashlight")
        if target then
            local arm, pose = self:flashlightPose(target.direction)
            if arm and pose then
                if self.ownedArm and self.ownedArm ~= arm then hub:restoreOwned(self.ownedArm, "C0") end
                self.ownedArm = arm
                hub:writeOwned(arm, "C0", pose)
                return
            end
        end
        if self.ownedArm then hub:restoreOwned(self.ownedArm, "C0") self.ownedArm = nil end
    end
    function self:release()
        for key, release in pairs(self.pressed) do pcall(release) self.pressed[key] = nil end
    end
    scope:add(function() self:release() self.challenge, self.flashPart = nil, nil end)
    function self:pulse(key)
        if not hub:isFocused() or self.pressed[key] or down(S.Input, key) then return false end
        local backends = {}
        local function backend(press, release)
            if press and release then backends[#backends + 1] = {press, release} end
        end
        if key == "MouseButton1" or key == "MouseButton2" then
            local prefix = key == "MouseButton1" and "mouse1" or "mouse2"
            backend(hub:api(prefix .. "press"), hub:api(prefix .. "release"))
        else
            local vk, kp, kr = vkey(key), hub:api("keypress"), hub:api("keyrelease")
            if vk and kp and kr then backend(function() kp(vk) end, function() kr(vk) end) end
            if S.VirtualInput then
                local ok, enum = pcall(function() return Enum.KeyCode[key] end)
                if ok and enum and enum ~= Enum.KeyCode.Unknown then
                    backend(function() S.VirtualInput:SendKeyEvent(true, enum, false, game) end,
                        function() S.VirtualInput:SendKeyEvent(false, enum, false, game) end)
                end
            end
        end
        for _, pair in ipairs(backends) do
            local press, release = pair[1], pair[2]
            local ok, result = pcall(press)
            if ok and result ~= false then
                self.pressed[key] = release
                task.delay(.035, function()
                    if self.pressed[key] == release then pcall(release) self.pressed[key] = nil end
                end)
                return true
            end
            pcall(release)
        end
        return false
    end
    local function visible(object)
        local node = object
        while node and node ~= hub.player do
            if node:IsA("GuiObject") and not node.Visible then return false end
            if node:IsA("LayerCollector") and not node.Enabled then return false end
            node = node.Parent
        end
        return true
    end
    function self:skill(delta, now)
        if not enabled("generator") and not enabled("healing") and not enabled("special") then return end
        if not hub:isFocused() then self:release() return end
        local character = validCharacter()
        if not character or S.Input:GetFocusedTextBox() then return end
        local pg = hub.player:FindFirstChildOfClass("PlayerGui")
        local gui = pg and pg:FindFirstChild("SkillCheckPromptGui")
        local check = gui and gui:FindFirstChild("Check")
        local line, goal = check and check:FindFirstChild("Line"), check and check:FindFirstChild("Goal")
        if not line or not goal or not visible(check) then
            if self.challenge and self.challenge.started then self.challenge = nil end
            self.lastGui, self.lastGoal, self.previousOffset, self.attempted = nil, nil, nil, false
            return
        end
        local context = character:FindFirstChild("CheckInterractable")
        local repairing = context and context:GetAttribute("isRepairing")
        local healing = context and context:GetAttribute("isHealing")
        local current = self.challenge and self.challenge.character == character and self.challenge
        if current then current.started = true end
        local kind = healing and "healing" or (repairing and current and current.kind == "special" and "special")
            or (repairing and "generator")
        if not kind or not enabled(kind) then return end
        if self.lastGui ~= check or (kind == "special" and self.lastGoal ~= goal.Rotation) then
            self.attempted, self.previousOffset = false, nil
        end
        self.lastGui, self.lastGoal = check, goal.Rotation
        local offset = line.Rotation - goal.Rotation
        local rotationSpeed = 360 / math.max(1.3 * (character:GetAttribute("skillcheckspeed") or 1), .4)
        if not self.attempted and now - self.lastPulse > .09 and Rules.skill(offset, self.previousOffset, delta, rotationSpeed) then
            -- Stay inside the actual best-result interval while the native key handler runs.
            local previous = line.Rotation
            line.Rotation = goal.Rotation + 109
            local key = hub.player:GetAttribute("kb_skillcheck") or "Space"
            if self:pulse(key) then
                self.attempted, self.lastPulse = true, now
                self.stats.skill = self.stats.skill + 1
            else
                line.Rotation = previous
                if now - self.lastPulse > 3 then hub:report("skill-input", "Skill-check input is unavailable or its key is already held") self.lastPulse = now end
            end
        end
        self.previousOffset = offset
    end
    scope:connect(hub.player.CharacterRemoving, function() self:release() self.challenge, self.flashPart, self.lastGui = nil, nil, nil end)
    return self
end
return Assist

end)()

local Ui = (function()
local Ui = {}
function Ui.mount(hub)
    local S, scope = hub.S, hub.scope:child()
    local self = {scope = scope, rows = {}, dragging = nil, slider = nil, pageScope = nil, style = false, capturing = false}
    local C = {bg = Color3.fromRGB(15, 18, 25), side = Color3.fromRGB(19, 24, 33), panel = Color3.fromRGB(25, 31, 42),
        line = Color3.fromRGB(44, 54, 70), text = Color3.fromRGB(237, 242, 249), dim = Color3.fromRGB(155, 170, 190),
        accent = Color3.fromRGB(107, 223, 190), selected = Color3.fromRGB(37, 80, 74), off = Color3.fromRGB(37, 44, 57)}
    local function make(class, properties, parent)
        local object = Instance.new(class)
        for key, value in pairs(properties or {}) do object[key] = value end
        object.Parent = parent
        return object
    end
    local function round(object, radius)
        make("UICorner", {CornerRadius = UDim.new(0, radius or 8)}, object)
        return object
    end
    local function label(parent, text, x, y, w, h, size, colour)
        return make("TextLabel", {Text = text, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
            BackgroundTransparency = 1, BorderSizePixel = 0, Font = Enum.Font.Gotham, TextSize = size or 12,
            TextColor3 = colour or C.text, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd}, parent)
    end
    local function button(parent, text, x, y, w, h)
        return round(make("TextButton", {Text = text, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
            BackgroundColor3 = C.off, BorderSizePixel = 0, Font = Enum.Font.GothamMedium, TextSize = 11,
            TextColor3 = C.text, AutoButtonColor = true}, parent), 7)
    end
    local pg = hub.player:FindFirstChildOfClass("PlayerGui") or hub.player:WaitForChild("PlayerGui", 10)
    assert(pg, "PlayerGui unavailable")
    local gui = make("ScreenGui", {Name = "VexedVD_Hub", ResetOnSpawn = false, IgnoreGuiInset = true,
        DisplayOrder = 475, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}, pg)
    scope:add(function() gui:Destroy() end)
    self.gui = gui
    local window = round(make("Frame", {Name = "Window", Size = UDim2.fromOffset(720, 592),
        AnchorPoint = Vector2.new(.5, .5), BackgroundColor3 = C.bg, BorderSizePixel = 0, Active = true}, gui), 14)
    self.window = window
    local scale = make("UIScale", {}, window)
    local side = round(make("Frame", {Size = UDim2.fromOffset(136, 592), BackgroundColor3 = C.side, BorderSizePixel = 0}, window), 14)
    label(side, "V I O L E N C E", 15, 23, 116, 20, 12, C.accent)
    label(side, "DISTRICT", 15, 44, 116, 28, 21)
    label(side, "HUB  /  " .. hub.version, 15, 76, 116, 18, 10, C.dim)
    local title = label(window, "Visuals", 157, 20, 470, 28, 22)
    local subtitle = label(window, "Your view, your settings.", 157, 52, 485, 20, 11, C.dim)
    local close = button(window, "HIDE", 646, 24, 56, 28)
    local body = make("ScrollingFrame", {Position = UDim2.fromOffset(157, 89), Size = UDim2.fromOffset(546, 476),
        BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = C.line,
        CanvasSize = UDim2.fromOffset(0, 0), ScrollingDirection = Enum.ScrollingDirection.Y}, window)
    self.body = body
    local toast = label(window, "", 157, 567, 545, 17, 10, C.accent)
    self.toast = function(message)
        toast.Text = tostring(message)
        local value = toast.Text
        task.delay(4, function() if scope.alive and toast.Text == value then toast.Text = "" end end)
    end
    local tabs = {}
    local draw
    for i, page in ipairs({"Visuals", "Assistance", "Camera"}) do
        local b = button(side, page, 10, 124 + (i - 1) * 48, 116, 37)
        b.TextSize = 12
        tabs[page] = b
        scope:connect(b.Activated, function() self.style = false hub:set({"page"}, page) draw() end)
    end
    local styleButton = button(side, "COLOURS & STYLE", 10, 286, 116, 33)
    scope:connect(styleButton.Activated, function() self.style = true draw() end)
    local key = button(side, "RIGHT SHIFT", 10, 461, 116, 31)
    label(side, "Menu key", 14, 441, 105, 17, 10, C.dim)
    scope:connect(key.Activated, function() self.capturing = true key.Text = "PRESS A KEY" end)
    local unload = button(side, "UNLOAD", 10, 511, 116, 31)
    local save = button(side, "Auto-save on", 10, 554, 116, 26)
    save.TextSize, save.BackgroundTransparency, save.TextColor3 = 9, 1, C.dim
    self.saveFailed = false
    function self:setSaveState(text, failed)
        self.saveFailed, save.Text = failed, text
        save.TextColor3 = failed and Color3.fromRGB(255, 170, 130) or C.dim
    end
    scope:connect(save.Activated, function() if self.saveFailed then hub:save() end end)
    scope:connect(unload.Activated, function() hub:Destroy() end)
    scope:connect(close.Activated, function() self:setVisible(false) end)
    local function stateButton(b, on)
        b.BackgroundColor3 = on and C.selected or C.off
        b.TextColor3 = on and C.accent or C.dim
    end
    local function row(y, heading, description)
        local row = round(make("Frame", {Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(540, 48),
            BackgroundColor3 = C.panel, BorderSizePixel = 0}, body), 8)
        label(row, heading, 12, 6, 398, 19, 12)
        label(row, description, 12, 27, 408, 14, 10, C.dim)
        return row
    end
    local function toggle(y, heading, description, setting)
        local r = row(y, heading, description)
        local b = button(r, "OFF", 432, 9, 96, 30)
        local refresh = function()
            local on = hub:get(setting) == true
            b.Text = on and "ON" or "OFF"
            stateButton(b, on)
        end
        self.rows[#self.rows + 1] = refresh
        self.pageScope:connect(b.Activated, function()
            local wanted = not hub:get(setting)
            local ok, reason = hub:canEnable(setting, wanted)
            if not ok then self.toast(reason) return end
            hub:set(setting, wanted)
        end)
        refresh()
    end
    local function number(y, heading, setting, low, high, step, logarithmic, suffix)
        label(body, heading, 3, y, 370, 20, 12)
        local box = round(make("TextBox", {Position = UDim2.fromOffset(424, y - 2), Size = UDim2.fromOffset(112, 26),
            Text = "", BackgroundColor3 = C.off, BorderSizePixel = 0, Font = Enum.Font.GothamMedium,
            TextSize = 11, TextColor3 = C.text, ClearTextOnFocus = false}, body), 6)
        local hit = make("Frame", {Name = "SliderHitArea", Position = UDim2.fromOffset(0, y + 22), Size = UDim2.fromOffset(536, 28),
            BackgroundTransparency = 1, BorderSizePixel = 0, Active = true}, body)
        local track = round(make("Frame", {Position = UDim2.fromOffset(5, 10), Size = UDim2.fromOffset(526, 6),
            BackgroundColor3 = C.line, BorderSizePixel = 0}, hit), 3)
        local fill = round(make("Frame", {Size = UDim2.fromScale(.5, 1), BackgroundColor3 = C.accent, BorderSizePixel = 0}, track), 3)
        local knob = round(make("Frame", {Size = UDim2.fromOffset(14, 14), AnchorPoint = Vector2.new(.5, .5),
            Position = UDim2.fromScale(.5, .5), BackgroundColor3 = C.text, BorderSizePixel = 0}, track), 7)
        local function alpha(value)
            return logarithmic and math.log(value / low) / math.log(high / low) or (value - low) / (high - low)
        end
        local function refresh()
            local value = hub:get(setting)
            local ratio = math.clamp(alpha(value), 0, 1)
            fill.Size, knob.Position = UDim2.fromScale(ratio, 1), UDim2.fromScale(ratio, .5)
            if not box:IsFocused() then box.Text = string.format(step < 1 and "%.2f" or "%.0f", value) .. (suffix or "") end
        end
        self.rows[#self.rows + 1] = refresh
        local function change(x)
            local ratio = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
            local value = logarithmic and low * (high / low) ^ ratio or low + (high - low) * ratio
            value = math.clamp(math.floor(value / step + .5) * step, low, high)
            hub:set(setting, value, true)
        end
        self.pageScope:connect(hit.InputBegan, function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                self.slider = change change(input.Position.X)
            end
        end)
        self.pageScope:connect(box.FocusLost, function()
            local cleaned = box.Text:gsub("[^%d%.%-]", "")
            local value = tonumber(box.Text) or tonumber(cleaned)
            if value and value == value then hub:set(setting, math.clamp(value, low, high)) else refresh() end
        end)
        refresh()
    end
    local names = {killer = "Killer", survivors = "Survivors", generators = "Generators", pallets = "Pallets", windows = "Windows",
        hooks = "Hooks", exits = "Exit gates", traps = "Traps", zombies = "Zombies", carrying = "Killer carrying"}
    function self:closePalette()
        if self.paletteScope then self.paletteScope:destroy() self.paletteScope = nil end
    end
    local function style()
        title.Text, subtitle.Text = "Visual style", "Click a colour for presets, or enter your own hex colour."
        local back = button(body, "BACK", 0, 0, 72, 27)
        self.pageScope:connect(back.Activated, function() self.style = false draw() end)
        for i, category in ipairs({"killer", "survivors", "generators", "pallets", "windows", "hooks", "exits", "traps", "zombies", "carrying"}) do
            local x, y = ((i - 1) % 2) * 274, 38 + math.floor((i - 1) / 2) * 35
            label(body, names[category], x + 3, y + 3, 104, 18, 11)
            local swatch = button(body, "", x + 112, y + 3, 20, 20)
            swatch.Name, swatch.BackgroundColor3 = "Colour_" .. category, Color3.fromHex(hub.cfg.colours[category])
            local box = round(make("TextBox", {Position = UDim2.fromOffset(x + 140, y), Size = UDim2.fromOffset(124, 26),
                BackgroundColor3 = C.off, BorderSizePixel = 0, ClearTextOnFocus = false, Text = "#" .. hub.cfg.colours[category],
                TextSize = 11, TextColor3 = C.text, Font = Enum.Font.GothamMedium}, body), 5)
            self.pageScope:connect(swatch.Activated, function()
                self:closePalette()
                local paletteScope = self.pageScope:child()
                self.paletteScope = paletteScope
                local palette = round(make("Frame", {Name = "ColourPresets", Position = UDim2.fromOffset(157 + math.min(x + 100, 288), 89 + y + 29),
                    Size = UDim2.fromOffset(250, 40), BackgroundColor3 = C.line, BorderSizePixel = 0, ZIndex = 10}, window), 7)
                paletteScope:add(function() palette:Destroy() end)
                for index, hex in ipairs({"FF687D", "70BDFF", "F4CD69", "78DDB8", "AFA4FF", "EEA56D", "F2F5FA", "B3D378"}) do
                    local preset = button(palette, "", 8 + (index - 1) * 26, 8, 20, 24)
                    preset.Name, preset.BackgroundColor3, preset.ZIndex = "Preset_" .. hex, Color3.fromHex(hex), 11
                    paletteScope:connect(preset.Activated, function()
                        hub:set({"colours", category}, hex)
                        box.Text, swatch.BackgroundColor3 = "#" .. hex, Color3.fromHex(hex)
                        self:closePalette()
                    end)
                end
                local dismiss = button(palette, "×", 220, 8, 23, 24)
                dismiss.ZIndex = 11
                paletteScope:connect(dismiss.Activated, function() self:closePalette() end)
            end)
            self.pageScope:connect(box.FocusLost, function()
                local value = box.Text:gsub("^#", ""):upper()
                if #value == 6 and value:match("^%x+$") then hub:set({"colours", category}, value) end
                box.Text = "#" .. hub.cfg.colours[category]
                swatch.BackgroundColor3 = Color3.fromHex(hub.cfg.colours[category])
            end)
        end
        number(232, "Aura / outline strength", {"style", "strength"}, .05, 1, .01)
        number(294, "Tag size", {"style", "tagSize"}, 10, 24, 1)
        number(356, "Maximum visual distance", {"style", "distance"}, 50, 1000000, 1, true, " studs")
        body.CanvasSize = UDim2.fromOffset(0, 420)
    end
    draw = function()
        if self.slider then hub:save() end
        self.slider = nil
        self:closePalette()
        if self.pageScope then self.pageScope:destroy() end
        self.pageScope = scope:child()
        table.clear(self.rows)
        for _, child in ipairs(body:GetChildren()) do child:Destroy() end
        body.CanvasPosition = Vector2.new()
        body.CanvasSize = UDim2.fromOffset(0, 465)
        for page, b in pairs(tabs) do stateButton(b, not self.style and page == hub.cfg.page) end
        stateButton(styleButton, self.style)
        title.Text = hub.cfg.page
        if self.style then style() return end
        if hub.cfg.page == "Visuals" then
            subtitle.Text = "Players use outlines. Tags appear above their targets."
            for i, category in ipairs(Config.categories) do
                local y = (i - 1) * 39
                label(body, names[category], 4, y + 7, 230, 23, 12)
                local human = category == "killer" or category == "survivors"
                local a = button(body, human and "OUTLINE" or "AURA", 245, y + 3, 122, 30)
                local b = button(body, human and "OUTLINE & TAG" or "AURA & TAG", 375, y + 3, 161, 30)
                self.rows[#self.rows + 1] = function()
                    stateButton(a, hub.cfg.modes[category] == 1)
                    stateButton(b, hub.cfg.modes[category] == 2)
                end
                self.pageScope:connect(a.Activated, function() hub:set({"modes", category}, Rules.mode(hub.cfg.modes[category], 1)) end)
                self.pageScope:connect(b.Activated, function() hub:set({"modes", category}, Rules.mode(hub.cfg.modes[category], 2)) end)
            end
            toggle(356, "Objective state colours", "Use state colours when the game exposes them.", {"style", "states"})
            toggle(410, "Killer carrying cue", "Change the outline colour while carrying.", {"style", "carryCue"})
            body.CanvasSize = UDim2.fromOffset(0, 466)
        elseif hub.cfg.page == "Assistance" then
            subtitle.Text = "Choose your assistance. Experimental controls need match testing."
            local options = {
                {"Twist of Fate silent aim", "Your shots, aimed at the visible killer.", "gun"},
                {"Flashlight beam assist", "Assist the beam while you use the flashlight.", "flashlight"},
                {"Perfect generator checks", "Best-result timing for generator checks.", "generator"},
                {"Perfect healing checks", "Best-result timing for healing checks.", "healing"},
                {"Special skill checks", "King's Scourge repeated checks.", "special"},
                {"Always fast vault", "Experimental fast-tier requests.", "fastVault"},
                {"No fall slowdown", "Experimental landing-penalty prevention.", "noFall"},
                {"3% haste", "Add 3% to native movement calculations.", "haste"},
            }
            for i, item in ipairs(options) do toggle((i - 1) * 52, item[1], item[2], {"assist", item[3]}) end
            number(423, "Aim selection radius", {"assist", "radius"}, 30, 2000, 1, false, " px")
            body.CanvasSize = UDim2.fromOffset(0, 474)
        else
            subtitle.Text = "Your preferred view, restored after temporary game camera states."
            toggle(0, "Zoom unlocker", "Allow the camera to zoom farther out.", {"camera", "zoom"})
            number(68, "Maximum zoom distance", {"camera", "zoomDistance"}, 8, 1000000, 1, true, " studs")
            toggle(143, "Custom field of view", "Use your chosen base FOV.", {"camera", "fov"})
            number(211, "Field of view", {"camera", "fovValue"}, 40, 120, 1, false, " degrees")
            toggle(290, "Preserve normal aiming zoom", "Let items aim normally, then restore your base view.", {"camera", "preserveAim"})
        end
        self:refresh()
    end
    function self:refresh()
        for _, refresh in ipairs(self.rows) do refresh() end
        key.Text = self.capturing and "PRESS A KEY" or hub.cfg.menuKey:upper()
    end
    function self:fit()
        local camera = S.Workspace.CurrentCamera
        local size = camera and camera.ViewportSize or Vector2.new(1280, 720)
        local factor = math.max(.1, math.min(1, (size.X - 24) / 720, (size.Y - 40) / 592))
        scale.Scale = factor
        local half = Vector2.new(720, 592) * (factor * .5)
        local x = math.clamp(hub.cfg.position.x * size.X, half.X + 8, math.max(half.X + 8, size.X - half.X - 8))
        local y = math.clamp(hub.cfg.position.y * size.Y, half.Y + 8, math.max(half.Y + 8, size.Y - half.Y - 8))
        window.Position = UDim2.fromOffset(x, y)
    end
    function self:setVisible(value)
        if not value then self:finishInteractions() end
        window.Visible = value
        self:updateMouse()
        hub:set({"menuVisible"}, value)
    end
    function self:updateMouse()
        local open = hub.active and window.Visible
        close.Modal = open
        if open then
            hub:writeOwned(S.Input, "MouseBehavior", Enum.MouseBehavior.Default)
            hub:writeOwned(S.Input, "MouseIconEnabled", true)
        else
            hub:restoreOwned(S.Input, "MouseBehavior")
            hub:restoreOwned(S.Input, "MouseIconEnabled")
        end
    end
    function self:finishInteractions()
        self.slider = nil
        self.capturing = false
        self:closePalette()
        if self.dragging then
            self.dragging = nil
            local camera = S.Workspace.CurrentCamera
            local size = camera and camera.ViewportSize
            if size and size.X > 0 and size.Y > 0 then
                hub:set({"position"}, {x = window.Position.X.Offset / size.X, y = window.Position.Y.Offset / size.Y}, true)
                self:fit()
            end
        end
        if hub.dirty then hub:save() end
        self:refresh()
    end
    scope:connect(window.InputBegan, function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
        local point = Vector2.new(input.Position.X, input.Position.Y)
        if point.Y - window.AbsolutePosition.Y > 82 * scale.Scale then return end
        if point.X - window.AbsolutePosition.X > 620 * scale.Scale then return end
        self.dragging = {at = point, position = window.AbsolutePosition + window.AbsoluteSize * .5}
    end)
    scope:connect(S.Input.InputChanged, function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            if self.slider then self.slider(input.Position.X)
            elseif self.dragging then
                local point = Vector2.new(input.Position.X, input.Position.Y)
                local position = self.dragging.position + point - self.dragging.at
                window.Position = UDim2.fromOffset(position.X, position.Y)
            end
        end
    end)
    scope:connect(S.Input.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            if self.slider or self.dragging then self:finishInteractions() end
        end
    end)
    draw()
    window.Visible = hub.cfg.menuVisible
    self:updateMouse()
    self:fit()
    return self
end
return Ui

end)()

if game.GameId ~= 6739698191 then return end
if not game:IsLoaded() then game.Loaded:Wait() end
local env = type(getgenv) == "function" and getgenv() or _G
local globals = getfenv(0)
local previous = env.VEXED_VD_HUB
if type(previous) == "table" and type(previous.Destroy) == "function" then pcall(previous.Destroy, previous) end
local S = {Players = game:GetService("Players"), Replicated = game:GetService("ReplicatedStorage"),
    Workspace = game:GetService("Workspace"), Run = game:GetService("RunService"), Tags = game:GetService("CollectionService"),
    Input = game:GetService("UserInputService"), Http = game:GetService("HttpService"), Actions = game:GetService("ContextActionService")}
pcall(function() S.VirtualInput = game:GetService("VirtualInputManager") end)
local player = S.Players.LocalPlayer
if not player then return end
local hub = {version = "1.1.1", active = true, S = S, player = player, env = env, scope = Scope.new(),
    errors = {}, modules = {}, owned = {}, nextMaintenance = 0, lastViewport = nil, focused = false, dirty = false}
env.VEXED_VD_HUB = hub
function hub:api(name)
    local value = self.env[name] or globals[name]
    return type(value) == "function" and value or nil
end
local io = {read = hub:api("readfile"), write = hub:api("writefile"),
    encode = function(value) return S.Http:JSONEncode(value) end,
    decode = function(value) return S.Http:JSONDecode(value) end}
hub.cfg, hub.configSource = Config.load(io)
function hub:report(key, message)
    self.errors[key] = (self.errors[key] or 0) + 1
    if self.errors[key] <= 3 then warn("[VD HUB] " .. tostring(key) .. ": " .. tostring(message)) end
end
function hub:save()
    self.saveDue = nil
    local ok, reason = Config.save(io, self.cfg)
    self.dirty = not ok
    local changed = self.saveState ~= ok
    self.saveState = ok
    if self.ui then self.ui:setSaveState(ok and "Saved" or "Not saved · retry", not ok) end
    if not ok then
        self:report("settings", reason)
        if changed and self.ui then self.ui.toast("Settings could not be saved. Click the save indicator to retry.") end
    end
    return ok
end
function hub:get(keys)
    local value = self.cfg
    for _, key in ipairs(keys) do value = value[key] end
    return value
end
function hub:set(keys, value, deferred)
    local cursor = self.cfg
    for i = 1, #keys - 1 do cursor = cursor[keys[i]] end
    cursor[keys[#keys]] = value
    self.cfg = Config.sanitize(self.cfg)
    self.dirty = true
    if deferred then
        self.saveDue = os.clock() + .3
        if self.ui then self.ui:setSaveState("Saving…", false) end
    else self:save() end
    if self.ui then self.ui:refresh() end
    if self.visuals then self.visuals.next = 0 end
end
function hub:isFocused()
    local probe = self:api("isrbxactive") or self:api("isgameactive")
    if probe then
        local ok, value = pcall(probe)
        if ok and type(value) == "boolean" then return value end
    end
    return self.focused
end
function hub:module(names)
    local object = S.Replicated:FindFirstChild("Modules")
    for name in names:gmatch("[^.]+") do object = object and object:FindFirstChild(name) end
    if not object or not object:IsA("ModuleScript") then return nil end
    local record = self.modules[names]
    if record and record.object == object then return record.value end
    local ok, value = pcall(require, object)
    if ok and type(value) == "table" then self.modules[names] = {object = object, value = value} return value end
    self:report("module:" .. names, ok and "Unexpected module value" or value)
end
function hub:canEnable(keys, wanted)
    if not wanted or keys[1] ~= "assist" then return true end
    if not self.assist then return false, "Assistance is preparing. Try again in a moment." end
    local name, cap = keys[2], self.assist.capabilities
    if name == "gun" or name == "noFall" then
        return cap.network == true, "This executor does not expose the required aim / fall hook."
    end
    if name == "flashlight" then
        return cap.network == true and cap.flashFacing == true, "Flashlight support is unavailable or still preparing."
    end
    if name == "haste" or name == "fastVault" then
        return cap[name] == true, "Movement support is unavailable or still preparing."
    end
    if name == "generator" or name == "healing" or name == "special" then
        local supported = S.VirtualInput ~= nil or (self:api("keypress") and self:api("keyrelease"))
        return not not supported, "This executor needs a working keyboard input API."
    end
    return true
end
function hub:writeOwned(object, key, value)
    local fields = self.owned[object]
    if not fields then fields = {} self.owned[object] = fields end
    local record = fields[key]
    if not record then record = {original = object[key]} fields[key] = record end
    if object[key] ~= value then object[key] = value end
    record.last = value
end
function hub:restoreOwned(object, key)
    local fields = self.owned[object]
    local record = fields and fields[key]
    if not record then return end
    pcall(function() if object[key] == record.last then object[key] = record.original end end)
    fields[key] = nil
    if not next(fields) then self.owned[object] = nil end
end
function hub:cameraStep()
    local camera = S.Workspace.CurrentCamera
    if not camera then return end
    if self.lastOwnedCamera and self.lastOwnedCamera ~= camera then self:restoreOwned(self.lastOwnedCamera, "FieldOfView") end
    self.lastOwnedCamera = camera
    if self.cfg.camera.zoom then self:writeOwned(player, "CameraMaxZoomDistance", math.max(player.CameraMinZoomDistance, self.cfg.camera.zoomDistance))
    else self:restoreOwned(player, "CameraMaxZoomDistance") end
    if camera.CameraType == Enum.CameraType.Scriptable then return end
    local native, modules = self.assist and self.assist.native, self.assist and self.assist.modules
    local fovModule = modules and modules.fov
    local override = native and native.override and native.override(fovModule)
    local tweening = native and native.tween and native.tween(fovModule)
    local aiming = player:GetAttribute("TofAimZoom") == true or (self.assist and self.assist.flashPart ~= nil) or override
    if self.cfg.camera.fov then
        if not self.cfg.camera.preserveAim or (not aiming and not tweening) then self:writeOwned(camera, "FieldOfView", self.cfg.camera.fovValue) end
    else self:restoreOwned(camera, "FieldOfView") end
end
local menuAction, captureAction = "VexedVD_MenuKey", "VexedVD_CaptureKey"
function hub:bindMenuKey()
    S.Actions:UnbindAction(menuAction)
    local ok, key = pcall(function() return Enum.KeyCode[self.cfg.menuKey] end)
    if not ok or not key or key == Enum.KeyCode.Unknown then
        key = Enum.KeyCode.RightShift
        self:set({"menuKey"}, "RightShift")
    end
    S.Actions:BindActionAtPriority(menuAction, function(_, state)
        if not self.active or not self.ui or self.ui.capturing or S.Input:GetFocusedTextBox() then return Enum.ContextActionResult.Pass end
        if state == Enum.UserInputState.Begin then self.ui:setVisible(not self.ui.window.Visible) end
        return Enum.ContextActionResult.Sink
    end, false, 4000, key)
end
function hub:GetReport()
    return {version = self.version, running = self.active, settings_source = self.configSource,
        capabilities = self.assist and self.assist.capabilities, actions = self.assist and self.assist.stats,
        highlights = self.visuals and self.visuals.highlightCount, errors = self.errors}
end
function hub:Destroy()
    if not self.active then return end
    if self.ui then self.ui:finishInteractions() end
    self:save()
    self.active = false
    self.scope:destroy()
    local objects = {}
    for object in pairs(self.owned) do objects[#objects + 1] = object end
    for _, object in ipairs(objects) do
        local keys = {}
        for key in pairs(self.owned[object]) do keys[#keys + 1] = key end
        for _, key in ipairs(keys) do self:restoreOwned(object, key) end
    end
    self.ui, self.visuals, self.assist = nil, nil, nil
end
hub.scope:add(function() S.Actions:UnbindAction(menuAction) S.Actions:UnbindAction(captureAction) end)
local ok, failure = xpcall(function()
    hub.ui = Ui.mount(hub)
    hub.visuals = Visuals.mount(hub)
    hub.assist = Assist.mount(hub)
    hub.scope:connect(S.Input.WindowFocused, function() hub.focused = true end)
    hub.scope:connect(S.Input.WindowFocusReleased, function()
        hub.focused = false
        hub.assist:release()
        hub.ui:finishInteractions()
        if hub.dirty then hub:save() end
    end)
    hub.scope:connect(S.Input.InputBegan, function() hub.focused = true end)
    hub:bindMenuKey()
    S.Actions:BindActionAtPriority(captureAction, function(_, state, input)
        if not hub.active or not hub.ui.capturing then return Enum.ContextActionResult.Pass end
        if state == Enum.UserInputState.Begin then
            hub.ui.capturing = false
            if input.KeyCode ~= Enum.KeyCode.Unknown and input.KeyCode ~= Enum.KeyCode.Escape then
                hub:set({"menuKey"}, input.KeyCode.Name) hub:bindMenuKey()
            end
            hub.ui:refresh()
        end
        return Enum.ContextActionResult.Sink
    end, false, 4500, Enum.UserInputType.Keyboard)
    local renderName = "VexedVD_Render"
    local function prepareModules()
        if hub.assist.moduleTask or hub.assist.modulesReady then return end
        hub.assist.moduleTask = true
        task.spawn(function()
            local owner = hub.assist
            if not owner then return end
            local ready, err = pcall(owner.mountModules, owner)
            owner.moduleTask = false
            if not ready then hub:report("assistance-modules", err) end
        end)
    end
    S.Run:BindToRenderStep(renderName, Enum.RenderPriority.Last.Value + 5, function(delta)
        if not hub.active then return end
        local mouseOk, mouseErr = pcall(hub.ui.updateMouse, hub.ui)
        if not mouseOk then hub:report("menu-cursor", mouseErr) end
        local cameraOk, err = pcall(hub.cameraStep, hub)
        if not cameraOk then hub:report("camera", err) end
        local skillOk, skillErr = pcall(hub.assist.skill, hub.assist, delta, os.clock())
        if not skillOk then hub:report("skill", skillErr) end
        local flashOk, flashErr = pcall(hub.assist.flashlightStep, hub.assist)
        if not flashOk then hub:report("flashlight", flashErr) end
    end)
    hub.scope:add(function() S.Run:UnbindFromRenderStep(renderName) end)
    hub.scope:connect(S.Run.Heartbeat, function()
        local now = os.clock()
        if hub.dirty and hub.saveDue and now >= hub.saveDue then hub:save() end
        local good, err = pcall(hub.visuals.step, hub.visuals, now)
        if not good then hub:report("visuals", err) end
        if now >= hub.nextMaintenance then
            hub.nextMaintenance = now + 1
            hub.assist:refreshRemotes()
            prepareModules()
            local camera = S.Workspace.CurrentCamera
            if camera and camera.ViewportSize ~= hub.lastViewport then hub.lastViewport = camera.ViewportSize hub.ui:fit() end
        end
    end)
    hub.scope:connect(player.OnTeleport, function() hub:save() end)
    prepareModules()
end, function(err) return tostring(err) .. "\n" .. debug.traceback() end)
if not ok then
    hub:report("startup", failure)
    hub:Destroy()
    return hub
end
print("[VD HUB] " .. hub.version .. " ready. " .. hub.cfg.menuKey .. " opens the menu. Settings save automatically.")
return hub

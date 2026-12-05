local Visuals = {}
local colors = {
    enemy = Color3.fromRGB(249, 93, 111), ally = Color3.fromRGB(96, 165, 250),
    neutral = Color3.fromRGB(166, 184, 196),
}
local priority = {enemy = 3, ally = 2, neutral = 1}

local function wanted(player, character)
    local junk = player:FindFirstChild("PlayerJunk")
    local level = junk and junk:FindFirstChild("WantedLevel")
    if level and level:IsA("ValueBase") and Core.finite(level.Value) then return math.clamp(level.Value, 0, 3) end
    local attribute = player:GetAttribute("WantedLevel")
    if Core.finite(attribute) then return math.clamp(attribute, 0, 3) end
    local board = character and character:FindFirstChild("WantedBillboard", true)
    local text = board and board:FindFirstChild("text")
    return if text and text:IsA("TextLabel") then Core.stars(text.Text) else nil
end

local function sequenceAt(sequence, t)
    local points = sequence.Keypoints
    if t <= points[1].Time then return points[1].Value end
    for i = 1, #points - 1 do
        local a, b = points[i], points[i + 1]
        if t <= b.Time then return a.Value + (b.Value - a.Value) * ((t - a.Time) / math.max(0.0001, b.Time - a.Time)) end
    end
    return points[#points].Value
end

function Visuals.new(ctx)
    local s, scope = ctx.services, ctx.scope
    local api = {groups = {}, count = 0, threat = "No streamed opponents nearby", mapStatus = "Waiting for minimap"}
    local roster, mapCandidates, worldPool, mapPool = {}, {}, {}, {}
    local poolRoot = scope:own(Instance.new("Folder"))
    poolRoot.Name, poolRoot.Parent = "VexedBVSTargets", ctx.gui
    local map, host, layer, settings, nextSettings = nil, nil, nil, nil, 0
    local function addPlayer(p) if p ~= ctx.player then roster[p] = true end end
    for _, p in s.Players:GetPlayers() do addPlayer(p) end
    scope:connect(s.Players.PlayerAdded, addPlayer)
    scope:connect(s.Players.PlayerRemoving, function(p) roster[p] = nil end)
    local function consider(node)
        if node:IsA("ViewportFrame") then mapCandidates[node] = true end
    end
    for _, node in ctx.guiParent:GetDescendants() do consider(node) end
    scope:connect(ctx.guiParent.DescendantAdded, consider)
    scope:add(function()
        if layer then layer:Destroy() end
        table.clear(roster)
        table.clear(mapCandidates)
    end)

    local function worldItem(index)
        if worldPool[index] then return worldPool[index] end
        local highlight = Instance.new("Highlight")
        highlight.Name = "Outline"
        highlight.FillTransparency = 1
        highlight.OutlineTransparency = 0.05
        highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        highlight.Enabled, highlight.Parent = false, poolRoot
        local tag = Instance.new("BillboardGui")
        tag.Name, tag.AlwaysOnTop, tag.LightInfluence = "Name", true, 0
        tag.Size, tag.StudsOffsetWorldSpace = UDim2.fromOffset(220, 28), Vector3.new(0, 4, 0)
        tag.Enabled, tag.Parent = false, ctx.gui
        scope:own(tag)
        local label = Instance.new("TextLabel")
        label.Size, label.BackgroundTransparency = UDim2.fromScale(1, 1), 1
        label.Font, label.TextSize = Enum.Font.GothamMedium, 12
        label.TextStrokeTransparency, label.Parent = 0.35, tag
        local item = {highlight = highlight, tag = tag, label = label}
        worldPool[index] = item
        return item
    end

    local function clearMap()
        if layer then layer:Destroy() end
        layer, host, map = nil, nil, nil
        table.clear(mapPool)
    end
    local function getMap(now)
        if map and (not map.Parent or not host.Parent or not layer.Parent) then clearMap() end
        if not map then
            for node in pairs(mapCandidates) do
                if not node.Parent then mapCandidates[node] = nil
                elseif node.CurrentCamera and node.CurrentCamera.Name == "MinimapCamera" then
                    local container = node.Parent:FindFirstChild("Blip Container")
                    if container and container:IsA("GuiObject") then
                        map, host = node, container
                        layer = Instance.new("Frame")
                        layer.Name, layer.Size, layer.BackgroundTransparency = "VexedBVSMarkers", UDim2.fromScale(1, 1), 1
                        layer.ClipsDescendants, layer.ZIndex, layer.Parent = true, 30, host
                        break
                    end
                end
            end
        end
        if not settings and now >= nextSettings then
            nextSettings = now + 5
            local scripts = ctx.player:FindFirstChild("PlayerScripts")
            local plum = scripts and scripts:FindFirstChild("PlumsMinimap")
            local module = plum and plum:FindFirstChild("Settings")
            if module and module:IsA("ModuleScript") then
                local ok, data = pcall(ctx.capabilities.requireModule, module)
                if ok and type(data) == "table" and type(data.Technical) == "table" and type(data.Gui) == "table" then settings = data end
            end
        end
        api.mapStatus = if map and settings and Core.mapDivide(settings) then "Minimap layer ready" else "Waiting for native minimap"
    end

    function api:update(now)
        getMap(now)
        local selfRoot = ctx.player.Character and ctx.player.Character:FindFirstChild("HumanoidRootPart")
        local selfPosition = selfRoot and selfRoot.Position
        local selfVelocity = selfRoot and selfRoot.AssemblyLinearVelocity or Vector3.zero
        local myHumanoid = ctx.player.Character and ctx.player.Character:FindFirstChildOfClass("Humanoid")
        local myCar = myHumanoid and myHumanoid.SeatPart and Vehicle.find(myHumanoid.SeatPart)
        local groups, count = {}, 0
        local localTeam = ctx.player.Team and ctx.player.Team.Name
        for player in pairs(roster) do
            if count >= 128 then break end
            count += 1
            local character = player.Character
            local root = character and character:FindFirstChild("HumanoidRootPart")
            local hum = character and character:FindFirstChildOfClass("Humanoid")
            if root and root.Parent and hum and hum.Health > 0 and selfPosition then
                local seat = hum.SeatPart
                local car = seat and Vehicle.find(seat)
                local target = car or character
                local part = if car then car:FindFirstChild("DriveSeat") else root
                if part and part:IsA("BasePart") and (not car or car ~= myCar) then
                    local distance = (part.Position - selfPosition).Magnitude
                    if distance <= ctx.config.range then
                        local level = wanted(player, character)
                        local relation = Core.relation(localTeam, player.Team and player.Team.Name, level, ctx.config.policy)
                        local group = groups[target]
                        if not group then
                            group = {target = target, part = part, relation = relation, distance = distance,
                                name = player.Name, wanted = level, unknownWanted = level == nil, occupants = 0, driver = false}
                            groups[target] = group
                        end
                        group.occupants += 1
                        group.unknownWanted = group.unknownWanted or level == nil
                        if level ~= nil then group.wanted = math.max(group.wanted or 0, level) end
                        if priority[relation] > priority[group.relation] then group.relation = relation end
                        if seat and seat.Name == "DriveSeat" or not group.driver and group.occupants == 1 then
                            group.name = player.Name
                            group.driver = seat ~= nil and seat.Name == "DriveSeat"
                        end
                    end
                end
            end
        end
        local ordered = {}
        for _, group in pairs(groups) do table.insert(ordered, group) end
        table.sort(ordered, function(a, b) return a.distance < b.distance end)
        self.groups, self.count, self.threat = ordered, #ordered, "No streamed opponents nearby"
        local worldIndex, nearest = 0, nil
        for _, group in ordered do
            if (group.wanted or 0) == 0 and group.unknownWanted then group.wanted = nil end
            if not nearest and group.relation == "enemy" then nearest = group end
            local mode = ctx.config[group.relation .. "Mode"]
            if mode ~= "Off" and worldIndex < Core.MAX_TARGETS then
                worldIndex += 1
                local item = worldItem(worldIndex)
                item.group = group
                item.highlight.Adornee, item.highlight.OutlineColor, item.highlight.Enabled = group.target, colors[group.relation], true
                item.tag.Adornee, item.tag.MaxDistance, item.tag.Enabled = group.part, ctx.config.range, mode == "Tag"
                item.label.TextColor3, item.label.TextSize = colors[group.relation], 12 * ctx.config.tagScale
                local stars = if group.wanted == nil then " · W?" elseif group.wanted > 0 then " · " .. tostring(group.wanted) .. "☆" else ""
                local passengers = if group.occupants > 1 then " +" .. tostring(group.occupants - 1) else ""
                item.label.Text = group.name .. passengers .. stars
            end
        end
        for i = worldIndex + 1, #worldPool do
            local item = worldPool[i]
            item.group, item.highlight.Enabled, item.tag.Enabled = nil, false, false
            item.highlight.Adornee, item.tag.Adornee = nil, nil
        end
        if nearest and selfRoot then
            local relative = nearest.part.Position - selfPosition
            local relativeVelocity = nearest.part.AssemblyLinearVelocity - selfVelocity
            local distance, closing = Core.closing(relative.X, relative.Z, relativeVelocity.X, relativeVelocity.Z)
            local localDirection = selfRoot.CFrame:VectorToObjectSpace(relative)
            local direction = if math.abs(localDirection.X) > math.abs(localDirection.Z) then (if localDirection.X > 0 then "right" else "left")
                else (if localDirection.Z < 0 then "ahead" else "behind")
            self.threat = string.format("Opponent %s · %.0f studs · %s %.0f", direction, distance,
                if closing >= 0 then "closing" else "opening", math.abs(closing) / Core.SPEED_DIVISOR)
        end
    end

    function api:render()
        for _, item in worldPool do
            if item.group and (not item.group.part.Parent or not item.group.target.Parent) then
                item.highlight.Enabled, item.tag.Enabled = false, false
            end
        end
        if not layer then return end
        layer.Visible = ctx.config.radar
        local divide = settings and Core.mapDivide(settings)
        if not ctx.config.radar or not divide or not map or not map.CurrentCamera then
            for _, item in mapPool do item.dot.Visible = false end
            return
        end
        local camera = map.CurrentCamera
        local size, corner = host.AbsoluteSize, settings.Gui.mapCornerRoundness
        local radius = if typeof(corner) == "UDim" then math.min(size.X, size.Y) * corner.Scale + corner.Offset else 0
        local gradient = map:FindFirstChildOfClass("UIGradient")
        local index = 0
        for _, group in self.groups do
            if group.relation ~= "neutral" and group.part.Parent then
                index += 1
                local item = mapPool[index]
                if not item then
                    local dot = Instance.new("Frame")
                    dot.Name, dot.AnchorPoint, dot.Size = "Target", Vector2.new(0.5, 0.5), UDim2.fromOffset(9, 9)
                    dot.BorderSizePixel, dot.ZIndex, dot.Parent = 0, 32, layer
                    local round = Instance.new("UICorner")
                    round.CornerRadius, round.Parent = UDim.new(1, 0), dot
                    local stroke = Instance.new("UIStroke")
                    stroke.Color, stroke.Thickness, stroke.Parent = Color3.fromRGB(15, 23, 42), 1.5, dot
                    item = {dot = dot, stroke = stroke}
                    mapPool[index] = item
                end
                local position = group.part.Position
                local localPosition = camera.CFrame:PointToObjectSpace(Vector3.new(position.X, 0, position.Z) / divide)
                local x, y = Core.project(localPosition.X, localPosition.Y, localPosition.Z, camera.FieldOfView, size.X, size.Y, radius)
                item.dot.Visible = x ~= nil
                if x then
                    item.dot.Position, item.dot.BackgroundColor3 = UDim2.fromOffset(x, y), colors[group.relation]
                    local alpha = if gradient and size.Y > 0 then math.clamp((1 - sequenceAt(gradient.Transparency, y / size.Y) - 0.25) / 0.75, 0, 1) else 1
                    item.dot.BackgroundTransparency, item.stroke.Transparency = 1 - alpha, 1 - alpha
                end
            end
        end
        for i = index + 1, #mapPool do mapPool[i].dot.Visible = false end
    end

    function api:halt()
        for _, item in worldPool do item.highlight.Enabled, item.tag.Enabled = false, false end
        if layer then layer.Visible = false end
        self.mapStatus, self.threat = "Radar paused", "Radar paused"
    end

    return api
end

return Visuals

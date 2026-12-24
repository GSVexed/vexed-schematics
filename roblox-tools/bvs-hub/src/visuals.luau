local Visuals = {}
local fallbackColor = Color3.fromRGB(166, 184, 196)
local priority = {enemy = 3, ally = 2, neutral = 1}
local wantedColors = {Color3.fromRGB(255, 208, 79), Color3.fromRGB(255, 148, 68), Color3.fromRGB(255, 76, 89)}
local function wantedColor(level)
    return wantedColors[math.clamp(math.floor(level), 1, 3)]
end

local function teamColor(player)
    local ok, color = pcall(function() return player.Team and player.Team.TeamColor.Color end)
    return if ok and typeof(color) == "Color3" then color else fallbackColor
end

local function direction(frame, vector)
    local localVector = frame:VectorToObjectSpace(vector)
    local sector = math.floor(math.atan2(localVector.X, -localVector.Z) / (math.pi / 4) + 0.5) % 8
    return ({"ahead", "ahead-right", "right", "behind-right", "behind", "behind-left", "left", "ahead-left"})[sector + 1]
end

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
    local api = {groups = {}, count = 0, threat = "No streamed opponents nearby", mapStatus = "Waiting for minimap",
        policeTotal = 0, policeContacts = 0, policeCue = "Checking police positions",
        wantedTotal = 0, wantedContacts = 0, wantedCue = "Checking wanted players",
        wantedRosterText = "Police-only wanted roster"}
    local nameplates = Nameplates.new(ctx)
    local roster, mapCandidates, worldPool, mapPool = {}, {}, {}, {}
    local poolRoot = scope:own(Instance.new("Folder"))
    poolRoot.Name, poolRoot.Parent = "VexedBVSTargets", s.Workspace
    poolRoot:SetAttribute("Owner", Core.OWNER)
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
    scope:connect(ctx.guiParent.DescendantRemoving, function(node) mapCandidates[node] = nil end)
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
        highlight.OutlineTransparency = 0
        highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        highlight.Enabled, highlight.Parent = false, poolRoot
        local tag = Instance.new("BillboardGui")
        tag.Name, tag.AlwaysOnTop, tag.LightInfluence = "Name", true, 0
        tag.Size, tag.StudsOffsetWorldSpace = UDim2.fromOffset(250, 37), Vector3.new(0, 4, 0)
        tag.Enabled, tag.Parent = false, ctx.guiParent
        tag:SetAttribute("Owner", Core.OWNER)
        scope:own(tag)
        local label = Instance.new("TextLabel")
        label.Size, label.Position, label.BackgroundTransparency = UDim2.new(1, 0, 0, 19), UDim2.fromOffset(0, 15), 1
        label.Font, label.TextSize = Enum.Font.GothamMedium, 12
        label.TextStrokeTransparency, label.Parent = 0, tag
        local role = Instance.new("TextLabel")
        role.Name, role.Size, role.BackgroundTransparency = "Role", UDim2.new(1, 0, 0, 15), 1
        role.Font, role.TextSize, role.TextColor3 = Enum.Font.GothamBold, 10, Color3.fromRGB(245, 248, 252)
        role.TextStrokeTransparency, role.Parent = 0, tag
        local item = {highlight = highlight, tag = tag, label = label, role = role}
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
        self.policeTotal, self.policeContacts = 0, 0
        self.wantedTotal, self.wantedContacts = 0, 0
        local localTeam = ctx.player.Team and ctx.player.Team.Name
        local policeLocal = Core.isPolice(localTeam)
        local wantedRoster = {}
        for player in pairs(roster) do
            if count >= 128 then break end
            count += 1
            local teamName = player.Team and player.Team.Name
            local police = Core.isPolice(teamName)
            if police then self.policeTotal += 1 end
            local character = player.Character
            -- WantedLevel is replicated player metadata when available; unknown is not zero.
            local level = wanted(player, character)
            local wantedTarget = Core.finite(level) and level >= 1
            local wantedRow
            if policeLocal and wantedTarget then
                self.wantedTotal += 1
                wantedRow = {name = player.Name, level = math.floor(level), distance = nil}
                table.insert(wantedRoster, wantedRow)
            end
            local root = character and character:FindFirstChild("HumanoidRootPart")
            local hum = character and character:FindFirstChildOfClass("Humanoid")
            if root and root.Parent and hum and hum.Health > 0 and selfPosition then
                local seat = hum.SeatPart
                local car = seat and Vehicle.find(seat)
                local target = car or character
                local part = if car then car:FindFirstChild("DriveSeat") else root
                if part and part:IsA("BasePart") and (not car or car ~= myCar) then
                    local distance = (part.Position - selfPosition).Magnitude
                    if wantedRow then wantedRow.distance = distance; self.wantedContacts += 1 end
                    local trackingRange = if policeLocal and wantedTarget then ctx.config.wantedRange
                        elseif police then ctx.config.policeRange else ctx.config.range
                    if ctx.config.radar or distance <= trackingRange then
                        local relation = Core.relation(localTeam, teamName, level, ctx.config.policy)
                        local group = groups[target]
                        if not group then
                            group = {target = target, part = part, relation = relation, distance = distance,
                                name = player.Name, wanted = level, unknownWanted = level == nil, occupants = 0,
                                police = police, team = teamName, color = teamColor(player), primaryScore = -1}
                            groups[target] = group
                        end
                        group.occupants += 1
                        group.police = group.police or police
                        group.unknownWanted = group.unknownWanted or level == nil
                        if level ~= nil then group.wanted = math.max(group.wanted or 0, level) end
                        if priority[relation] > priority[group.relation] then group.relation = relation end
                        local score = (if policeLocal and wantedTarget then 1000 + math.floor(level) * 100 else 0)
                            + (if police then 100 else 0) + (if seat and seat.Name == "DriveSeat" then 10 else 0)
                        if score > group.primaryScore then
                            group.name, group.color, group.team, group.primaryScore, group.mapPart = player.Name, teamColor(player), teamName, score, root
                            group.player, group.character, group.humanoid = player, character, hum
                        end
                    end
                end
            end
        end
        table.sort(wantedRoster, function(a, b)
            if a.level ~= b.level then return a.level > b.level end
            if a.distance == nil then return false end
            if b.distance == nil then return true end
            return a.distance < b.distance
        end)
        if policeLocal then
            local lines = {}
            for i = 1, math.min(7, #wantedRoster) do
                local entry = wantedRoster[i]
                local where = if entry.distance then string.format("%.0f studs", entry.distance) else "location not streamed"
                lines[#lines + 1] = string.format("%d★  %s · %s", entry.level, entry.name, where)
            end
            if #wantedRoster > 7 then lines[#lines + 1] = string.format("+%d more confirmed wanted", #wantedRoster - 7) end
            self.wantedRosterText = if #lines > 0 then table.concat(lines, "\n") else "No confirmed wanted stars in the replicated roster"
        else
            self.wantedRosterText = "Join the police team to see confirmed wanted players"
        end
        local ordered = {}
        for _, group in pairs(groups) do table.insert(ordered, group) end
        local function worldRank(group)
            if policeLocal and Core.finite(group.wanted) and group.wanted >= 1 then return 0 end
            if ctx.config.policePriority and not policeLocal and group.police then return 0 end
            return if group.relation == "enemy" then 1 else 2
        end
        table.sort(ordered, function(a, b)
            local ra, rb = worldRank(a), worldRank(b)
            if ra ~= rb then return ra < rb end
            if ra == 0 and policeLocal and ctx.config.wantedPriority == "Most wanted" and a.wanted ~= b.wanted then
                return (a.wanted or 0) > (b.wanted or 0)
            end
            return a.distance < b.distance
        end)
        self.groups, self.count, self.threat = ordered, #ordered, "No streamed opponents nearby"
        local worldIndex, nearest, nearestPolice, nearestWanted = 0, nil, nil, nil
        for _, group in ordered do
            if (group.wanted or 0) == 0 and group.unknownWanted then group.wanted = nil end
            if group.relation == "enemy" and (not nearest or group.distance < nearest.distance) then nearest = group end
            if policeLocal and Core.finite(group.wanted) and group.wanted >= 1
                and group.distance <= ctx.config.wantedRange then
                local higher = nearestWanted and ctx.config.wantedPriority == "Most wanted" and group.wanted ~= nearestWanted.wanted
                if not nearestWanted or (higher and group.wanted > nearestWanted.wanted)
                    or (not higher and group.distance < nearestWanted.distance) then nearestWanted = group end
            end
            if group.police then
                self.policeContacts += 1
                if not nearestPolice or group.distance < nearestPolice.distance then nearestPolice = group end
            end
            local isWanted = policeLocal and Core.finite(group.wanted) and group.wanted >= 1
            local mode = if isWanted then ctx.config.wantedMode
                elseif policeLocal and ctx.config.wantedOnly and not group.police then "Off"
                elseif group.police then ctx.config.policeMode else ctx.config[group.relation .. "Mode"]
            local worldRange = if isWanted then ctx.config.wantedRange
                elseif group.police then ctx.config.policeRange else ctx.config.range
            local color = if isWanted then wantedColor(group.wanted) else group.color
            if mode ~= "Off" and group.distance <= worldRange and worldIndex < Core.MAX_TARGETS then
                worldIndex += 1
                local item = worldItem(worldIndex)
                item.group = group
                item.highlight.Adornee, item.highlight.OutlineColor, item.highlight.Enabled = group.target, color, true
                item.tag.Adornee, item.tag.MaxDistance, item.tag.Enabled = group.part, worldRange, mode == "Tag" and not nameplates:visible(group, now)
                item.label.TextColor3, item.label.TextSize = color, 12 * ctx.config.tagScale
                item.role.TextSize = 10 * ctx.config.tagScale
                item.role.Text = (if isWanted then "WANTED · " .. tostring(group.wanted) .. " STAR"
                    elseif group.police then "POLICE" else group.team or "TEAM UNKNOWN")
                    .. string.format(" · %.0f studs", group.distance)
                local showUnknown = Core.isPolice(localTeam) and not group.police
                local stars = if group.wanted == nil then (if showUnknown then " · W?" else "")
                    elseif group.wanted > 0 then " · " .. tostring(group.wanted) .. "☆" else ""
                local passengers = if group.occupants > 1 then " +" .. tostring(group.occupants - 1) else ""
                item.label.Text = group.name .. passengers .. (if isWanted then " · " .. string.rep("★", math.floor(group.wanted)) else stars)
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
            local frame = ctx.vehicle.current and ctx.vehicle.current.seat.CFrame or selfRoot.CFrame
            self.threat = string.format("Opponent %s · %.0f studs · %s %.0f", direction(frame, relative), distance,
                if closing >= 0 then "closing" else "opening", math.abs(closing) / Core.SPEED_DIVISOR)
        end
        if policeLocal and nearestWanted and selfRoot then
            local frame = ctx.vehicle.current and ctx.vehicle.current.seat.CFrame or selfRoot.CFrame
            self.wantedCue = string.format("WANTED %d★ %s · %.0f studs · %s · %d/%d located",
                nearestWanted.wanted, nearestWanted.name, nearestWanted.distance,
                direction(frame, nearestWanted.part.Position - selfPosition), self.wantedContacts, self.wantedTotal)
            if ctx.config.pursuit then
                local relative = nearestWanted.part.Position - selfPosition
                local velocity = nearestWanted.part.AssemblyLinearVelocity - selfVelocity
                local _, closing = Core.closing(relative.X, relative.Z, velocity.X, velocity.Z)
                self.wantedCue ..= string.format(" · %s %.0f mph", if closing >= 0 then "closing" else "opening", math.abs(closing) / Core.SPEED_DIVISOR)
            end
        elseif policeLocal then
            self.wantedCue = string.format("WANTED · %d confirmed · %d positions streamed · none within tracking range", self.wantedTotal, self.wantedContacts)
        else
            self.wantedCue = "Wanted finder available on police team"
        end
        if nearestPolice and selfRoot then
            local frame = ctx.vehicle.current and ctx.vehicle.current.seat.CFrame or selfRoot.CFrame
            self.policeCue = string.format("POLICE %s · %.0f studs · %d contacts", direction(frame, nearestPolice.part.Position - selfPosition), nearestPolice.distance, self.policeContacts)
        elseif self.policeTotal > 0 then
            self.policeCue = string.format("POLICE · %d on team · locations not streamed or outside range", self.policeTotal)
        else self.policeCue = "POLICE · none currently on the police team" end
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
        local policeLocal = Core.isPolice(ctx.player.Team and ctx.player.Team.Name)
        for _, group in self.groups do
            local isWanted = policeLocal and Core.finite(group.wanted) and group.wanted >= 1
            local shouldShow = not policeLocal or not ctx.config.wantedOnly or isWanted or group.police
            if group.part.Parent and shouldShow and (not isWanted or group.distance <= ctx.config.wantedRange) then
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
                    local glyph = Instance.new("TextLabel")
                    glyph.Size, glyph.BackgroundTransparency, glyph.Text = UDim2.fromScale(1, 1), 1, "P"
                    glyph.Font, glyph.TextSize, glyph.TextColor3 = Enum.Font.GothamBold, 10, Color3.fromRGB(255, 255, 255)
                    glyph.TextStrokeTransparency, glyph.ZIndex, glyph.Parent = 0, 36, dot
                    item = {dot = dot, stroke = stroke, round = round, glyph = glyph}
                    mapPool[index] = item
                end
                local mapPart = if group.mapPart and group.mapPart.Parent then group.mapPart else group.part
                local position = mapPart.Position
                local localPosition = camera.CFrame:PointToObjectSpace(Vector3.new(position.X, 0, position.Z) / divide)
                local x, y = Core.project(localPosition.X, localPosition.Y, localPosition.Z, camera.FieldOfView, size.X, size.Y, radius)
                item.dot.Visible = x ~= nil
                if x then
                    local viewport = s.Workspace.CurrentCamera and s.Workspace.CurrentCamera.ViewportSize
                    local scale = if viewport then math.clamp(viewport.X / 1920, 0.65, 2) else 1
                    local pixels = (if isWanted then 20 elseif group.police then 16 else 14) * scale
                    item.dot.Size, item.dot.ZIndex = UDim2.fromOffset(pixels, pixels), if isWanted then 38 elseif group.police then 35 else 32
                    item.dot.Position, item.dot.BackgroundColor3 = UDim2.fromOffset(x, y), if isWanted then wantedColor(group.wanted) else group.color
                    item.round.CornerRadius = if isWanted or group.police then UDim.new(0, 3) else UDim.new(1, 0)
                    item.stroke.Color, item.stroke.Thickness = if isWanted or group.police then Color3.fromRGB(245, 248, 252) else Color3.fromRGB(15, 23, 42), if isWanted or group.police then 2 else 1.5
                    item.glyph.Visible, item.glyph.TextSize = isWanted or group.police, 10 * scale
                    item.glyph.Text = if isWanted then tostring(math.floor(group.wanted)) else "P"
                    local alpha = if gradient and size.Y > 0 then math.clamp((1 - sequenceAt(gradient.Transparency, y / size.Y) - 0.25) / 0.75, 0, 1) else 1
                    item.dot.BackgroundTransparency, item.stroke.Transparency = 1 - alpha, 1 - alpha
                    item.glyph.TextTransparency = 1 - alpha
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


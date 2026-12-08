local UI = {}
local C = {
    bg = Color3.fromRGB(16, 23, 32), panel = Color3.fromRGB(23, 33, 45),
    line = Color3.fromRGB(46, 61, 76), text = Color3.fromRGB(230, 238, 245),
    muted = Color3.fromRGB(141, 158, 177), accent = Color3.fromRGB(85, 217, 181),
    accentBg = Color3.fromRGB(31, 66, 64),
}

function UI.new(ctx)
    local scope, input = ctx.scope, ctx.services.UserInputService
    local function make(class, props, parent)
        local node = Instance.new(class)
        for k, v in pairs(props) do node[k] = v end
        node.Parent = parent
        return node
    end
    local function round(node, radius)
        make("UICorner", {CornerRadius = UDim.new(0, radius or 8)}, node)
    end
    local function text(parent, label, size, color)
        return make("TextLabel", {BackgroundTransparency = 1, Text = label, TextSize = size or 13,
            Font = Enum.Font.Gotham, TextColor3 = color or C.text, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd, BorderSizePixel = 0}, parent)
    end
    local function button(parent, label)
        local node = make("TextButton", {BackgroundColor3 = C.panel, BorderSizePixel = 0,
            Text = label, TextSize = 12, Font = Enum.Font.GothamMedium, TextColor3 = C.muted,
            AutoButtonColor = true}, parent)
        round(node, 6)
        return node
    end

    local api = {open = true}
    local window = make("Frame", {Name = "Window", Size = UDim2.fromOffset(448, 530),
        BackgroundColor3 = C.bg, BorderSizePixel = 0, Active = true}, ctx.gui)
    round(window, 13)
    make("UIStroke", {Color = C.line, Thickness = 1}, window)
    local scale = make("UIScale", {Scale = 1}, window)
    local header = make("Frame", {Size = UDim2.new(1, 0, 0, 65), BackgroundTransparency = 1, Active = true}, window)
    local brand = text(header, "VEXED  /  " .. Core.VERSION, 10, C.accent)
    brand.Position, brand.Size, brand.Font = UDim2.fromOffset(20, 12), UDim2.new(1, -70, 0, 15), Enum.Font.GothamBold
    local title = text(header, "Birmingham", 22)
    title.Position, title.Size, title.Font = UDim2.fromOffset(19, 30), UDim2.new(1, -70, 0, 27), Enum.Font.GothamBold
    local hide = button(header, "−")
    hide.Position, hide.Size, hide.TextSize = UDim2.new(1, -45, 0, 20), UDim2.fromOffset(26, 26), 18
    local tabs = make("Frame", {Position = UDim2.fromOffset(16, 72), Size = UDim2.new(1, -32, 0, 32), BackgroundTransparency = 1}, window)
    local pages, tabButtons, refreshers = {}, {}, {}
    local currentTab = "Drive"
    local activeSlider, drag, dragInput
    local lastViewport, lastScale

    local footer = text(window, "Right Shift · session settings", 10, C.muted)
    footer.Position, footer.Size = UDim2.new(0, 20, 1, -26), UDim2.new(1, -40, 0, 17)

    for i, name in {"Drive", "Radar", "Camera", "Settings"} do
        local tab = button(tabs, name)
        tab.Position, tab.Size = UDim2.new((i - 1) / 4, 3, 0, 0), UDim2.new(1 / 4, -6, 1, 0)
        tabButtons[name] = tab
        local page = make("ScrollingFrame", {Name = name, Position = UDim2.fromOffset(18, 115),
            Size = UDim2.new(1, -36, 1, -149), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollBarThickness = 3, ScrollBarImageColor3 = C.line, BackgroundTransparency = 1, BorderSizePixel = 0,
            Visible = name == currentTab}, window)
        make("UIListLayout", {Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder}, page)
        make("UIPadding", {PaddingRight = UDim.new(0, 7), PaddingBottom = UDim.new(0, 5)}, page)
        pages[name] = page
        scope:connect(tab.Activated, function()
            currentTab = name
            for key, p in pairs(pages) do p.Visible = key == name end
            api:update()
        end)
    end

    local order = 0
    local function row(page, height)
        order += 1
        return make("Frame", {LayoutOrder = order, Size = UDim2.new(1, 0, 0, height), BackgroundTransparency = 1}, page)
    end
    local function note(page, message, height)
        local r = row(page, height or 34)
        local label = text(r, message, 11, C.muted)
        label.Size, label.TextWrapped, label.TextTruncate = UDim2.fromScale(1, 1), true, Enum.TextTruncate.None
        return label
    end
    local function toggle(page, label, getter, setter)
        local r = row(page, 30)
        local caption = text(r, label)
        caption.Size = UDim2.new(1, -70, 1, 0)
        local control = button(r, "OFF")
        control.Position, control.Size = UDim2.new(1, -56, 0, 2), UDim2.fromOffset(56, 26)
        scope:connect(control.Activated, function() setter(not getter()); ctx.changed(); api:update() end)
        table.insert(refreshers, function()
            local enabled = getter()
            control.Text, control.BackgroundColor3, control.TextColor3 = if enabled then "ON" else "OFF",
                if enabled then C.accentBg else C.panel, if enabled then C.accent else C.muted
        end)
    end
    local function cycle(page, label, choices, labels, getter, setter)
        local r = row(page, 34)
        local caption = text(r, label)
        caption.Size = UDim2.new(0.44, -6, 1, 0)
        local control = button(r, "")
        control.Position, control.Size = UDim2.new(0.44, 0, 0, 2), UDim2.new(0.56, 0, 0, 30)
        scope:connect(control.Activated, function()
            local index = table.find(choices, getter()) or 0
            setter(choices[index % #choices + 1]); ctx.changed(); api:update()
        end)
        table.insert(refreshers, function() control.Text = labels[getter()] or tostring(getter()) end)
    end
    local function slider(page, label, low, high, step, getter, setter, format)
        local r = row(page, 48)
        local caption = text(r, label)
        caption.Size = UDim2.new(0.7, 0, 0, 22)
        local number = text(r, "", 12, C.accent)
        number.Position, number.Size, number.TextXAlignment = UDim2.new(0.7, 0, 0, 0), UDim2.new(0.3, 0, 0, 22), Enum.TextXAlignment.Right
        local track = make("Frame", {Position = UDim2.new(0, 5, 0, 29), Size = UDim2.new(1, -10, 0, 12),
            BackgroundTransparency = 1, Active = true}, r)
        local bar = make("Frame", {Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 0, 4),
            BackgroundColor3 = C.panel, BorderSizePixel = 0}, track)
        round(bar, 2)
        local fill = make("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.accent, BorderSizePixel = 0}, bar)
        round(fill, 2)
        local knob = make("Frame", {Size = UDim2.fromOffset(11, 11), AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0, 0.5), BackgroundColor3 = C.accent, BorderSizePixel = 0}, track)
        round(knob, 6)
        local function assign(x)
            if track.AbsoluteSize.X <= 0 then return end
            local a = math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
            setter(math.clamp(math.floor((low + a * (high - low)) / step + 0.5) * step, low, high))
            ctx.changed(); api:update()
        end
        scope:connect(track.InputBegan, function(event)
            if event.UserInputType == Enum.UserInputType.MouseButton1 or event.UserInputType == Enum.UserInputType.Touch then
                activeSlider, dragInput = assign, event
                assign(event.Position.X)
            end
        end)
        table.insert(refreshers, function()
            local value = getter()
            local alpha = math.clamp((value - low) / (high - low), 0, 1)
            number.Text, fill.Size, knob.Position = string.format(format, value), UDim2.fromScale(alpha, 1), UDim2.fromScale(alpha, 0.5)
        end)
    end
    local function profileToggle(label, key)
        toggle(pages.Drive, label, function() return ctx.vehicle:profile()[key] end, function(value)
            local p = ctx.vehicle:profile(); p[key], p.preset = value, "Custom"
        end)
    end
    local status = row(pages.Drive, 80)
    status.BackgroundColor3, status.BackgroundTransparency = C.panel, 0
    round(status)
    local vehicleName, vehicleDetail = text(status, "On foot", 14), text(status, "Enter the driver's seat", 10, C.muted)
    vehicleName.Position, vehicleName.Size = UDim2.fromOffset(11, 8), UDim2.new(1, -22, 0, 20)
    vehicleDetail.Position, vehicleDetail.Size = UDim2.fromOffset(11, 31), UDim2.new(1, -22, 0, 18)
    local speedDetail = text(status, "Measured speed appears while driving", 10, C.accent)
    speedDetail.Position, speedDetail.Size = UDim2.fromOffset(11, 52), UDim2.new(1, -22, 0, 18)
    local presetRow = row(pages.Drive, 32)
    for i, name in {"Stock", "Road", "Pursuit"} do
        local control = button(presetRow, name)
        control.Size, control.Position = UDim2.new(1 / 3, -5, 1, 0), UDim2.new((i - 1) / 3, 2, 0, 0)
        scope:connect(control.Activated, function()
            ctx.config.profiles[ctx.vehicle.key] = Core.preset(name)
            ctx.changed(); api:update()
        end)
        table.insert(refreshers, function()
            local selected = ctx.vehicle:profile().preset == name
            control.BackgroundColor3, control.TextColor3 = if selected then C.accentBg else C.panel, if selected then C.accent else C.muted
        end)
    end
    profileToggle("Responsive steering", "steering")
    profileToggle("Acceleration & higher speed", "acceleration")
    profileToggle("Stronger service braking", "braking")
    profileToggle("Lateral grip assistance", "grip")
    profileToggle("Gentle launch boost", "launch")
    slider(pages.Drive, "Top-speed increase", 0, 12, 1, function() return ctx.vehicle:profile().speedGain end,
        function(v) local p = ctx.vehicle:profile(); p.speedGain, p.preset = v, "Custom" end, "+%.0f%%")
    slider(pages.Drive, "Assist strength", 0.5, 1.25, 0.05, function() return ctx.vehicle:profile().strength end,
        function(v) local p = ctx.vehicle:profile(); p.strength, p.preset = v, "Custom" end, "%.2f×")
    slider(pages.Drive, "Steering response", 0.8, 1.25, 0.05, function() return ctx.vehicle:profile().response end,
        function(v) local p = ctx.vehicle:profile(); p.response, p.preset = v, "Custom" end, "%.2f×")
    note(pages.Drive, "Road +8%; Pursuit +12% wheel targets (~84/87 mph from 78). Saved tuning is preserved. Launch fades by 18 mph; spins pause assistance.", 58)

    local policeSetup = button(row(pages.Radar, 32), "Set up police tracking")
    policeSetup.Size = UDim2.fromScale(1, 1)
    scope:connect(policeSetup.Activated, function()
        ctx.config.policy, ctx.config.wantedOnly, ctx.config.wantedFinder = "Wanted", true, true
        ctx.config.radar, ctx.config.wantedMode = true, "Tag"
        ctx.changed(); api:update()
    end)
    cycle(pages.Radar, "Wanted target priority", {"Nearest", "Most wanted"}, {},
        function() return ctx.config.wantedPriority end, function(v) ctx.config.wantedPriority = v end)
    toggle(pages.Radar, "Hide tags beside native names", function() return ctx.config.hideNativeTags end, function(v) ctx.config.hideNativeTags = v end)
    toggle(pages.Radar, "Wanted finder · police team", function() return ctx.config.wantedFinder end, function(v) ctx.config.wantedFinder = v end)
    toggle(pages.Radar, "Hide non-wanted civilians", function() return ctx.config.wantedOnly end, function(v) ctx.config.wantedOnly = v end)
    cycle(pages.Radar, "Wanted world visuals", {"Off", "Aura", "Tag"}, {Off = "OFF", Aura = "Outline", Tag = "Outline + tag"},
        function() return ctx.config.wantedMode end, function(v) ctx.config.wantedMode = v end)
    slider(pages.Radar, "Wanted display range · studs", 500, 16000, 500, function() return ctx.config.wantedRange end,
        function(v) ctx.config.wantedRange = v end, "%.0f")
    local wantedStatus = note(pages.Radar, "Police wanted finder", 32)
    local wantedRoster = note(pages.Radar, "Waiting for wanted roster", 150)
    toggle(pages.Radar, "Team-colour minimap markers", function() return ctx.config.radar end, function(v) ctx.config.radar = v end)
    toggle(pages.Radar, "Police finder", function() return ctx.config.policeFinder end, function(v) ctx.config.policeFinder = v end)
    toggle(pages.Radar, "Prioritise police outlines", function() return ctx.config.policePriority end, function(v) ctx.config.policePriority = v end)
    cycle(pages.Radar, "Police world visuals", {"Off", "Aura", "Tag"}, {Off = "OFF", Aura = "Outline", Tag = "Outline + tag"},
        function() return ctx.config.policeMode end, function(v) ctx.config.policeMode = v end)
    slider(pages.Radar, "Police range · studs", 500, 12000, 500, function() return ctx.config.policeRange end, function(v) ctx.config.policeRange = v end, "%.0f")
    cycle(pages.Radar, "Target policy", {"Sides", "Wanted"}, {Sides = "Opposing sides", Wanted = "Roles + wanted"},
        function() return ctx.config.policy end, function(v) ctx.config.policy = v end)
    for _, spec in {{"Enemy world visuals", "enemyMode"}, {"Ally world visuals", "allyMode"}, {"Neutral world visuals", "neutralMode"}} do
        local key = spec[2]
        cycle(pages.Radar, spec[1], {"Off", "Aura", "Tag"}, {Off = "OFF", Aura = "Outline", Tag = "Outline + tag"},
            function() return ctx.config[key] end, function(v) ctx.config[key] = v end)
    end
    slider(pages.Radar, "Display range · studs", 250, 6000, 250, function() return ctx.config.range end, function(v) ctx.config.range = v end, "%.0f")
    slider(pages.Radar, "Tag size", 0.75, 1.5, 0.05, function() return ctx.config.tagScale end, function(v) ctx.config.tagScale = v end, "%.2f×")
    toggle(pages.Radar, "Pursuit direction & closing cue", function() return ctx.config.pursuit end, function(v) ctx.config.pursuit = v end)
    local radarStatus = note(pages.Radar, "Waiting for minimap", 24)
    note(pages.Radar, "Actual team colours are used throughout. P marks police on the minimap; POLICE labels and the finder help locate officers. Only available positions are shown.", 64)

    toggle(pages.Camera, "Zoom unlocker", function() return ctx.config.zoom end, function(v) ctx.config.zoom = v end)
    slider(pages.Camera, "Maximum zoom · studs", 100, 1500, 50, function() return ctx.config.zoomDistance end,
        function(v) ctx.config.zoomDistance = v end, "%.0f")
    local cameraStatus = note(pages.Camera, "Zoom ready", 38)
    note(pages.Camera, "Use the mouse wheel to zoom. Cockpit cameras and cutscenes keep their own controls. Disable zoom unlocker to restore the game's zoom range.", 58)

    toggle(pages.Settings, "Compact driving HUD", function() return ctx.config.hud end, function(v) ctx.config.hud = v end)
    toggle(pages.Settings, "Anti-AFK", function() return ctx.config.antiIdle end, function(v) ctx.config.antiIdle = v end)
    cycle(pages.Settings, "Vehicle preset file", {"Auto", "volt", "estate", "other"},
        {Auto = "Automatic detection", volt = "Chancellor Volt", estate = "Police Valkora Estate", other = "Other vehicle"},
        function() return ctx.config.profileChoice end, function(v) ctx.config.profileChoice = v end)
    note(pages.Settings, "Each vehicle profile saves separately. Select Police Valkora Estate here if its spawned model cannot be identified automatically.", 48)
    local function action(label, callback)
        local r = row(pages.Settings, 33)
        local b = button(r, label)
        b.Size, b.TextColor3 = UDim2.fromScale(1, 1), C.text
        scope:connect(b.Activated, callback)
    end
    action("Copy compact status report", function()
        if type(ctx.capabilities.clipboard) == "function" then
            local ok = pcall(ctx.capabilities.clipboard, ctx.report())
            ctx.notice = if ok then "Status report copied" else "Clipboard unavailable"
        else ctx.notice = "Clipboard unavailable" end
        ctx.noticeUntil = ctx.now() + 4
        api:update()
    end)
    slider(pages.Settings, "Menu size", 0.75, 1.15, 0.05, function() return ctx.config.menuScale end,
        function(v) ctx.config.menuScale = v end, "%.2f×")
    action("Reset current driving profile", function()
        ctx.config.profiles[ctx.vehicle.key] = Core.preset("Stock"); ctx.changed(); api:update()
    end)
    action("Unload & restore vehicle", function() ctx.unload() end)
    note(pages.Settings, "Right Shift toggles this window. Driving keys remain yours. Exit the car or unload to remove assistance and restore steering.", 50)

    local hud = make("Frame", {Name = "DrivingHUD", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18),
        Size = UDim2.fromOffset(530, 52), BackgroundColor3 = C.bg, BackgroundTransparency = 0.12, BorderSizePixel = 0}, ctx.gui)
    round(hud, 10)
    local hudScale = make("UIScale", {Scale = 1}, hud)
    local hudTop, hudBottom = text(hud, "", 12), text(hud, "", 10, C.muted)
    hudTop.Position, hudTop.Size = UDim2.fromOffset(13, 7), UDim2.new(1, -26, 0, 18)
    hudBottom.Position, hudBottom.Size = UDim2.fromOffset(13, 28), UDim2.new(1, -26, 0, 16)

    local function place(x, y)
        local viewport = ctx.services.Workspace.CurrentCamera and ctx.services.Workspace.CurrentCamera.ViewportSize
        if not viewport then return end
        window.Position = UDim2.fromOffset(math.clamp(x, 4, math.max(4, viewport.X - window.AbsoluteSize.X - 4)),
            math.clamp(y, 4, math.max(4, viewport.Y - window.AbsoluteSize.Y - 4)))
    end
    function api:setOpen(open)
        self.open, window.Visible = open, open
        activeSlider, drag, dragInput = nil, nil, nil
    end
    scope:connect(hide.Activated, function() api:setOpen(false) end)
    scope:connect(header.InputBegan, function(event)
        if event.UserInputType == Enum.UserInputType.MouseButton1 or event.UserInputType == Enum.UserInputType.Touch then
            if event.Position.X >= hide.AbsolutePosition.X then return end
            drag, dragInput = {x = event.Position.X, y = event.Position.Y, position = window.AbsolutePosition}, event
        end
    end)
    scope:connect(input.InputChanged, function(event)
        if not api.open then return end
        if event.UserInputType ~= Enum.UserInputType.MouseMovement and event ~= dragInput then return end
        if activeSlider then activeSlider(event.Position.X)
        elseif drag then place(drag.position.X + event.Position.X - drag.x, drag.position.Y + event.Position.Y - drag.y) end
    end)
    scope:connect(input.InputEnded, function(event)
        if event.UserInputType == Enum.UserInputType.MouseButton1 or event == dragInput then activeSlider, drag, dragInput = nil, nil, nil end
    end)
    scope:connect(input.WindowFocusReleased, function() activeSlider, drag, dragInput = nil, nil, nil end)
    function api:update()
        if scope.closed then return end
        for _, f in refreshers do f() end
        for name, tab in pairs(tabButtons) do
            tab.BackgroundColor3, tab.TextColor3 = if name == currentTab then C.accentBg else C.panel, if name == currentTab then C.accent else C.muted
        end
        vehicleName.Text = ctx.vehicle.name
        vehicleDetail.Text = ctx.vehicle.status .. " · " .. ctx.vehicle.steeringStatus
        speedDetail.Text = string.format("Actual %.0f mph · peak %.0f · target %s", ctx.vehicle.speed, ctx.vehicle.peak,
            if ctx.vehicle.targetSpeed then string.format("~%.0f mph", ctx.vehicle.targetSpeed) else "unavailable / stock")
        radarStatus.Text = ctx.visuals.mapStatus .. " · " .. tostring(ctx.visuals.count) .. " targets"
        wantedStatus.Text = ctx.visuals.wantedCue
        wantedRoster.Text = ctx.visuals.wantedRosterText
        cameraStatus.Text = ctx.camera.status
        footer.Text = if ctx.notice and ctx.now() < ctx.noticeUntil then ctx.notice else "Right Shift · " .. ctx.persistenceStatus
        hud.Visible = ctx.config.hud
        hudTop.Text = if ctx.vehicle.current then string.format("%.0f mph  ·  %s  ·  %s", ctx.vehicle.speed, ctx.vehicle.name, ctx.vehicle.status)
            else "On foot · " .. (ctx.player.Team and ctx.player.Team.Name or "No team")
        hudBottom.Text = if ctx.config.wantedFinder and Core.isPolice(ctx.player.Team and ctx.player.Team.Name) then ctx.visuals.wantedCue
            elseif ctx.config.policeFinder then ctx.visuals.policeCue
            elseif ctx.config.pursuit then ctx.visuals.threat else ctx.vehicle.steeringStatus
        local camera = ctx.services.Workspace.CurrentCamera
        local viewport = camera and camera.ViewportSize
        if viewport and (viewport ~= lastViewport or lastScale ~= ctx.config.menuScale) then
            local first = lastViewport == nil
            lastViewport = viewport
            lastScale = ctx.config.menuScale
            scale.Scale = math.clamp(math.min((viewport.X - 30) / 448, (viewport.Y - 35) / 530, lastScale), 0.5, 1.15)
            hudScale.Scale = math.clamp((viewport.X - 24) / 530, 0.5, 1)
            if first then place(viewport.X - 448 * scale.Scale - 24, math.max(12, (viewport.Y - 530 * scale.Scale) / 2))
            else place(window.AbsolutePosition.X, window.AbsolutePosition.Y) end
        end
    end
    api:update()
    return api
end

return UI


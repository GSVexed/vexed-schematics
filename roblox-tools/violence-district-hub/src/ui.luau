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

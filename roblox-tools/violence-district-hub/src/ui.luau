local Ui = {}
function Ui.mount(hub)
    local S, scope = hub.S, hub.scope:child()
    local self = {scope = scope, rows = {}, layouts = {}, style = false}
    local C = {bg = Color3.fromRGB(21,22,24), panel = Color3.fromRGB(30,31,33), line = Color3.fromRGB(51,51,51),
        accent = Color3.fromRGB(218,190,122), text = Color3.fromRGB(235,232,224), dim = Color3.fromRGB(146,146,143),
        selected = Color3.fromRGB(63,57,41), off = Color3.fromRGB(35,36,38)}
    local function make(class, props, parent)
        local object = Instance.new(class)
        for key,value in pairs(props or {}) do object[key] = value end
        object.Parent = parent
        return object
    end
    local function round(object, radius)
        make("UICorner", {CornerRadius = UDim.new(0,radius or 8)}, object) return object
    end
    local function label(parent, text, x,y,w,h,size,colour)
        return make("TextLabel", {Text = text, Position = UDim2.fromOffset(x,y), Size = UDim2.fromOffset(w,h),
            BackgroundTransparency = 1, BorderSizePixel = 0, Font = Enum.Font.Gotham, TextSize = size or 12,
            TextColor3 = colour or C.text, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd},parent)
    end
    local function button(parent,text,x,y,w,h)
        return round(make("TextButton", {Text = text, Position = UDim2.fromOffset(x,y), Size = UDim2.fromOffset(w,h),
            BackgroundColor3 = C.off, BorderSizePixel = 0, Font = Enum.Font.GothamMedium, TextSize = 10,
            TextColor3 = C.text, AutoButtonColor = true, Modal = false},parent),6)
    end
    local pg = hub.player:FindFirstChildOfClass("PlayerGui") or hub.player:WaitForChild("PlayerGui",10)
    assert(pg,"PlayerGui unavailable")
    local gui = make("ScreenGui", {Name = "VexedVD_Hub",ResetOnSpawn = false,IgnoreGuiInset = true,DisplayOrder = 475,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling},pg)
    self.gui = gui
    scope:add(function() gui:Destroy() end)
    local window = round(make("Frame", {Name = "Window",AnchorPoint = Vector2.new(.5,.5), BackgroundColor3 = C.bg,
        BorderSizePixel = 0, Active = true, Visible = hub.cfg.menuVisible},gui),12)
    self.window = window
    make("UIStroke",{Color = C.line,Thickness = 1,Transparency = .1},window)
    local scale = make("UIScale",{},window)
    local mark = round(make("Frame",{Position = UDim2.fromOffset(16,16),Size = UDim2.fromOffset(32,32),BackgroundColor3 = C.selected,BorderSizePixel = 0},window),8)
    label(mark,"VD",6,4,28,24,13,C.accent)
    local heading = label(window,"V I O L E N C E  D I S T R I C T",59,15,290,18,11)
    local subtitle = label(window,"Make your next move.",59,34,285,16,10,C.dim)
    local appearance = button(window,"APPEARANCE",0,18,86,27)
    local close = button(window,"×",0,18,27,27)
    close.Name = "HideMenu"
    local tabs = {}
    local draw
    for i,page in ipairs({"Visuals","Assistance","Camera"}) do
        local b = button(window,page == "Assistance" and "Assist" or page,16 + (i-1)*94,65,88,29)
        b.Name = "Tab_"..page
        tabs[page] = b
        scope:connect(b.Activated,function() self.style = false hub:set({"page"},page) draw() end)
    end
    local body = make("ScrollingFrame",{Name = "Content",Position = UDim2.fromOffset(16,106),BackgroundTransparency = 1,
        BorderSizePixel = 0,ScrollBarThickness = 2,ScrollBarImageColor3 = C.line,CanvasSize = UDim2.fromOffset(0,0),
        ScrollingDirection = Enum.ScrollingDirection.Y},window)
    self.body = body
    local key = button(window,"RIGHT SHIFT",16,0,110,24)
    key.TextSize, key.BackgroundTransparency = 9,1
    local save = button(window,"Auto-save on",0,0,112,24)
    save.TextSize,save.BackgroundTransparency,save.TextColor3 = 9,1,C.dim
    local unload = button(window,"UNLOAD",0,0,59,24)
    unload.TextSize,unload.BackgroundTransparency,unload.TextColor3 = 9,1,C.dim
    local toast = label(window,"",130,0,220,24,10,C.accent)
    self.toast = function(message)
        toast.Text = tostring(message)
        local text = toast.Text
        task.delay(4,function() if scope.alive and toast.Text == text then toast.Text = "" end end)
    end
    function self:setSaveState(text, failed) self.saveFailed,save.Text = failed,text save.TextColor3 = failed and Color3.fromRGB(239,153,112) or C.dim end
    scope:connect(save.Activated,function() if self.saveFailed then hub:save() end end)
    scope:connect(appearance.Activated,function() self.style = not self.style draw() end)
    scope:connect(close.Activated,function() self:setVisible(false) end)
    scope:connect(unload.Activated,function() hub:Destroy() end)
    scope:connect(key.Activated,function() self.capturing = true self:refresh() end)
    local function selected(b,on)
        b.BackgroundColor3,b.TextColor3 = on and C.selected or C.off,on and C.accent or C.dim
    end
    local function layout(fn) self.layouts[#self.layouts+1] = fn fn(self.width or 528) end
    local function toggle(y, heading, description, setting, prominent)
        local frame = round(make("Frame",{Position = UDim2.fromOffset(0,y),Size = UDim2.new(1,-5,0,description and 52 or 40),
            BackgroundColor3 = prominent and C.selected or C.panel,BorderSizePixel = 0},body),8)
        local title = label(frame,heading,12,description and 7 or 10,300,20,12,prominent and C.accent or C.text)
        local detail = description and label(frame,description,12,29,300,15,10,C.dim)
        local b = button(frame,"OFF",0,description and 12 or 7,53,27)
        b.Name = "Toggle_"..setting[#setting]
        layout(function(w) title.Size = UDim2.fromOffset(w-88,20) if detail then detail.Size = UDim2.fromOffset(w-88,15) end b.Position = UDim2.fromOffset(w-70,description and 12 or 7) end)
        self.rows[#self.rows+1] = function() local on = hub:get(setting) == true b.Text = on and "ON" or "OFF" selected(b,on) end
        self.pageScope:connect(b.Activated,function()
            local value = not hub:get(setting)
            local ok,reason = hub:canEnable(setting,value)
            if not ok then self.toast(reason) return end
            hub:set(setting,value)
        end)
    end
    local function card(y,heading,description,setting,index,count,height)
        local frame = round(make("Frame",{BackgroundColor3 = C.panel,BorderSizePixel = 0},body),8)
        local title = label(frame,heading,11,8,140,description and 20 or 32,11)
        title.TextWrapped,title.TextTruncate = true,Enum.TextTruncate.None
        local detail = description and label(frame,description,11,29,140,17,10,C.dim)
        local b = button(frame,"OFF",0,height-32,45,24)
        b.Name = "Toggle_"..setting[#setting]
        layout(function(w)
            local width = (w-5-(count-1)*8)/count
            frame.Position,frame.Size = UDim2.fromOffset((index-1)*(width+8),y),UDim2.fromOffset(width,height)
            title.Size = UDim2.fromOffset(width-22,description and 20 or 32)
            if detail then detail.Size = UDim2.fromOffset(width-22,17) end
            b.Position = UDim2.fromOffset(width-56,height-32)
        end)
        self.rows[#self.rows+1] = function() local on = hub:get(setting) == true b.Text = on and "ON" or "OFF" selected(b,on) end
        self.pageScope:connect(b.Activated,function()
            local value = not hub:get(setting) local ok,reason = hub:canEnable(setting,value)
            if not ok then self.toast(reason) return end hub:set(setting,value)
        end)
    end
    local function number(y,heading,setting,low,high,step,logarithmic,suffix)
        local title = label(body,heading,3,y,300,20,11)
        local box = round(make("TextBox",{Text = "",BackgroundColor3 = C.off,BorderSizePixel = 0,ClearTextOnFocus = false,
            Font = Enum.Font.GothamMedium,TextSize = 10,TextColor3 = C.text,Size = UDim2.fromOffset(108,24)},body),5)
        box.Name = "Number_"..setting[#setting]
        local hit = make("Frame",{Name = "SliderHitArea",Position = UDim2.fromOffset(0,y+23),Size = UDim2.new(1,-5,0,28),
            BackgroundTransparency = 1,BorderSizePixel = 0,Active = true},body)
        local track = round(make("Frame",{Position = UDim2.fromOffset(5,11),Size = UDim2.new(1,-10,0,4),BackgroundColor3 = C.line,BorderSizePixel = 0},hit),2)
        local fill = round(make("Frame",{Size = UDim2.fromScale(.5,1),BackgroundColor3 = C.accent,BorderSizePixel = 0},track),2)
        local knob = round(make("Frame",{Size = UDim2.fromOffset(12,12),AnchorPoint = Vector2.new(.5,.5),Position = UDim2.fromScale(.5,.5),BackgroundColor3 = C.text,BorderSizePixel = 0},track),6)
        layout(function(w) title.Size = UDim2.fromOffset(w-121,20) box.Position = UDim2.fromOffset(w-113,y-1) end)
        local function refresh()
            local value = hub:get(setting)
            local ratio = math.clamp(logarithmic and math.log(value/low)/math.log(high/low) or (value-low)/(high-low),0,1)
            fill.Size,knob.Position = UDim2.fromScale(ratio,1),UDim2.fromScale(ratio,.5)
            if not box:IsFocused() then box.Text = string.format(step < 1 and "%.2f" or "%.0f",value)..(suffix or "") end
        end
        self.rows[#self.rows+1] = refresh
        local function change(x)
            local ratio = math.clamp((x-track.AbsolutePosition.X)/math.max(track.AbsoluteSize.X,1),0,1)
            local value = logarithmic and low*(high/low)^ratio or low+(high-low)*ratio
            hub:set(setting,math.clamp(math.floor(value/step+.5)*step,low,high),true)
        end
        self.pageScope:connect(hit.InputBegan,function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then self.slider = change change(input.Position.X) end
        end)
        self.pageScope:connect(box.FocusLost,function()
            local value = tonumber(box.Text) or tonumber((box.Text:gsub("[^%d%.%-]","")))
            if value and value == value then hub:set(setting,math.clamp(value,low,high)) else refresh() end
        end)
    end
    local names = {killer="Killer",survivors="Survivors",generators="Generators",pallets="Pallets",windows="Windows",hooks="Hooks",exits="Exit gates",traps="Traps",zombies="Zombies",carrying="Carrying cue"}
    function self:closePalette() if self.paletteScope then self.paletteScope:destroy() self.paletteScope = nil end end
    local function style()
        local hint = label(body,"Choose a swatch or enter a hex colour.",3,0,400,18,10,C.dim)
        layout(function(w) hint.Size = UDim2.fromOffset(w-10,18) end)
        for i,category in ipairs({"killer","survivors","generators","pallets","windows","hooks","exits","traps","zombies","carrying"}) do
            local col, y = (i-1)%2,26+math.floor((i-1)/2)*34
            local title = label(body,names[category],0,y+4,90,20,10)
            local swatch = button(body,"",0,y+3,20,22)
            swatch.Name,swatch.BackgroundColor3 = "Colour_"..category,Color3.fromHex(hub.cfg.colours[category])
            local box = round(make("TextBox",{Size = UDim2.fromOffset(76,26),BackgroundColor3 = C.off,BorderSizePixel = 0,
                ClearTextOnFocus = false,Text = "#"..hub.cfg.colours[category],TextSize = 10,TextColor3 = C.text,Font = Enum.Font.GothamMedium},body),5)
            layout(function(w)
                local half = (w-14)/2 local x = col*(half+9)
                title.Position,title.Size = UDim2.fromOffset(x+3,y+3),UDim2.fromOffset(half-109,22)
                swatch.Position,box.Position = UDim2.fromOffset(x+half-104,y+3),UDim2.fromOffset(x+half-77,y+1)
            end)
            self.pageScope:connect(box.FocusLost,function()
                local value = box.Text:gsub("^#",""):upper()
                if #value == 6 and value:match("^%x+$") then hub:set({"colours",category},value) end
                box.Text,swatch.BackgroundColor3 = "#"..hub.cfg.colours[category],Color3.fromHex(hub.cfg.colours[category])
            end)
            self.pageScope:connect(swatch.Activated,function()
                self:closePalette()
                local ps = self.pageScope:child() self.paletteScope = ps
                local palette = round(make("Frame",{Name = "ColourPresets",AnchorPoint = Vector2.new(.5,.5),Position = UDim2.fromScale(.5,.5),Size = UDim2.fromOffset(290,48),BackgroundColor3 = C.line,ZIndex = 10,BorderSizePixel = 0},window),8)
                ps:add(function() palette:Destroy() end)
                for n,hex in ipairs({"FF687D","70BDFF","E9C95E","B69B46","78DDB8","AFA4FF","F2F5FA","B3D378"}) do
                    local b = button(palette,"",10+(n-1)*30,12,24,24) b.Name,b.BackgroundColor3,b.ZIndex = "Preset_"..hex,Color3.fromHex(hex),11
                    ps:connect(b.Activated,function() hub:set({"colours",category},hex) box.Text,swatch.BackgroundColor3 = "#"..hex,Color3.fromHex(hex) self:closePalette() end)
                end
                local b = button(palette,"×",254,12,26,24) b.ZIndex = 11 ps:connect(b.Activated,function() self:closePalette() end)
            end)
        end
        number(210,"Aura strength",{"style","strength"},.05,1,.01)
        number(269,"Tag size",{"style","tagSize"},10,24,1)
        number(328,"Object distance",{"style","distance"},50,1000000,1,true," studs")
        number(387,"Player distance",{"style","playerDistance"},50,1000000,1,true," studs")
        body.CanvasSize = UDim2.fromOffset(0,445)
    end
    draw = function()
        if self.slider then hub:save() end self.slider = nil self:closePalette()
        if self.pageScope then self.pageScope:destroy() end self.pageScope = scope:child()
        table.clear(self.rows) table.clear(self.layouts)
        for _,child in ipairs(body:GetChildren()) do child:Destroy() end
        body.CanvasPosition = Vector2.new()
        for page,b in pairs(tabs) do selected(b,not self.style and page == hub.cfg.page) end selected(appearance,self.style)
        if self.style then style()
        elseif hub.cfg.page == "Visuals" then
            for i,category in ipairs(Config.categories) do
                local y = (i-1)*30
                local dot = round(make("Frame",{Position = UDim2.fromOffset(4,y+11),Size = UDim2.fromOffset(6,6),BackgroundColor3 = Color3.fromHex(hub.cfg.colours[category]),BorderSizePixel = 0},body),3)
                local title = label(body,names[category],18,y+5,150,20,11)
                local human = category == "killer" or category == "survivors"
                local modes = {}
                for m,text in ipairs({"OFF",human and "OUTLINE" or "AURA",human and "OUTLINE & TAG" or "AURA & TAG"}) do
                    local b = button(body,text,0,y+1,m == 1 and 39 or m == 2 and 76 or 114,26)
                    b.Name = "Mode_"..category.."_"..(m-1) modes[m] = b
                    self.pageScope:connect(b.Activated,function() hub:set({"modes",category},m-1) end)
                end
                layout(function(w)
                    local x = w-245 title.Size = UDim2.fromOffset(math.max(80,x-24),20)
                    modes[1].Position,modes[2].Position,modes[3].Position = UDim2.fromOffset(x,y+1),UDim2.fromOffset(x+44,y+1),UDim2.fromOffset(x+125,y+1)
                end)
                self.rows[#self.rows+1] = function() for m,b in ipairs(modes) do selected(b,hub.cfg.modes[category] == m-1) end dot.BackgroundColor3 = Color3.fromHex(hub.cfg.colours[category]) end
            end
            toggle(277,"Objective state colours",nil,{"style","states"})
            toggle(323,"Killer carrying cue",nil,{"style","carryCue"})
            body.CanvasSize = UDim2.fromOffset(0,365)
        elseif hub.cfg.page == "Assistance" then
            toggle(0,"Auto pallet","Hold left mouse near a pallet. Release to stop.",{"assist","pallet"},true)
            card(60,"Twist of Fate","Silent aim",{"assist","gun"},1,2,84)
            card(60,"Flashlight","Beam assistance",{"assist","flashlight"},2,2,84)
            toggle(152,"Auto skill check","Generators, healing and supported special checks.",{"assist","skillCheck"})
            card(216,"Always fast vault",nil,{"assist","fastVault"},1,3,74)
            card(216,"No fall slowdown",nil,{"assist","noFall"},2,3,74)
            card(216,"3% haste",nil,{"assist","haste"},3,3,74)
            number(304,"Aim selection radius",{"assist","radius"},30,2000,1,false," px")
            body.CanvasSize = UDim2.fromOffset(0,358)
        else
            toggle(0,"Zoom unlocker",nil,{"camera","zoom"})
            number(54,"Maximum zoom",{"camera","zoomDistance"},8,1000000,1,true," studs")
            toggle(122,"Field of view",nil,{"camera","fov"})
            number(176,"Field of view",{"camera","fovValue"},40,120,1,false," degrees")
            toggle(244,"Preserve normal aiming zoom","Let items aim normally, then restore your view.",{"camera","preserveAim"})
            body.CanvasSize = UDim2.fromOffset(0,300)
        end
        self:refresh()
    end
    function self:refresh()
        for _,fn in ipairs(self.rows) do fn() end
        key.Text = self.capturing and "PRESS A KEY" or hub.cfg.menuKey:upper()
    end
    function self:fit()
        local camera = S.Workspace.CurrentCamera
        local vp = camera and camera.ViewportSize or Vector2.new(1280,720)
        local w,h = math.min(hub.cfg.size.w,math.max(440,vp.X-24)),math.min(hub.cfg.size.h,math.max(320,vp.Y-24))
        local factor = math.max(.1,math.min(1,(vp.X-16)/w,(vp.Y-16)/h)) scale.Scale = factor
        window.Size = UDim2.fromOffset(w,h)
        local x = math.clamp(hub.cfg.position.x*vp.X,w*factor*.5+8,math.max(w*factor*.5+8,vp.X-w*factor*.5-8))
        local y = math.clamp(hub.cfg.position.y*vp.Y,h*factor*.5+8,math.max(h*factor*.5+8,vp.Y-h*factor*.5-8))
        window.Position = UDim2.fromOffset(x,y)
        appearance.Position,close.Position = UDim2.fromOffset(w-139,18),UDim2.fromOffset(w-43,18)
        heading.Size = UDim2.fromOffset(w-210,18)
        subtitle.Size = UDim2.fromOffset(w-210,16)
        body.Size = UDim2.fromOffset(w-32,h-140)
        key.Position,save.Position,unload.Position = UDim2.fromOffset(16,h-28),UDim2.fromOffset(w-192,h-28),UDim2.fromOffset(w-76,h-28)
        toast.Position,toast.Size = UDim2.fromOffset(130,h-28),UDim2.fromOffset(math.max(10,w-332),24)
        self.width = w-32 for _,fn in ipairs(self.layouts) do fn(self.width) end
    end
    function self:updateMouse() if hub.cursor then hub.cursor:step() end end
    function self:setVisible(value)
        if not value then self:finishInteractions() end window.Visible = value
        self:updateMouse() hub:set({"menuVisible"},value)
    end
    function self:finishInteractions()
        self.slider,self.capturing,self.dragging,self.resizing = nil,false,nil,nil
        self:closePalette()
        local focused = S.Input:GetFocusedTextBox()
        if focused and focused:IsDescendantOf(gui) then pcall(focused.ReleaseFocus,focused) end
        if hub.dirty then hub:save() end self:refresh()
    end
    local function pointer(input) return Vector2.new(input.Position.X,input.Position.Y) end
    local function startResize(input,dx,dy)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
        self:closePalette()
        self.resizing = {at = pointer(input),w = window.Size.X.Offset,h = window.Size.Y.Offset,x = window.Position.X.Offset,y = window.Position.Y.Offset,dx = dx,dy = dy,factor = scale.Scale}
        self.dragging = nil
    end
    for _,edge in ipairs({{-1,0},{1,0},{0,-1},{0,1},{-1,-1},{1,-1},{-1,1},{1,1}}) do
        local dx,dy = edge[1],edge[2]
        local grip = make("Frame",{Name = "Resize_"..dx.."_"..dy,BackgroundTransparency = 1,BorderSizePixel = 0,Active = true,ZIndex = 5,
            AnchorPoint = Vector2.new(dx == 1 and 1 or 0,dy == 1 and 1 or 0),
            Position = UDim2.new(dx == 1 and 1 or 0,dx == 0 and 10 or 0,dy == 1 and 1 or 0,dy == 0 and 10 or 0),
            Size = UDim2.new(dx == 0 and 1 or 0,dx == 0 and -20 or (dy == 0 and 6 or 12),dy == 0 and 1 or 0,dy == 0 and -20 or (dx == 0 and 6 or 12))},window)
        scope:connect(grip.InputBegan,function(input) startResize(input,dx,dy) end)
    end
    local gripMark = label(window,"⌟",0,0,12,15,15,C.accent)
    gripMark.AnchorPoint,gripMark.Position = Vector2.new(1,1),UDim2.new(1,-3,1,-2)
    scope:connect(window.InputBegan,function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
        local point = pointer(input) local offset = (point-window.AbsolutePosition)/scale.Scale
        if self.resizing or offset.Y < 8 or offset.Y > 57 or offset.X < 10 or offset.X > window.Size.X.Offset-146 then return end
        self.dragging = {at = point,x = window.Position.X.Offset,y = window.Position.Y.Offset}
    end)
    scope:connect(S.Input.InputChanged,function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then return end
        local camera = S.Workspace.CurrentCamera local vp = camera and camera.ViewportSize or Vector2.new(1280,720)
        if self.slider then self.slider(input.Position.X)
        elseif self.resizing then
            local r = self.resizing local delta = (pointer(input)-r.at)/r.factor
            local w = math.clamp(r.w+delta.X*r.dx,440,math.max(440,math.min(1200,vp.X-24)))
            local h = math.clamp(r.h+delta.Y*r.dy,320,math.max(320,math.min(1000,vp.Y-24)))
            hub:set({"size"},{w = w,h = h},true)
            hub:set({"position"},{x = (r.x+(w-r.w)*r.dx*r.factor*.5)/vp.X,y = (r.y+(h-r.h)*r.dy*r.factor*.5)/vp.Y},true)
            self:fit()
        elseif self.dragging then
            local d = self.dragging local delta = pointer(input)-d.at
            hub:set({"position"},{x = (d.x+delta.X)/vp.X,y = (d.y+delta.Y)/vp.Y},true) self:fit()
        end
    end)
    scope:connect(S.Input.InputEnded,function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            if self.slider or self.dragging or self.resizing then self:finishInteractions() end
        end
    end)
    self:fit() draw()
    return self
end
return Ui

local Ui = {}
function Ui.mount(hub)
    local S, scope = hub.S, hub.scope:child()
    local self = {scope = scope, rows = {}, layouts = {}, style = false}
    local C = {bg = Color3.fromRGB(19,21,27),head = Color3.fromRGB(25,28,36),panel = Color3.fromRGB(28,31,40),line = Color3.fromRGB(42,46,57),
        accent = Color3.fromRGB(221,191,121),text = Color3.fromRGB(237,236,231),dim = Color3.fromRGB(154,157,167),
        selected = Color3.fromRGB(57,51,37),off = Color3.fromRGB(34,38,48)}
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
    local function stroke(object,colour,transparency)
        return make("UIStroke",{Name = "Border",Color = colour or C.line,Thickness = 1,Transparency = transparency or 0,
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border},object)
    end
    local function line(parent,x,y,w,h,colour,rotation)
        return make("Frame",{Position = UDim2.fromOffset(x,y),Size = UDim2.fromOffset(w,h),BackgroundColor3 = colour or C.dim,
            BorderSizePixel = 0,Rotation = rotation or 0,Active = false},parent)
    end
    local function icon(parent,kind,x,y,colour)
        local frame = make("Frame",{Name = "Icon_"..kind,Position = UDim2.fromOffset(x,y),Size = UDim2.fromOffset(16,16),BackgroundTransparency = 1,Active = false},parent)
        local col = colour or C.dim
        local function ring(xp,yp,w,h)
            local r = round(make("Frame",{Position=UDim2.fromOffset(xp,yp),Size=UDim2.fromOffset(w,h),BackgroundTransparency=1,BorderSizePixel=0},frame),math.min(w,h)/2)
            stroke(r,col,.1) return r
        end
        if kind == "eye" then ring(1,4,14,8) ring(6,6,4,4)
        elseif kind == "crosshair" then
            ring(3,3,10,10) line(frame,7,0,2,4,col) line(frame,7,12,2,4,col) line(frame,0,7,4,2,col) line(frame,12,7,4,2,col)
        elseif kind == "camera" then ring(1,4,14,10) ring(5,6,6,6) line(frame,4,2,5,2,col)
        elseif kind == "sliders" then
            for i,px in ipairs({4,10,6}) do local yy=3+(i-1)*5 line(frame,1,yy,14,1,col) ring(px,yy-2,3,4) end
        elseif kind == "close" then line(frame,2,7,13,1,col,45) line(frame,2,7,13,1,col,-45)
        end
        return frame
    end
    local function button(parent,text,x,y,w,h)
        return round(make("TextButton", {Text = text, Position = UDim2.fromOffset(x,y), Size = UDim2.fromOffset(w,h),
            BackgroundColor3 = C.off, BorderSizePixel = 0, Font = Enum.Font.GothamMedium, TextSize = 10,
            TextColor3 = C.text, AutoButtonColor = true, Modal = false},parent),6)
    end
    -- Keep the overlay outside the game's PlayerGui initialization namespace.
    local host
    local getUI=hub:api("gethui")
    if getUI then local ok,value=pcall(getUI) if ok and typeof(value)=="Instance" then host=value end end
    if not host then local ok,value=pcall(game.GetService,game,"CoreGui") if ok then host=value end end
    assert(host and not host:IsA("PlayerGui"),"Protected UI host unavailable")
    self.host=host
    local gui = make("ScreenGui", {Name = "VexedVD_Hub",ResetOnSpawn = false,IgnoreGuiInset = true,DisplayOrder = 475,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling},host)
    self.gui = gui
    scope:add(function() gui:Destroy() end)
    local shadow=round(make("Frame",{Name="Shadow",AnchorPoint=Vector2.new(.5,.5),BackgroundColor3=Color3.fromRGB(0,0,0),
        BackgroundTransparency=.65,BorderSizePixel=0,Active=false,Visible=hub.cfg.menuVisible},gui),16)
    local window = round(make("Frame", {Name = "Window",AnchorPoint = Vector2.new(.5,.5), BackgroundColor3 = C.bg,
        BorderSizePixel = 0, Active = true, ClipsDescendants = true, Visible = hub.cfg.menuVisible},gui),12)
    self.window = window
    stroke(window,C.line,0)
    local scale = make("UIScale",{},window)
    local chrome = round(make("Frame",{Name="Chrome",Size=UDim2.new(1,0,0,104),BackgroundColor3=C.head,BorderSizePixel=0},window),12)
    local chromeBottom=line(chrome,0,91,560,13,C.head) chromeBottom.Size=UDim2.new(1,0,0,13)
    local topAccent=line(window,0,0,0,1,C.accent) topAccent.BackgroundTransparency=.25
    line(window,20,21,2,29,C.accent)
    local mark=label(window,'V<font color="#DDBF79">/</font>D',31,21,43,29,19)
    mark.RichText,mark.Font=true,Enum.Font.GothamMedium
    local heading = label(window,"VIOLENCE DISTRICT",86,18,270,16,11,C.accent)
    heading.Font=Enum.Font.GothamMedium
    local subtitle = label(window,"Make your next move.",85,36,290,20,16,C.text)
    subtitle.Font=Enum.Font.GothamMedium
    local versionBadge = label(window,"",86,57,310,11,10,C.accent)
    versionBadge.Name,versionBadge.Font = "VersionLabel",Enum.Font.GothamMedium
    self.versionLabel = versionBadge
    local appearance = button(window,"",0,24,32,32) appearance.Name="Appearance"
    stroke(appearance) icon(appearance,"sliders",8,8,C.dim)
    local close = button(window,"",0,24,32,32) close.Name="HideMenu"
    stroke(close) icon(close,"close",8,8,C.dim)
    local tabs,tabRules = {},{}
    local draw
    for _,page in ipairs({"Visuals","Assistance","Camera"}) do
        local b=button(window,page == "Assistance" and "Assist" or page,0,70,150,33)
        b.Name,b.TextSize,b.BackgroundTransparency="Tab_"..page,12,1
        local glyph=icon(b,page == "Visuals" and "eye" or page == "Assistance" and "crosshair" or "camera",0,9,C.dim)
        local rule=make("Frame",{Position=UDim2.new(0,0,1,-2),Size=UDim2.new(1,0,0,2),BackgroundColor3=C.accent,BorderSizePixel=0,Visible=false},b)
        tabs[page],tabRules[page]={button=b,glyph=glyph},rule
        scope:connect(b.Activated,function()
            if self.cameraLooking then return end
            self.style=false hub:set({"page"},page) draw()
        end)
    end
    local headerRule=line(window,0,103,560,1,C.line)
    local body = make("ScrollingFrame",{Name = "Content",Position = UDim2.fromOffset(20,116),BackgroundTransparency = 1,
        BorderSizePixel = 0,ScrollBarThickness = 2,ScrollBarImageColor3 = C.line,CanvasSize = UDim2.fromOffset(0,0),
        ScrollingDirection = Enum.ScrollingDirection.Y},window)
    self.body = body
    local footer=make("Frame",{Name="Footer",AnchorPoint=Vector2.new(0,1),Position=UDim2.fromScale(0,1),Size=UDim2.new(1,0,0,38),BackgroundColor3=C.head,BorderSizePixel=0},window)
    local footerRule=line(footer,0,0,560,1,C.line)
    local key = button(footer,"RIGHT SHIFT",20,7,88,24)
    local keyBorder=stroke(key)
    local keyHint=label(footer,"show / hide",116,10,86,18,10,C.dim)
    key.TextSize, key.BackgroundTransparency = 10,0
    local save = button(footer,"Settings remembered",0,7,138,24)
    save.TextSize,save.BackgroundTransparency,save.TextColor3 = 10,1,C.dim
    local unload = button(footer,"Unload",0,7,48,24)
    unload.TextSize,unload.BackgroundTransparency,unload.TextColor3 = 10,1,C.dim
    local toast = label(window,"",20,0,500,21,11,C.accent)
    toast.BackgroundColor3,toast.ZIndex = C.bg,30
    self.toast = function(message)
        toast.Text = tostring(message)
        local text = toast.Text
        task.delay(4,function() if scope.alive and toast.Text == text then toast.Text = "" end end)
    end
    function self:setSaveState(text, failed) self.saveFailed,save.Text = failed,text == "Saved" and "Settings remembered" or text save.TextColor3 = failed and Color3.fromRGB(239,153,112) or C.dim end
    scope:connect(save.Activated,function() if self.saveFailed then hub:save() end end)
    scope:connect(appearance.Activated,function() if self.cameraLooking then return end self.style = not self.style draw() end)
    scope:connect(close.Activated,function() if not self.cameraLooking then self:setVisible(false) end end)
    scope:connect(unload.Activated,function() if not self.cameraLooking then hub:Destroy() end end)
    scope:connect(key.Activated,function() if not self.cameraLooking then self.capturing = true self:refresh() end end)
    local function selected(b,on)
        b.BackgroundColor3,b.TextColor3 = on and C.selected or C.off,on and C.accent or C.dim
        local border=b:FindFirstChild("Border") if border then border.Color = on and C.accent or C.line border.Transparency=on and .45 or 0 end
    end
    local function layout(fn) self.layouts[#self.layouts+1] = fn fn(self.width or 528) end
    local function toggle(y, heading, description, setting, prominent)
        local frame = round(make("Frame",{Position = UDim2.fromOffset(0,y),Size = UDim2.new(1,-5,0,description and 52 or 40),
            BackgroundColor3 = prominent and C.panel or C.bg,BorderSizePixel = 0},body),8)
        local title = label(frame,heading,12,description and 7 or 10,300,20,13,prominent and C.accent or C.text)
        local detail = description and label(frame,description,12,29,300,15,10,C.dim)
        if prominent then line(frame,0,8,2,36,C.accent) else line(frame,0,description and 51 or 39,1,1,C.line).Size=UDim2.new(1,-5,0,1) end
        local b = button(frame,"OFF",0,description and 12 or 7,49,27) stroke(b)
        b.Name = "Toggle_"..setting[#setting]
        layout(function(w) title.Size = UDim2.fromOffset(w-88,20) if detail then detail.Size = UDim2.fromOffset(w-88,15) end b.Position = UDim2.fromOffset(w-70,description and 12 or 7) end)
        self.rows[#self.rows+1] = function() local on = hub:get(setting) == true b.Text = on and "ON" or "OFF" selected(b,on) end
        self.pageScope:connect(b.Activated,function()
            if self.cameraLooking then return end
            local value = not hub:get(setting)
            local ok,reason = hub:canEnable(setting,value)
            if not ok then self.toast(reason) return end
            hub:set(setting,value)
        end)
    end
    local function card(y,heading,description,setting,index,count,height)
        local frame = round(make("Frame",{BackgroundColor3 = C.panel,BorderSizePixel = 0},body),8)
        stroke(frame,C.line,.2)
        local title = label(frame,heading,11,8,140,description and 20 or 32,12)
        title.TextWrapped,title.TextTruncate = true,Enum.TextTruncate.None
        local detail = description and label(frame,description,11,29,140,17,10,C.dim)
        local b = button(frame,"OFF",0,height-32,45,24)
        b.BackgroundTransparency = 1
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
            if self.cameraLooking then return end
            local value = not hub:get(setting) local ok,reason = hub:canEnable(setting,value)
            if not ok then self.toast(reason) return end hub:set(setting,value)
        end)
    end
    local function number(y,heading,setting,low,high,step,logarithmic,suffix)
        local title = label(body,heading,3,y,300,20,12)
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
            if not self.cameraLooking and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then self.slider = change change(input.Position.X) end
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
                if self.cameraLooking then return end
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
        toggle(205,"Objective state colours",nil,{"style","states"})
        toggle(251,"Killer carrying cue",nil,{"style","carryCue"})
        number(306,"Aura strength",{"style","strength"},.05,1,.01)
        number(365,"Tag size",{"style","tagSize"},10,24,1)
        number(424,"Object distance",{"style","distance"},50,1000000,1,true," studs")
        number(483,"Player distance",{"style","playerDistance"},50,1000000,1,true," studs")
        body.CanvasSize = UDim2.fromOffset(0,540)
    end
    draw = function()
        if self.slider then hub:save() end self.slider = nil self:closePalette()
        if self.pageScope then self.pageScope:destroy() end self.pageScope = scope:child()
        table.clear(self.rows) table.clear(self.layouts)
        for _,child in ipairs(body:GetChildren()) do child:Destroy() end
        body.CanvasPosition = Vector2.new()
        for page,tab in pairs(tabs) do
            local active=not self.style and page == hub.cfg.page
            tab.button.TextColor3=active and C.text or C.dim
            tabRules[page].Visible=active
        end
        selected(appearance,self.style)
        if self.style then style()
        elseif hub.cfg.page == "Visuals" then
            local help=label(body,"VISIBILITY",3,0,230,18,10,C.dim)
            for i,category in ipairs(Config.categories) do
                local y=24+(i-1)*34
                local bar=round(make("Frame",{Position=UDim2.fromOffset(4,y+8),Size=UDim2.fromOffset(4,16),BackgroundColor3=Color3.fromHex(hub.cfg.colours[category]),BorderSizePixel=0},body),2)
                local title=label(body,names[category],19,y+5,160,22,12)
                local human=category == "killer" or category == "survivors"
                local group=round(make("Frame",{Name="Modes_"..category,Size=UDim2.fromOffset(220,30),BackgroundColor3=C.off,BorderSizePixel=0},body),6)
                stroke(group)
                local modes={}
                for m,text in ipairs({"OFF",human and "OUTLINE" or "AURA",human and "OUTLINE + TAG" or "AURA + TAG"}) do
                    local b=button(group,text,0,3,m == 1 and 35 or m == 2 and 65 or 108,24)
                    b.Name,b.BackgroundTransparency="Mode_"..category.."_"..(m-1),1 modes[m]=b
                    b.Position=UDim2.fromOffset(m == 1 and 3 or m == 2 and 41 or 109,3)
                    self.pageScope:connect(b.Activated,function() if not self.cameraLooking then hub:set({"modes",category},m-1) end end)
                end
                layout(function(w) group.Position=UDim2.fromOffset(w-225,y+1) title.Size=UDim2.fromOffset(w-251,22) end)
                self.rows[#self.rows+1]=function()
                    for m,b in ipairs(modes) do local active=hub.cfg.modes[category] == m-1 selected(b,active) b.BackgroundTransparency=active and 0 or 1 end
                    bar.BackgroundColor3=Color3.fromHex(hub.cfg.colours[category])
                end
            end
            body.CanvasSize=UDim2.fromOffset(0,332)
        elseif hub.cfg.page == "Assistance" then
            toggle(0,"Auto pallet","Hold left mouse near a pallet. Release to stop.",{"assist","pallet"},true)
            card(60,"Twist of Fate","Silent aim",{"assist","gun"},1,2,78)
            card(60,"Flashlight","Aim assist",{"assist","flashlight"},2,2,78)
            toggle(146,"Auto parry","Parrying Dagger only. Dormant with other items.",{"assist","parry"},true)
            toggle(206,"Auto skill check","Generators, healing and supported special checks.",{"assist","skillCheck"})
            label(body,"MOVEMENT",3,266,260,17,10,C.dim)
            card(290,"Fast sprint vault",nil,{"assist","fastVault"},1,3,74)
            card(290,"No fall slowdown",nil,{"assist","noFall"},2,3,74)
            card(290,"2% haste",nil,{"assist","haste"},3,3,74)
            number(370,"Aim selection radius",{"assist","radius"},30,2000,1,false," px")
            body.CanvasSize = UDim2.fromOffset(0,424)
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
        versionBadge.Text = "VERSION  " .. tostring(hub.version) .. "  |  BUILD  " .. tostring(hub.build)
        key.Text = self.capturing and "PRESS A KEY" or hub.cfg.menuKey == "RightShift" and "R SHIFT" or hub.cfg.menuKey:upper()
        if self.updateScrolling then self:updateScrolling() end
    end
    function self:updateScrolling()
        local height=body.CanvasSize.Y.Offset
        local available=body.Size.Y.Offset
        local needed=height > available+1
        body.ScrollingEnabled,body.ScrollBarThickness=needed,needed and 2 or 0
        if not needed then body.CanvasPosition=Vector2.new()
        elseif body.CanvasPosition.Y > height-available then body.CanvasPosition=Vector2.new(0,math.max(0,height-available)) end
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
        shadow.Position,shadow.Size=UDim2.fromOffset(x,y+5*factor),UDim2.fromOffset((w+12)*factor,(h+12)*factor)
        appearance.Position,close.Position=UDim2.fromOffset(w-94,24),UDim2.fromOffset(w-56,24)
        heading.Size,subtitle.Size=UDim2.fromOffset(w-205,16),UDim2.fromOffset(w-196,24)
        local tabWidth=(w-40)/3
        for i,page in ipairs({"Visuals","Assistance","Camera"}) do
            local tab=tabs[page]
            tab.button.Position,tab.button.Size=UDim2.fromOffset(20+(i-1)*tabWidth,70),UDim2.fromOffset(tabWidth,34)
            tab.glyph.Position=UDim2.fromOffset(tabWidth/2-43,9)
        end
        chrome.Size,headerRule.Size,footerRule.Size=UDim2.new(1,0,0,104),UDim2.fromOffset(w,1),UDim2.fromOffset(w,1)
        topAccent.Position,topAccent.Size=UDim2.fromOffset(w*.18,0),UDim2.fromOffset(w*.64,1)
        body.Size=UDim2.fromOffset(w-40,h-162)
        save.Position,unload.Position=UDim2.fromOffset(w-223,7),UDim2.fromOffset(w-78,7)
        keyHint.Visible=w >= 535
        toast.Position,toast.Size=UDim2.fromOffset(20,h-63),UDim2.fromOffset(w-40,21)
        self.width=w-40 for _,fn in ipairs(self.layouts) do fn(self.width) end
        self:updateScrolling()
    end
    local shield=make("Frame",{Name="CameraHoldShield",Size=UDim2.fromScale(1,1),BackgroundTransparency=1,Active=true,Visible=false,ZIndex=40},window)
    function self:setCameraLooking(value)
        if self.cameraLooking == value then return end
        if value then self:finishInteractions() end
        self.cameraLooking,shield.Visible=value,value
        subtitle.Text=value and "Release right mouse to edit." or "Make your next move."
        if hub.recorder then hub:record("cursor.camera-hold",{held=value},true) end
    end
    function self:updateMouse() if hub.cursor then hub.cursor:step() end end
    function self:setVisible(value)
        if not value then self:finishInteractions() end window.Visible,shadow.Visible = value,value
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
        if self.cameraLooking then return end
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
    local gripMark = label(footer,"↘",0,0,18,22,16,C.accent)
    gripMark.AnchorPoint,gripMark.Position = Vector2.new(1,1),UDim2.new(1,-3,1,-2)
    scope:connect(window.InputBegan,function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
        local point = pointer(input) local offset = (point-window.AbsolutePosition)/scale.Scale
        if self.cameraLooking or self.resizing or offset.Y < 8 or offset.Y > 57 or offset.X < 10 or offset.X > window.Size.X.Offset-110 then return end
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

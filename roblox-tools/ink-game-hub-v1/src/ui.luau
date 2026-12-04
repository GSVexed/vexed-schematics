local UI = {}
local C = {
    background=Color3.fromRGB(21,24,22), panel=Color3.fromRGB(31,35,31),
    line=Color3.fromRGB(57,65,57), text=Color3.fromRGB(237,235,223),
    muted=Color3.fromRGB(156,168,155), accent=Color3.fromRGB(179,211,157),
    accentText=Color3.fromRGB(24,39,24), danger=Color3.fromRGB(218,135,119),
}
local function make(class, parent, properties)
    local object=Instance.new(class)
    for key,value in pairs(properties or {}) do object[key]=value end
    object.Parent=parent
    return object
end
local function corner(object, radius)
    return make("UICorner",object,{CornerRadius=UDim.new(0,radius or 8)})
end
local function label(parent,text,x,y,width,height,size,color,font)
    return make("TextLabel",parent,{Text=text,Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(width,height),
        BackgroundTransparency=1,TextColor3=color or C.text,TextSize=size or 13,
        Font=font or Enum.Font.Gotham,TextXAlignment=Enum.TextXAlignment.Left,
        TextYAlignment=Enum.TextYAlignment.Center,TextTruncate=Enum.TextTruncate.AtEnd})
end
function UI.new(parent, input, camera, callbacks, config, version)
    local self={connections={},open=true,tab="Assist",renderers={},destroyed=false}
    local function on(signal,fn)
        local connection=signal:Connect(fn)
        self.connections[#self.connections+1]=connection
        return connection
    end
    local gui=make("ScreenGui",parent,{Name="VexedInkHub",ResetOnSpawn=false,IgnoreGuiInset=true,DisplayOrder=110,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
    self.gui=gui
    local window=make("Frame",gui,{Name="Window",BackgroundColor3=C.background,BorderSizePixel=0,Size=UDim2.fromOffset(424,462),Position=UDim2.fromOffset(44,150)})
    corner(window,12)
    make("UIStroke",window,{Color=C.line,Thickness=1})
    local scale=make("UIScale",window,{Scale=1})
    local header=make("Frame",window,{Name="Header",Size=UDim2.new(1,0,0,78),BackgroundTransparency=1,Active=true})
    label(header,"VEXED  /  INK",22,13,280,20,11,C.accent,Enum.Font.GothamBold)
    label(header,"A little more control.",22,35,280,24,21,C.text,Enum.Font.GothamMedium)
    local versionText=label(header,"v"..version,318,16,66,18,11,C.muted,Enum.Font.Code)
    versionText.TextXAlignment=Enum.TextXAlignment.Right
    local hide=make("TextButton",header,{Text="×",Position=UDim2.fromOffset(386,11),Size=UDim2.fromOffset(24,24),
        TextSize=22,Font=Enum.Font.Gotham,TextColor3=C.muted,BackgroundTransparency=1,AutoButtonColor=false,Modal=true})
    on(hide.MouseButton1Click,function() self:SetOpen(false) end)
    make("Frame",window,{Position=UDim2.fromOffset(22,78),Size=UDim2.fromOffset(380,1),BorderSizePixel=0,BackgroundColor3=C.line})
    local tabs=make("Frame",window,{Position=UDim2.fromOffset(22,91),Size=UDim2.fromOffset(380,32),BackgroundTransparency=1})
    local panels,tabButtons={},{ }
    for i,name in ipairs({"Assist","Visuals","Session"}) do
        local button=make("TextButton",tabs,{Text=name,Position=UDim2.fromOffset((i-1)*129,0),Size=UDim2.fromOffset(122,32),
            BackgroundColor3=C.panel,TextColor3=C.muted,TextSize=12,Font=Enum.Font.GothamMedium,BorderSizePixel=0,AutoButtonColor=false})
        corner(button,7)
        tabButtons[name]=button
        local panel=make("Frame",window,{Name=name,Position=UDim2.fromOffset(22,137),Size=UDim2.fromOffset(380,264),BackgroundTransparency=1,Visible=name==self.tab})
        panels[name]=panel
        on(button.MouseButton1Click,function() self:SetTab(name) end)
    end
    function self:SetTab(name)
        self.tab=name
        for key,panel in pairs(panels) do
            panel.Visible=key==name
            tabButtons[key].BackgroundColor3=key==name and C.accent or C.panel
            tabButtons[key].TextColor3=key==name and C.accentText or C.muted
        end
    end
    local function row(panel,index,title,description,key,modes)
        local y=(index-1)*57
        local frame=make("Frame",panel,{Position=UDim2.fromOffset(0,y),Size=UDim2.fromOffset(380,51),BackgroundTransparency=1})
        label(frame,title,0,0,274,23,13,C.text,Enum.Font.GothamMedium)
        label(frame,description,0,23,276,20,11,C.muted)
        if index>1 then make("Frame",frame,{Position=UDim2.fromOffset(0,-5),Size=UDim2.fromOffset(380,1),BackgroundColor3=C.line,BackgroundTransparency=0.4,BorderSizePixel=0}) end
        local button=make("TextButton",frame,{Position=UDim2.fromOffset(288,8),Size=UDim2.fromOffset(92,30),BackgroundColor3=C.panel,
            TextColor3=C.muted,Font=Enum.Font.GothamMedium,TextSize=11,BorderSizePixel=0,AutoButtonColor=false})
        corner(button,6)
        local function render()
            local value=config[key]
            button.Text=modes and modes[value+1] or value and "ON" or "OFF"
            local active=value==true or type(value)=="number" and value>0
            button.BackgroundColor3=active and C.accent or C.panel
            button.TextColor3=active and C.accentText or C.muted
        end
        self.renderers[#self.renderers+1]=render
        on(button.MouseButton1Click,function()
            local value=modes and (config[key]+1)%#modes or not config[key]
            callbacks.change(key,value)
            render()
        end)
        render()
        return frame
    end
    row(panels.Assist,1,"Auto fight / QTE","Power Hold and matching-key duels.","qte")
    row(panels.Assist,2,"Dalgona breathing","Uses a breath when fear starts rising.","breathing")
    row(panels.Assist,3,"Rope balance","Presses against the direction of a fall.","balance")
    row(panels.Assist,4,"Red light brake","Stops movement on the red indicator.","redlight")
    row(panels.Visuals,1,"Player outlines","Health colours with optional names.","players",{"OFF","OUTLINES","+ NAMES"})
    row(panels.Visuals,2,"Glass outlines","Shows the current replicated glass flags.","glass",{"OFF","OUTLINES","+ LABELS"})
    row(panels.Visuals,3,"Extended zoom","A wider view when you need it.","zoom")
    local fovRow=row(panels.Visuals,4,"Field of view","Keep the game's value or set your own.","fovEnabled")
    local less=make("TextButton",panels.Visuals,{Text="−",Position=UDim2.fromOffset(0,233),Size=UDim2.fromOffset(30,26),
        BackgroundColor3=C.panel,TextColor3=C.text,TextSize=18,Font=Enum.Font.Gotham,BorderSizePixel=0})
    corner(less,5)
    local amount=label(panels.Visuals,tostring(config.fov).."°",38,233,45,26,12,C.muted,Enum.Font.Code)
    local more=make("TextButton",panels.Visuals,{Text="+",Position=UDim2.fromOffset(85,233),Size=UDim2.fromOffset(30,26),
        BackgroundColor3=C.panel,TextColor3=C.text,TextSize=18,Font=Enum.Font.Gotham,BorderSizePixel=0})
    corner(more,5)
    on(less.MouseButton1Click,function() callbacks.change("fov",math.max(60,config.fov-5)) amount.Text=tostring(config.fov).."°" end)
    on(more.MouseButton1Click,function() callbacks.change("fov",math.min(110,config.fov+5)) amount.Text=tostring(config.fov).."°" end)
    local metrics={}
    for i,item in ipairs({{"round","ROUND"},{"health","HEALTH"},{"alive","PLAYERS ALIVE"},{"checks","QTE INPUTS"}}) do
        local x=(i-1)%2*194
        local y=math.floor((i-1)/2)*72
        local block=make("Frame",panels.Session,{Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(186,63),BackgroundColor3=C.panel,BorderSizePixel=0})
        corner(block,7)
        label(block,item[2],12,7,160,16,9,C.muted,Enum.Font.GothamBold)
        metrics[item[1]]=label(block,"—",12,26,160,24,16,C.text,Enum.Font.GothamMedium)
    end
    local anti=row(panels.Session,1,"Anti-idle","Keeps the client active while you wait.","antiidle")
    anti.Position=UDim2.fromOffset(0,154)
    local function utility(text,x,fn,color)
        local b=make("TextButton",panels.Session,{Text=text,Position=UDim2.fromOffset(x,222),Size=UDim2.fromOffset(184,30),
            BackgroundColor3=C.panel,TextColor3=color or C.muted,TextSize=11,Font=Enum.Font.GothamMedium,BorderSizePixel=0})
        corner(b,6) on(b.MouseButton1Click,fn)
    end
    utility("Reset preferences",0,function() callbacks.reset() self:Refresh() end)
    utility("Unload hub",196,callbacks.unload,C.danger)
    make("Frame",window,{Position=UDim2.fromOffset(22,414),Size=UDim2.fromOffset(380,1),BorderSizePixel=0,BackgroundColor3=C.line})
    local dot=make("Frame",window,{Position=UDim2.fromOffset(23,431),Size=UDim2.fromOffset(6,6),BackgroundColor3=C.accent,BorderSizePixel=0})
    corner(dot,3)
    local status=label(window,"Ready",36,422,255,25,11,C.muted)
    local shortcut=label(window,"RIGHT SHIFT",294,422,109,25,10,C.muted,Enum.Font.Code)
    shortcut.TextXAlignment=Enum.TextXAlignment.Right
    function self:SetStatus(text,active)
        if self.destroyed then return end
        status.Text=text
        dot.BackgroundColor3=active and C.accent or C.muted
    end
    function self:SetSession(round,health,alive,checks)
        if self.destroyed then return end
        metrics.round.Text=round or "Lobby"
        metrics.health.Text=health and tostring(math.floor(health)) or "—"
        metrics.alive.Text=tostring(alive or 0)
        metrics.checks.Text=tostring(checks or 0)
    end
    function self:Refresh()
        for _,render in ipairs(self.renderers) do render() end
        amount.Text=tostring(config.fov).."°"
    end
    function self:SetOpen(open)
        if self.destroyed then return end
        self.open=open
        window.Visible=open
        callbacks.open(open)
    end
    local dragging,initialPointer,initialPosition
    on(header.InputBegan,function(event)
        if event.UserInputType==Enum.UserInputType.MouseButton1 or event.UserInputType==Enum.UserInputType.Touch then
            dragging=true initialPointer=event.Position initialPosition=window.Position
        end
    end)
    on(input.InputEnded,function(event)
        if event.UserInputType==Enum.UserInputType.MouseButton1 or event.UserInputType==Enum.UserInputType.Touch then dragging=false end
    end)
    on(input.InputChanged,function(event)
        if not dragging then return end
        if event.UserInputType~=Enum.UserInputType.MouseMovement and event.UserInputType~=Enum.UserInputType.Touch then return end
        local delta=event.Position-initialPointer
        local viewport=camera.ViewportSize
        local x=math.clamp(initialPosition.X.Offset+delta.X,12,math.max(12,viewport.X-window.AbsoluteSize.X-12))
        local y=math.clamp(initialPosition.Y.Offset+delta.Y,12,math.max(12,viewport.Y-window.AbsoluteSize.Y-12))
        window.Position=UDim2.fromOffset(x,y)
    end)
    local function resize()
        local viewport=camera.ViewportSize
        scale.Scale=math.min(1,(viewport.X-30)/424,(viewport.Y-50)/462)
        local x=math.clamp(window.Position.X.Offset,12,math.max(12,viewport.X-424*scale.Scale-12))
        local y=math.clamp(window.Position.Y.Offset,12,math.max(12,viewport.Y-462*scale.Scale-12))
        window.Position=UDim2.fromOffset(x,y)
    end
    function self:SetCamera(nextCamera)
        if self.viewportConnection then self.viewportConnection:Disconnect() end
        camera=nextCamera
        self.viewportConnection=on(camera:GetPropertyChangedSignal("ViewportSize"),resize)
        resize()
    end
    self:SetCamera(camera)
    self:SetTab("Assist")
    function self:Destroy()
        if self.destroyed then return end
        self.destroyed=true
        for _,connection in ipairs(self.connections) do connection:Disconnect() end
        self.connections={}
        callbacks.open(false)
        gui:Destroy()
    end
    callbacks.open(true)
    return self
end
return UI

local UI={}
local C={bg=Color3.fromRGB(19,23,23),panel=Color3.fromRGB(28,34,34),line=Color3.fromRGB(49,61,59),
 text=Color3.fromRGB(235,240,230),muted=Color3.fromRGB(149,169,160),accent=Color3.fromRGB(172,220,181),ink=Color3.fromRGB(22,42,30),danger=Color3.fromRGB(232,145,132)}
local function make(class,parent,props)
    local o=Instance.new(class) for k,v in pairs(props or {}) do o[k]=v end o.Parent=parent return o
end
local function round(o,r) make("UICorner",o,{CornerRadius=UDim.new(0,r or 7)}) end
local function text(parent,value,pos,size,fontSize,colour)
    return make("TextLabel",parent,{Text=value,Position=UDim2.fromOffset(pos[1],pos[2]),Size=UDim2.fromOffset(size[1],size[2]),
        BackgroundTransparency=1,TextColor3=colour or C.text,TextSize=fontSize or 12,Font=Enum.Font.Gotham,
        TextXAlignment=Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd})
end
function UI.new(parent,input,world,config,callbacks,version)
    local self={open=true,connections={},rows={},labels={},destroyed=false,tab="Assist"}
    local function on(signal,fn) local c=signal:Connect(fn) self.connections[#self.connections+1]=c return c end
    local gui=make("ScreenGui",parent,{Name="VexedInkHubV3",ResetOnSpawn=false,IgnoreGuiInset=true,DisplayOrder=120,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
    self.gui=gui
    local compact=make("Frame",gui,{Name="Compact",BackgroundColor3=C.bg,BackgroundTransparency=0.16,BorderSizePixel=0,
        Position=UDim2.fromOffset(16,94),Size=UDim2.fromOffset(278,46),Visible=false}) round(compact,8)
    local compactRound=text(compact,"INK",{12,5},{252,15},9,C.accent)
    local compactHint=text(compact,"",{12,21},{252,18},11,C.text)
    local frame=make("Frame",gui,{Name="Window",BackgroundColor3=C.bg,BorderSizePixel=0,Size=UDim2.fromOffset(500,554),Position=UDim2.fromOffset(config.uiX,config.uiY)}) round(frame,13)
    make("UIStroke",frame,{Color=C.line,Thickness=1})
    local scale=make("UIScale",frame,{Scale=config.uiScale})
    local header=make("Frame",frame,{Size=UDim2.fromOffset(500,81),BackgroundTransparency=1,Active=true})
    text(header,"VEXED / INK",{20,12},{260,17},11,C.accent).Font=Enum.Font.GothamBold
    text(header,"Play with a clearer view.",{20,35},{355,26},20).Font=Enum.Font.GothamMedium
    text(header,"v"..version,{387,12},{77,17},10,C.muted).TextXAlignment=Enum.TextXAlignment.Right
    local hide=make("TextButton",header,{Text="×",Position=UDim2.fromOffset(470,8),Size=UDim2.fromOffset(22,25),BackgroundTransparency=1,
        TextColor3=C.muted,TextSize=22,Font=Enum.Font.Gotham,Modal=true,AutoButtonColor=false})
    on(hide.MouseButton1Click,function() self:SetOpen(false) end)
    make("Frame",frame,{Position=UDim2.fromOffset(20,81),Size=UDim2.fromOffset(460,1),BackgroundColor3=C.line,BorderSizePixel=0})
    local panels,buttons={},{}
    for i,name in ipairs({"Assist","World","Session","Settings"}) do
        local b=make("TextButton",frame,{Text=name,Position=UDim2.fromOffset(14,96+(i-1)*43),Size=UDim2.fromOffset(83,34),
            BackgroundColor3=C.panel,TextColor3=C.muted,TextSize=11,Font=Enum.Font.GothamMedium,BorderSizePixel=0,AutoButtonColor=false}) round(b,7)
        buttons[name]=b
        local panel=make("ScrollingFrame",frame,{Name=name,Position=UDim2.fromOffset(112,96),Size=UDim2.fromOffset(366,399),BackgroundTransparency=1,
            BorderSizePixel=0,ScrollBarThickness=3,ScrollBarImageColor3=C.line,CanvasSize=UDim2.fromOffset(0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y,Visible=name=="Assist"})
        panels[name]=panel
        make("UIListLayout",panel,{Padding=UDim.new(0,8),SortOrder=Enum.SortOrder.LayoutOrder})
        make("UIPadding",panel,{PaddingBottom=UDim.new(0,8),PaddingRight=UDim.new(0,6)})
        on(b.MouseButton1Click,function() self:SetTab(name) end)
    end
    function self:SetTab(name)
        self.tab=name
        for n,p in pairs(panels) do p.Visible=n==name buttons[n].BackgroundColor3=n==name and C.accent or C.panel buttons[n].TextColor3=n==name and C.ink or C.muted end
    end
    local function row(panel,key,title,description,modes)
        local f=make("Frame",panel,{Name=key,Size=UDim2.new(1,0,0,77),BackgroundColor3=C.panel,BorderSizePixel=0}) round(f,8)
        text(f,title,{12,8},{242,20},12).Font=Enum.Font.GothamMedium
        text(f,description,{12,30},{332,17},10,C.muted)
        local status=text(f,"Waiting for round",{12,51},{332,17},10,C.accent)
        local b=make("TextButton",f,{Position=UDim2.fromOffset(258,8),Size=UDim2.fromOffset(83,24),BackgroundColor3=C.panel,TextColor3=C.muted,
            Font=Enum.Font.GothamMedium,TextSize=10,BorderSizePixel=0,AutoButtonColor=false}) round(b,5)
        self.rows[key]={panel=panel,button=b,status=status,modes=modes}
        on(b.MouseButton1Click,function()
            local value=modes and (config[key]+1)%#modes or not config[key]
            callbacks.change(key,value) self:Refresh()
        end)
    end
    row(panels.Assist,"qte","Fight / matching keys","Native duel timing, with local result tracking.")
    row(panels.Assist,"cookie","Auto cookie","Traces the current cookie's remaining outline.")
    row(panels.Assist,"breathing","Breathing backup","Reduces fear while the cookie is active.")
    row(panels.Assist,"tug","Tug of War checks","Native circle and recognized bar checks.")
    row(panels.Assist,"recovery","Recovery checks","Lunchbox recovery timing and result feedback.")
    row(panels.Assist,"balance","Rope balance","Corrects the current fall direction.")
    row(panels.Assist,"pentathlon","Pentathlon assists","Gonggi, Flying Stone, Top balance and Jegi.")
    row(panels.Assist,"jump","Predict rope jump","Experimental · needs live collision validation.")
    row(panels.Assist,"redlight","Red light brake","Reactive movement input hold. Default off.")
    row(panels.World,"overlays","Visual overlays","Pause outlines and labels together.")
    row(panels.World,"players","Player outlines","Outline-only, health or role colours.",{"OFF","OUTLINES","+ NAMES"})
    row(panels.World,"roleColours","Role colours","Highlight hunters and hiders in Hide and Seek.")
    row(panels.World,"hnsNames","Hide and Seek names","Simple names during that round only.")
    row(panels.World,"hnsFocus","Hide and Seek focus","Show everyone or the opposing role.",{"ALL","THREATS"})
    row(panels.World,"guards","Guard player outlines","Optional outlines for living guard players.")
    row(panels.World,"glass","Glass outlines","Green: clear flag · red: break · amber: unknown.",{"OFF","OUTLINES","+ LABELS"})
    row(panels.World,"glassGuide","Next glass tile","Emphasizes clear evidence in the next numbered row.")
    row(panels.World,"mingle","Mingle room guide","Current count, suggested room and backup.")
    row(panels.World,"hns","Hide and Seek guide","Keys, compatible doors and exit flags.")
    row(panels.World,"objectNames","Object labels","Compact labels for doors and exits.")
    row(panels.World,"threats","Combat awareness","Nearby threat and native item cooldown data.")
    local function card(panel,title,key)
        local f=make("Frame",panel,{Size=UDim2.new(1,0,0,65),BackgroundColor3=C.panel,BorderSizePixel=0}) round(f,8)
        text(f,title,{12,8},{330,16},9,C.muted).Font=Enum.Font.GothamBold
        self.labels[key]=text(f,"—",{12,28},{330,25},15)
    end
    card(panels.Session,"CURRENT ROUND","round")
    card(panels.Session,"HEALTH / CONTESTANTS ALIVE","health")
    card(panels.Session,"QTE INPUTS / LOCAL PASSES / LOCAL FAILS","qte")
    card(panels.Session,"CURRENT GUIDANCE","guidance")
    card(panels.Session,"PERFORMANCE / HUB COST","performance")
    card(panels.Session,"RECORDING / COMPATIBILITY","diagnostics")
    local function utility(panel,title,fn,colour)
        local b=make("TextButton",panel,{Text=title,Size=UDim2.new(1,0,0,34),BackgroundColor3=C.panel,TextColor3=colour or C.text,
            Font=Enum.Font.GothamMedium,TextSize=11,BorderSizePixel=0,AutoButtonColor=false}) round(b,7) on(b.MouseButton1Click,fn)
    end
    utility(panels.Session,"Save diagnostics now (optional)",callbacks.export)
    row(panels.Settings,"zoom","Extended zoom","Keeps the wider view through camera changes.")
    row(panels.Settings,"fovEnabled","Custom field of view","Yields to scripted cameras and cookie scenes.")
    utility(panels.Settings,"Field of view −5°",function() callbacks.change("fov",math.max(60,config.fov-5)) end)
    utility(panels.Settings,"Field of view +5°",function() callbacks.change("fov",math.min(110,config.fov+5)) end)
    utility(panels.Settings,"Smaller menu",function() callbacks.change("uiScale",math.max(0.65,config.uiScale-0.05)) self:Resize() end)
    utility(panels.Settings,"Larger menu",function() callbacks.change("uiScale",math.min(1.1,config.uiScale+0.05)) self:Resize() end)
    utility(panels.Settings,"Fewer player outlines",function() callbacks.change("visualLimit",math.max(4,config.visualLimit-4)) end)
    utility(panels.Settings,"More player outlines",function() callbacks.change("visualLimit",math.min(24,config.visualLimit+4)) end)
    utility(panels.Settings,"Outline distance −100",function() callbacks.change("distance",math.max(100,config.distance-100)) end)
    utility(panels.Settings,"Outline distance +100",function() callbacks.change("distance",math.min(2000,config.distance+100)) end)
    row(panels.Settings,"antiidle","Anti-idle","Pauses during focused input and interactions.")
    row(panels.Settings,"compact","Compact round display","A small status line while the menu is closed.")
    row(panels.Settings,"performance","Automatic load reduction","Pauses optional visuals after a severe frame stall.")
    row(panels.Settings,"diagnostics","Local diagnostics","Automatically saved by the PC recorder.")
    utility(panels.Settings,"Save preferences now (optional)",callbacks.save)
    card(panels.Settings,"PREFERENCE SAVING","preferences")
    utility(panels.Settings,"Reset preferences",function() callbacks.reset() self:Refresh() self:Resize() end)
    utility(panels.Settings,"Unload hub · End",callbacks.unload,C.danger)
    make("Frame",frame,{Position=UDim2.fromOffset(20,508),Size=UDim2.fromOffset(460,1),BackgroundColor3=C.line,BorderSizePixel=0})
    local footer=text(frame,"Ready",{20,517},{350,24},10,C.muted)
    text(frame,"RIGHT SHIFT",{390,517},{90,24},9,C.muted).TextXAlignment=Enum.TextXAlignment.Right
    function self:SetOpen(open)
        if self.destroyed then return end self.open=open frame.Visible=open compact.Visible=not open and config.compact and self.inMatch==true callbacks.open(open)
    end
    function self:Refresh()
        for key,row in pairs(self.rows) do
            local value=config[key]
            row.button.Text=row.modes and row.modes[value+1] or value and "ON" or "OFF"
            local active=value==true or type(value)=="number" and value>0
            row.button.BackgroundColor3=active and C.accent or C.bg row.button.TextColor3=active and C.ink or C.muted
        end
    end
    function self:Update(statuses,metrics,status)
        if self.destroyed then return end
        if self.open then for key,row in pairs(self.rows) do
            if row.panel.Visible then U.set(row.status,"Text",statuses[key] or (config[key]==false or config[key]==0) and "Off" or "Preference enabled") end
        end end
        if self.open and (panels.Session.Visible or panels.Settings.Visible) then for key,value in pairs(metrics) do if self.labels[key] then U.set(self.labels[key],"Text",tostring(value)) end end end
        self.inMatch=metrics.round~=nil and metrics.round~="Lobby"
        U.set(compact,"Visible",not self.open and config.compact and self.inMatch)
        U.set(compactRound,"Text","INK / "..tostring(metrics.round or "Lobby"):upper())
        U.set(compactHint,"Text",tostring(metrics.guidance or status))
        if self.open then U.set(footer,"Text",status) end
    end
    function self:Resize()
        local camera=world.CurrentCamera if not camera then return end
        local viewport=camera.ViewportSize
        scale.Scale=math.max(0.2,math.min(config.uiScale,(viewport.X-24)/500,(viewport.Y-24)/554))
        local x=math.clamp(frame.Position.X.Offset,12,math.max(12,viewport.X-500*scale.Scale-12))
        local y=math.clamp(frame.Position.Y.Offset,12,math.max(12,viewport.Y-554*scale.Scale-12))
        frame.Position=UDim2.fromOffset(x,y)
    end
    function self:ApplyPreferences()
        frame.Position=UDim2.fromOffset(config.uiX,config.uiY)
        self:Refresh() self:Resize()
    end
    local dragging,origin,position
    on(header.InputBegan,function(event)
        if event.UserInputType==Enum.UserInputType.MouseButton1 then dragging=true origin=event.Position position=frame.Position end
    end)
    on(input.InputChanged,function(event)
        if dragging and event.UserInputType==Enum.UserInputType.MouseMovement then
            local d=event.Position-origin frame.Position=UDim2.fromOffset(position.X.Offset+d.X,position.Y.Offset+d.Y) self:Resize()
        end
    end)
    on(input.InputEnded,function(event)
        if dragging and event.UserInputType==Enum.UserInputType.MouseButton1 then dragging=false callbacks.location(frame.Position.X.Offset,frame.Position.Y.Offset) end
    end)
    local function watchCamera()
        if self.viewportConnection then self.viewportConnection:Disconnect() end
        local camera=world.CurrentCamera
        if camera then self.viewportConnection=on(camera:GetPropertyChangedSignal("ViewportSize"),function() self:Resize() end) end
        self:Resize()
    end
    on(world:GetPropertyChangedSignal("CurrentCamera"),watchCamera)
    function self:Destroy()
        if self.destroyed then return end self.destroyed=true
        for _,c in ipairs(self.connections) do c:Disconnect() end callbacks.open(false) gui:Destroy()
    end
    self:Refresh() watchCamera() self:SetTab("Assist") callbacks.open(true)
    return self
end
return UI

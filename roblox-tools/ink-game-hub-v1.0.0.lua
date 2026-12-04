-- Vexed Ink hub v1.0.0
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId~=7008097940 then return end
local env=type(getgenv)=="function" and getgenv() or _G
local core=[========[
local Engine=(function()
local Engine={}
Engine.__index=Engine
function Engine.new()
    return setmetatable({prompts=setmetatable({}, {__mode="k"}),lastBreath=-math.huge,
        balance=setmetatable({}, {__mode="k"})},Engine)
end
function Engine:qte(prompt,now)
    if not prompt or not prompt.id or not prompt.visible or not prompt.key then return nil end
    local ratio,lower,upper=prompt.ratio,prompt.lower,prompt.upper
    if type(ratio)~="number" or type(lower)~="number" or type(upper)~="number" or lower>=upper then return nil end
    if ratio~=ratio or lower~=lower or upper~=upper then return nil end
    local state=self.prompts[prompt.id]
    if not state or state.key~=prompt.key or state.cycle~=prompt.cycle then
        state={key=prompt.key,cycle=prompt.cycle,pressed=false}
        self.prompts[prompt.id]=state
    end
    if state.pressed then return nil end
    -- Only use an adapter's established acceptance interval; no guessed timings.
    local margin=(upper-lower)*0.15
    if ratio>=lower+margin and ratio<=upper-(upper-lower)*0.05 then
        state.pressed=true
        state.at=now
        return prompt.key
    end
    return nil
end
function Engine:forgetPrompt(id)
    self.prompts[id]=nil
end
function Engine:breathe(active,fear,now)
    if not active or type(fear)~="number" or fear<7 or now-self.lastBreath<2.12 then return nil end
    self.lastBreath=now
    return "Q"
end
function Engine:resist(id,rotation,now)
    if not id or type(rotation)~="number" or rotation~=rotation then return nil end
    local state=self.balance[id]
    if not state then
        if math.abs(rotation)<0.2 then return nil end
        state={sign=rotation>0 and 1 or -1,last=-math.huge}
        self.balance[id]=state
    end
    if rotation*state.sign<=0 or now-state.last<0.15 then return nil end
    state.last=now
    return state.sign>0 and "A" or "D"
end
function Engine.brake(enabled,round,red,alive)
    return enabled==true and round=="RedLightGreenLight" and red==true and alive==true
end
function Engine.healthColour(health,maximum)
    local fraction=math.clamp((tonumber(health) or 0)/math.max(1,tonumber(maximum) or 100),0,1)
    if fraction>0.65 then return 0.61,0.83,0.62 end
    if fraction>0.3 then return 0.93,0.76,0.4 end
    return 0.9,0.4,0.36
end
function Engine.glassPair(firstFlag,secondFlag)
    if firstFlag==true and secondFlag~=true then return false,true end
    if secondFlag==true and firstFlag~=true then return true,false end
    return nil,nil
end
return Engine

end)()
local Sender=(function()
local Sender={}
Sender.__index=Sender
local VK={Q=81,E=69,R=82,F=70,G=71,A=65,D=68,Space=32}
local CONTROLLER={ButtonX=true,ButtonY=true,ButtonA=true,ButtonB=true}
function Sender.new(env,input,gameObject)
    local ok,manager=pcall(function() return gameObject:GetService("VirtualInputManager") end)
    return setmetatable({env=env,input=input,game=gameObject,manager=ok and manager or nil,held={},alive=true,count=0},Sender)
end
function Sender:release(name)
    local backend=self.held[name]
    if not backend then return end
    self.held[name]=nil
    if backend=="virtual" then
        pcall(function() self.manager:SendKeyEvent(false,Enum.KeyCode[name],false,self.game) end)
    else
        pcall(self.env.keyrelease or keyrelease,VK[name])
    end
end
function Sender:pulse(name)
    if not self.alive or not (VK[name] or CONTROLLER[name]) or self.held[name] or self.input:GetFocusedTextBox() then return false end
    local key=Enum.KeyCode[name]
    if self.input:IsKeyDown(key) then return false end
    local ok=false
    if self.manager then ok=pcall(function() self.manager:SendKeyEvent(true,key,false,self.game) end) end
    if ok then self.held[name]="virtual"
    else
        local down,up=self.env.keypress or keypress,self.env.keyrelease or keyrelease
        if VK[name] and type(down)=="function" and type(up)=="function" then
            ok=pcall(down,VK[name])
            if ok then self.held[name]="native" end
        end
    end
    if not ok then self.lastError="Keyboard input is unavailable" return false end
    self.lastError=nil
    self.count=self.count+1
    task.delay(0.035,function() self:release(name) end)
    return true
end
function Sender:Destroy()
    self.alive=false
    local keys={}
    for name in pairs(self.held) do keys[#keys+1]=name end
    for _,name in ipairs(keys) do self:release(name) end
end
return Sender

end)()
local QTE=(function()
-- Current HBGQTE uses tick()-StartedAt >= Duration/2.15 and expires at Duration/1.75.
-- Read its active prompt state and send ordinary inputs; no hooks or result remotes.
local QTE={}
QTE.__index=QTE
local KEYS={E=true,F=true,R=true,Q=true,G=true,X=true,Y=true,A=true,B=true}
local function find(object,name)
    return object and object:FindFirstChild(name) or nil
end
local function shown(object,pg)
    local node=object
    while node and node~=pg do
        if node:IsA("GuiObject") and not node.Visible then return false end
        if node:IsA("LayerCollector") and not node.Enabled then return false end
        node=node.Parent
    end
    return node==pg
end
local function live(inner,outer,pg)
    return inner and outer and inner.Parent and outer.Parent and shown(inner,pg) and shown(outer,pg)
        and not inner:GetAttribute("Failed") and not inner:GetAttribute("Tweening") and not outer:GetAttribute("PressedOnce")
end
function QTE.new(replicated,player,world,loader)
    return setmetatable({replicated=replicated,player=player,world=world,loader=loader or require,
        history=setmetatable({}, {__mode="k"}),module=nil,moduleScript=nil,nextLoad=0,alive=true},QTE)
end
function QTE:poll()
    if not self.alive then return {},false end
    local pg=self.player:FindFirstChildOfClass("PlayerGui")
    local impact=find(pg,"ImpactFrames")
    if not impact or not find(impact,"QTEHolder") then return {},false end
    local now=tick()
    local source=find(find(self.replicated,"Modules"),"HBGQTE")
    if source~=self.moduleScript then self.module,self.moduleScript,self.nextLoad=nil,source,0 end
    if source and not self.module and now>=self.nextLoad then
        self.nextLoad=now+5
        local ok,module=pcall(self.loader,source)
        if ok and type(module)=="table" and type(module.ActiveButtons)=="table" then self.module=module end
    end
    local out,seen={},{}
    local busy=false
    if self.module then
        for key,entry in pairs(self.module.ActiveButtons) do
            if KEYS[key] and type(entry)=="table" and live(entry.Inner,entry.Outer,pg) then
                busy=true
                local duration,started=entry.Duration,entry.StartedAt
                if type(duration)=="number" and duration>0 and duration<120 and type(started)=="number" then
                    seen[entry.Inner]=true
                    out[#out+1]={id=entry.Inner,key=entry.Console and "Button"..key or key,
                        cycle=entry.Inner:GetAttribute("StartedAt") or started,visible=true,
                        ratio=(now-started)/duration,lower=1/2.15,upper=1/1.75}
                end
            end
        end
    end
    -- A separate script VM can expose a different require cache. The GUI carries
    -- StartedAt and the native linear outer-ring tween supplies the same duration.
    local templates=find(find(self.replicated,"UI"),"QTEs")
    local template=find(templates,"OuterRingTemplate")
    local initial=template and template.Size.X.Scale
    for _,holder in ipairs(impact:GetChildren()) do
        if holder.Name=="QTEHolder" then
            local children=holder:GetChildren()
            local outerByZ={}
            for _,node in ipairs(children) do
                if node:IsA("GuiObject") and node.Name=="OuterRingTemplate" then outerByZ[node.ZIndex]=node end
            end
            for _,inner in ipairs(children) do
                if not inner:IsA("GuiObject") then continue end
                local main=find(inner,"QTEMain")
                local label=find(find(find(main,"Button"),"Inner"),"Info")
                local key=label and label.Text
                local outer=outerByZ[inner.ZIndex and inner.ZIndex-1]
                local started=inner:GetAttribute("StartedAt")
                if not seen[inner] and KEYS[key] and type(started)=="number" and live(inner,outer,pg) then
                    busy=true
                    local size=outer.Size.X.Scale
                    local previous=self.history[outer]
                    local duration=previous and previous.duration
                    if previous and now>previous.time and size<previous.size and initial and initial>0 then
                        local inferred=(now-previous.time)*initial/(previous.size-size)
                        if inferred>0.1 and inferred<120 then duration=inferred end
                    end
                    self.history[outer]={time=now,size=size,duration=duration}
                    if duration then
                        out[#out+1]={id=inner,key=key,cycle=started,visible=true,ratio=(now-started)/duration,lower=1/2.15,upper=1/1.75}
                    end
                end
            end
        end
    end
    return out,busy
end
function QTE:Destroy()
    self.alive=false self.module=nil self.history={}
end
return QTE

end)()
local Visuals=(function()
local Visuals={}
Visuals.__index=Visuals
function Visuals.new(workspace,players,localPlayer)
    local folder=Instance.new("Folder")
    folder.Name="VexedInkVisuals"
    folder.Parent=workspace
    return setmetatable({folder=folder,workspace=workspace,players=players,localPlayer=localPlayer,records={}},Visuals)
end
function Visuals:mark(object,adornee,text,colour,mode,seen)
    if not object or not object.Parent or mode==0 then return end
    seen[object]=true
    local row=self.records[object]
    if not row then
        local highlight=Instance.new("Highlight")
        highlight.Name="Outline"
        highlight.Adornee=object
        highlight.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop
        highlight.FillTransparency=1
        highlight.OutlineTransparency=0.08
        highlight.Parent=self.folder
        row={highlight=highlight}
        self.records[object]=row
    end
    row.highlight.OutlineColor=colour
    if mode==2 and adornee then
        if not row.tag then
            local tag=Instance.new("BillboardGui")
            tag.Name="Name"
            tag.AlwaysOnTop=true
            tag.MaxDistance=600
            tag.LightInfluence=0
            tag.Size=UDim2.fromOffset(170,22)
            tag.StudsOffsetWorldSpace=Vector3.new(0,2.5,0)
            tag.Parent=self.folder
            local label=Instance.new("TextLabel")
            label.Size=UDim2.fromScale(1,1)
            label.BackgroundTransparency=1
            label.Font=Enum.Font.GothamMedium
            label.TextSize=12
            label.TextStrokeColor3=Color3.new(0,0,0)
            label.TextStrokeTransparency=0.35
            label.Parent=tag
            row.tag,row.label=tag,label
        end
        row.tag.Adornee=adornee
        row.tag.Enabled=true
        row.label.Text=text
        row.label.TextColor3=colour
    elseif row.tag then row.tag.Enabled=false end
end
function Visuals:update(config,round)
    local seen={}
    if config.players>0 then
        for _,person in ipairs(self.players:GetPlayers()) do
            local character=person.Character
            local humanoid=character and character:FindFirstChildOfClass("Humanoid")
            if person~=self.localPlayer and character and character.Parent and humanoid and humanoid.Health>0 and not character:FindFirstChild("Dead") then
                local r,g,b=Engine.healthColour(humanoid.Health,humanoid.MaxHealth)
                self:mark(character,character:FindFirstChild("Head") or character.PrimaryPart,person.Name,Color3.new(r,g,b),config.players,seen)
            end
        end
    end
    local bridge=round=="GlassBridge" and self.workspace:FindFirstChild("GlassBridge")
    local holder=bridge and bridge:FindFirstChild("GlassHolder")
    if config.glass>0 and holder then
        for _,row in ipairs(holder:GetChildren()) do
            local tiles={}
            for _,tile in ipairs(row:GetChildren()) do
                if tile:IsA("Model") and tile.PrimaryPart and tile.PrimaryPart.CanCollide then tiles[#tiles+1]=tile end
            end
            if #tiles==2 then
                local a,b=Engine.glassPair(tiles[1].PrimaryPart:GetAttribute("exploitingisevil"),tiles[2].PrimaryPart:GetAttribute("exploitingisevil"))
                for index,safe in pairs({[1]=a,[2]=b}) do
                    local tile=tiles[index]
                    self:mark(tile,tile.PrimaryPart,safe and "CLEAR" or "AVOID",safe and Color3.fromRGB(174,218,154) or Color3.fromRGB(221,119,108),config.glass,seen)
                end
            end
        end
    end
    for object,row in pairs(self.records) do
        if not seen[object] or not object.Parent then
            row.highlight:Destroy()
            if row.tag then row.tag:Destroy() end
            self.records[object]=nil
        end
    end
end
function Visuals:Destroy()
    self.folder:Destroy()
    self.records={}
end
return Visuals

end)()
local UI=(function()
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

end)()
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId~=7008097940 then return end
local VERSION="1.0.0"
local env=type(getgenv)=="function" and getgenv() or _G
local previous=env.VEXED_INK_HUB
if type(previous)=="table" and previous.running then
    if previous.version==VERSION then
        if previous.ui then previous.ui:SetOpen(true) end
        return previous
    elseif type(previous.unload)=="function" then previous.unload() end
end
local Players=game:GetService("Players")
local Input=game:GetService("UserInputService")
local Run=game:GetService("RunService")
local World=game:GetService("Workspace")
local Replicated=game:GetService("ReplicatedStorage")
local Http=game:GetService("HttpService")
local Actions=game:GetService("ContextActionService")
local player=Players.LocalPlayer
local deadline=os.clock()+30
while not player and os.clock()<deadline do task.wait(0.1) player=Players.LocalPlayer end
if not player then warn("[INK] Local player is unavailable") return end
local pg=player:WaitForChild("PlayerGui")
local defaults={qte=true,breathing=true,balance=true,redlight=false,players=1,glass=2,
    zoom=true,fovEnabled=false,fov=85,antiidle=true}
local config={}
for k,v in pairs(defaults) do config[k]=v end
local readFile=env.readfile or readfile
local writeFile=env.writefile or writefile
local SETTINGS="VEXED_INK_SETTINGS_v1.json"
if type(readFile)=="function" then
    local ok,data=pcall(function() return Http:JSONDecode(readFile(SETTINGS)) end)
    if ok and type(data)=="table" then
        for k,v in pairs(defaults) do if type(data[k])==type(v) then config[k]=data[k] end end
    end
end
config.players=math.clamp(math.floor(config.players),0,2)
config.glass=math.clamp(math.floor(config.glass),0,2)
config.fov=math.clamp(config.fov,60,110)
local state={running=true,version=VERSION,settings=config,inputs=0,errors={},connections={}}
env.VEXED_INK_HUB=state
local function read(object,property)
    if not object then return nil end
    local ok,value=pcall(function() return object[property] end)
    if ok then return value end
    return nil
end
local function find(object,name)
    if not object then return nil end
    return object:FindFirstChild(name)
end
local function visible(object)
    if not object or not object.Parent then return false end
    local node=object
    while node and node~=pg do
        if node:IsA("GuiObject") and node.Visible==false then return false end
        if node:IsA("LayerCollector") and node.Enabled==false then return false end
        node=node.Parent
    end
    return node==pg
end
local function on(signal,name,fn)
    local connection=signal:Connect(function(...)
        if not state.running then return end
        local ok,reason=pcall(fn,...)
        if not ok then
            state.errors[name]=(state.errors[name] or 0)+1
            if state.errors[name]<=2 then warn("[INK] "..name..": "..tostring(reason)) end
        end
    end)
    state.connections[#state.connections+1]=connection
    return connection
end
local function save()
    if type(writeFile)~="function" then return end
    local ok=pcall(function() writeFile(SETTINGS,Http:JSONEncode(config)) end)
    state.preferencesSaved=ok
end
local engine=Engine.new()
local sender=Sender.new(env,Input,game)
local visuals=Visuals.new(World,Players,player)
local qte=QTE.new(Replicated,player,World)
local ui
local oldMouseIcon=nil
local function menu(open)
    if open then
        if oldMouseIcon==nil then oldMouseIcon=Input.MouseIconEnabled end
        Input.MouseIconEnabled=true
    elseif oldMouseIcon~=nil then
        if Input.MouseIconEnabled==true then Input.MouseIconEnabled=oldMouseIcon end
        oldMouseIcon=nil
    end
end
local originalZoom=player.CameraMaxZoomDistance
local appliedZoom=nil
local fovs=setmetatable({}, {__mode="k"})
local lastFov=setmetatable({}, {__mode="k"})
local function restoreCamera()
    if appliedZoom and player.CameraMaxZoomDistance==appliedZoom then player.CameraMaxZoomDistance=originalZoom end
    appliedZoom=nil
    for camera,value in pairs(fovs) do
        if camera.Parent and lastFov[camera] and math.abs(camera.FieldOfView-lastFov[camera])<0.05 then camera.FieldOfView=value end
    end
    fovs,lastFov=setmetatable({}, {__mode="k"}),setmetatable({}, {__mode="k"})
end
local braking=false
local function setBrake(enabled)
    if braking==enabled then return end
    braking=enabled
    if enabled then
        Actions:BindActionAtPriority("VexedInkBrake",function() return Enum.ContextActionResult.Sink end,false,5000,
            Enum.PlayerActions.CharacterForward,Enum.PlayerActions.CharacterBackward,
            Enum.PlayerActions.CharacterLeft,Enum.PlayerActions.CharacterRight,Enum.PlayerActions.CharacterJump,
            Enum.KeyCode.Q,Enum.KeyCode.LeftShift)
    else Actions:UnbindAction("VexedInkBrake") end
end
function state.unload()
    if not state.running then return end
    state.running=false
    if type(writeFile)=="function" then pcall(writeFile,"VEXED_INK_HUB_STATE_v1.0.0.txt","stopped") end
    setBrake(false)
    sender:Destroy()
    qte:Destroy()
    visuals:Destroy()
    for _,c in ipairs(state.connections) do pcall(function() c:Disconnect() end) end
    state.connections={}
    restoreCamera()
    if ui then ui:Destroy() end
    menu(false)
end
local root=pg
if type(env.gethui or gethui)=="function" then
    local ok,value=pcall(env.gethui or gethui)
    if ok and typeof(value)=="Instance" then root=value end
end
local function change(key,value)
    config[key]=value
    if key=="zoom" or key=="fovEnabled" then restoreCamera() end
    save()
end
ui=UI.new(root,Input,World.CurrentCamera,{
    change=change,open=menu,unload=state.unload,
    reset=function()
        for key,value in pairs(defaults) do config[key]=value end
        setBrake(false) restoreCamera() save()
    end,
},config,VERSION)
state.ui=ui
on(Input.InputBegan,"menu",function(event)
    if event.KeyCode==Enum.KeyCode.RightShift and not Input:GetFocusedTextBox() then ui:SetOpen(not ui.open) end
end)
on(World:GetPropertyChangedSignal("CurrentCamera"),"camera",function()
    if World.CurrentCamera then ui:SetCamera(World.CurrentCamera) end
end)
local red=false
local function observeEffect(packet)
    if type(packet)~="table" or packet.EffectName~="TrafficLight" then return end
    if packet.RedLight then red=true end
    if packet.GreenLight or packet.Over or packet.Setup then red=false end
end
local subscribed=setmetatable({}, {__mode="k"})
local function remotes()
    local folder=find(Replicated,"Remotes")
    if not folder then return end
    for _,name in ipairs({"Effects","EffectsUnreliable"}) do
        local remote=find(folder,name)
        if remote and not subscribed[remote] then
            subscribed[remote]=true
            on(remote.OnClientEvent,"traffic_light",observeEffect)
        end
    end
end
remotes()
local round=""
local activePrompt=false
local status="Ready"
local inputRetry=0
local function pulse(key)
    if not key or os.clock()<inputRetry then return false end
    if sender:pulse(key) then return true end
    if sender.lastError then inputRetry=os.clock()+2 end
    return false
end
local qteAccumulator=0
on(Run.RenderStepped,"quick_time",function(dt)
    if ui and ui.open and not Input.MouseIconEnabled then Input.MouseIconEnabled=true end
    qteAccumulator=qteAccumulator+dt
    if qteAccumulator<1/90 then return end
    qteAccumulator=0
    if not config.qte or Input:GetFocusedTextBox() then activePrompt=false return end
    local character=player.Character
    local humanoid=character and character:FindFirstChildOfClass("Humanoid")
    if not humanoid or humanoid.Health<=0 or find(character,"Dead") then activePrompt=false return end
    local prompts,busy=qte:poll()
    activePrompt=busy==true
    local used={}
    local now=os.clock()
    for _,prompt in ipairs(prompts) do
        local key=engine:qte(prompt,now)
        if key and not used[key] then
            used[key]=true
            if pulse(key) then state.inputs=state.inputs+1 else engine:forgetPrompt(prompt.id) end
        end
    end
end)
local lastHelper,lastStatus,lastCamera,lastRemote=0,0,0,-10
on(Run.Heartbeat,"session",function()
    local now=os.clock()
    local values=find(World,"Values")
    local current=find(values,"CurrentGame")
    round=current and tostring(current.Value) or ""
    local character=player.Character
    local humanoid=character and character:FindFirstChildOfClass("Humanoid")
    local alive=humanoid and humanoid.Health>0 and not find(character,"Dead")
    local started=find(values,"GameStarted")
    local impact=find(pg,"ImpactFrames")
    local indicator=find(impact,"TrafficLightEmpty")
    local lights=find(find(find(Replicated,"Effects"),"Images"),"TrafficLights")
    if indicator and lights and visible(indicator) then
        local redImage,greenImage=find(lights,"RedLight"),find(lights,"GreenLight")
        if redImage and indicator.Image==redImage.Image then red=true end
        if greenImage and indicator.Image==greenImage.Image then red=false end
    end
    setBrake(Engine.brake(config.redlight,round,red,alive==true) and (not started or started.Value==true))
    if braking and humanoid then humanoid:Move(Vector3.zero,false) end
    if now-lastHelper>=0.06 then
        lastHelper=now
        if alive and not activePrompt and not Input:GetFocusedTextBox() then
            if config.breathing and round=="Dalgona" then
                local breathing=find(find(pg,"DalgonaUI"),"Breathing")
                local bar=find(breathing,"CrackProgressBar")
                local fill=find(find(bar,"Holder"),"Fill")
                if breathing and visible(breathing) and fill then
                    local fear=fill.Size.X.Scale*100
                    local shadow=find(bar,"ChanceShadow")
                    local text=read(shadow,"Text") or read(find(shadow,"Chance"),"Text")
                    if type(text)=="string" then fear=tonumber(string.match(text,"[%d%.]+")) or fear end
                    pulse(engine:breathe(true,fear,now))
                end
            elseif config.balance and round=="JumpRope" and impact and find(character,"PlayingJumpRope") then
                for _,panel in ipairs(impact:GetChildren()) do
                    local indicator=find(panel,"Indicator")
                    if indicator and find(panel,"ArrowLeft") and find(panel,"ArrowRight") and visible(panel) then
                        pulse(engine:resist(panel,indicator.Rotation,now))
                    end
                end
            end
        end
    end
    if now-lastStatus>=0.3 then
        lastStatus=now
        visuals:update(config,round)
        local aliveCount=0
        for _,person in ipairs(Players:GetPlayers()) do
            local h=person.Character and person.Character:FindFirstChildOfClass("Humanoid")
            if h and h.Health>0 and not find(person.Character,"Dead") then aliveCount=aliveCount+1 end
        end
        local display=({RedLightGreenLight="Red / Green Light",LightsOut="Lights Out / Brawl",Dalgona="Dalgona",
            JumpRope="Jump Rope",GlassBridge="Glass Bridge",HideAndSeek="Hide and Seek",SkySquidGames="Sky Squid"})[round] or (round~="" and round or "Lobby")
        ui:SetSession(display,humanoid and humanoid.Health,aliveCount,state.inputs)
        if Input:GetFocusedTextBox() then status="Paused while typing"
        elseif sender.lastError then status=sender.lastError
        elseif braking then status="Red light · movement held"
        elseif activePrompt then status="Quick-time prompt active"
        elseif round=="" or not started or not started.Value then status="Ready for the next round"
        else status="Assists ready" end
        ui:SetStatus(status,activePrompt or braking)
        state.status=status
    end
    if now-lastCamera>=0.5 then
        lastCamera=now
        local camera=World.CurrentCamera
        local gameShared=type(env.shared)=="table" and env.shared or shared
        local cutscene=type(gameShared)=="table" and gameShared.IsInCutscene
        if camera and camera.CameraType==Enum.CameraType.Custom and not cutscene then
            if config.zoom then
                appliedZoom=math.max(originalZoom,512)
                player.CameraMaxZoomDistance=appliedZoom
            end
            if config.fovEnabled then
                if not fovs[camera] then fovs[camera]=camera.FieldOfView end
                camera.FieldOfView=config.fov
                lastFov[camera]=config.fov
            end
        end
    end
    if now-lastRemote>=5 then lastRemote=now remotes() end
end)
on(player.Idled,"anti_idle",function()
    if not config.antiidle then return end
    local virtual=game:GetService("VirtualUser")
    virtual:CaptureController()
    virtual:Button2Down(Vector2.zero,World.CurrentCamera.CFrame)
    task.delay(0.1,function() pcall(function() virtual:Button2Up(Vector2.zero,World.CurrentCamera.CFrame) end) end)
end)
local queue=env.queue_on_teleport or queue_on_teleport or env.queueonteleport or queueonteleport
if type(queue)=="function" and type(readFile)=="function" then
    local bootstrap='if not game:IsLoaded() then game.Loaded:Wait() end; if game.GameId==7008097940 then local e=type(getgenv)=="function" and getgenv() or _G; local r=e.readfile or readfile; local active,flag=pcall(r,"VEXED_INK_HUB_STATE_v1.0.0.txt"); if active and flag=="running" then local ok,s=pcall(r,"VEXED_INK_HUB_CODE_v1.0.0.lua"); if ok then local f=loadstring(s); if f then f() end end end end'
    local ok=pcall(queue,bootstrap)
    state.teleportContinuation=ok
end
return state

]========]
local write=env.writefile or writefile
if type(write)=="function" then
    local saved=pcall(write,"VEXED_INK_HUB_CODE_v1.0.0.lua",core)
    if saved then pcall(write,"VEXED_INK_HUB_STATE_v1.0.0.txt","running") end
end
return loadstring(core)()

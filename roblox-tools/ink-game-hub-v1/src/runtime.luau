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

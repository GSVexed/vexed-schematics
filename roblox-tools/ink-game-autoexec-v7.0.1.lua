-- Vexed Ink Core v7.0.1 automatic bootstrap.
-- Clean selected runtime; 6.3.2 remains the verified rollback.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId~=7008097940 then return end
-- Vexed Ink Core 7 clean selected runtime.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId~=7008097940 then return end
local VERSION="7.0.1"
local env=type(getgenv)=="function" and getgenv() or _G
local previous=env.VEXED_INK_CORE7
if type(previous)=="table" and previous.alive and previous.version==VERSION and previous.job==game.JobId then return previous end
if type(previous)=="table" and previous.alive and type(previous.shutdown)=="function" then pcall(previous.shutdown) end
local old=env.VEXED_INK_V5
if type(old)=="table" and old.alive and type(old.shutdown)=="function" then pcall(old.shutdown) end
local Players=game:GetService("Players")
local Input=game:GetService("UserInputService")
local player=Players.LocalPlayer
if not player then warn("[INK CORE 7] Local player unavailable") return end
local defaults={qte=true,cookie=true,tug=true,balance=true,jump=true,glass=true,hns=true,zoom=true,antiidle=true,
    autoRun=true,distance=700,uiScale=0.82}
local settings=table.clone(defaults)
local remembered=env.VEXED_INK_CORE7_PREFS
if type(remembered)=="table" then
    for key,value in pairs(defaults) do
        if type(remembered[key])==type(value) then settings[key]=remembered[key] end
    end
end
settings.distance=type(settings.distance)=="number" and math.clamp(settings.distance,200,1200) or defaults.distance
settings.uiScale=type(settings.uiScale)=="number" and math.clamp(settings.uiScale,0.68,1.05) or defaults.uiScale
local state={version=VERSION,job=game.JobId,alive=true,settings=settings,settingsRevision=0,mode="PREPARING",message="Starting clean runtime",
    engine=nil,menuOpen=false,loadedParts=0,totalParts=15}
env.VEXED_INK_CORE7=state
local connections={} local uiConnections={} local gui local window local statusLabel local modeLabel local pauseButton local scaleObject
local function connect(signal,callback,list)
    local connection=signal:Connect(callback)
    local target=list or connections
    target[#target+1]=connection
    return connection
end
local function clear(list)
    for _,connection in ipairs(list) do pcall(connection.Disconnect,connection) end
    table.clear(list)
end
local function make(class,parent,props)
    local object=Instance.new(class)
    for key,value in pairs(props or {}) do object[key]=value end
    object.Parent=parent
    return object
end
local colours={base=Color3.fromRGB(16,20,23),panel=Color3.fromRGB(24,30,33),surface=Color3.fromRGB(34,42,45),
    stroke=Color3.fromRGB(64,78,77),mint=Color3.fromRGB(151,229,194),muted=Color3.fromRGB(145,166,168),
    white=Color3.fromRGB(236,243,239),orange=Color3.fromRGB(239,177,123),red=Color3.fromRGB(226,121,118)}
local function round(object,radius) make("UICorner",object,{CornerRadius=UDim.new(0,radius)}) end
local function text(parent,value,x,y,width,height,size,colour,bold)
    return make("TextLabel",parent,{Text=value,Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(width,height),
        BackgroundTransparency=1,TextColor3=colour or colours.white,Font=bold and Enum.Font.GothamBold or Enum.Font.Gotham,
        TextSize=size or 12,TextXAlignment=Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd})
end
local function button(parent,value,x,y,width,height,background)
    local object=make("TextButton",parent,{Text=value,Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(width,height),
        BackgroundColor3=background or colours.surface,TextColor3=colours.white,BorderSizePixel=0,
        Font=Enum.Font.GothamBold,TextSize=11,AutoButtonColor=true})
    round(object,7)
    return object
end
function state.publish(mode,message)
    if not state.alive then return end
    state.mode=string.upper(tostring(mode or state.mode))
    state.message=tostring(message or state.message):sub(1,140)
    if modeLabel then
        modeLabel.Text=state.mode.."  ·  "..tostring(state.loadedParts).."/"..tostring(state.totalParts)
        modeLabel.TextColor3=state.mode=="ACTIVE" and colours.orange or state.mode=="RECOVERING" and colours.red or colours.mint
    end
    if statusLabel then statusLabel.Text=state.message end
    if pauseButton then
        pauseButton.Text=settings.autoRun and "PAUSE HELPERS" or "RESUME HELPERS"
        pauseButton.BackgroundColor3=settings.autoRun and colours.mint or colours.orange
        pauseButton.TextColor3=colours.base
    end
end
local featureRows={
    {"qte","Fight / Brawl QTE"},{"cookie","Dalgona tracing"},{"tug","Tug of War timing"},
    {"balance","Jump Rope balance"},{"jump","Jump Rope auto-jump"},{"glass","Glass Bridge guide"},
    {"hns","Hide & Seek intel"},{"zoom","Extended zoom"},{"antiidle","Idle protection"}
}
local function remember(restartGameplay)
    env.VEXED_INK_CORE7_PREFS=table.clone(settings)
    if restartGameplay then state.settingsRevision+=1 end
    if type(state.savePreferences)=="function" then state.savePreferences() end
end
function state.resetSettings()
    for key,value in pairs(defaults) do settings[key]=value end
    remember(true)
    if gui then state.ensureUI(true) end
end
function state.setMenu(value)
    state.menuOpen=value==true
    if gui then gui.Enabled=state.menuOpen end
    if state.engine and state.menuOpen and type(state.engine.pauseInput)=="function" then state.engine:pauseInput() end
end
local function buildUI()
    clear(uiConnections)
    if gui then gui:Destroy() end
    local pg=player:FindFirstChildOfClass("PlayerGui")
    if not pg then return end
    gui=make("ScreenGui",pg,{Name="VexedInkCore7",ResetOnSpawn=false,IgnoreGuiInset=true,DisplayOrder=90,Enabled=state.menuOpen})
    window=make("Frame",gui,{Name="Window",Position=UDim2.new(0.5,-174,0.5,-211),Size=UDim2.fromOffset(348,422),
        BackgroundColor3=colours.base,BorderSizePixel=0,Active=true})
    scaleObject=make("UIScale",window,{Scale=settings.uiScale})
    round(window,12) make("UIStroke",window,{Color=colours.stroke,Thickness=1,Transparency=0.25})
    local header=make("Frame",window,{Size=UDim2.fromOffset(348,54),BackgroundColor3=colours.panel,BorderSizePixel=0,Active=true})
    round(header,12)
    text(header,"INK CORE",16,8,190,22,15,colours.white,true)
    modeLabel=text(header,"PREPARING",16,29,220,16,10,colours.mint,true)
    local minus=button(header,"−",278,11,24,28,colours.surface)
    local plus=button(header,"+",308,11,24,28,colours.surface)
    connect(minus.MouseButton1Click,function() settings.uiScale=math.clamp(settings.uiScale-0.05,0.68,1.05) scaleObject.Scale=settings.uiScale remember(false) end,uiConnections)
    connect(plus.MouseButton1Click,function() settings.uiScale=math.clamp(settings.uiScale+0.05,0.68,1.05) scaleObject.Scale=settings.uiScale remember(false) end,uiConnections)
    statusLabel=text(window,state.message,16,62,316,34,11,colours.muted,false)
    local y=100
    for _,row in ipairs(featureRows) do
        local key,name=row[1],row[2]
        local holder=make("Frame",window,{Position=UDim2.fromOffset(14,y),Size=UDim2.fromOffset(320,27),BackgroundColor3=colours.panel,BorderSizePixel=0})
        round(holder,6) text(holder,name,10,3,220,21,11,colours.white,false)
        local toggle=button(holder,settings[key] and "ON" or "OFF",258,3,52,21,settings[key] and colours.mint or colours.surface)
        toggle.TextColor3=settings[key] and colours.base or colours.muted
        connect(toggle.MouseButton1Click,function()
            settings[key]=not settings[key]
            toggle.Text=settings[key] and "ON" or "OFF"
            toggle.BackgroundColor3=settings[key] and colours.mint or colours.surface
            toggle.TextColor3=settings[key] and colours.base or colours.muted
            remember(key~="zoom" and key~="antiidle")
        end,uiConnections)
        y+=30
    end
    pauseButton=button(window,"PAUSE HELPERS",14,374,126,32,colours.mint)
    local reset=button(window,"RESET",148,374,78,32,colours.surface)
    local finish=button(window,"UNLOAD",234,374,100,32,colours.red)
    connect(pauseButton.MouseButton1Click,function()
        settings.autoRun=not settings.autoRun remember(false)
        if not settings.autoRun and state.engine then state.engine:pauseInput() end
        state.publish(settings.autoRun and "armed" or "paused",settings.autoRun and "Selected helpers enabled" or "All gameplay helpers paused")
    end,uiConnections)
    connect(reset.MouseButton1Click,function() state.resetSettings() end,uiConnections)
    connect(finish.MouseButton1Click,function() state.shutdown() end,uiConnections)
    local dragging=false local dragStart local startPosition
    connect(header.InputBegan,function(event)
        if event.UserInputType==Enum.UserInputType.MouseButton1 then dragging=true dragStart=event.Position startPosition=window.Position end
    end,uiConnections)
    connect(Input.InputChanged,function(event)
        if dragging and event.UserInputType==Enum.UserInputType.MouseMovement then
            local delta=event.Position-dragStart
            window.Position=UDim2.new(startPosition.X.Scale,startPosition.X.Offset+delta.X,startPosition.Y.Scale,startPosition.Y.Offset+delta.Y)
        end
    end,uiConnections)
    connect(Input.InputEnded,function(event) if event.UserInputType==Enum.UserInputType.MouseButton1 then dragging=false end end,uiConnections)
    state.publish(state.mode,state.message)
end
function state.ensureUI(force)
    local pg=player:FindFirstChildOfClass("PlayerGui")
    if force or not gui or gui.Parent~=pg then buildUI() end
end
connect(Input.InputBegan,function(event,processed)
    if processed or Input:GetFocusedTextBox() then return end
    if event.KeyCode==Enum.KeyCode.RightShift or event.KeyCode==Enum.KeyCode.RightControl then state.setMenu(not state.menuOpen) end
end)
connect(player.Idled,function()
    if not state.alive or not settings.antiidle or state.menuOpen or Input:GetFocusedTextBox() then return end
    pcall(function()
        local virtual=game:GetService("VirtualUser")
        virtual:CaptureController()
        virtual:ClickButton2(Vector2.new(0,0))
    end)
end)
function state.shutdown()
    if not state.alive then return end
    state.alive=false
    if state.engine then pcall(state.engine.stop,state.engine) state.engine=nil end
    clear(uiConnections) clear(connections)
    if gui then gui:Destroy() gui=nil end
    if env.VEXED_INK_CORE7==state then env.VEXED_INK_CORE7=nil end
end
state.ensureUI(true)
state.publish("preparing","Loading the clean selected runtime")
-- CORE7_CONTROLLER_FOLLOWS
local VERSION_COMPONENT="7.0.1"
local moduleCommit="0000000000000000000000000000000000000000"
local Http=game:GetService("HttpService")
local env=type(getgenv)=="function" and getgenv() or _G
local modules={}
local loadNames={"U","Logic","Scope","Runtime","Index","Sender","Context","QTE","Cookie","Tug","Jump","Glass","HNS","Visuals","Engine"}
local ROUND_ALIAS={HideNSeek="HideAndSeek",HideAndSeekHalloween="HideAndSeek",HideAndSeekChristmas="HideAndSeek",
    GlassSteppingStones="GlassBridge",SkySquidGames="SkySquidGame"}
local QTE_ROUND={Brawl=true,Fight=true,LightsOut=true,Dinner=true,Rebel=true,SquidGame=true,SkySquidGame=true,Dalgona=true}
local generation=0 local loadIndex=0 local loadFailures=0 local monitorBusy=false
local SETTINGS_PATH="VEXED_INK_CORE7_SETTINGS.json"
local function storageFunction(name)
    local value=env[name] or _G[name]
    return type(value)=="function" and value or nil
end
local function readSmall(path)
    local read=storageFunction("readfile")
    local exists=storageFunction("isfile")
    if not read or exists and not exists(path) then return nil end
    local ok,value=pcall(read,path)
    return ok and type(value)=="string" and #value<=4096 and value or nil
end
local function restorePreferences()
    local raw=readSmall(SETTINGS_PATH)
    if not raw then return end
    local ok,saved=pcall(Http.JSONDecode,Http,raw)
    if not ok or type(saved)~="table" or saved.schema~="INK_CORE7_SETTINGS_V1" or type(saved.settings)~="table" then return end
    for key,current in pairs(state.settings) do
        local value=saved.settings[key]
        if type(value)==type(current) then state.settings[key]=value end
    end
    state.settings.distance=math.clamp(state.settings.distance,200,1200)
    state.settings.uiScale=math.clamp(state.settings.uiScale,0.68,1.05)
    env.VEXED_INK_CORE7_PREFS=table.clone(state.settings)
    state.settingsRevision+=1
end
function state.savePreferences()
    if not state.alive then return false end
    env.VEXED_INK_CORE7_PREFS=table.clone(state.settings)
    local write=storageFunction("writefile")
    local read=storageFunction("readfile")
    if not write then state.saveStatus="Session only" return false end
    local packet={schema="INK_CORE7_SETTINGS_V1",version=VERSION_COMPONENT,settings=state.settings}
    local ok,encoded=pcall(Http.JSONEncode,Http,packet)
    if not ok or type(encoded)~="string" or #encoded>4096 then state.saveStatus="Encoding failed" return false end
    local saved=pcall(write,SETTINGS_PATH,encoded)
    if not saved then state.saveStatus="Write failed" return false end
    local verified=true
    if read then
        local checked,value=pcall(read,SETTINGS_PATH)
        verified=checked and value==encoded
    end
    state.saveStatus=verified and "Saved and verified" or "Saved; readback unavailable"
    return verified
end
restorePreferences()
state.ensureUI(true)
local function componentUrl(symbol)
    return "https://raw.githubusercontent.com/GSVexed/vexed-schematics/"..moduleCommit.."/roblox-tools/ink-game-v7-components/"..symbol..".lua"
end
local function loadNext()
    if not state.alive then return end
    local nextIndex=loadIndex+1
    local symbol=loadNames[nextIndex]
    if not symbol then
        state.publish("armed","Clean runtime ready · waiting for selected rounds")
        return
    end
    local ownGeneration=generation
    state.publish("preparing",("Loading selected runtime %d/%d · %s"):format(nextIndex,#loadNames,symbol))
    task.defer(function()
        if not state.alive or ownGeneration~=generation then return end
        local okSource,source=pcall(game.HttpGet,game,componentUrl(symbol),true)
        local chunk
        if okSource and type(source)=="string" and #source<=40000 and type(loadstring)=="function" then
            local okCompile,value=pcall(loadstring,source,"INK_CORE7_"..symbol)
            if okCompile and type(value)=="function" then chunk=value end
        end
        local factory
        if chunk then
            local okFactory,value=pcall(chunk)
            if okFactory and type(value)=="function" then factory=value end
        end
        local module
        if factory then
            local okModule,value=pcall(factory,modules)
            if okModule and type(value)=="table" then module=value end
        end
        if not module then
            loadFailures+=1
            if loadFailures<=3 then
                state.publish("recovering","Component unavailable · bounded retry "..tostring(loadFailures).."/3")
                task.delay(loadFailures,loadNext)
            else
                state.publish("error","Component loading stopped · gameplay remains unloaded")
            end
            return
        end
        modules[symbol]=module loadIndex=nextIndex state.loadedParts=loadIndex loadFailures=0
        task.delay(0.22,loadNext)
    end)
end
local function monitor()
    if not state.alive or monitorBusy then return end
    monitorBusy=true
    pcall(state.ensureUI)
    if state.loadedParts==#loadNames then
        local values=game:GetService("Workspace"):FindFirstChild("Values")
        local started=values and values:FindFirstChild("GameStarted")
        local current=values and values:FindFirstChild("CurrentGame")
        local raw=current and tostring(current.Value) or ""
        local round=ROUND_ALIAS[raw] or raw
        local playing=started and started.Value==true and round~="" and round~="Lobby"
        local selected=playing and (state.settings.qte and QTE_ROUND[round] or round=="Dalgona" and state.settings.cookie
            or round=="TugOfWar" and state.settings.tug or round=="JumpRope" and (state.settings.balance or state.settings.jump)
            or round=="GlassBridge" and state.settings.glass or round=="HideAndSeek" and state.settings.hns)
        if state.settings.zoom then
            if not state.zoomBefore then state.zoomBefore=game:GetService("Players").LocalPlayer.CameraMaxZoomDistance end
            local localPlayer=game:GetService("Players").LocalPlayer
            if localPlayer.CameraMaxZoomDistance<512 then localPlayer.CameraMaxZoomDistance=512 state.zoomApplied=512 end
        elseif state.zoomApplied then
            local localPlayer=game:GetService("Players").LocalPlayer
            if localPlayer.CameraMaxZoomDistance==state.zoomApplied then localPlayer.CameraMaxZoomDistance=state.zoomBefore end
            state.zoomApplied=nil state.zoomBefore=nil
        end
        if state.settings.autoRun and selected then
            if not state.engine or not state.engine.running then
                local ok,value=xpcall(modules.Engine.start,function(err) return debug.traceback(tostring(err),2):sub(1,1400) end,state)
                if ok and type(value)=="table" then
                    state.engine=value
                else
                    state.lastGameplayFailure={call="Engine.start",error=tostring(value):sub(1,1400),at=os.clock()}
                    state.publish("error","Runtime start failed · helpers remain unloaded")
                end
            end
        elseif state.engine then
            pcall(state.engine.stop,state.engine) state.engine=nil
        end
    end
    monitorBusy=false
end
local function monitorAgain()
    if not state.alive then return end
    monitor()
    task.delay(0.65,monitorAgain)
end
local coreShutdown=state.shutdown
local pulseEnabled=true
state.shutdown=function()
    if not state.alive then return end
    generation+=1 pulseEnabled=false
    if state.zoomApplied then
        local localPlayer=game:GetService("Players").LocalPlayer
        if localPlayer.CameraMaxZoomDistance==state.zoomApplied then localPlayer.CameraMaxZoomDistance=state.zoomBefore end
    end
    coreShutdown()
end
task.delay(0.6,monitorAgain)
task.delay(1.0,loadNext)
state.publish("preparing","Clean selected runtime · staged loading")
local session=("ink7-%d-%d"):format(os.time(),math.random(1000,999999))
local pulseSequence=0
local producer={status="starting",sequence=0,session=session,supervisorAt=os.clock(),journal="Not needed"}
state.incidentProducer=producer
local function stopProducer(reason)
    if not pulseEnabled then return end
    pulseEnabled=false producer.status="stopped" producer.reason=reason producer.stoppedAt=os.clock()
    local record={schema="VEXED_INK_PRODUCER_V1",version=VERSION_COMPONENT,moduleCommit=moduleCommit,session=session,
        at=os.time(),clock=os.clock(),sequence=pulseSequence,reason=reason,coverage="producer_stop_only_not_freeze_cause"}
    task.defer(function()
        local write=storageFunction("writefile") local read=storageFunction("readfile")
        local ok,encoded=pcall(Http.JSONEncode,Http,record)
        if not ok or type(encoded)~="string" or #encoded>2048 or not write then producer.journal="Unavailable" return end
        local saved=pcall(write,"VEXED_INK_V7_PRODUCER.json",encoded)
        local checked,value=false,nil
        if saved and read then checked,value=pcall(read,"VEXED_INK_V7_PRODUCER.json") end
        producer.journal=saved and checked and value==encoded and "Bytes verified" or "Not verified"
    end)
end
local function incidentPulse()
    if not state.alive or not pulseEnabled then return end
    pulseSequence+=1 producer.sequence=pulseSequence producer.status="sampling" producer.attemptAt=os.clock()
    local gameplay
    if state.engine and state.engine.running then
        local ok,value=pcall(state.engine.diagnostics,state.engine)
        if ok then gameplay=value else producer.diagnosticsErrors=(producer.diagnosticsErrors or 0)+1 end
    end
    local faults={}
    local nativeFailure=gameplay and gameplay.lastNativeFailure
    if nativeFailure then faults[#faults+1]="Native "..tostring(nativeFailure.call)..": "..tostring(nativeFailure.error):sub(1,600) end
    local adapterError=gameplay and gameplay.lastAdapterError or state.lastGameplayFailure and state.lastGameplayFailure.error
    if adapterError then faults[#faults+1]="Adapter: "..tostring(adapterError):sub(1,700) end
    local packet={schema="VEXED_INK_FLIGHT_V1",universe=7008097940,version=VERSION_COMPONENT,kind="pulse",session=session,
        clock=os.clock(),at=os.time(),sequence=pulseSequence,round=gameplay and gameplay.round or "Lobby",mode=state.mode,
        active=gameplay and gameplay.activeAdapter or "idle",worker=gameplay and gameplay.runtime or nil,
        adapters=gameplay and gameplay.adapters or {},error=#faults>0 and table.concat(faults," | "):sub(1,1400) or nil,
        producer={status="sampling",priorSentAt=producer.sentAt,priorTransportMs=producer.transportMs,
            supervisorAt=producer.supervisorAt,diagnosticsErrors=producer.diagnosticsErrors or 0},
        moduleCommit=moduleCommit,coverage="sampled_1Hz_not_instruction_trace"}
    local ok,encoded=pcall(Http.JSONEncode,Http,packet)
    if not ok then stopProducer("encode_failed") return end
    if type(encoded)~="string" or #encoded>4096 then stopProducer("packet_bound") return end
    producer.status="sending"
    local before=os.clock()
    local sent=pcall(print,"[VEXED INK FLIGHT] "..encoded)
    producer.transportMs=(os.clock()-before)*1000
    if not sent then stopProducer("console_failed") return end
    producer.sentAt=os.clock()
    if producer.transportMs>50 then stopProducer("console_slow") return end
    producer.status="waiting"
    if state.alive then task.delay(1,incidentPulse) end
end
task.delay(1,incidentPulse)
return state

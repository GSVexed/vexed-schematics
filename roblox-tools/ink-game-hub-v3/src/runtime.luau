if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId~=7008097940 then return end
local VERSION="3.0.0"
local env=type(getgenv)=="function" and getgenv() or _G
local old=env.VEXED_INK_HUB
if type(old)=="table" and old.running then
    if old.version==VERSION then if old.ui then old.ui:SetOpen(true) end return old end
    if type(old.unload)=="function" then pcall(old.unload) end
end
local Players=game:GetService("Players")
local World=game:GetService("Workspace")
local Rep=game:GetService("ReplicatedStorage")
local Input=game:GetService("UserInputService")
local Run=game:GetService("RunService")
local Http=game:GetService("HttpService")
local Actions=game:GetService("ContextActionService")
local player=Players.LocalPlayer
local untilTime=os.clock()+30
while not player and os.clock()<untilTime do task.wait(0.1) player=Players.LocalPlayer end
if not player then warn("[INK] Local player is unavailable") return end
local defaults={qte=true,cookie=true,breathing=true,tug=true,recovery=true,balance=true,pentathlon=true,jump=false,redlight=false,
    players=1,glass=1,mingle=true,hns=true,roleColours=true,hnsNames=true,hnsFocus=0,guards=false,objectNames=true,threats=true,distance=700,
    zoom=true,fovEnabled=false,fov=85,antiidle=true,diagnostics=true,compact=true,performance=true,glassGuide=true,uiX=44,uiY=108,uiScale=0.95,fearTarget=5}
local config=table.clone(defaults)
local read,write=env.readfile or readfile,env.writefile or writefile
if type(read)=="function" then
    for _,name in ipairs({"VEXED_INK_SETTINGS_v3.json","VEXED_INK_SETTINGS_v2.json","VEXED_INK_SETTINGS_v1.json"}) do
        local ok,data=pcall(function() return Http:JSONDecode(read(name)) end)
        if ok and type(data)=="table" then
            for key,value in pairs(defaults) do
                if type(data[key])==type(value) and (type(value)~="number" or U.finite(data[key])) then config[key]=data[key] end
            end
            break
        end
    end
end
config.players=math.clamp(math.floor(config.players),0,2) config.glass=math.clamp(math.floor(config.glass),0,2)
config.hnsFocus=math.clamp(math.floor(config.hnsFocus),0,1)
config.distance=math.clamp(config.distance,100,2000) config.fov=math.clamp(config.fov,60,110) config.uiScale=math.clamp(config.uiScale,0.65,1.1)
config.fearTarget=math.clamp(config.fearTarget,1,15)
local state={version=VERSION,running=false,starting=true,settings=config,connections={},errors={},statuses={},validation="live verification pending"}
env.VEXED_INK_HUB=state
local telemetry=Telemetry.new(env,Http,VERSION)
telemetry.enabled=config.diagnostics
local performance=Performance.new(telemetry)
local glass=Glass.new(World)
local legacy=env.VEXED_INK_CAPTURE
if type(legacy)=="table" and legacy.running and type(legacy.stop)=="function" then
    local stopped=pcall(legacy.stop)
    state.legacyCollectorStopped=stopped
    telemetry:record("collector","stop_requested_for_performance",{accepted=stopped})
end
local sender=Sender.new(env,Input,game,telemetry)
local context=Context.new(World,Rep,Players,player,Http)
local qte=QTE.new(sender,telemetry)
local cookie=Cookie.new(World,Rep,game:GetService("GuiService"),sender,telemetry)
local checks=Checks.new(sender,telemetry)
checks.externalPump=true
local assists=Assists.new(World,Rep,sender,telemetry,Actions)
local discovery=Discovery.new(telemetry)
local navigation,visuals,ui
local oldMouseIcon
local zoomBefore,zoomApplied
local fovs=U.weak()
local function restoreCamera()
    if zoomApplied and player.CameraMaxZoomDistance==zoomApplied then player.CameraMaxZoomDistance=zoomBefore end
    zoomApplied,zoomBefore=nil,nil
    for camera,row in pairs(fovs) do
        if camera.Parent and math.abs(camera.FieldOfView-row.applied)<0.05 then camera.FieldOfView=row.original end
    end
    fovs=U.weak()
end
local function menu(open)
    if open then
        cookie:stop("Close menu to trace · Right Shift")
        if oldMouseIcon==nil then oldMouseIcon=Input.MouseIconEnabled end Input.MouseIconEnabled=true
    elseif oldMouseIcon~=nil then
        if Input.MouseIconEnabled==true then Input.MouseIconEnabled=oldMouseIcon end oldMouseIcon=nil
    end
end
local function save()
    if type(write)=="function" then state.preferencesSaved=pcall(function() write("VEXED_INK_SETTINGS_v3.json",Http:JSONEncode(config)) end) end
end
local function on(signal,fn)
    local c=signal:Connect(fn) state.connections[#state.connections+1]=c return c
end
local failureUntil={}
local function feature(name,fn,...)
    if failureUntil[name] and os.clock()<failureUntil[name] then return false end
    local started=os.clock()
    local ok,value=pcall(fn,...)
    performance:cost(name,os.clock()-started)
    if not ok then
        local n=(state.errors[name] or 0)+1 state.errors[name]=n
        if n<=2 then warn("[INK] "..name..": "..tostring(value)) end
        telemetry:record(name,"adapter_error",{message=tostring(value):sub(1,100)})
        failureUntil[name]=os.clock()+math.min(3,0.15*n)
        state.statuses[name]="Paused · native state unavailable"
        sender:releaseOwner(name)
    else failureUntil[name]=nil end
    return ok,value
end
function state.unload()
    if state.unloaded then return end state.unloaded=true state.running=false state.starting=false
    if type(write)=="function" then pcall(write,"VEXED_INK_HUB_STATE_v3.0.0.txt","stopped") end
    for _,c in ipairs(state.connections) do pcall(function() c:Disconnect() end) end state.connections={}
    for _,object in ipairs({qte,cookie,checks,assists,navigation,visuals,glass}) do if object then pcall(function() object:Destroy() end) end end
    sender:Destroy() restoreCamera()
    if ui then pcall(function() ui:Destroy() end) end menu(false)
    if not ui then
        local pg=player:FindFirstChildOfClass("PlayerGui")
        local orphan=U.find(pg,"VexedInkHubV3")
        if orphan then pcall(function() orphan:Destroy() end) end
    end
    performance:report(true)
    telemetry:record("hub","unloaded",{}) telemetry:flush(true)
end
local function startup()
    context:poll()
    if not context.pg then context.pg=player:WaitForChild("PlayerGui",30) end
    if not context.pg then error("Player interface unavailable") end
    navigation=Navigation.new(World,telemetry) navigation.externalPump=true
    visuals=Visuals.new(World)
    local parent=context.pg
    local hui=env.gethui or gethui
    if type(hui)=="function" then local ok,value=pcall(hui) if ok and typeof(value)=="Instance" then parent=value end end
    ui=UI.new(parent,Input,World,config,{
        change=function(key,value)
            config[key]=value
            if key=="diagnostics" then telemetry.enabled=value end
            if key=="zoom" or key=="fovEnabled" then restoreCamera() end
            if value==false or value==0 then sender:releaseOwner(key) end
            telemetry:record(key,"setting_changed",{enabled=value}) save()
        end,
        location=function(x,y) config.uiX=x config.uiY=y save() end,
        reset=function() for k,v in pairs(defaults) do config[k]=v end restoreCamera() save() end,
        open=menu,unload=state.unload,export=function() telemetry:flush(true) end,
    },VERSION)
    if old and old.ui then ui:SetOpen(old.ui.open==true) elseif context.started and context.round~="" then ui:SetOpen(false) end
    state.ui=ui state.sender=sender state.telemetry=telemetry state.context=context state.performance=performance state.glass=glass
    state.running=true state.starting=false
    assists.previousRound=context.round
    on(Input.InputBegan,function(event)
        if not state.running then return end
        sender:observe(event,"begin")
        if not sender.injecting then sender:setFocused(true) end
        if not Input:GetFocusedTextBox() then
            if event.KeyCode==Enum.KeyCode.RightShift then ui:SetOpen(not ui.open)
            elseif event.KeyCode==Enum.KeyCode.End then state.unload() return end
        end
        if not sender.injecting and not sender.held.Q then assists:manual(event.KeyCode) end
    end)
    on(Input.InputChanged,function(event) sender:observe(event,"change") end)
    on(Input.InputEnded,function(event) sender:observe(event,"end") end)
    on(Input.WindowFocusReleased,function() sender:setFocused(false) cookie:stop("Paused while window is unfocused") end)
    on(Input.WindowFocused,function() sender:setFocused(true) end)
    local subscribed=U.weak()
    local function subscribe()
        for _,root in ipairs({U.find(Rep,"Remotes"),U.find(player.Character,"Remotes")}) do
            for _,name in ipairs({"Effects","EffectsUnreliable","LunchboxRecovery","JumpRopeRating"}) do
                local remote=U.find(root,name)
                if not remote or subscribed[remote] then continue end
                local signal=U.get(remote,"OnClientEvent")
                if not signal then continue end subscribed[remote]=true
                on(signal,function(packet)
                    if not state.running then return end
                    feature("feedback",function()
                        assists:effect(packet) navigation:effect(packet) glass:effect(packet) checks:feedback(name,packet)
                    end)
                end)
            end
        end
    end
    subscribe()
    on(player.CharacterAdded,function() task.defer(subscribe) end)
    on(player.OnTeleport,function()
        if state.running then telemetry:record("hub","teleport_checkpoint",{}) telemetry:flush(true) end
    end)
    local lastAssist,lastWorld,lastCamera,lastRemote,lastUi,lastRound=0,0,0,-10,0,nil
    local lastHealth,lastAlive
    local lastInputs,lastPrepare,pumpCursor=-10,-10,0
    on(Run.RenderStepped,function(dt)
        if not state.running then return end
        performance:frame(dt,config.performance)
        if os.clock()-lastInputs<1/120 then return end lastInputs=os.clock()
        local ok=feature("context",context.poll,context,true)
        if not ok then return end
        feature("input",sender.tick,sender)
        if Input:GetFocusedTextBox() then
            for _,owner in ipairs({"cookie","qte","tug","recovery","pentathlon","balance","breathing","jump"}) do sender:releaseOwner(owner) end
        end
        feature("qte",qte.poll,qte,context,config.qte)
        feature("cookie",cookie.step,cookie,context,config.cookie,ui.open,qte.busy)
        feature("checks",checks.step,checks,context,config,qte.busy,ui.open)
        if os.clock()-lastAssist>=1/45 then
            lastAssist=os.clock() feature("assists",assists.step,assists,context,config,qte.busy,cookie,checks)
        end
        if ui.open and not Input.MouseIconEnabled then Input.MouseIconEnabled=true end
    end)
    on(Run.Heartbeat,function()
        if not state.running then return end
        local now=os.clock()
        if context.round~=lastRound then telemetry:record("round","changed",{round=context.round}) lastRound=context.round end
        local health=context.humanoid and context.humanoid.Health
        if U.finite(health) and health~=lastHealth then
            telemetry:record("life","health_changed",{health=health,round=context.round,delta=lastHealth and health-lastHealth or 0})
            lastHealth=health
        end
        if context.alive~=lastAlive then telemetry:record("life",context.alive and "alive" or "eliminated",{round=context.round}) lastAlive=context.alive end
        if now-lastPrepare>=0.25 then
            lastPrepare=now
            feature("prepare",function() navigation:prepare(context,config) glass:prepare(context,config) end)
        end
        feature("indexing",function()
            local indexes={checks.index,checks.worldIndex,navigation.index,glass.index}
            for _=1,#indexes do
                pumpCursor=pumpCursor%#indexes+1
                local index=indexes[pumpCursor]
                if not index.complete then index:step(performance.throttled and 32 or 64,performance.throttled and 0.00035 or 0.0007) break end
            end
        end)
        local worldInterval=performance.throttled and 0.75 or 0.4
        if now-lastWorld>=worldInterval then
            lastWorld=now
            feature("navigation",navigation.update,navigation,context,config)
            feature("glass",glass.update,glass,context,config)
            visuals.limit=performance.throttled and 32 or 64
            feature("visuals",visuals.update,visuals,context,config,navigation,glass)
            if not performance.throttled and not qte.busy then feature("discovery",discovery.step,discovery,context,checks,cookie)
            else performance.skipped+=1 end
        end
        if now-lastCamera>=0.5 then
            lastCamera=now
            feature("camera",function()
                local camera=World.CurrentCamera
                if not camera or camera.CameraType~=Enum.CameraType.Custom then return end
                local gameShared=type(env.shared)=="table" and env.shared or shared
                if type(gameShared)=="table" and gameShared.IsInCutscene then return end
                if config.zoom then
                    if not zoomApplied then zoomBefore=player.CameraMaxZoomDistance end
                    zoomApplied=math.max(zoomBefore,512) U.set(player,"CameraMaxZoomDistance",zoomApplied)
                end
                if config.fovEnabled then
                    local row=fovs[camera]
                    if not row or math.abs(camera.FieldOfView-row.applied)>0.05 then row={original=camera.FieldOfView} fovs[camera]=row end
                    U.set(camera,"FieldOfView",config.fov) row.applied=config.fov
                end
            end)
        end
        if now-lastRemote>=3 then lastRemote=now feature("subscriptions",subscribe) end
        telemetry.enabled=config.diagnostics
        performance:report(false)
        if not qte.busy and not cookie.holding and context.round~="TugOfWar" then
            feature("diagnostics",telemetry.flush,telemetry,false)
        end
        if now-lastUi>=0.25 then
            lastUi=now
            feature("interface",function()
                local statuses=table.clone(state.statuses)
                statuses.qte=qte.status statuses.cookie=cookie.status
                for k,v in pairs(assists.status) do statuses[k]=v end
                for k,v in pairs(checks.status) do statuses[k]=v end
                for k,v in pairs(navigation.status) do statuses[k]=v end
                statuses.glass=glass.status statuses.glassGuide=glass.status
                statuses.performance=performance.throttled and "Reducing optional work during frame drops" or "Cached indexes · bounded background work"
                statuses.players=("%d studs · outlines only"):format(config.distance)
                statuses.zoom="Restores owned changes on unload" statuses.fovEnabled=tostring(config.fov).."° · yields to scripted cameras"
                statuses.diagnostics=config.diagnostics and (telemetry.storage or "Waiting for first write") or "Off"
                local guidance
                if context.round=="GlassBridge" then guidance=glass.status
                elseif context.round=="Mingle" then guidance=navigation.status.mingle
                elseif context.round=="HideAndSeek" then guidance=navigation.status.hns
                elseif context.round=="Dalgona" then guidance=cookie.status
                elseif U.find(context.character,"BeingPowerHeld") then guidance="Grabbed · watching matching-key prompts"
                elseif navigation.threat then guidance=("%s · %.0f studs"):format(navigation.threat.name,navigation.threat.distance)
                elseif #navigation.cooldowns>0 then local cd=navigation.cooldowns[1] guidance=("%s · %.1fs"):format(cd.name,cd.remaining) end
                if not guidance and U.finite(context.timeLeft) then guidance=("Round time · %.0fs"):format(context.timeLeft) end
                local status=sender.lastError or qte.busy and qte.status or context.round=="Dalgona" and cookie.status or assists.braking and assists.status.redlight or "Assistance follows the current round"
                ui:Update(statuses,{round=context.round~="" and context.round or "Lobby",
                    health=("%s HP / %d alive"):format(context.humanoid and math.floor(context.humanoid.Health) or "—",context:count()),
                    qte=("%d / %d / %d"):format(qte.inputs,qte.passes,qte.failures),guidance=qte.busy and qte.status or guidance or "No immediate guidance",
                    performance=performance.current.fps>0 and ("%.0f FPS · p95 ≤%.0f ms · hub %.2f ms/frame"):format(performance.current.fps,performance.current.p95ms,performance.current.hubMeanMs) or "Collecting frame timings…",
                    diagnostics=(telemetry.storage or "Local capture pending").." · live verification pending"},status)
                state.status=status state.inputs=qte.inputs
            end)
        end
    end)
    on(player.Idled,function()
        if not config.antiidle or Input:GetFocusedTextBox() or qte.busy or cookie.holding or ui.open or not sender.focused then return end
        feature("antiidle",function()
            local camera=World.CurrentCamera if not camera or camera.CameraType~=Enum.CameraType.Custom then return end
            local virtual=game:GetService("VirtualUser") virtual:CaptureController() virtual:Button2Down(Vector2.zero,camera.CFrame)
            task.delay(0.08,function() pcall(function() virtual:Button2Up(Vector2.zero,camera.CFrame) end) end)
        end)
    end)
    local queue=env.queue_on_teleport or queue_on_teleport or env.queueonteleport or queueonteleport
    if type(queue)=="function" and type(read)=="function" and type(write)=="function" then
        local source='if not game:IsLoaded() then game.Loaded:Wait() end; if game.GameId==7008097940 then local e=type(getgenv)=="function" and getgenv() or _G; local r=e.readfile or readfile; local ok,s=pcall(r,"VEXED_INK_HUB_STATE_v3.0.0.txt"); if ok and s=="running" then local a,c=pcall(r,"VEXED_INK_HUB_CODE_v3.0.0.lua"); if a then local f=loadstring(c); if f then f() end end end end'
        state.teleportContinuation=pcall(queue,source)
    end
    telemetry:record("hub","started",{version=VERSION,teleport=state.teleportContinuation==true})
end
local ok,reason=pcall(startup)
if not ok then state.unload() if env.VEXED_INK_HUB==state then env.VEXED_INK_HUB=nil end warn("[INK] Startup stopped cleanly: "..tostring(reason)) return nil end
return state

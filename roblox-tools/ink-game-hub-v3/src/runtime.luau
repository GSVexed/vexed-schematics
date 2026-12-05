if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId~=7008097940 then return end
local VERSION="3.2.1"
local env=type(getgenv)=="function" and getgenv() or _G
local old=env.VEXED_INK_HUB
if type(old)=="table" and old.running then
    if old.version==VERSION then if old.ui then old.ui:SetOpen(true) end return old end
    -- Old unloads could synchronously encode and write diagnostics during upgrade.
    if type(old.telemetry)=="table" then old.telemetry.enabled=false end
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
    zoom=true,fovEnabled=false,fov=85,antiidle=true,diagnostics=true,compact=true,performance=true,glassGuide=true,overlays=true,visualLimit=12,uiX=44,uiY=108,uiScale=0.95,fearTarget=5}
local config=table.clone(defaults)
local inherited=type(old)=="table" and type(old.settings)=="table"
if inherited then
    for key,value in pairs(defaults) do
        local saved=old.settings[key]
        if type(saved)==type(value) and (type(value)~="number" or U.finite(saved)) then config[key]=saved end
    end
end
local function clampConfig()
config.players=math.clamp(math.floor(config.players),0,2) config.glass=math.clamp(math.floor(config.glass),0,2)
config.hnsFocus=math.clamp(math.floor(config.hnsFocus),0,1)
config.distance=math.clamp(config.distance,100,2000) config.fov=math.clamp(config.fov,60,110) config.uiScale=math.clamp(config.uiScale,0.65,1.1)
config.visualLimit=math.clamp(math.floor(config.visualLimit),4,24)
config.fearTarget=math.clamp(config.fearTarget,1,15)
end
clampConfig()
local state={version=VERSION,job=game.JobId,running=false,starting=true,settings=config,connections={},errors={},statuses={},validation="live verification pending",
    -- Explicit, opt-in research mode. No automatic assists, world indexes, or gameplay changes.
    isolation=env.VEXED_INK_ISOLATE==true}
env.VEXED_INK_INSTANCE_SERIAL=(tonumber(env.VEXED_INK_INSTANCE_SERIAL) or 0)+1
state.sessionId="ink-"..tostring(os.time()).."-"..string.format("%.0f",os.clock()*1000000).."-"..tostring(env.VEXED_INK_INSTANCE_SERIAL)
state.preferencesRevision=0 state.preferencesReady=inherited and old.preferencesReady~=false or false
state.activeFeatures={}
env.VEXED_INK_HUB=state
local telemetry=Telemetry.new(env,Http,VERSION,type(old)=="table" and old.telemetry or nil)
telemetry.enabled=config.diagnostics
local performance=Performance.new(telemetry)
local flight=Recorder.new(env,Http,state,telemetry,performance)
state.flight=flight telemetry.recorder=flight
telemetry.export=function(force) return flight:send(force,"manual") end
local glass=Glass.new(World)
local function retireCollector()
    local legacy=env.VEXED_INK_CAPTURE
    if type(legacy)~="table" then return end
    if legacy.running and type(legacy.stop)=="function" then
        state.legacyCollectorStopped=pcall(legacy.stop)
        telemetry:record("collector","stop_requested_for_performance",{accepted=state.legacyCollectorStopped})
    end
    local function releaseFinished()
        if legacy.running~=true and env.VEXED_INK_CAPTURE==legacy then
            env.VEXED_INK_CAPTURE=nil state.legacyCollectorReleased=true
            telemetry:record("collector","finished_references_released",{})
            return true
        end
        return false
    end
    if not releaseFinished() and state.legacyCollectorStopped then
        task.spawn(function()
            for _=1,12 do task.wait(0.5) if releaseFinished() then break end end
        end)
    end
end
flight:emit({kind="boot",phase="retire_collector"})
retireCollector()
flight:emit({kind="boot",phase="input_initializing"})
local sender=Sender.new(env,Input,game,telemetry)
flight:emit({kind="boot",phase="input_ready"})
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
state.preferencesStatus="Waiting for PC recorder · preferences remain active"
local function save()
    state.preferencesRevision+=1 state.preferencesReady=true state.preferencesSaved=false
    state.preferencesStatus="Autosave pending · changes are active"
end
local function flushPreferences() return flight:send(true,"manual") end
local function exportDiagnostics() return flight:send(true,"manual") end
function state.restorePreferences(session,data)
    if not state.running or session~=state.sessionId or state.preferencesReady or state.preferencesRevision~=0 or type(data)~="table" then return false end
    restoreCamera()
    for key,value in pairs(defaults) do
        local saved=data[key]
        if type(saved)==type(value) and (type(value)~="number" or U.finite(saved)) then config[key]=saved end
    end
    clampConfig() telemetry.enabled=config.diagnostics state.preferencesReady=true
    if ui then ui:ApplyPreferences() end
    state.preferencesStatus="Preferences restored · confirming autosave"
    flight:send(true,"restored")
    return true
end
function state.confirmSaved(session,revision,sequence,saved)
    if not state.running then return false end
    return flight:ack(session,revision,sequence,saved)
end
local function on(signal,fn)
    local c=signal:Connect(fn) state.connections[#state.connections+1]=c return c
end
local failureUntil,busyFeatures={},{}
-- A slow optional adapter is temporarily quarantined instead of running repeatedly.
-- Critical context and input ownership are never quarantined; they retain safety cleanup.
local slowCallCount={}
local optionalAdapters={indexing=true,prepare=true,navigation=true,glass=true,visuals=true,discovery=true,interface=true,camera=true,subscriptions=true}
local slowThreshold={indexing=0.008,prepare=0.014,navigation=0.014,glass=0.014,visuals=0.014,discovery=0.010,interface=0.018,camera=0.014,subscriptions=0.014}
local function feature(name,fn,...)
    if busyFeatures[name] then return false end
    if failureUntil[name] and os.clock()<failureUntil[name] then return false end
    local started=os.clock() busyFeatures[name]=true state.activeFeatures[name]=started
    local ok,value=pcall(fn,...)
    busyFeatures[name]=nil state.activeFeatures[name]=nil
    local elapsed=os.clock()-started
    performance:cost(name,elapsed)
    if optionalAdapters[name] then
        local count=slowCallCount[name] or 0
        count=elapsed>(slowThreshold[name] or 0.018) and count+1 or math.max(0,count-1)
        slowCallCount[name]=count
        if count>=3 then
            slowCallCount[name]=0
            failureUntil[name]=os.clock()+8
            state.statuses[name]="Temporarily paused · repeated slow calls"
            telemetry:record("performance","adapter_quarantined",{name=name,elapsed_ms=elapsed*1000})
            return ok,value
        end
    end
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
    telemetry:record("hub","unloaded",{})
    flight:send(true,"unload") flight.closed=true
    local boot=env.VEXED_INK_BOOT
    if type(boot)=="table" and boot.hub==state then boot.hub=nil end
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
        location=function(x,y) if config.uiX~=x or config.uiY~=y then config.uiX=x config.uiY=y save() end end,
        reset=function() for k,v in pairs(defaults) do config[k]=v end restoreCamera() save() end,
        open=menu,unload=state.unload,save=flushPreferences,export=exportDiagnostics,
    },VERSION)
    if old and old.ui then ui:SetOpen(old.ui.open==true) elseif context.started and context.round~="" then ui:SetOpen(false) end
    state.ui=ui state.sender=sender state.telemetry=telemetry state.context=context state.performance=performance state.glass=glass
    state.running=true state.starting=false
    -- Replace stale bootstrap references so unloaded older hubs can be collected.
    local boot=env.VEXED_INK_BOOT
    if type(boot)=="table" and boot.job==game.JobId then boot.hub=state boot.version=VERSION end
    assists.previousRound=context.round
    on(Input.InputBegan,function(event)
        if not state.running then return end
        if not state.isolation then sender:observe(event,"begin") end
        if not sender.injecting then sender:setFocused(true) end
        if not Input:GetFocusedTextBox() then
            if event.KeyCode==Enum.KeyCode.RightShift then ui:SetOpen(not ui.open)
            elseif event.KeyCode==Enum.KeyCode.End then state.unload() return end
        end
        if not state.isolation and not sender.injecting and not sender.held.Q then assists:manual(event.KeyCode) end
    end)
    on(Input.InputChanged,function(event) if not state.isolation then sender:observe(event,"change") end end)
    on(Input.InputEnded,function(event) if not state.isolation then sender:observe(event,"end") end end)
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
    if not state.isolation then subscribe() end
    on(player.CharacterAdded,function() if not state.isolation then task.defer(subscribe) end end)
    local teleportSaved=false
    on(player.OnTeleport,function(phase)
        if phase~=nil and phase~=Enum.TeleportState.Started then return end
        if state.running and not teleportSaved then
            teleportSaved=true telemetry:record("hub","teleport_checkpoint",{})
            flight:send(true,"teleport")
        end
    end)
    local lastAssist,lastWorld,lastCamera,lastRemote,lastUi,lastRound=0,0,0,-10,0,nil
    local lastHealth,lastAlive
    local lastInputs,lastPrepare,pumpCursor,lastFlight=-10,-10,0,-10
    on(Run.RenderStepped,function(dt)
        if state.running and env.VEXED_INK_HUB==state then performance.focused=sender.focused performance:frame(dt,config.performance) end
    end)
    on(Run.Heartbeat,function()
        if not state.running or env.VEXED_INK_HUB~=state or state.isolation then return end
        local lobby=context:isLobby()
        if os.clock()-lastInputs<(lobby and 0.5 or 1/60) and not next(sender.held) then return end lastInputs=os.clock()
        local ok=feature("context",context.poll,context,true)
        if not ok then return end
        feature("input",sender.tick,sender)
        if ui.open and not Input.MouseIconEnabled then Input.MouseIconEnabled=true end
        if context:isLobby() then
            if not state.lobbyPaused then
                cookie:stop("Waiting for Dalgona") qte:Destroy()
                -- No index/listener setup for idle lobby variants.
            end
            state.lobbyPaused=true
            return
        end
        state.lobbyPaused=false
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
    local lastLobbyWork,lastIndex=-10,-10
    on(Run.Heartbeat,function()
        if not state.running or env.VEXED_INK_HUB~=state then return end
        local now=os.clock()
        -- Isolation tests intentionally have no assist, visual or server-event work.
        -- They still maintain a minimal, externally recorded health and FPS heartbeat.
        if state.isolation then
            if now-lastLobbyWork<1 then return end
            lastLobbyWork=now
            feature("context",context.poll,context,true)
            performance:report(false)
            if now-lastFlight>=5 then lastFlight=now feature("recorder",flight.send,flight,false) end
            if now-lastUi>=1 then
                lastUi=now
                ui:Update({performance="Isolation mode · no gameplay helpers",
                    diagnostics="Recorder enabled for freeze comparison"},
                    {round="Lobby",health="Read-only",qte="0 / 0 / 0",
                     guidance="No automation or overlays",performance="Read-only FPS sampling",
                     diagnostics="PC recorder / minimal activity",preferences=state.preferencesStatus},
                    "ISOLATION TEST · Right Shift menu · End unload")
            end
            return
        end
        if context:isLobby() then
            if now-lastLobbyWork<1 then return end
            lastLobbyWork=now
            visuals:suspend(true)
            performance:report(false)
            if now-lastFlight>=5 then lastFlight=now feature("recorder",flight.send,flight,false) end
            if now-lastUi>=1 then
                lastUi=now
                feature("interface",function()
                    ui:Update({performance="Lobby · optional helpers sleeping",
                        diagnostics="PC recorder active",overlays="Paused in lobby"},
                        {round="Lobby",health="Waiting for match",qte="0 / 0 / 0",
                         guidance="Helpers start with the round",
                         performance="No lobby world scans",diagnostics="PC recorder / periodic checkpoints",
                         preferences=state.preferencesStatus},
                        "Lobby · stable idle mode")
                end)
            end
            return
        end
        if context.round~=lastRound then
            telemetry:record("round","changed",{round=context.round})
            lastRound=context.round
        end
        visuals:suspend(config.overlays==false or performance.level==2)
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
        if performance.level<2 and now-lastIndex>=1/30 then
            lastIndex=now
            feature("indexing",function()
            local indexes={checks.index,checks.worldIndex,navigation.index,glass.index}
            for _=1,#indexes do
                pumpCursor=pumpCursor%#indexes+1
                local index=indexes[pumpCursor]
                if not index.complete then index:step(performance.throttled and 32 or 64,performance.throttled and 0.00035 or 0.0007) break end
            end
        end)
        end
        local worldInterval=performance.throttled and 1 or 0.5
        if now-lastWorld>=worldInterval then
            lastWorld=now
            feature("navigation",navigation.update,navigation,context,config)
            feature("glass",glass.update,glass,context,config)
            visuals.limit=performance.throttled and math.min(4,config.visualLimit) or config.visualLimit
            visuals.objectLimit=performance.throttled and 8 or 18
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
        if now-lastFlight>=1 then lastFlight=now feature("recorder",flight.send,flight,false) end
        if now-lastUi>=0.4 and (ui.open or context.round~="") then
            lastUi=now
            feature("interface",function()
                local statuses=table.clone(state.statuses)
                statuses.qte=qte.status statuses.cookie=cookie.status
                for k,v in pairs(assists.status) do statuses[k]=v end
                for k,v in pairs(checks.status) do statuses[k]=v end
                for k,v in pairs(navigation.status) do statuses[k]=v end
                statuses.glass=glass.status statuses.glassGuide=glass.status
                statuses.performance=performance.level==2 and "Recovering · visual overlays paused" or performance.throttled and "Reduced visual budget" or "Bounded work · no live disk logging"
                statuses.overlays=config.overlays==false and "Paused manually" or statuses.performance
                statuses.players=("Up to %d nearest · %d studs · game rounds only"):format(visuals.limit or config.visualLimit,config.distance)
                statuses.zoom="Restores owned changes on unload" statuses.fovEnabled=tostring(config.fov).."° · yields to scripted cameras"
                statuses.diagnostics=config.diagnostics and (flight.lastAck>=0 and now-flight.lastAck<20 and "Autosaved on PC" or "Memory buffer · waiting for PC recorder") or "Off"
                local guidance
                if context.round=="GlassBridge" then guidance=glass.status
                elseif context.round=="Mingle" then guidance=navigation.status.mingle
                elseif context.round=="HideAndSeek" then guidance=navigation.status.hns
                elseif context.round=="Dalgona" then guidance=cookie.status
                elseif U.find(context.character,"BeingPowerHeld") then guidance="Grabbed · watching matching-key prompts"
                elseif navigation.threat then guidance=("%s · %.0f studs"):format(navigation.threat.name,navigation.threat.distance)
                elseif #navigation.cooldowns>0 then local cd=navigation.cooldowns[1] guidance=("%s · %.1fs"):format(cd.name,cd.remaining) end
                if performance.level==2 and context.round~="Dalgona" then guidance="FPS recovery · overlays paused briefly" end
                if not guidance and U.finite(context.timeLeft) then guidance=("Round time · %.0fs"):format(context.timeLeft) end
                local status=sender.lastError or qte.busy and qte.status or context.round=="Dalgona" and cookie.status or assists.braking and assists.status.redlight or "Assistance follows the current round"
                ui:Update(statuses,{round=context.round~="" and context.round or "Lobby",
                    health=("%s HP / %d alive"):format(context.humanoid and math.floor(context.humanoid.Health) or "—",context:count()),
                    qte=("%d / %d / %d"):format(qte.inputs,qte.passes,qte.failures),guidance=qte.busy and qte.status or guidance or "No immediate guidance",
                    performance=performance.current.fps>0 and ("%.0f FPS · p95 ≤%.0f ms · hub %.2f ms/frame"):format(performance.current.fps,math.ceil(performance.current.p95ms),performance.current.hubMeanMs) or "Collecting frame timings…",
                    diagnostics=flight.lastAck>=0 and now-flight.lastAck<20 and "Autosaved on PC" or "Waiting for PC recorder · memory buffer active",preferences=state.preferencesStatus},status)
                state.status=status state.inputs=qte.inputs
            end)
        end
    end)
    on(player.Idled,function(idleSeconds)
        state.idleEvents=(state.idleEvents or 0)+1
        if not state.running or state.isolation or not config.antiidle or Input:GetFocusedTextBox() or qte.busy or cookie.holding or ui.open or not sender.focused then return end
        local camera=World.CurrentCamera
        if not camera or camera.CameraType~=Enum.CameraType.Custom then return end
        if sender.held.Mouse2 then return end
        local started=os.clock()
        state.idlePhase="dispatching"
        telemetry:record("antiidle","dispatch_started",{idle_seconds=U.finite(idleSeconds) and idleSeconds or 0})
        if config.diagnostics then print("[VEXED INK TRACE] antiidle_begin") end
        local previousError=sender.lastError
        local ran,sent=feature("antiidle",sender.pulse,sender,"antiidle","Mouse2")
        if not ran or not sent then
            state.idlePhase="skipped" state.statuses.antiidle="Idle input skipped · backend or physical input unavailable"
            if sender.lastError=="Input backend unavailable" then sender.lastError=previousError end
            telemetry:record("antiidle","input_skipped",{duration_ms=(os.clock()-started)*1000})
            if config.diagnostics then print("[VEXED INK TRACE] antiidle_skipped") end
            return
        end
        state.idlePhase="held" state.statuses.antiidle="Idle input sent · release tracked"
        task.delay(0.06,function()
            local held=sender.held.Mouse2
            local released=not held or held.owner~="antiidle"
            state.idlePhase=released and "released" or "release_pending"
            telemetry:record("antiidle",released and "released" or "release_pending",{duration_ms=(os.clock()-started)*1000})
            if config.diagnostics then print("[VEXED INK TRACE] antiidle_"..state.idlePhase) end
        end)
    end)
    local queue=env.queue_on_teleport or queue_on_teleport or env.queueonteleport or queueonteleport
    if type(queue)=="function" and not state.isolation then
        local source='if not game:IsLoaded() then game.Loaded:Wait() end; if game.GameId~=7008097940 then return end; local e=type(getgenv)=="function" and getgenv() or _G; local current=e.VEXED_INK_HUB; if type(current)=="table" and current.job==game.JobId and current.running~=true then return end; local ok,body=pcall(function() return game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/main/roblox-tools/ink-game-hub.lua?t="..tostring(os.time())) end); if ok and type(body)=="string" and #body<65536 then local f=loadstring(body); if f then pcall(f) end end'
        state.teleportContinuation=pcall(queue,source)
    end
    telemetry:record("hub","started",{version=VERSION,teleport=state.teleportContinuation==true,isolation=state.isolation})
    print("[VEXED INK BOOT] version="..VERSION.." status=running mode="..(state.isolation and "isolation" or "normal"))
    flight:send(true,"startup")
end
local ok,reason=pcall(startup)
if not ok then state.unload() if env.VEXED_INK_HUB==state then env.VEXED_INK_HUB=nil end warn("[INK] Startup stopped cleanly: "..tostring(reason)) return nil end
return state

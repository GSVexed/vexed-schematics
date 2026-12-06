-- Ink Game v4 lazy engine. This module is not downloaded or compiled in SAFE mode.
-- All gameplay connections, indexes, simulated input and world visuals are scoped to the active round and fully disposable.
-- V6.2: lazy per-round activation; no eagerly constructed input, QTE, cookie, index, assists or visual adapters.
local Engine={}
function Engine.start(host,stillCurrent)
    if type(host)~="table" or type(host.settings)~="table" or type(host.publish)~="function" then
        return nil,"Invalid v4 host contract"
    end
    if game.GameId~=7008097940 or not host.alive then return nil,"Not current Ink Game" end
    local Players=game:GetService("Players")
    local World=game:GetService("Workspace")
    local Rep=game:GetService("ReplicatedStorage")
    local UserInput=game:GetService("UserInputService")
    local Run=game:GetService("RunService")
    local Actions=game:GetService("ContextActionService")
    local Http=game:GetService("HttpService")
    local player=Players.LocalPlayer
    if not player then return nil,"Local player unavailable" end
    local config=host.settings
    local recorder=type(host.faultRecorder)=="table" and host.faultRecorder or nil
    local constructed=0
    local staged={}
    local function abort(reason)
        for i=#staged,1,-1 do
            local part=staged[i]
            if type(part)=="table" and type(part.Destroy)=="function" then
                pcall(part.Destroy,part)
            end
        end
        error(reason,0)
    end
    local function stage(name,fn)
        -- Roblox can choke on initializing all adapters in one scheduler
        -- slice. Spread their construction over multiple frames instead.
        -- Called only inside the task.defer startup coroutine.
        if constructed>0 then task.wait(0.015) end
        if not host.alive or config.autoRun==false or
          type(stillCurrent)=="function" and not stillCurrent() then
            abort("Ink startup cancelled")
        end
        constructed+=1
        if recorder and recorder.checkpoint then
            recorder.checkpoint("Engine",name,"enter")
        end
        local ok,value=pcall(fn)
        if recorder and recorder.checkpoint then
            recorder.checkpoint("Engine",name,ok and "ok" or "error")
        end
        if not ok then abort("Ink engine constructor "..name.." failed: "..tostring(value)) end
        staged[#staged+1]=value
        return value
    end
    -- No disk writes directly in the hot path. The host recorder batches
    -- infrequent bounded checkpoints and captures constructor boundaries.
    -- Small bounded in-memory event counts for after-the-fact diagnosis.
    local events,byName={},{}
    local telemetry={enabled=true}
    function telemetry:record(name,event,details)
        local label=tostring(name)..":"..tostring(event)
        byName[label]=(byName[label] or 0)+1
        if #events>=64 then table.remove(events,1) end
        events[#events+1]={t=os.clock(),name=label}
    end
    function telemetry:beginBoundary(tag)
        return recorder and recorder.nativeEnter and recorder.nativeEnter(tag) or nil
    end
    function telemetry:endBoundary(token,ok)
        if recorder and recorder.nativeLeave then recorder.nativeLeave(token,ok) end
    end
    function telemetry:snapshot() end

    -- V6.2: no gameplay object, world index or virtual-input manager exists
    -- until the corresponding feature is actually needed in this round.
    -- A no-op adapter supports safe cleanup/hints while a real adapter loads.
    local function inertIndex()
        return {items={},count=0,complete=true,setRoots=function() end,
            step=function() return 0 end,Destroy=function() end}
    end
    local function idleAction() return nil end
    local function inertAdapter()
        -- Explicit no-op methods, never a fallback __index function: unknown
        -- fields such as .threat, .outline and .nextPart must stay nil.
        return {index=inertIndex(),worldIndex=inertIndex(),status={},
            held={},reservations={},focused=true,paused=false,
            inputs=0,passes=0,failures=0,completed=0,busy=false,
            braking=false,holding=false,rows={},mingle={},hns={},
            bind=idleAction,poll=idleAction,step=idleAction,
            stop=idleAction,Destroy=idleAction,releaseOwner=idleAction,
            release=idleAction,tick=idleAction,observe=idleAction,
            setFocused=function(self,focused) self.focused=focused end,
            manual=idleAction,brake=idleAction,feedback=idleAction,
            effect=idleAction,prepare=idleAction,update=idleAction,
            move=idleAction,pulse=idleAction,fear=function() return 0 end}
    end
    local sender=inertAdapter()
    sender.held={} sender.reservations={} sender.focused=true sender.paused=false
    local context=stage("context",function() return Context.new(World,Rep,Players,player,Http) end)
    local qte,cookie,checks,assists,navigation,glass=
        inertAdapter(),inertAdapter(),inertAdapter(),inertAdapter(),inertAdapter(),inertAdapter()
    local visuals=nil
    local state={running=true,started=os.clock(),mode="idle",round="Lobby",events=events,counts=byName,
        errors={},quarantined={},tickCount=0,lastCost=0,lastFrameMs=0,maxFrameMs=0,maxCycleMs=0,slowCycles=0,peakAdapterMs=0,
        input=sender,config=config}
    local connections={}
    local runtime
    local loadedAdapters={}
    local activating=false
    local adapterCooldown={}
    local adapterErrors={}
    local adapterLastStarted=0
    local adapterSequence={"sender","assists","checks","cookie","qte","navigation","glass"}
    local adapterConstructors={
        sender=function()
            return Sender.new(type(getgenv)=="function" and getgenv() or _G,UserInput,game,telemetry)
        end,
        assists=function() return Assists.new(World,Rep,sender,telemetry,Actions,recorder) end,
        checks=function()
            local v=Checks.new(sender,telemetry)
            v.externalPump=true
            return v
        end,
        cookie=function() return Cookie.new(World,Rep,game:GetService("GuiService"),sender,telemetry) end,
        qte=function() return QTE.new(sender,telemetry) end,
        navigation=function()
            local v=Navigation.new(World,telemetry)
            v.externalPump=true
            return v
        end,
        glass=function() return Glass.new(World) end
    }
    local function activateOne()
        if activating or not state.running or not host.alive then return end
        local r=context.round
        local wanted={}
        local function need(name) wanted[name]=true end
        -- All original gameplay features remain available. Only the current
        -- round's relevant implementations are instantiated, once per session.
        if r~="RedLightGreenLight" and config.qte then need("qte") end
        if r=="RedLightGreenLight" and config.redlight then need("assists") end
        if r=="Dalgona" then
            if config.cookie or config.breathing then need("cookie") end
            if config.breathing then need("assists") end
        elseif r=="JumpRope" then
            if config.balance or config.jump then need("checks") need("assists") end
        elseif r=="Pentathlon" then
            if config.pentathlon or config.ddakjiGuide then need("checks") end
        elseif r=="TugOfWar" then
            if config.tug then need("checks") end
        end
        if config.recovery then
            local prompt=U.find(context.pg,"LunchboxRecoveryCheck")
            if prompt and U.visible(prompt,context.pg) then need("checks") end
        end
        if r=="Mingle" and config.mingle or r=="HideAndSeek" and config.hns or
            config.threats and (r=="LightsOut" or r=="Dinner" or
            r=="HideAndSeek" or r=="SkySquidGame" or r=="SquidGame" or r=="Rebel") then
            need("navigation")
        end
        if r=="GlassBridge" and config.overlays and config.glass>0 then need("glass") end
        if wanted.qte or wanted.cookie or wanted.checks or wanted.assists then
            need("sender")
        end
        for _,name in ipairs(adapterSequence) do
            if wanted[name] and not loadedAdapters[name] and
                os.clock()>=(adapterCooldown[name] or 0) then
                activating=true
                -- Never construct a heavy adapter inside Heartbeat or a
                -- high-frequency input callback. One construction at a time.
                task.defer(function()
                    local finished=false
                    if state.running and host.alive and config.autoRun~=false then
                        local ok,value=pcall(adapterConstructors[name])
                        if ok and type(value)=="table" and state.running and host.alive then
                            if name=="sender" then
                                sender=value
                                sender.permitted=function()
                                    return state.running and host.alive and config.autoRun~=false
                                        and not host.menuOpen
                                end
                                state.input=sender
                            elseif name=="assists" then assists=value
                            elseif name=="checks" then checks=value
                            elseif name=="cookie" then cookie=value
                            elseif name=="qte" then qte=value
                            elseif name=="navigation" then navigation=value
                            elseif name=="glass" then glass=value end
                            loadedAdapters[name]=true
                            adapterCooldown[name]=nil
                            finished=true
                        elseif ok and type(value)=="table" and type(value.Destroy)=="function" then
                            pcall(value.Destroy,value)
                        end
                    end
                    if not finished and state.running then
                        adapterErrors[name]=(adapterErrors[name] or 0)+1
                        adapterCooldown[name]=os.clock()+math.min(60,4*adapterErrors[name])
                        state.errors[name]=(state.errors[name] or 0)+1
                    end
                    activating=false
                end)
                break
            end
        end
    end
    sender.permitted=function()
        return state.running and host.alive and config.autoRun~=false and not host.menuOpen
    end
    local function on(signal,callback)
        if not signal then return end
        local con=signal:Connect(callback)
        connections[#connections+1]=con
        return con
    end
    local lastContext,lastScheduler,lastAssist,lastChecks,lastCookie,lastQte=-20,-20,-20,-20,-20,-20
    local lastWorld,lastIndex,lastPrepare,lastCamera,lastPublish=-20,-20,-20,-20,-20
    local round,match=nil,false
    local pauseUntil=0
    local lastFrame=0
    local slowCounts,blocked={},{}
    local adapterProfile={}
    local cycleBudget=0.0036
    local workBudget={world=0.014,visuals=0.010,prepare=0.007,index=0.004,camera=0.005,
        assists=0.012,checks=0.009,cookie=0.011,qte=0.009}
    local noncritical={world=true,visuals=true,prepare=true,index=true,camera=true}
    local executing={}
    local function call(name,callback,...)
        local now=os.clock()
        if not state.running or not host.alive or executing[name] then return false end
        if blocked[name] and now<blocked[name] then return false end
        executing[name]=true
        local previousAdapter=state.activeAdapter
        state.activeAdapter=name
        local before=now
        if recorder and recorder.enter then pcall(recorder.enter,name) end
        local ok,value=pcall(callback,...)
        if recorder and recorder.leave then pcall(recorder.leave,name,ok,os.clock()-before) end
        local elapsed=os.clock()-before
        executing[name]=nil
        state.activeAdapter=previousAdapter
        -- Constant-time timing profile: identify genuine hot adapters without
        -- writing an event log every frame.
        local row=adapterProfile[name]
        if not row then row={calls=0,errors=0,totalMs=0,maxMs=0} adapterProfile[name]=row end
        local ms=elapsed*1000
        row.calls+=1
        row.totalMs+=ms
        row.maxMs=math.max(row.maxMs,ms)
        if not ok then row.errors+=1 end
        state.lastCost=ms
        state.peakAdapterMs=math.max(state.peakAdapterMs,state.lastCost)
        if elapsed>(workBudget[name] or 0.014) then
            slowCounts[name]=(slowCounts[name] or 0)+1
            if elapsed>0.06 then pauseUntil=math.max(pauseUntil,os.clock()+2) end
            if noncritical[name] and slowCounts[name]>=2 then
                blocked[name]=os.clock()+8
                state.quarantined[name]=blocked[name]
                slowCounts[name]=0
                telemetry:record("scheduler","module_paused",{name=name})
            elseif not noncritical[name] and name~="context" and
               slowCounts[name]>=4 then
                -- Short, automatic backpressure for unexpectedly heavy input
                -- adapters. No saved toggle is changed or feature removed.
                blocked[name]=os.clock()+0.5
                state.quarantined[name]=blocked[name]
                slowCounts[name]=0
                if name=="assists" then assists:brake(false) end
                telemetry:record("scheduler","adapter_cooled",{name=name})
            end
        else slowCounts[name]=math.max(0,(slowCounts[name] or 0)-1) end
        if not ok then
            state.lastAdapterFailure=name
            state.errors[name]=(state.errors[name] or 0)+1
            blocked[name]=os.clock()+math.min(30,2*(state.errors[name]))
            telemetry:record("scheduler","module_failed",{name=name})
            return false
        end
        return true,value
    end
    local function release()
        assists:brake(false)
        for _,owner in ipairs({"qte","cookie","tug","recovery","pentathlon","breathing","balance","jump","antiidle"}) do
            sender:releaseOwner(owner)
        end
    end
    function state:pauseInput()
        if not self.running then return end
        sender.paused=true
        release()
        cookie:stop("Menu or text focus · input paused")
        self.inputPaused=true
    end
    local function dropVisuals()
        if visuals then visuals:Destroy() visuals=nil end
    end
    local function leaveRound()
        release()
        cookie:stop("Idle until match")
        cookie.outline=nil
        cookie.index:setRoots({})
        qte:bind(nil)
        qte.busy=false
        assists.red=nil assists.redAt=-10 assists.previousRound=nil
        checks.index:setRoots({})
        checks.worldIndex:setRoots({})
        navigation.index:setRoots({})
        glass.index:setRoots({})
        dropVisuals()
        navigation.mingle={}
        navigation.hns={}
        glass.rows={}
        state.mode="idle"
    end
    function state:stop()
        if not self.running then return end
        self.running=false
        if runtime then runtime:stop() end
        -- Cleanup must continue even if a game object was destroyed mid-match.
        pcall(leaveRound)
        pcall(dropVisuals)
        for _,con in ipairs(connections) do pcall(function() con:Disconnect() end) end
        connections={}
        for _,part in ipairs({qte,cookie,checks,assists,navigation,glass}) do
            pcall(function() part:Destroy() end)
        end
        pcall(function() sender:Destroy() end)
        if state.zoomApplied and player.CameraMaxZoomDistance==state.zoomApplied then
            player.CameraMaxZoomDistance=state.zoomBefore
        end
        if state.camera and state.originalFov and state.camera.Parent and
          math.abs(state.camera.FieldOfView-state.appliedFov)<0.05 then
            state.camera.FieldOfView=state.originalFov
        end
        if host.engine==state then host.engine=nil end
        host.publish("safe",self.emergency or "Gameplay helpers unloaded")
    end
    local function cameraWork()
        -- Disabling a camera option restores only our own previously applied change.
        -- Do not disturb the game's cutscene camera or third-party preferences.
        if not config.zoom and state.zoomApplied then
            if player.CameraMaxZoomDistance==state.zoomApplied then
                player.CameraMaxZoomDistance=state.zoomBefore
            end
            state.zoomApplied=nil
            state.zoomBefore=nil
        end
        if not config.fovEnabled and state.camera and state.appliedFov then
            if state.camera.Parent and math.abs(state.camera.FieldOfView-state.appliedFov)<0.05 then
                state.camera.FieldOfView=state.originalFov
            end
            state.appliedFov=nil
            state.originalFov=nil
            state.camera=nil
        end
        if not config.zoom and not config.fovEnabled then return end
        local camera=World.CurrentCamera
        if not camera or camera.CameraType~=Enum.CameraType.Custom then return end
        local sharedEnv=type(shared)=="table" and shared or nil
        if sharedEnv and sharedEnv.IsInCutscene then return end
        if config.zoom then
            if not state.zoomApplied then state.zoomBefore=player.CameraMaxZoomDistance end
            local desired=math.max(state.zoomBefore or 40,512)
            if player.CameraMaxZoomDistance~=desired then player.CameraMaxZoomDistance=desired end
            state.zoomApplied=desired
        end
        if config.fovEnabled then
            if state.camera~=camera then
                state.camera=camera
                state.originalFov=camera.FieldOfView
                state.appliedFov=nil
            end
            if math.abs(camera.FieldOfView-config.fov)>0.05 then
                camera.FieldOfView=config.fov
                state.appliedFov=config.fov
            end
        end
    end
    local subscribed={}
    local characterRemoteRoot=nil
    local characterConnections={}
    local function subscribe()
        local liveCharacterRoot=U.find(player.Character,"Remotes")
        if liveCharacterRoot~=characterRemoteRoot then
            -- Do not retain long-lived callbacks or dead character models
            -- across respawns during a long Ink session.
            for remote,con in pairs(characterConnections) do
                pcall(function() con:Disconnect() end)
                subscribed[remote]=nil
                local i=table.find(connections,con)
                if i then table.remove(connections,i) end
            end
            characterConnections={}
            characterRemoteRoot=liveCharacterRoot
        end
        local sharedRoot=U.find(Rep,"Remotes")
        local roots={}
        if sharedRoot then roots[#roots+1]=sharedRoot end
        if liveCharacterRoot and liveCharacterRoot~=sharedRoot then
            roots[#roots+1]=liveCharacterRoot
        end
        for _,root in ipairs(roots) do
            for _,name in ipairs({"Effects","EffectsUnreliable","LunchboxRecovery","JumpRopeRating"}) do
                local remote=U.find(root,name)
                if remote and not subscribed[remote] then
                    local signal=U.get(remote,"OnClientEvent")
                    if signal then
                        subscribed[remote]=true
                        local connection=on(signal,function(packet)
                            if not state.running or not host.alive or type(packet)~="table" then return end
                            local r=state.round
                            -- Dispatch only native feedback relevant to the
                            -- active round and requested feature, not four
                            -- unrelated adapters for every replicated effect.
                            if name=="LunchboxRecovery" then
                                if config.recovery then
                                    call("feedback",function() checks:feedback(name,packet) end)
                                end
                            elseif name=="JumpRopeRating" then
                                if r=="JumpRope" and (config.balance or config.jump) then
                                    call("feedback",function() checks:feedback(name,packet) end)
                                end
                            elseif packet.EffectName=="TrafficLight" then
                                if r=="RedLightGreenLight" and config.redlight then
                                    call("feedback",function() assists:effect(packet) end)
                                end
                            elseif packet.EffectName=="MingleGUI" then
                                if r=="Mingle" and config.mingle then
                                    call("feedback",function() navigation:effect(packet) end)
                                end
                            elseif packet.EffectName=="GlassShatter" then
                                if r=="GlassBridge" and config.glass>0 then
                                    call("feedback",function() glass:effect(packet) end)
                                end
                            elseif r=="JumpRope" and (config.balance or config.jump) then
                                -- Rope references arrive through Effects.
                                if typeof(packet.Rope)=="Instance" then
                                    call("feedback",function() assists:effect(packet) end)
                                end
                            end
                        end)
                        if root==liveCharacterRoot and connection then
                            characterConnections[remote]=connection
                        end
                    end
                end
            end
        end
    end
    on(player.CharacterAdded,function()
        task.defer(function() if state.running then subscribe() end end)
    end)
    local function needsPointerOwnership()
        return state.running and (state.round=="Dalgona" and config.cookie or
            state.round=="Pentathlon" and config.pentathlon)
    end
    on(UserInput.InputBegan,function(event)
        if not state.running then return end
        if needsPointerOwnership() then sender:observe(event,"begin") end
        if state.round=="Dalgona" and not sender.injecting and
            event.KeyCode==Enum.KeyCode.Q then assists:manual(event.KeyCode) end
    end)
    on(UserInput.InputChanged,function(event)
        if needsPointerOwnership() then sender:observe(event,"change") end
    end)
    on(UserInput.InputEnded,function(event)
        if needsPointerOwnership() then sender:observe(event,"end") end
    end)
    on(UserInput.WindowFocusReleased,function()
        sender:setFocused(false)
        cookie:stop("Unfocused")
        assists:brake(false)
    end)
    on(UserInput.WindowFocused,function() sender:setFocused(true) end)
    on(player.Idled,function()
        if not state.running or not host.alive or not config.antiidle or not sender.focused
          or host.menuOpen or UserInput:GetFocusedTextBox() or qte.busy or cookie.holding then return end
        -- Never hold an injected mouse button during idle. The earlier hub's
        -- stuck-release path was a plausible contributor to its hangs.
        -- VirtualUser performs a bounded idle gesture without an owned key lease.
        local ok=pcall(function()
            local virtual=game:GetService("VirtualUser")
            virtual:CaptureController()
            virtual:ClickButton2(Vector2.new(0,0))
        end)
        if ok then telemetry:record("antiidle","idle_gesture",{}) end
    end)
    -- Prime only the immediately time-critical Red Light adapter when the
    -- current match begins during engine startup. Other adapters stay lazy.
    -- This avoids missing an initial TrafficLight packet while retaining the
    -- old time-sensitive brake behavior and focus-loss cleanup guarantees.
    local values=World:FindFirstChild("Values")
    local activeFlag=values and values:FindFirstChild("GameStarted")
    local gameName=values and values:FindFirstChild("CurrentGame")
    if config.redlight and activeFlag and activeFlag.Value==true and
       gameName and type(gameName.Value)=="string" and
       gameName.Value:find("RedLightGreenLight",1,true) then
        sender=stage("sender",function()
            return Sender.new(type(getgenv)=="function" and getgenv() or _G,UserInput,game,telemetry)
        end)
        sender.permitted=function()
            return state.running and host.alive and config.autoRun~=false and not host.menuOpen
        end
        loadedAdapters.sender=true
        state.input=sender
        assists=stage("assists",function()
            return Assists.new(World,Rep,sender,telemetry,Actions,recorder)
        end)
        loadedAdapters.assists=true
    end
    subscribe()
    local function indexWork()
        -- No array allocations, no irrelevant world index maintenance.
        -- Budget at most two of the *current round's* indexes per pass.
        local remaining=2
        local function advance(index)
            if remaining>0 and index and not index.complete then
                index:step(20,0.00018)
                remaining-=1
            end
        end
        local r=context.round
        if r=="TugOfWar" and config.tug or r=="JumpRope" and (config.balance or config.jump) then
            advance(checks.index)
        elseif r=="Pentathlon" and (config.pentathlon or config.ddakjiGuide) then
            advance(checks.index)
            if config.pentathlon then advance(checks.worldIndex) end
        -- Cookie owns its own bounded index cadence during Dalgona.
        elseif r=="Mingle" and config.mingle or r=="HideAndSeek" and config.hns then
            advance(navigation.index)
        elseif r=="GlassBridge" and config.overlays and config.glass>0 then
            advance(glass.index)
        end
    end
    local function visualWork()
        if not config.overlays or (config.players==0 and config.glass==0 and not config.mingle and not config.hns) then
            dropVisuals()
            return
        end
        if not visuals then
            visuals=Visuals.new(World)
            visuals.limit=math.min(12,config.visualLimit or 8)
            visuals.objectLimit=12
        end
        visuals.limit=math.min(os.clock()<pauseUntil+6 and 6 or 12,config.visualLimit or 8)
        visuals:suspend(os.clock()<pauseUntil)
        if os.clock()>=pauseUntil then visuals:update(context,config,navigation,glass) end
    end
    local function cycle(dt)
        if not state.running or not host.alive or host.engine~=state then return end
        if state.emergency then state:stop() return end
        local cycleStarted=os.clock()
        local now=cycleStarted
        local function budgetAvailable()
            return state.running and host.alive and not sender.paused and os.clock()-cycleStarted < cycleBudget
        end
        state.tickCount+=1
        -- Retry pending releases at frame cadence while there is anything held;
        -- this is constant-time on the usual zero-input path.
        local hadOwnedInputs=next(sender.held)~=nil
        if hadOwnedInputs then sender:tick() end
        if type(dt)=="number" and dt>0 then
            state.lastFrameMs=dt*1000
            state.maxFrameMs=math.max(state.maxFrameMs,state.lastFrameMs)
            if dt>0.15 then
                pauseUntil=math.max(pauseUntil,now+8)
                state.mode="recovering"
                if visuals then visuals:suspend(true) end
            end
        end
        -- Single scheduler callback; no RenderStepped hook, no per-frame console packets.
        lastScheduler=now
        local contextOK=call("context",context.poll,context,true)
        if not contextOK then
            state.mode="recovering"
            state:pauseInput()
            return
        end
        if not state.running or not host.alive then return end
        local isMatch=context.started==true and context.round~="" and context.round~="Lobby"
        if isMatch~=match or (isMatch and round~=context.round) then
            leaveRound()
            match=isMatch
            round=isMatch and context.round or "Lobby"
            if match then state.mode="active" subscribe() end
        end
        state.round=round or "Lobby"
        if match then activateOne() end
        runtime.interval=not match and 0.45 or round=="RedLightGreenLight" and 1/30 or 1/40
        -- All gameplay subsystems stay idle in the lobby, including ESP creation.
        if not match then
            if now-lastPublish>=1.5 then
                lastPublish=now host.publish("active","Waiting for the next round · no lobby scanning")
            end
            return
        end
        if not hadOwnedInputs then sender:tick() end
        local lightRound=context.round=="RedLightGreenLight"
        state.lightweightRound=lightRound
        local interactionBlocked=host.menuOpen or not sender.focused or UserInput:GetFocusedTextBox()~=nil
        if interactionBlocked then
            if not state.inputPaused then state:pauseInput() end
        else
            state.inputPaused=false
            sender.paused=false
            -- Fast native checks take priority; lower-priority work is shed when
            -- this tick has already spent the configured CPU budget.
            if not lightRound and config.qte and now-lastQte>=1/40 then
                lastQte=now
                call("qte",qte.poll,qte,context,true)
            elseif not config.qte and qte.busy then
                -- A player can disable QTE assistance mid-round. Do not leave
                -- a stale "busy" flag suppressing all other enabled helpers.
                qte.busy=false
                qte:bind(nil)
                sender:releaseOwner("qte")
            end
            if context.round=="Dalgona" then
                if now-lastCookie>=1/30 and budgetAvailable() then
                    lastCookie=now
                    call("cookie",cookie.step,cookie,context,config.cookie,false,qte.busy)
                end
            end
            -- The recovery prompt can be active across rounds. No need to scan
            -- Tug/Pentathlon/Jump indexes during Red Light unless it is visible.
            local recoveryGUI=config.recovery and U.find(context.pg,"LunchboxRecoveryCheck")
            local needsChecks=(
               context.round=="TugOfWar" and config.tug
               or context.round=="Pentathlon" and (config.pentathlon or config.ddakjiGuide)
               or context.round=="JumpRope" and config.balance)
              or recoveryGUI and U.visible(recoveryGUI,context.pg)
            if needsChecks and now-lastChecks>=1/30 and budgetAvailable() then
                lastChecks=now
                call("checks",checks.step,checks,context,config,qte.busy,false)
            end
            local needsAssists=assists.braking or context.round=="RedLightGreenLight" and config.redlight
               or context.round=="Dalgona" and config.breathing
               or context.round=="JumpRope" and (config.balance or config.jump)
            if needsAssists and now-lastAssist>=1/30 and budgetAvailable() then
                lastAssist=now
                call("assists",assists.step,assists,context,config,qte.busy,cookie,checks)
            end
        end
        local shouldPrepare=not lightRound and (
           context.round=="Mingle" and config.mingle or
           context.round=="HideAndSeek" and config.hns or
           context.round=="GlassBridge" and config.overlays and config.glass>0)
        if not interactionBlocked and shouldPrepare and now-lastPrepare>=0.55 and budgetAvailable() then
            lastPrepare=now
            call("prepare",function()
                if context.round=="GlassBridge" then glass:prepare(context,config)
                else navigation:prepare(context,config) end
            end)
        end
        if not interactionBlocked and not lightRound and now-lastIndex>=0.04 and now>=pauseUntil and budgetAvailable() then
            lastIndex=now call("index",indexWork)
        end
        if not interactionBlocked and now-lastWorld>=0.85 and now>=pauseUntil and budgetAvailable() then
            lastWorld=now
            local r=context.round
            if r=="Mingle" and config.mingle or r=="HideAndSeek" and config.hns then
                call("world",function() navigation:update(context,config) end)
            elseif r=="GlassBridge" and config.overlays and config.glass>0 then
                call("world",function() glass:update(context,config) end)
            elseif config.threats and (
                r=="LightsOut" or r=="Dinner" or r=="HideAndSeek" or
                r=="SkySquidGame" or r=="SquidGame" or r=="Rebel") then
                call("world",function() navigation:update(context,config) end)
            end
            local relevantVisuals=config.players>0 or
                r=="GlassBridge" and config.glass>0 or
                r=="Mingle" and config.mingle or
                r=="HideAndSeek" and config.hns
            if config.overlays and relevantVisuals then
                if budgetAvailable() then call("visuals",visualWork) end
            else dropVisuals() end
        end
        if now-lastCamera>=1 and budgetAvailable() then
            lastCamera=now call("camera",cameraWork)
        end
        local cycleCost=os.clock()-cycleStarted
        state.maxCycleMs=math.max(state.maxCycleMs,cycleCost*1000)
        if cycleCost>cycleBudget then state.slowCycles+=1 end
        if now-lastPublish>=1 then
            lastPublish=now
            state.mode=now<pauseUntil and "recovering" or "active"
            -- The compact match HUD should say what matters now, not only report
            -- a frame time. All cues come from observed client state and are hints,
            -- never declarations of a server-accepted result.
            local hint="Monitoring native round state"
            if qte.busy then hint="QTE · "..tostring(qte.status or "Reading the prompt")
            elseif context.round=="Dalgona" then
                hint=tostring(cookie.status or "Reading cookie").." · "..tostring(assists.status.breathing or "Fear status unknown")
            elseif context.round=="TugOfWar" then hint=tostring(checks.status.tug or "Watching native checks")
            elseif context.round=="Pentathlon" then hint=tostring(checks.status.pentathlon or "Watching minigame")
            elseif context.round=="JumpRope" then hint=tostring(assists.status.balance or "Watching rope balance")
            elseif context.round=="GlassBridge" then hint=tostring(glass.status or "Classifying replicated panels")
            elseif context.round=="Mingle" then hint=tostring(navigation.status.mingle or "Reading room occupancy")
            elseif context.round=="HideAndSeek" then hint=tostring(navigation.status.hns or "Reading live doors")
            elseif context.round=="RedLightGreenLight" then hint=tostring(assists.status.redlight or "Read the traffic light") end
            if navigation.threat and context.root then
                local d=math.floor(navigation.threat.distance+0.5)
                if context.round~="Dalgona" and context.round~="GlassBridge" then
                    hint=("Nearby threat %d studs · %s"):format(d,hint)
                end
            end
            host.publish(now<pauseUntil and "recovering" or "active",
                (tostring(context.round).." · "..hint):sub(1,112))
        end
    end
    runtime=Runtime.new(cycle,function()
        state.errors.runtime=(state.errors.runtime or 0)+1
        state.mode="recovering"
        state:pauseInput()
        if recorder and recorder.checkpoint then recorder.checkpoint("Runtime","cycle","error") end
    end,function()
        sender.paused=true
        state.mode="recovering"
        state.stalledAdapter=state.activeAdapter
        pauseUntil=math.max(pauseUntil,os.clock()+2)
    end)
    on(Run.Heartbeat,function(dt) runtime:step(dt) end)
    -- Public in-memory diagnostics; no network or disk transport.
    function state:diagnostics()
        local held=0
        for _ in pairs(sender.held) do held+=1 end
        local function clean(text)
            if type(text)~="string" then return "Waiting" end
            return text:sub(1,115)
        end
        return {
            status=self.mode,round=self.round,maxFrameMs=self.maxFrameMs,
            maxCycleMs=self.maxCycleMs,slowCycles=self.slowCycles,
            peakAdapterMs=self.peakAdapterMs,lastCostMs=self.lastCost,
            errors=self.errors,quarantined=self.quarantined,
            adapterProfile=adapterProfile,
            adapters=table.clone(loadedAdapters),adapterFailures=table.clone(adapterErrors),
            runtime=runtime:diagnostics(),activeAdapter=self.activeAdapter,
            stalledAdapter=self.stalledAdapter,
            lightweightRound=self.lightweightRound==true,
            lastAdapterFailure=self.lastAdapterFailure,
            events=self.counts,ticks=self.tickCount,input=held.." held key(s)",
            qte={status=clean(qte.status),detected=qte.inputs,passes=qte.passes,
                 failures=qte.failures,busy=qte.busy==true},
            cookie={status=clean(cookie.status),completed=cookie.completed},
            checks={tug=clean(checks.status.tug),recovery=clean(checks.status.recovery),
                    pentathlon=clean(checks.status.pentathlon),ddakji=clean(checks.status.ddakjiGuide)},
            assists={breathing=clean(assists.status.breathing),balance=clean(assists.status.balance),
                     jump=clean(assists.status.jump),redlight=clean(assists.status.redlight)},
            navigation={mingle=clean(navigation.status.mingle),hns=clean(navigation.status.hns),
                        map=clean(navigation.mapName),threat=navigation.threat and
                        math.floor(navigation.threat.distance+0.5) or nil},
            glass={status=clean(glass.status),nextVerified=glass.nextPart~=nil},
            world={visuals=visuals~=nil,playerLimit=visuals and visuals.limit or 0,
                   cookieIndex=cookie.index.count,hnsIndex=navigation.index.count,
                   glassIndex=glass.index.count}
        }
    end
    host.publish("active","Helpers activated · waiting for current round")
    return state
end
return Engine

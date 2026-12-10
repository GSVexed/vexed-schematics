local Engine={}
local QTE_ROUND={Brawl=true,Fight=true,LightsOut=true,Dinner=true,Rebel=true,SquidGame=true,SkySquidGame=true,Dalgona=true}
local OWNER_MODULE={qte="QTE",cookie="Cookie",tug="Tug",balance="Jump",jump="Jump"}
function Engine.start(host)
    local World=game:GetService("Workspace")
    local Rep=game:GetService("ReplicatedStorage")
    local Players=game:GetService("Players")
    local Run=game:GetService("RunService")
    local Input=game:GetService("UserInputService")
    local Http=game:GetService("HttpService")
    local player=Players.LocalPlayer
    local state={running=true,round="Lobby",mode="idle",events={},failures={},quarantined={},generation=0,maxFrameMs=0,maxCycleMs=0,slowCycles=0}
    local engineScope=Scope.new("engine",1)
    local context=Context.new(World,Players,player,Http)
    local sender=Sender.new(type(getgenv)=="function" and getgenv() or _G,Input,game,nil)
    local active={} local roundScope local runtime local focused=true
    local pending={} local subscribed=U.weak()
    local suspendWorldUntil=0 local pauseAllUntil=0
    local last={qte=-10,cookie=-10,tug=-10,jump=-10,prepare=-10,index=-10,world=-10,visual=-10,subscribe=-10,publish=-10}
    local budgets={QTE=0.012,Cookie=0.015,Tug=0.010,Jump=0.012,Glass=0.007,HNS=0.007,Visuals=0.007}
    local telemetry={}
    function telemetry:record(module,event,details)
        local row={module=module,event=event,at=os.clock(),details=details}
        state.events[#state.events+1]=row
        while #state.events>16 do table.remove(state.events,1) end
    end
    function telemetry:nativeFailure(failure)
        state.lastNativeFailure=failure
    end
    sender.telemetry=telemetry
    local function moduleEnabled(name)
        return active[name]~=nil and not state.quarantined[name]
    end
    sender.permitted=function(owner)
        local name=OWNER_MODULE[owner]
        return state.running and host.alive and host.settings.autoRun and focused and not host.menuOpen and os.clock()>=pauseAllUntil
            and context:isMatch() and context.alive and context.participant~=false and (not name or moduleEnabled(name))
    end
    local function releaseInputs()
        for _,owner in ipairs({"qte","cookie","tug","balance","jump"}) do sender:releaseOwner(owner) end
    end
    local function destroyRound()
        releaseInputs()
        if roundScope then roundScope:Destroy() roundScope=nil end
        active={} pending={} subscribed=U.weak() state.quarantined={} state.failures={}
        state.mode="idle"
    end
    local function own(name,value)
        if not value then return nil end
        active[name]=value
        roundScope:add(value,function(object) object:Destroy() end)
        return value
    end
    local function call(name,method,...)
        if not state.running or state.quarantined[name] or type(method)~="function" then return false end
        local started=os.clock()
        local previous=state.activeAdapter
        state.activeAdapter=name
        local ok,result=xpcall(method,function(err) return debug.traceback(tostring(err),2):sub(1,1400) end,...)
        local elapsed=os.clock()-started
        state.activeAdapter=previous
        state.maxCycleMs=math.max(state.maxCycleMs,elapsed*1000)
        if elapsed>(budgets[name] or 0.010) then
            state.failures[name]=(state.failures[name] or 0)+1
            if state.failures[name]>=3 then
                state.quarantined[name]="budget"
                local object=active[name]
                if object then pcall(object.Destroy,object) active[name]=nil end
                releaseInputs()
                telemetry:record("scheduler","module_quarantined",{name=name,reason="budget"})
            end
        else
            state.failures[name]=math.max(0,(state.failures[name] or 0)-1)
        end
        if not ok then
            state.lastAdapterFailure=name state.lastAdapterFailureAt=os.clock() state.lastAdapterError=tostring(result):sub(1,1400)
            state.quarantined[name]="error"
            local object=active[name]
            if object then pcall(object.Destroy,object) active[name]=nil end
            releaseInputs()
            telemetry:record("scheduler","module_quarantined",{name=name,reason="error"})
            return false
        end
        return true,result
    end
    local function handlePacket(name,packet)
        if type(packet)~="table" or not roundScope or not roundScope.alive then return end
        if name=="JumpRopeRating" then
            pending.balance={at=os.clock(),packet={Action=packet.Action,Success=packet.Success}}
        elseif name=="Effects" or name=="EffectsUnreliable" then
            if typeof(packet.Rope)=="Instance" then pending.rope={at=os.clock(),packet={Rope=packet.Rope}} end
            if packet.EffectName=="GlassShatter" then pending.glass={at=os.clock(),packet={EffectName=packet.EffectName,GlassPart=packet.GlassPart}} end
        end
    end
    local function subscribe()
        if not roundScope or not roundScope.alive then return end
        for _,root in ipairs({U.find(Rep,"Remotes"),U.find(player.Character,"Remotes")}) do
            for _,name in ipairs({"Effects","EffectsUnreliable","JumpRopeRating"}) do
                local remote=U.find(root,name)
                if remote and not subscribed[remote] then
                    local signal=U.get(remote,"OnClientEvent")
                    if signal then
                        subscribed[remote]=roundScope:connect(signal,function(packet) handlePacket(name,packet) end)
                    end
                end
            end
        end
    end
    local function enterRound(round)
        destroyRound()
        if not context:isMatch() then state.round="Lobby" return end
        state.generation+=1 state.round=round state.mode="active"
        roundScope=Scope.new(round,state.generation)
        if host.settings.qte and QTE_ROUND[round] then own("QTE",QTE.new(sender,telemetry)) end
        if round=="Dalgona" and host.settings.cookie then own("Cookie",Cookie.new(World,game:GetService("GuiService"),sender,telemetry)) end
        if round=="TugOfWar" and host.settings.tug then own("Tug",Tug.new(sender,telemetry)) end
        if round=="JumpRope" and (host.settings.balance or host.settings.jump) then own("Jump",Jump.new(sender,telemetry)) end
        if round=="GlassBridge" and host.settings.glass then
            own("Glass",Glass.new(World)) own("Visuals",Visuals.new(World))
        elseif round=="HideAndSeek" and host.settings.hns then
            own("HNS",HNS.new(World)) own("Visuals",Visuals.new(World))
        end
        subscribe()
        host.publish("active",round.." · round scope ready")
    end
    local function processFeedback()
        local now=os.clock()
        if pending.balance then
            local row=pending.balance pending.balance=nil
            if now-row.at<=2 and moduleEnabled("Jump") then call("Jump",active.Jump.feedback,active.Jump,row.packet) end
        end
        if pending.rope then
            local row=pending.rope pending.rope=nil
            if now-row.at<=2 and moduleEnabled("Jump") then call("Jump",active.Jump.effect,active.Jump,row.packet) end
        end
        if pending.glass then
            local row=pending.glass pending.glass=nil
            if now-row.at<=2 and moduleEnabled("Glass") then call("Glass",active.Glass.effect,active.Glass,row.packet) end
        end
    end
    local function wantedRound(round)
        return host.settings.qte and QTE_ROUND[round] or round=="Dalgona" and host.settings.cookie
            or round=="TugOfWar" and host.settings.tug or round=="JumpRope" and (host.settings.balance or host.settings.jump)
            or round=="GlassBridge" and host.settings.glass or round=="HideAndSeek" and host.settings.hns
    end
    local revision=host.settingsRevision
    local character=player.Character
    local function cycle(dt)
        if not state.running or not host.alive then return end
        local cycleStarted=os.clock() local now=cycleStarted
        if type(dt)=="number" and dt>0 then
            state.maxFrameMs=math.max(state.maxFrameMs,dt*1000)
            if dt>0.15 then suspendWorldUntil=math.max(suspendWorldUntil,now+8) end
            if dt>0.35 then pauseAllUntil=math.max(pauseAllUntil,now+2) releaseInputs() end
        end
        context:poll()
        if not context:isMatch() then
            host.publish("idle","Round ended · gameplay runtime unloaded")
            state:stop()
            return
        end
        local round=context:isMatch() and context.round or "Lobby"
        if not wantedRound(round) then
            host.publish("idle",round.." · no selected helper · runtime unloaded")
            state:stop()
            return
        end
        if round~=state.round or player.Character~=character or revision~=host.settingsRevision then
            revision=host.settingsRevision character=player.Character enterRound(round)
        end
        runtime.interval=context:isMatch() and 1/40 or 0.20
        sender.paused=host.menuOpen or not focused or os.clock()<pauseAllUntil
        if sender.paused then releaseInputs() else sender:tick() end
        if not context:isMatch() then
            if now-last.publish>=1.5 then last.publish=now host.publish("idle","Waiting for a selected round · no world scanning") end
            return
        end
        if now-last.subscribe>=0.75 then last.subscribe=now subscribe() end
        processFeedback()
        local budget=function() return os.clock()-cycleStarted<0.0025 end
        local qteBusy=false
        if moduleEnabled("QTE") and now-last.qte>=1/40 and not sender.paused then
            last.qte=now local _,busy=call("QTE",active.QTE.poll,active.QTE,context,true) qteBusy=busy==true
        end
        if moduleEnabled("Cookie") and now-last.cookie>=1/30 and not sender.paused and budget() then
            last.cookie=now call("Cookie",active.Cookie.step,active.Cookie,context,true,host.menuOpen,qteBusy)
        end
        if moduleEnabled("Tug") and now-last.tug>=1/30 and not sender.paused and budget() then
            last.tug=now call("Tug",active.Tug.step,active.Tug,context)
        end
        if moduleEnabled("Jump") and now-last.jump>=1/30 and not sender.paused and budget() then
            last.jump=now call("Jump",active.Jump.step,active.Jump,context,host.settings)
        end
        local worldSuspended=now<suspendWorldUntil
        if moduleEnabled("Visuals") then active.Visuals:suspend(worldSuspended) end
        if not worldSuspended and now-last.prepare>=0.75 and budget() then
            last.prepare=now
            if moduleEnabled("Glass") then call("Glass",active.Glass.prepare,active.Glass,context)
            elseif moduleEnabled("HNS") then call("HNS",active.HNS.prepare,active.HNS,context) end
        end
        if not worldSuspended and now-last.index>=0.05 and budget() then
            last.index=now
            if moduleEnabled("Glass") then active.Glass.index:step(24,0.00018)
            elseif moduleEnabled("HNS") then active.HNS.index:step(24,0.00018) end
        end
        if not worldSuspended and now-last.world>=0.40 and budget() then
            last.world=now
            if moduleEnabled("Glass") then call("Glass",active.Glass.update,active.Glass,context)
            elseif moduleEnabled("HNS") then call("HNS",active.HNS.update,active.HNS,context,host.settings) end
        end
        if not worldSuspended and now-last.visual>=0.40 and budget() and moduleEnabled("Visuals") then
            last.visual=now
            if moduleEnabled("Glass") then call("Visuals",active.Visuals.updateGlass,active.Visuals,context,active.Glass)
            elseif moduleEnabled("HNS") then call("Visuals",active.Visuals.updateHNS,active.Visuals,context,active.HNS,host.settings) end
        end
        local cycleCost=(os.clock()-cycleStarted)*1000
        state.maxCycleMs=math.max(state.maxCycleMs,cycleCost)
        if cycleCost>2.5 then state.slowCycles+=1 end
        if now-last.publish>=1 then
            last.publish=now
            local hint="Monitoring selected round"
            if moduleEnabled("QTE") and active.QTE.busy then hint=active.QTE.status
            elseif moduleEnabled("Cookie") then hint=active.Cookie.status
            elseif moduleEnabled("Tug") then hint=active.Tug.status
            elseif moduleEnabled("Jump") then hint=active.Jump.status
            elseif moduleEnabled("Glass") then hint=active.Glass.status
            elseif moduleEnabled("HNS") then hint=active.HNS.status end
            host.publish(worldSuspended and "recovering" or "active",(state.round.." · "..tostring(hint)):sub(1,120))
        end
    end
    runtime=Runtime.new(cycle,function(reason)
        state.lastAdapterFailure="Runtime" state.lastAdapterFailureAt=os.clock() state.lastAdapterError=tostring(reason):sub(1,1400)
        pauseAllUntil=os.clock()+4 releaseInputs() state.mode="recovering"
    end,function()
        pauseAllUntil=os.clock()+2 suspendWorldUntil=os.clock()+8 releaseInputs() state.mode="recovering"
    end)
    engineScope:connect(Run.Heartbeat,function(dt) runtime:step(dt) end)
    engineScope:connect(Input.InputBegan,function(event)
        if moduleEnabled("Cookie") then sender:observe(event,"begin") end
    end)
    engineScope:connect(Input.InputChanged,function(event)
        if moduleEnabled("Cookie") then sender:observe(event,"change") end
    end)
    engineScope:connect(Input.InputEnded,function(event)
        if moduleEnabled("Cookie") then sender:observe(event,"end") end
    end)
    engineScope:connect(Input.WindowFocusReleased,function()
        focused=false sender:setFocused(false) releaseInputs()
        if moduleEnabled("Cookie") then active.Cookie:stop("Window unfocused") end
    end)
    engineScope:connect(Input.WindowFocused,function() focused=true sender:setFocused(true) end)
    function state:pauseInput()
        sender.paused=true pauseAllUntil=math.max(pauseAllUntil,os.clock()+0.25) releaseInputs()
    end
    function state:stop()
        if not self.running then return end
        self.running=false runtime:stop() destroyRound() sender:Destroy() engineScope:Destroy()
        if host.engine==self then host.engine=nil end
    end
    function state:diagnostics()
        local adapters={}
        for name in pairs(active) do adapters[string.lower(name)]=true end
        return {status=self.mode,round=self.round,activeAdapter=self.activeAdapter or "idle",adapters=adapters,quarantined=self.quarantined,
            runtime=runtime:diagnostics(),maxFrameMs=self.maxFrameMs,maxCycleMs=self.maxCycleMs,slowCycles=self.slowCycles,
            lastAdapterFailure=self.lastAdapterFailure,lastAdapterFailureAt=self.lastAdapterFailureAt,lastAdapterError=self.lastAdapterError,
            lastNativeFailure=self.lastNativeFailure}
    end
    context:poll() enterRound(context:isMatch() and context.round or "Lobby")
    return state
end
return Engine

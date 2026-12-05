-- Bounded console transport. All durable writes belong to the independent PC recorder.
local Recorder={}
Recorder.__index=Recorder
local PREFIX="[VEXED INK FLIGHT] "
local ROUNDS={RedLightGreenLight=true,Dalgona=true,LightsOut=true,Dinner=true,TugOfWar=true,Mingle=true,HideAndSeek=true,
    GlassBridge=true,JumpRope=true,Pentathlon=true,SquidGame=true,SkySquidGame=true,Rebel=true}
function Recorder.new(env,http,state,telemetry,performance)
    return setmetatable({env=env,http=http,state=state,telemetry=telemetry,performance=performance,nextSend=-1,
        ackedSequence=0,ackedRevision=-1,lastAck=-1,lastBoundary=-10,serial=0,session=state.sessionId},Recorder)
end
function Recorder:emit(packet)
    if self.emitting then return false end self.emitting=true
    packet.schema="VEXED_INK_FLIGHT_V1" packet.universe=7008097940 packet.version=self.state.version
    packet.session=self.session packet.clock=os.clock() packet.at=os.time()
    local ok=pcall(function()
        local bytes=self.http:JSONEncode(packet)
        if #bytes>65536 then error("Recorder packet exceeded its bound") end
        (self.env.print or print)(PREFIX..bytes)
    end)
    self.emitting=false
    if not ok then self.nextSend=os.clock()+30 self.state.preferencesStatus="Autosave transport unavailable · retrying later" end
    return ok
end
function Recorder:send(force,reason)
    local now=os.clock()
    if self.closed or self.emitting or (reason~="unload" and reason~="teleport" and now<(force and (self.lastSend or -10)+0.5 or self.nextSend)) then return false end
    self.lastSend=now self.nextSend=now+5
    local h,t=self.state,self.telemetry
    local settings={}
    for key,value in pairs(h.settings) do if type(value)=="boolean" or U.finite(value) then settings[key]=value end end
    local packet={kind="checkpoint",reason=reason or "automatic",settings=settings,revision=h.preferencesRevision or 0,
        ready=h.preferencesReady==true,diagnostics=h.settings.diagnostics==true,running=h.running==true,
        latestSequence=t.sequence,sequence=self.ackedSequence,events={},metrics={},adapters={},active={}}
    if packet.diagnostics then
        local context=h.context
        packet.round=context and (context.round=="" and "Lobby" or ROUNDS[context.round] and context.round or "Unknown") or "Starting"
        packet.focused=h.sender and h.sender.focused==true packet.menu=h.ui and h.ui.open==true
        local rows=t.rows
        if #rows>0 then packet.oldestSequence=rows[1].n end
        for _,row in ipairs(rows) do
            if row.n>self.ackedSequence and #packet.events<64 then packet.events[#packet.events+1]=table.clone(row) packet.sequence=row.n end
        end
        for key,value in pairs(self.performance.current) do if U.finite(value) then packet.metrics[key]=value end end
        packet.metrics.frameAge=self.performance.lastFrame and math.max(0,now-self.performance.lastFrame) or 0
        local count=0
        for name,row in pairs(self.performance.adapters) do
            if count>=24 then break end count+=1
            packet.adapters[name]={calls=row.n,maxMs=row.max*1000,totalMs=row.total*1000}
        end
        for name,since in pairs(h.activeFeatures or {}) do
            if now-since>=0.05 then packet.active[name]=math.min(86400,now-since) end
        end
    end
    return self:emit(packet)
end
function Recorder:ack(session,revision,sequence,saved)
    if self.closed or session~=self.session then return false end
    self.lastAck=os.clock()
    if U.finite(sequence) then self.ackedSequence=math.max(self.ackedSequence,math.min(math.floor(sequence),self.telemetry.sequence)) end
    if saved==true and U.finite(revision) and revision==(self.state.preferencesRevision or 0) then
        self.ackedRevision=revision self.state.preferencesSaved=true self.state.preferencesReady=true
        self.state.preferencesStatus="Preferences autosaved on PC"
    elseif saved==false then self.state.preferencesStatus="PC save failed · recording the error outside Roblox" end
    self.telemetry.storage="Autosaved on PC"
    return true
end
function Recorder:beginBoundary(call)
    if not self.telemetry.enabled then return nil end
    self.serial+=1
    local row={serial=self.serial,call=call,started=os.clock()}
    if os.clock()-self.lastBoundary>=1 then
        self.lastBoundary=os.clock() row.sent=self:emit({kind="boundary",phase="begin",call=call,serial=row.serial})
    end
    return row
end
function Recorder:endBoundary(row,ok)
    if not row then return end
    local elapsed=os.clock()-row.started
    if row.sent or elapsed>=0.1 then self:emit({kind="boundary",phase="end",call=row.call,serial=row.serial,ok=ok==true,durationMs=elapsed*1000}) end
end
return Recorder

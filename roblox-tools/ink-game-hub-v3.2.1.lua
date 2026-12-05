-- Vexed Ink hub v3.2.1; one compilation and no cached-core file writes.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId~=7008097940 then return end
local bootEnv=type(getgenv)=="function" and getgenv() or _G
local existing=bootEnv.VEXED_INK_HUB
if type(existing)=="table" and existing.running and existing.version=="3.2.1" then
    if existing.ui then existing.ui:SetOpen(true) end
    return existing
end
local U=(function()
local U={}
function U.get(object,key)
    if not object then return nil end
    local ok,value=pcall(function() return object[key] end)
    if ok then return value end
    return nil
end
function U.find(object,name,recursive)
    return object and object:FindFirstChild(name,recursive==true) or nil
end
function U.path(object,...)
    for _,name in ipairs({...}) do object=U.find(object,name) if not object then return nil end end
    return object
end
function U.visible(object,root)
    if not object or not object.Parent then return false end
    local node=object
    while node and node~=root do
        if node:IsA("GuiObject") and not node.Visible then return false end
        if node:IsA("LayerCollector") and not node.Enabled then return false end
        if node:IsA("CanvasGroup") and node.GroupTransparency>=0.99 then return false end
        node=node.Parent
    end
    return node==root
end
function U.weak() return setmetatable({}, {__mode="k"}) end
function U.finite(v) return type(v)=="number" and v==v and v>-math.huge and v<math.huge end
function U.children(root) return root and root:GetChildren() or {} end
function U.descendants(root,limit)
    local out,queue,cursor={},{root},1
    while queue[cursor] and #out<(limit or 4096) do
        local object=queue[cursor] cursor+=1
        for _,child in ipairs(object:GetChildren()) do
            out[#out+1]=child queue[#queue+1]=child
            if #out>=(limit or 4096) then break end
        end
    end
    return out
end
function U.part(object)
    if not object then return nil end
    if object:IsA("BasePart") then return object end
    return U.get(object,"PrimaryPart") or object:FindFirstChildWhichIsA("BasePart",true)
end
function U.number(text)
    if type(text)=="number" then return text end
    return type(text)=="string" and tonumber(text:match("%-?%d+%.?%d*")) or nil
end
function U.guiX(object)
    local pos,size=U.get(object,"AbsolutePosition"),U.get(object,"AbsoluteSize")
    return pos and size and pos.X+size.X/2 or nil
end
function U.key(text)
    if type(text)~="string" then return nil end
    local clean=text:gsub("<.->",""):upper()
    local token=clean:match("^%s*([A-Z0-9]+)%s*$") or clean:match("^%s*PRESS%s+%[?([A-Z0-9]+)%]?%s*!?%s*$") or clean:match("^%s*%[([A-Z0-9]+)%]%s*$")
    local alias=({["1"]="One",["2"]="Two",["3"]="Three",["4"]="Four",SPACE="Space",SPACEBAR="Space",
        BUTTONX="ButtonX",BUTTONY="ButtonY",BUTTONB="ButtonB",BUTTONA="ButtonA"})[token]
    if alias then return alias end
    return ({Q=true,E=true,R=true,F=true,G=true,A=true,D=true,W=true,S=true,X=true,Y=true,B=true})[token] and token or nil
end
function U.set(object,key,value)
    if object[key]~=value then object[key]=value return true end
    return false
end
return U

end)()
local Logic=(function()
local Logic={}
local healthColours={Color3.fromRGB(164,215,166),Color3.fromRGB(237,195,111),Color3.fromRGB(232,125,119)}
function Logic.angleError(angle,goal) return (angle-goal+180)%360-180 end
function Logic.angleHit(angle,goal,margin)
    return U.finite(angle) and U.finite(goal) and math.abs(Logic.angleError(angle,goal))<=margin
end
function Logic.inWindow(ratio,lower,upper)
    if not U.finite(ratio) or not U.finite(lower) or not U.finite(upper) or lower>=upper then return false end
    return ratio>=lower+(upper-lower)*0.12 and ratio<upper-(upper-lower)*0.04
end
function Logic.ringDuration(samples,started)
    if #samples<2 then return nil end
    local first,last=samples[1],samples[#samples]
    local dt=last.t-first.t
    if dt<0.008 or first.size<=last.size or last.size<0 then return nil end
    local slope=(last.size-first.size)/dt
    local duration=(last.t-started)-last.size/slope
    if not U.finite(duration) or duration<0.15 or duration>120 then return nil end
    local tolerance=math.max(first.size*0.012,0.00001)
    for _,sample in ipairs(samples) do
        if math.abs(sample.size-(first.size+slope*(sample.t-first.t)))>tolerance then return nil end
    end
    return duration
end
function Logic.roomScore(room,required,timeLeft,speed)
    if not room or not U.finite(required) or required<1 or not room.distance then return nil end
    if room.blocked then return nil end
    local eta=room.distance/math.max(1,speed or 16)+0.8
    if timeLeft and eta>=timeLeft then return nil end
    local count=room.count or 0
    local after=count+(room.localInside and 0 or 1)
    if after>required then return nil end
    local missing=required-after
    return 100-missing*17-room.distance*0.22-(room.doorKnown and 0 or 4),eta
end
function Logic.nearest(points,position,used)
    local best,distance
    for i,point in ipairs(points) do
        if not used or not used[i] then
            local d=(point-position).Magnitude
            if not distance or d<distance then best,distance=i,d end
        end
    end
    return best,distance
end
function Logic.health(health,maximum)
    local p=(tonumber(health) or 0)/math.max(1,tonumber(maximum) or 100)
    if p>0.65 then return healthColours[1] end
    if p>0.3 then return healthColours[2] end
    return healthColours[3]
end
function Logic.balanceKey(position,velocity)
    if not U.finite(position) or not U.finite(velocity) then return nil end
    local desired=math.clamp((0.5-position)*3,-0.6,0.6)
    local error=desired-velocity
    if error>0.18 then return "D" end
    if error< -0.2 then return "A" end
    return nil
end
return Logic

end)()
local Index=(function()
-- A live, bounded index. Tree walks resume across frames; settled trees are never re-walked.
local Index={}
Index.__index=Index
function Index.new(predicate,capacity)
    return setmetatable({predicate=predicate,capacity=capacity or 512,roots={},rootSet={},connections={},items={},order={},count=0,
        visited=U.weak(),pending={},queued=U.weak(),first=1,last=0,stack={},work=0,totalWork=0,maxWork=0,generation=0,complete=true},Index)
end
function Index:contains(object)
    local node=object
    while node do if self.rootSet[node] then return true end node=node.Parent end
    return false
end
function Index:remove(object)
    if self.items[object] then self.items[object]=nil self.count-=1 self.complete=false self.revision=(self.revision or 0)+1 end
    self.visited[object]=nil
end
function Index:inspect(object)
    if not self.items[object] and self.predicate(object) then
        if self.count>=self.capacity then self.capped=true return end
        self.items[object]=true self.count+=1 self.order[#self.order+1]=object self.revision=(self.revision or 0)+1
    end
end
function Index:enqueue(object)
    if self.queued[object] or self.visited[object] then return end
    if self.last-self.first>=4096 then self.rescan=true return end
    self.last+=1 self.pending[self.last]=object self.queued[object]=true self.complete=false
end
function Index:setRoots(roots)
    local same=#roots==#self.roots
    if same then for i,root in ipairs(roots) do if root~=self.roots[i] then same=false break end end end
    if same then return false end
    for _,connection in ipairs(self.connections) do connection:Disconnect() end
    self.connections={} self.roots=table.clone(roots) self.rootSet={}
    self.items={} self.order={} self.count=0 self.visited=U.weak() self.queued=U.weak()
    self.pending={} self.first=1 self.last=0 self.stack={} self.capped=false self.rescan=false self.generation+=1 self.revision=(self.revision or 0)+1 self.compact=nil
    for _,root in ipairs(roots) do
        self.rootSet[root]=true
        self.connections[#self.connections+1]=root.DescendantAdded:Connect(function(object)
            -- Recognize a freshly spawned prompt immediately, without walking its tree here.
            self:inspect(object) self:enqueue(object)
        end)
        self.connections[#self.connections+1]=root.DescendantRemoving:Connect(function(object) self:remove(object) end)
        self:enqueue(root)
    end
    self.complete=#roots==0
    return true
end
function Index:step(maxWork,budget)
    local started=os.clock()
    self.work=0
    while self.work<(maxWork or 64) and (self.work==0 or os.clock()-started<(budget or 0.0005)) do
        local frame=self.stack[#self.stack]
        if not frame then
            local object=self.pending[self.first]
            if not object then break end
            self.pending[self.first]=nil self.first+=1 self.queued[object]=nil
            frame={object=object} self.stack[1]=frame
        end
        self.work+=1
        local object=frame.object
        if not frame.children then
            if self.visited[object] or not self:contains(object) then table.remove(self.stack) continue end
            self.visited[object]=true self:inspect(object)
            frame.children=object:GetChildren() frame.cursor=1
        else
            local child=frame.children[frame.cursor]
            if not child then table.remove(self.stack) continue end
            frame.cursor+=1 self.stack[#self.stack+1]={object=child}
        end
    end
    if self.first>self.last and #self.stack==0 then
        self.pending={} self.first=1 self.last=0
        if self.rescan then
            self.rescan=false self.visited=U.weak()
            for _,root in ipairs(self.roots) do self:enqueue(root) end
        else self.complete=true end
        -- Compaction participates in the same work/time budget as discovery.
        if #self.order>self.count*2+128 and not self.compact then self.compact={source=self.order,cursor=1,out={}} end
        local compact=self.compact
        if compact then
            while compact.source[compact.cursor] and self.work<(maxWork or 64) and os.clock()-started<(budget or 0.0005) do
                local object=compact.source[compact.cursor] compact.cursor+=1 self.work+=1
                if self.items[object] then compact.out[#compact.out+1]=object end
            end
            if not compact.source[compact.cursor] then
                self.order=compact.out self.orderRevision=(self.orderRevision or 0)+1 self.compact=nil
            end
        end
        self.complete=self.first>self.last and #self.stack==0 and not self.compact and not self.rescan
    end
    self.totalWork+=self.work self.maxWork=math.max(self.maxWork,self.work)
    return self.work
end
function Index:Destroy() self:setRoots({}) end
return Index

end)()
local Performance=(function()
-- Bounded frame accounting; severe stalls reduce optional work immediately.
local Performance={}
Performance.__index=Performance
local bins={1/240,1/144,1/90,1/60,1/45,1/30,1/20,1/10,1}
function Performance.new(telemetry)
    return setmetatable({telemetry=telemetry,adapters={},hist=table.create(#bins,0),frames=0,seconds=0,last=os.clock(),
        pressure=0,worstFrame=0,recoveryUntil=0,throttleUntil=0,throttled=false,level=0,
        current={fps=0,p95ms=0,hubMeanMs=0,hubMaxMs=0},skipped=0,stalls=0,unfocused=0},Performance)
end
function Performance:cost(name,seconds)
    local row=self.adapters[name]
    if not row then row={n=0,total=0,max=0} self.adapters[name]=row end
    row.n+=1 row.total+=seconds row.max=math.max(row.max,seconds)
end
function Performance:frame(dt,automatic)
    if not U.finite(dt) or dt<=0 then return end
    local now=os.clock()
    -- Some executor stalls are absent from the engine delta. Keep the wall-clock gap.
    if self.lastFrame then dt=math.max(dt,now-self.lastFrame) end self.lastFrame=now
    self.frames+=1 if self.focused==false then self.unfocused+=1 end self.seconds+=dt self.worstFrame=math.max(self.worstFrame,dt)
    local bucket=#bins
    for i,bound in ipairs(bins) do if dt<=bound+0.000001 then bucket=i break end end
    self.hist[bucket]+=1
    self.pressure=self.pressure*math.exp(-math.min(dt,10)*1.5)+(dt>1/35 and 1 or 0)
    if dt>=0.1 then self.stalls+=1 end
    if automatic then
        if dt>=0.1 then self.recoveryUntil=now+4 self.throttleUntil=now+8 end
        if self.pressure>=2.5 and dt>1/35 then self.throttleUntil=math.max(self.throttleUntil,now+5) end
        self.level=now<self.recoveryUntil and 2 or now<self.throttleUntil and 1 or 0
    else self.level=0 end
    self.throttled=self.level>0
end
function Performance:report(force)
    if not force and os.clock()-self.last<10 then return end
    if self.frames==0 then return end
    local p95,n=0,0
    for i,count in ipairs(self.hist) do
        n+=count
        if n>=self.frames*0.95 then p95=(i==#bins and math.max(bins[i],self.worstFrame) or bins[i])*1000 break end
    end
    local total,maximum=0,0
    for _,row in pairs(self.adapters) do total+=row.total maximum=math.max(maximum,row.max) end
    self.current={fps=self.frames/math.max(self.seconds,0.001),p95ms=p95,hubMeanMs=total/self.frames*1000,hubMaxMs=maximum*1000,
        wallFps=self.frames/math.max(os.clock()-self.last,0.001),stalls=self.stalls}
    self.telemetry:record("performance","frames",{fps=self.current.fps,p95_ms=p95,hub_mean_ms=self.current.hubMeanMs,
        adapter_max_ms=self.current.hubMaxMs,worst_frame_ms=self.worstFrame*1000,slow_frames=self.hist[7]+self.hist[8]+self.hist[9],
        frames=self.frames,unfocused_frames=self.unfocused,focused_end=self.focused~=false,reduced=self.throttled,level=self.level,stalls=self.stalls,wall_fps=self.current.wallFps,background_skips=self.skipped})
    for name,row in pairs(self.adapters) do
        if row.max>=0.001 then self.telemetry:record("performance","adapter",{name=name,mean_ms=row.total/row.n*1000,max_ms=row.max*1000,calls=row.n}) end
    end
    self.last=os.clock() self.frames=0 self.seconds=0 self.worstFrame=0 self.stalls=0 self.unfocused=0
    table.clear(self.hist) for i=1,#bins do self.hist[i]=0 end
    table.clear(self.adapters) self.skipped=0
end
return Performance

end)()
local Glass=(function()
-- Only replicated evidence is classified. An absent flag alone never means safe.
local Glass={}
Glass.__index=Glass
function Glass.new(world)
    local self=setmetatable({world=world,rows={},status="Waiting for Glass Bridge",shattered=U.weak()},Glass)
    self.index=Index.new(function(object)
        return object:IsA("Model") and object.Parent and object.Parent.Name:match("^ClonedPanel%d+$")~=nil
    end,256)
    return self
end
function Glass:effect(packet)
    if type(packet)=="table" and packet.EffectName=="GlassShatter" and typeof(packet.GlassPart)=="Instance" then self.shattered[packet.GlassPart]=true end
end
function Glass:prepare(context,config)
    local holder=context.round=="GlassBridge" and config.glass>0 and U.path(self.world,"GlassBridge","GlassHolder") or nil
    self.index:setRoots(holder and {holder} or {}) self.holder=holder
end
function Glass:update(context,config)
    self.rows={} self.nextPart=nil
    if not self.holder then self.status=config.glass==0 and "Off" or "Waiting for Glass Bridge" return end
    local grouped,ids={},{}
    for model in pairs(self.index.items) do
        if not model.Parent or model.Parent.Parent~=self.holder then continue end
        local row=model.Parent
        local number=tonumber(row.Name:match("^ClonedPanel(%d+)$"))
        local group=grouped[row]
        if not group then group={id=number,tiles={}} grouped[row]=group end
        local part=model.PrimaryPart
        if part then group.tiles[#group.tiles+1]={object=model,part=part,flag=part:GetAttribute("exploitingisevil")==true,
            delayed=part:GetAttribute("DelayedBreaking")==true,killing=part:GetAttribute("ActuallyKilling")==true,
            intact=part.Parent~=nil and part.CanCollide==true and not self.shattered[part]} end
        if number then
            if ids[number]==nil then ids[number]=group elseif ids[number]~=group then ids[number]=false end
        end
    end
    local pity=self.world:GetAttribute("GlassBridgePityEnabled")==true
    local clear,unknown=0,0
    for _,group in pairs(grouped) do
        local tiles=group.tiles
        local modified=pity
        for _,tile in ipairs(tiles) do if tile.delayed then modified=true end end
        local pair=not modified and #tiles==2 and tiles[1].intact and tiles[2].intact and tiles[1].flag~=tiles[2].flag
        for _,tile in ipairs(tiles) do
            if not tile.intact then tile.kind="broken" tile.text="BROKEN"
            elseif modified then
                tile.kind="modified" tile.text=tile.flag and "BREAK FLAG · MODIFIED" or "UNKNOWN · MODIFIED"
            elseif tile.flag then tile.kind="break" tile.text="BREAK FLAG"
            elseif pair then tile.kind="clear" tile.text="CLEAR FLAG" group.clear=tile clear+=1
            else tile.kind="unknown" tile.text="UNKNOWN" unknown+=1 end
            self.rows[#self.rows+1]=tile
        end
    end
    self.status=("%d clear flags · %d unknown · %s"):format(clear,unknown,self.index.complete and "replicated evidence" or "reading bridge")
    if not config.glassGuide or not context.root or not context.humanoid or context.humanoid.FloorMaterial==Enum.Material.Air then return end
    if not self.rayParams then self.rayParams=RaycastParams.new() self.rayParams.FilterType=Enum.RaycastFilterType.Include end
    local modern=pcall(function() self.rayParams.IncludeInstances={self.holder} end)
    if not modern then self.rayParams.FilterDescendantsInstances={self.holder} end
    local result=self.world:Raycast(context.root.Position,Vector3.new(0,-7,0),self.rayParams)
    local part=result and result.Instance
    local model=part and part.Parent
    local standing=model and grouped[model.Parent]
    local nextRow=standing and standing.id and ids[standing.id+1]
    if nextRow and nextRow.clear then
        self.nextPart=nextRow.clear.part nextRow.clear.next=true nextRow.clear.text="NEXT · CLEAR FLAG"
        self.status=("Next row %d · clear flag · watch modifiers"):format(nextRow.id)
    elseif standing and standing.id then self.status=("Next row %d · unverified"):format(standing.id+1) end
end
function Glass:Destroy() self.index:Destroy() self.rows={} end
return Glass

end)()
local Telemetry=(function()
local Telemetry={}
Telemetry.__index=Telemetry
function Telemetry.new(env,http,version,previous)
    local self=setmetatable({env=env,http=http,version=version,rows={},counts={},sequence=0,dirty=false,lastFlush=-10,
        started=os.time(),maxRows=600,enabled=true,segment=1,snapshots={}},Telemetry)
    if type(previous)=="table" and type(previous.rows)=="table" then
        self.started=previous.started or self.started self.sequence=previous.sequence or 0 self.segment=(previous.segment or 0)+1
        for i=math.max(1,#previous.rows-self.maxRows+1),#previous.rows do self.rows[#self.rows+1]=table.clone(previous.rows[i]) end
        for key,value in pairs(previous.counts or {}) do self.counts[key]=value end
        for i=math.max(1,#(previous.snapshots or {})-1),#(previous.snapshots or {}) do self.snapshots[#self.snapshots+1]=previous.snapshots[i] end
        return self
    end

    return self
end
function Telemetry:snapshot(kind,nodes)
    if not self.enabled then return end
    self.snapshots[#self.snapshots+1]={kind=kind,at=os.time(),segment=self.segment,nodes=nodes}
    while #self.snapshots>8 do table.remove(self.snapshots,1) end
    self:record("discovery","layout_saved",{kind=kind,nodes=#nodes})
end
function Telemetry:record(feature,event,detail)
    if not self.enabled then return end
    self.sequence+=1 self.dirty=true
    local key=feature..":"..event
    self.counts[key]=(self.counts[key] or 0)+1
    local row={n=self.sequence,t=math.floor(os.clock()*1000)/1000,at=os.time(),segment=self.segment,feature=feature,event=event}
    if type(detail)=="table" then
        for k,v in pairs(detail) do
            if (type(v)=="number" and U.finite(v)) or type(v)=="boolean" then row[k]=v
            elseif type(v)=="string" then row[k]=v:sub(1,120) end
        end
    end
    self.rows[#self.rows+1]=row
    if #self.rows>self.maxRows then table.remove(self.rows,1) end
end
function Telemetry:flush(force)
    if type(self.export)=="function" then return self.export(force) end
    self.storage="Recorder connection pending"
    return false
end
function Telemetry:beginBoundary(call)
    if self.recorder then return self.recorder:beginBoundary(call) end
end
function Telemetry:endBoundary(row,ok)
    if self.recorder then self.recorder:endBoundary(row,ok) end
end
return Telemetry

end)()
local Recorder=(function()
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

end)()
local Sender=(function()
local Sender={}
Sender.__index=Sender
local VK={Q=81,E=69,R=82,F=70,G=71,A=65,D=68,W=87,S=83,Space=32,One=49,Two=50,Three=51,Four=52}
local PADS={ButtonX=true,ButtonY=true,ButtonA=true,ButtonB=true,ButtonR2=true}
local function dispatch(self,tag,fn,...)
    if self.dispatchBusy then return false end
    self.dispatchBusy=true self.injecting=true
    local boundary=self.telemetry and type(self.telemetry.beginBoundary)=="function" and self.telemetry:beginBoundary(tag)
    local ok=pcall(fn,...)
    if self.telemetry and type(self.telemetry.endBoundary)=="function" then self.telemetry:endBoundary(boundary,ok) end
    self.injecting=false self.dispatchBusy=false
    return ok
end
function Sender.new(env,input,gameObject,telemetry)
    local ok,manager=pcall(function() return gameObject:GetService("VirtualInputManager") end)
    local self=setmetatable({env=env,input=input,game=gameObject,manager=ok and manager or nil,telemetry=telemetry,
        held={},reservations={},blockedUntil={},lastFailure={},running=true,serial=0,mouseOwner=nil,mouseUntil=0,focused=true,focusVerified=false,
        focusProbe=env.isrbxactive or isrbxactive},Sender)
    if type(self.focusProbe)=="function" then
        local success,focused=pcall(self.focusProbe)
        if success and type(focused)=="boolean" then self.focused=focused self.focusVerified=true end
    end
    return self
end
function Sender:reserve(owner,keys,priority,untilTime)
    for _,key in ipairs(keys) do
        local old=self.reservations[key]
        if not old or old.untilTime<os.clock() or old.owner==owner or old.priority<=priority then
            self.reservations[key]={owner=owner,priority=priority,untilTime=untilTime}
        end
    end
end
function Sender:allowed(owner,key)
    if self.dispatchBusy or not self.running or not self.focused or self.input:GetFocusedTextBox() then return false end
    if self.blockedUntil[key] and self.blockedUntil[key]>os.clock() then return false end
    local lock=self.reservations[key]
    return not lock or lock.untilTime<os.clock() or lock.owner==owner
end
function Sender:_event(key,down,backend)
    if down and backend=="native" and not self.focusVerified then return false end
    if key=="Mouse1" or key=="Mouse2" then
        local second=key=="Mouse2"
        if not second then self.expectedButton={down=down,untilTime=os.clock()+0.15} end
        if backend=="virtual" then
            local p=self.input:GetMouseLocation()
            return dispatch(self,"virtual:"..key..(down and ":down" or ":up"),function() self.manager:SendMouseButtonEvent(p.X,p.Y,second and 1 or 0,down,self.game,0) end)
        end
        local press,release
        if second then press=self.env.mouse2press or mouse2press release=self.env.mouse2release or mouse2release
        else press=self.env.mouse1press or mouse1press release=self.env.mouse1release or mouse1release end
        if down and (type(press)~="function" or type(release)~="function") then return false end
        local fn=down and press or release
        return type(fn)=="function" and dispatch(self,"native:"..key..(down and ":down" or ":up"),fn)
    end
    if backend=="virtual" then return dispatch(self,"virtual:"..key..(down and ":down" or ":up"),function() self.manager:SendKeyEvent(down,Enum.KeyCode[key],false,self.game) end) end
    local press,release=self.env.keypress or keypress,self.env.keyrelease or keyrelease
    if down and (type(press)~="function" or type(release)~="function") then return false end
    local fn=down and press or release
    return type(fn)=="function" and VK[key] and dispatch(self,"native:"..key..(down and ":down" or ":up"),fn,VK[key])
end
function Sender:release(key)
    local row=self.held[key]
    if not row then return true end
    local ok=self:_event(key,false,row.backend)
    if ok then
        if row.releasePending and self.telemetry then self.telemetry:record(row.owner,"release_recovered",{key=key,retries=row.retries or 0}) end
        self.held[key]=nil
        if self.lastError=="Input release pending" then
            local pending=false for _,other in pairs(self.held) do if other.releasePending then pending=true end end
            if not pending then self.lastError=nil end
        end
    else
        row.releasePending=true row.retries=(row.retries or 0)+1 row.expires=os.clock()+0.05
        self.lastError="Input release pending"
        if self.telemetry and row.retries==1 then self.telemetry:record(row.owner,"release_failed",{key=key}) end
    end
    return ok==true
end
function Sender:releaseOwner(owner)
    local keys={}
    for key,row in pairs(self.held) do if row.owner==owner then keys[#keys+1]=key end end
    for _,key in ipairs(keys) do self:release(key) end
    if self.mouseOwner==owner then self.mouseOwner=nil end
end
function Sender:down(owner,key,lease)
    if not self:allowed(owner,key) or not (VK[key] or PADS[key] or key=="Mouse1" or key=="Mouse2") then return false end
    local old=self.held[key]
    if old then
        if old.owner~=owner or old.releasePending then return false end
        old.expires=os.clock()+(lease or 0.12) return true
    end
    if key=="Mouse1" or key=="Mouse2" then
        local button=key=="Mouse2" and Enum.UserInputType.MouseButton2 or Enum.UserInputType.MouseButton1
        if self.input:IsMouseButtonPressed(button) then return false end
    elseif self.input:IsKeyDown(Enum.KeyCode[key]) then return false end
    local backend=self.manager and "virtual" or "native"
    local ok=self:_event(key,true,backend)
    if not ok and backend=="virtual" and (VK[key] or key=="Mouse1" or key=="Mouse2") then backend="native" ok=self:_event(key,true,backend) end
    if not ok then
        self.lastError="Input backend unavailable" self.blockedUntil[key]=os.clock()+0.15
        if self.telemetry and os.clock()-(self.lastFailure[owner] or -10)>2 then
            self.lastFailure[owner]=os.clock() self.telemetry:record(owner,"input_unavailable",{key=key})
        end
        return false
    end
    self.serial+=1
    self.held[key]={owner=owner,backend=backend,expires=os.clock()+(lease or 0.12),serial=self.serial}
    self.lastError=nil
    return true
end
function Sender:pulse(owner,key)
    if self.held[key] then return false end
    if not self:down(owner,key,0.035) then return false end
    local serial=self.held[key].serial
    task.delay(0.035,function()
        local row=self.held[key]
        if row and row.serial==serial then self:release(key) end
    end)
    return true
end
function Sender:observe(event,phase)
    if self.injecting then return end
    local now=os.clock()
    if event.UserInputType==Enum.UserInputType.MouseMovement then
        local expected=self.expectedPointer
        local p=event.Position
        if expected and p and now<=expected.untilTime and math.abs(p.X-expected.x)<=3 and math.abs(p.Y-expected.y)<=3 then return end
    elseif event.UserInputType==Enum.UserInputType.MouseButton1 then
        local expected=self.expectedButton
        if expected and now<=expected.untilTime and expected.down==(phase=="begin") then self.expectedButton=nil return end
        if phase~="begin" then return end
    else return end
    self.pointerPauseUntil=now+0.4 self.manualPointer=true
    if self.held.Mouse1 then self:release("Mouse1") end
    self.mouseOwner=nil
end
function Sender:move(owner,x,y)
    local manual=self.pointerPauseUntil and os.clock()<self.pointerPauseUntil
        or self.input:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) and not self.held.Mouse1
    self.manualPointer=manual==true
    if manual then return false end
    if not self:allowed(owner,"Mouse1") or not U.finite(x) or not U.finite(y) then return false end
    if self.mouseOwner and self.mouseOwner~=owner and self.mouseUntil>os.clock() then return false end
    self.expectedPointer={x=math.floor(x),y=math.floor(y),untilTime=os.clock()+0.2}
    local ok=false
    if self.manager then ok=dispatch(self,"virtual:pointer",function() self.manager:SendMouseMoveEvent(math.floor(x),math.floor(y),self.game) end) end
    if not ok then
        local fn=self.env.mousemoveabs or mousemoveabs
        if type(fn)=="function" and self.focusVerified then ok=dispatch(self,"native:pointer",fn,math.floor(x),math.floor(y)) end
    end
    if ok then self.mouseOwner,self.mouseUntil=owner,os.clock()+0.15 else self.lastError="Pointer movement unavailable" end
    return ok
end
function Sender:tick()
    local now=os.clock()
    local release={}
    for key,row in pairs(self.held) do if row.expires<=now then release[#release+1]=key end end
    for _,key in ipairs(release) do self:release(key) end
    for key,row in pairs(self.reservations) do if row.untilTime<=now then self.reservations[key]=nil end end
    if self.mouseUntil<=now then self.mouseOwner=nil end
end
function Sender:setFocused(value)
    self.focused=value self.focusVerified=true
    if not value then for key in pairs(self.held) do self:release(key) end end
end
function Sender:Destroy()
    self.running=false self.reservations={}
    for key in pairs(self.held) do self:release(key) end
    if next(self.held) then
        task.spawn(function()
            local untilTime=os.clock()+1.5
            repeat task.wait(0.05) self:tick() until not next(self.held) or os.clock()>=untilTime
            if next(self.held) then warn("[INK] Input release still pending; release the affected key manually.") end
        end)
    end
end
return Sender

end)()
local Context=(function()
local Context={}
Context.__index=Context
local ALIAS={SkySquidGames="SkySquidGame",RedLightGreenLightHalloween="RedLightGreenLight",RedLightGreenLightChristmas="RedLightGreenLight"}
function Context.new(world,rep,players,player,http)
    return setmetatable({world=world,rep=rep,players=players,player=player,http=http,roster={},rosterRaw=nil},Context)
end
function Context:poll(allowCached)
    local clock=os.clock()
    if self.serverAnchor then self.serverNow=self.serverAnchor+clock-self.serverClock end
    if allowCached and self.lastPoll and clock-self.lastPoll<1/30 then return self end
    self.lastPoll=clock
    local values=U.find(self.world,"Values")
    local current=U.find(values,"CurrentGame")
    self.rawRound=tostring(current and current.Value or "")
    self.round=ALIAS[self.rawRound] or self.rawRound
    self.started=U.get(U.find(values,"GameStarted"),"Value")==true
    self.hardcore=U.get(U.find(values,"HardcoreMode"),"Value")==true
    self.pg=self.player:FindFirstChildOfClass("PlayerGui")
    self.character=self.player.Character
    self.humanoid=self.character and self.character:FindFirstChildOfClass("Humanoid")
    self.root=U.find(self.character,"HumanoidRootPart")
    self.alive=self.humanoid~=nil and self.humanoid.Health>0 and not U.find(self.character,"Dead") and self.player:GetAttribute("IsDead")~=true
    self.guard=self.player:GetAttribute("IsGuard")==true
    self.hider=self.player:GetAttribute("IsHider")==true
    self.hunter=self.player:GetAttribute("IsHunter")==true
    self.timeLeft=self.world:GetAttribute("CurrentGameTime")
    local raw=U.get(U.find(values,"CurrentPlayersAliveTBL"),"Value")
    if raw~=self.rosterRaw then
        self.rosterRaw=raw self.roster={} self.rosterKnown=false
        if type(raw)=="string" then
            local ok,list=pcall(function() return self.http:JSONDecode(raw) end)
            if ok and type(list)=="table" then
                self.rosterKnown=true
                for _,name in pairs(list) do if type(name)=="string" then self.roster[name]=true end end
            end
        end
    end
    self.participant=not self.guard and (not self.rosterKnown or self.roster[self.player.Name]==true)
    if not self.serverClock or clock-self.serverClock>=0.5 then
        local ok,now=pcall(function() return self.world:GetServerTimeNow() end)
        self.serverAnchor=ok and now or nil self.serverNow=self.serverAnchor self.serverClock=clock
    end
    return self
end
-- Centralized lobby recognition: Ink may use "Lobby" as a real round label.
-- The live match flag is authoritative for gating high-frequency assistance.
function Context:isLobby()
    return self.started~=true or self.round=="" or self.round=="Lobby"
end
function Context:living(person)
    local character=person.Character
    local hum=character and character:FindFirstChildOfClass("Humanoid")
    return hum and hum.Health>0 and not U.find(character,"Dead") and person:GetAttribute("IsDead")~=true
end
function Context:contestant(person)
    return self:living(person) and person:GetAttribute("IsGuard")~=true and (not self.rosterKnown or self.roster[person.Name]==true)
end
function Context:people()
    if not self.peopleAt or os.clock()-self.peopleAt>=0.25 then self.peopleList=self.players:GetPlayers() self.peopleAt=os.clock() end
    return self.peopleList
end
function Context:count()
    local n=0 for _,person in ipairs(self:people()) do if self:contestant(person) then n+=1 end end return n
end
return Context

end)()
local QTE=(function()
-- Passive GUI adapter. Never requires or modifies the native QTE module.
local QTE={}
QTE.__index=QTE
local PC={E=true,F=true,R=true,Q=true,G=true}
local PAD={X="ButtonX",Y="ButtonY",B="ButtonB",A="ButtonA"}
function QTE.new(sender,telemetry)
    return setmetatable({sender=sender,telemetry=telemetry,history=U.weak(),attempts=U.weak(),inputs=0,passes=0,failures=0},QTE)
end
function QTE:bind(impact)
    if self.impact==impact then return end
    for _,connection in ipairs(self.connections or {}) do connection:Disconnect() end
    self.impact=impact self.connections={} self.holders=U.weak()
    if not impact then return end
    for _,object in ipairs(impact:GetChildren()) do if object.Name=="QTEHolder" then self.holders[object]=true end end
    self.connections[1]=impact.ChildAdded:Connect(function(object) if object.Name=="QTEHolder" then self.holders[object]=true end end)
    self.connections[2]=impact.ChildRemoved:Connect(function(object) self.holders[object]=nil end)
end
function QTE:poll(context,enabled)
    local impact=U.find(context.pg,"ImpactFrames")
    self.busy=U.find(context.character,"ActiveQTE")~=nil self.status="Waiting for prompt"
    self:bind(impact)
    local now=tick()
    local seen={}
    if impact then for holder in pairs(self.holders) do
        if holder.Name~="QTEHolder" then continue end
        local outers={}
        local children=holder:GetChildren()
        for _,o in ipairs(children) do if o:IsA("GuiObject") and o.Name=="OuterRingTemplate" then outers[o.ZIndex]=o end end
        local latest,ambiguous={},{}
        for _,inner in ipairs(children) do
            local text=U.get(U.path(inner,"QTEMain","Button","Inner","Info"),"Text")
            local key=PC[text] and text or PAD[text]
            local started=inner:GetAttribute("StartedAt")
            if key and U.finite(started) then
                local previous=latest[key]
                if not previous or started>previous.started then latest[key]={inner=inner,started=started} ambiguous[key]=false
                elseif started==previous.started then ambiguous[key]=true end
            end
        end
        for _,inner in ipairs(children) do
            if not inner:IsA("GuiObject") then continue end
            local outer=outers[inner.ZIndex-1]
            local label=U.path(inner,"QTEMain","Button","Inner","Info")
            local text=U.get(label,"Text")
            local key=PC[text] and text or PAD[text]
            local started=inner:GetAttribute("StartedAt")
            if not outer or not key or not U.finite(started) then continue end
            seen[inner]=true
            local state=self.attempts[inner]
            if not state or state.started~=started then
                state={started=started,key=key,samples={},first=now}
                self.attempts[inner]=state
                self.telemetry:record("qte","detected",{key=key})
            end
            local failed=inner:GetAttribute("Failed")==true
            local pressed=outer:GetAttribute("PressedOnce")==true
            if failed or pressed then
                if not state.result then
                    state.result=state.sent and (failed and "local_fail" or "local_pass") or (failed and "unanswered_failure" or "other_input_observed")
                    if state.sent then if failed then self.failures+=1 else self.passes+=1 end end
                    self.telemetry:record("qte",state.result,{key=key})
                end
                continue
            end
            if inner:GetAttribute("Tweening") or not U.visible(inner,context.pg) or not U.visible(outer,context.pg) then continue end
            self.busy=true
            self.sender:reserve("qte",{key},100,os.clock()+0.12)
            local size=outer.Size.X.Scale
            local samples=state.samples
            if #samples==0 or now>samples[#samples].t then
                samples[#samples+1]={t=now,size=size}
                if #samples>7 then table.remove(samples,1) end
            end
            local duration=Logic.ringDuration(samples,started)
            if not duration then self.status="Reading prompt timing" continue end
            local ratio=(now-started)/duration
            self.status=enabled and "Timing matching keys" or "Manual prompt · helpers paused"
            if enabled and latest[key] and latest[key].inner==inner and not ambiguous[key] and context.alive and not (context.started and context.participant==false) and not state.sent and Logic.inWindow(ratio,1/2.15,1/1.75) then
                if self.sender:pulse("qte",key) then
                    state.sent=true self.inputs+=1
                    self.telemetry:record("qte","input_sent",{key=key,ratio=ratio,duration=duration})
                end
            end
        end
    end end
    for inner,state in pairs(self.attempts) do
        if not seen[inner] and not state.closed then
            state.closed=true
            if state.sent and not state.result then self.telemetry:record("qte","outcome_unknown",{key=state.key}) end
            if not state.sent and not state.result then self.telemetry:record("qte","unanswered_or_cancelled",{key=state.key}) end
        end
    end
    return self.busy
end
function QTE:Destroy() self:bind(nil) self.sender:releaseOwner("qte") self.attempts={} end
return QTE

end)()
local Cookie=(function()
-- Trace native remaining outline geometry through mouse input. No fake completion.
local Cookie={}
Cookie.__index=Cookie
function Cookie.new(world,rep,guiService,sender,telemetry)
    local self=setmetatable({world=world,rep=rep,guiService=guiService,sender=sender,telemetry=telemetry,
        lastScan=-10,outline=nil,target=nil,lastDone=0,status="Waiting for cookie",completed=0,cursor=1},Cookie)
    self.index=Index.new(function(object) return object:IsA("BasePart") and not object:GetAttribute("Done") end,8192)
    return self
end
function Cookie:stop(reason)
    self.sender:releaseOwner("cookie")
    self.target=nil self.settle=nil self.holding=false
    if reason then self.status=reason end
end
function Cookie:fear(context)
    local bar=U.path(context.pg,"DalgonaUI","Breathing","CrackProgressBar")
    local text=U.get(U.find(bar,"ChanceShadow"),"Text")
    return U.number(text) or (U.get(U.path(bar,"Holder","Fill"),"Size") and bar.Holder.Fill.Size.X.Scale*100) or 0
end
function Cookie:discover(context)
    if os.clock()-self.lastScan<0.7 then return end
    self.lastScan=os.clock()
    local effects=U.find(self.world,"Effects")
    local best,score
    for _,model in ipairs(U.children(effects)) do
        if not model:IsA("Model") and not model:IsA("Folder") then continue end
        if model.Name:sub(-7)~="Outline" then continue end
        local p=model:FindFirstChildWhichIsA("BasePart")
        if p then
            local distance=p and context.root and (p.Position-context.root.Position).Magnitude or math.huge
            if distance<12 and (not score or distance<score) then best,score=model,distance end
        end
    end
    if best and best~=self.outline then
        self:stop() self.outline=best self.initial=0 self.cursor=1 self.orderRevision=nil self.index:setRoots({best}) self.seenComplete=false self.lastDone=os.clock() self.stalls=0 self.blockedCount=nil
        self.telemetry:record("cookie","outline_found",{shape=best.Name,parts=self.initial})
    end
end
function Cookie:step(context,enabled,menuOpen,qteBusy)
    if not enabled then self:stop("Off") self.stalls=0 self.blockedCount=nil return end
    if context.round~="Dalgona" or not context.alive or context.guard then self:stop("Waiting for Dalgona") self.outline=nil self.index:setRoots({}) return end
    if menuOpen then self:stop("Close menu to trace · Right Shift") return end
    if qteBusy then self:stop("Paused for duel") return end
    local playing=U.find(context.player,"PlayingDalgonaCurrently") or context.character and context.character:GetAttribute("HasDalgonaFolders")
    local camera=self.world.CurrentCamera
    if not playing or not camera or camera.CameraType~=Enum.CameraType.Scriptable then self:stop("Waiting for active cookie") return end
    self:discover(context)
    local outline=self.outline
    if not outline or not outline.Parent then self:stop("Reading cookie geometry") return end
    self.index:step(48,0.00025)
    if self.index.orderRevision~=self.orderRevision then self.orderRevision=self.index.orderRevision self.cursor=1 end
    local remaining=self.index.count
    if self.index.complete and self.initial==0 then self.initial=remaining end
    if self.blockedCount then
        if remaining<self.blockedCount then self.blockedCount=nil self.stalls=0
        else self:stop("Trace paused · native progress needs checking") return end
    end
    if remaining==0 and self.index.capped then self:stop("Outline coverage capped · manual trace needed") return end
    if remaining==0 and self.index.complete then
        self:stop("Trace complete · awaiting game result")
        if not self.seenComplete then self.seenComplete=true self.completed+=1 self.telemetry:record("cookie","native_outline_completed",{shape=outline.Name}) end
        return
    end
    if self:fear(context)>=18 then self:stop("Breathing before continuing") return end
    if not self.target or self.target.Parent~=outline or self.target:GetAttribute("Done") then
        if self.target then self.lastDone=os.clock() self.stalls=0 end
        self:stop()
        -- Native outline order avoids an O(points) nearest-point search for every click.
        -- Work stays bounded even for custom cookies with thousands of points.
        local best
        local order=self.index.order
        for _=1,32 do
            local point=order[self.cursor]
            if not point then break end self.cursor+=1
            if point.Parent~=outline or point:GetAttribute("Done") then self.index:remove(point) continue end
            local pixel,visible=camera:WorldToScreenPoint(point.Position)
            if visible and pixel.Z>0 then best=point break end
        end
        if not best and self.index.complete and self.cursor>#order and self.index.count>0 then self.cursor=1 end
        self.target=best self.targetSince=os.clock()
        if not best then self.status=self.index.complete and "Waiting for visible outline points" or "Reading cookie points" return end
    end
    local target=self.target
    local worldPoint=target.CFrame:PointToWorldSpace(Vector3.new(0,target.Size.Y/2,0))
    local pixel,onScreen=camera:WorldToScreenPoint(worldPoint)
    if not onScreen or pixel.Z<=0 then self:stop("Waiting for cookie camera") return end
    -- Native obj.Mouse subtracts GuiInset before ScreenPointToRay. Undo that offset.
    local inset=self.guiService:GetGuiInset()
    local x,y=pixel.X+inset.X,pixel.Y+inset.Y
    local viewport=camera.ViewportSize
    if x<2 or x>viewport.X-2 or y<2 or y>viewport.Y-2 then self:stop("Cookie point outside viewport") return end
    self.sender:reserve("cookie",{"Mouse1"},80,os.clock()+0.12)
    if not self.sender:move("cookie",x,y) then self:stop(self.sender.manualPointer and "Manual pointer · trace paused" or "Pointer input unavailable") return end
    if not self.settle then self.settle=os.clock() return end
    if os.clock()-self.settle<0.035 then return end
    if os.clock()-self.targetSince>0.65 then
        self.stalls=(self.stalls or 0)+1
        if self.stalls>=3 then self.blockedCount=remaining end
        self:stop("Trace stalled · waiting for native progress")
        self.retryAt=os.clock()+0.5
        self.telemetry:record("cookie","point_stalled",{remaining=remaining})
        return
    end
    if self.retryAt and os.clock()<self.retryAt then return end
    if self.sender:down("cookie","Mouse1",0.12) then
        self.holding=true self.status=("Tracing %s · %d left"):format(outline.Name:gsub("Outline$",""),remaining)
    end
end
function Cookie:Destroy() self.index:Destroy() self:stop() self.outline=nil end
return Cookie

end)()
local Checks=(function()
local controlNames={CircleBase=true,MainBar=true,DdakjiPowerBar=true,QTEScreen=true,Indicator=true}
local Checks={}
Checks.__index=Checks
local function ancestorNamed(node,name,root)
    while node and node~=root do if node.Name==name then return node end node=node.Parent end
    return nil
end
function Checks.new(sender,telemetry)
    local self=setmetatable({sender=sender,telemetry=telemetry,states=U.weak(),status={},recoveryResults=0},Checks)
    self.index=Index.new(function(object) return controlNames[object.Name]==true end,256)
    self.worldIndex=Index.new(function(object)
        return object.Name=="GrabHighlight" and object:IsA("Highlight") or object.Name=="Ball" and object:IsA("BasePart")
            or object.Name==self.characterName and object:IsA("Model")
    end,256)
    return self
end
function Checks:feedback(name,packet)
    if name=="LunchboxRecovery" and type(packet)=="table" and packet.Action=="Result" then
        self.recoveryResults+=1
        self.telemetry:record("recovery",packet.Success and "confirmed_success" or "confirmed_failure",{})
    elseif name=="JumpRopeRating" and type(packet)=="table" then
        if packet.Action=="BalanceResult" or packet.Action=="CancelBalance" then
            self.balanceEnd=os.clock() self.balanceActive=false
            self.telemetry:record("balance",packet.Action=="CancelBalance" and "cancelled" or packet.Success and "confirmed_success" or "confirmed_failure",{})
        elseif packet.Action=="StartBalance" then self.balanceEnd=nil self.balanceActive=true end
    end
end
function Checks:scan(context,config)
    local active=(context.round=="TugOfWar" and config.tug) or (context.round=="Pentathlon" and config.pentathlon) or (context.round=="JumpRope" and (config.balance or config.jump))
    if self.pg~=context.pg or self.active~=active or not self.rootsAt or os.clock()-self.rootsAt>=0.5 then
        self.rootsAt=os.clock()
        self.pg=context.pg self.active=active
        local roots={}
        if active then for _,object in ipairs(U.children(context.pg)) do
            if object.Name=="ImpactFrames" or object.Name=="OtherUIHolder" or object.Name:lower():find("tug",1,true) then roots[#roots+1]=object end
        end end
        self.index:setRoots(roots)
    end
    local effects=active and context.round=="Pentathlon" and U.find(context.world,"Effects") or nil
    self.worldIndex:setRoots(effects and {effects} or {})
    self.characterName=context.character and context.character.Name
    if not self.externalPump then self.index:step(64,0.0004) self.worldIndex:step(48,0.0003) end
end
function Checks:recovery(context,enabled,busy)
    self.status.recovery=enabled and "Waiting for recovery check" or "Off"
    local gui=U.find(context.pg,"LunchboxRecoveryCheck")
    if not gui or not U.visible(gui,context.pg) then return end
    self.sender:reserve("recovery",{"Space"},90,os.clock()+0.12)
    if not enabled or busy or not context.alive then return end
    local started,goal,id=gui:GetAttribute("StartsAt"),gui:GetAttribute("GoalAngle"),gui:GetAttribute("CheckId")
    if not U.finite(started) or not U.finite(goal) or not context.serverNow then self.status.recovery="Unsupported check timing" return end
    local state=self.states[gui]
    if not state or state.id~=id then state={id=id} self.states[gui]=state self.telemetry:record("recovery","detected",{}) end
    self.status.recovery="Timing recovery check"
    local age=context.serverNow-started
    if not state.sent and age>=0 and age<=2 and Logic.angleHit(age*180%360,goal,12) then
        if self.sender:pulse("recovery","Space") then state.sent=true self.telemetry:record("recovery","input_sent",{age=age}) end
    end
end
function Checks:circle(node,owner,context)
    local arrow=U.find(node,"Arrow")
    local goal
    for _,name in ipairs({"Small","Medium","Large"}) do
        local candidate=U.find(node,name)
        if candidate and U.visible(candidate,context.pg) then goal=candidate break end
    end
    local button=U.find(node,"TextButton")
    local label=button and button:FindFirstChildWhichIsA("TextLabel",true)
    local key=U.key(U.get(label,"Text"))
    if key=="X" then key="ButtonX" end
    if not arrow or not goal or not key or not U.visible(arrow,context.pg) then return false end
    local a,g=U.get(arrow,"Rotation"),U.get(goal,"Rotation")
    if not U.finite(a) or not U.finite(g) then return false end
    local state=self.states[node]
    if not state then state={last=-10,armed=true} self.states[node]=state end
    local errorAngle=math.abs(Logic.angleError(a,g))
    if state.goal~=g then state.goal=g state.armed=true end
    if errorAngle>45 then state.armed=true end
    if state.armed and errorAngle<=4 and os.clock()-state.last>=0.25 then
        if self.sender:pulse(owner,key) then
            state.last=os.clock() state.armed=false
            self.telemetry:record(owner,"input_sent",{layout="circle",angle_error=errorAngle})
        end
    end
    return true
end
function Checks:linear(node,owner,context,key,lower,upper)
    local mover=U.find(node,"PlayerMover") or U.find(node,"Needle") or U.find(node,"Indicator") or U.find(node,"Pointer")
    if not mover or not U.visible(mover,context.pg) then return false end
    local state=self.states[mover]
    if not state then state={last=-10,armed=true} self.states[mover]=state end
    local x=mover.Position.X.Scale
    if not lower then
        local zone=U.find(node,"SuccessZone") or U.find(node,"Perfect") or U.find(node,"HitArea") or U.find(node,"Target")
        local mx=U.guiX(mover)
        if not zone or not mx or not U.visible(zone,context.pg) then return false end
        local left,size=zone.AbsolutePosition.X,zone.AbsoluteSize.X
        if size<=0 then return false end
        x=(mx-left)/size lower,upper=0.25,0.75
    end
    local inside=x>=lower and x<=upper
    if not inside then state.armed=true end
    if inside and state.armed and os.clock()-state.last>=0.14 then
        if self.sender:pulse(owner,key) then state.last=os.clock() state.armed=false self.telemetry:record(owner,"input_sent",{layout="bar",ratio=x}) end
    end
    return true
end
function Checks:step(context,config,busy,menuOpen)
    if context.round~="JumpRope" then self.balanceActive=nil self.balanceEnd=nil end
    self:scan(context,config)
    if self.activeRevision~=self.index.revision or not self.activeAt or os.clock()-self.activeAt>=0.05 then
        self.activeAt=os.clock() self.activeRevision=self.index.revision self.activeControls={}
        for node in pairs(self.index.items) do
            if #self.activeControls>=24 then break end
            if U.visible(node,context.pg) then self.activeControls[#self.activeControls+1]=node end
        end
    end
    self:recovery(context,config.recovery,busy)
    self.status.tug=config.tug and "Waiting for Tug of War" or "Off"
    self.status.pentathlon=config.pentathlon and "Waiting for Pentathlon" or "Off"
    if not context.alive or busy or context.started and context.participant==false then return end
    if context.round=="TugOfWar" and config.tug then
        local compatible=false
        for _,node in ipairs(self.activeControls) do
            if not U.visible(node,context.pg) or ancestorNamed(node,"LunchboxRecoveryCheck",context.pg) then continue end
            if node.Name=="CircleBase" then compatible=self:circle(node,"tug",context) or compatible
            elseif node.Name=="MainBar" then
                local root=node
                local isTug=false
                while root and root~=context.pg do if root.Name:lower():find("tug",1,true) then isTug=true break end root=root.Parent end
                if isTug then
                    local label=node.Parent:FindFirstChild("Keybind",true) or node.Parent:FindFirstChild("InputKey",true)
                    local key=U.key(U.get(label,"Text"))
                    if key then compatible=self:linear(node,"tug",context,key) or compatible end
                end
            end
        end
        self.status.tug=compatible and "Timing native check · live verification pending" or "Waiting for compatible skill-check UI"
    end
    if not config.pentathlon or context.round~="Pentathlon" then return end
    self.status.pentathlon="Waiting for active event"
    for _,node in ipairs(self.activeControls) do
        if not U.visible(node,context.pg) then continue end
        local gonggi=ancestorNamed(node,"Gonggi",context.pg)
        if node.Name=="QTEScreen" and gonggi then
            local inner=U.path(node,"MainBar","ButtonContents","Inner")
            local best
            for _,o in ipairs(U.children(inner)) do
                if o:IsA("ImageLabel") and o.Visible and o.ImageTransparency<0.2 and o:GetAttribute("InputType") then
                    if not best or o.LayoutOrder<best.LayoutOrder then best=o end
                end
            end
            if best then
                local n=best:GetAttribute("InputType")
                local key=({"One","Two","Three","Four"})[n]
                local state=self.states[best]
                if key and not state then
                    if self.sender:pulse("pentathlon",key) then self.states[best]={sent=true} self.telemetry:record("pentathlon","gonggi_key_sent",{number=n}) end
                end
                self.status.pentathlon="Gonggi · matching the sequence"
            end
        elseif node.Name=="MainBar" and ancestorNamed(node,"FlyingStone",context.pg) and not menuOpen then
            self:linear(node,"pentathlon",context,"Mouse1",0.486,0.514)
            self.status.pentathlon="Flying Stone · timing centre"
        elseif node.Name=="MainBar" and ancestorNamed(node,"SpinningTop",context.pg) then
            local mover=U.find(node,"PlayerMover")
            if mover then
                local row=self.states[mover] or {last=-10} self.states[mover]=row
                local x,now=mover.Position.X.Scale,os.clock()
                local velocity=row.sampleAt and now>row.sampleAt and (x-row.x)/(now-row.sampleAt) or 0
                row.x=x row.sampleAt=now
                local key=Logic.balanceKey(x,velocity)
                if key and now-row.last>=0.085 then
                    if self.sender:pulse("pentathlon",key) then row.last=now end
                end
                self.status.pentathlon="Spinning Top · stabilizing"
            end
        end
    end
    if not menuOpen then self:worldPentathlon(context) end
end
function Checks:worldPentathlon(context)
    local holder=U.find(context.pg,"OtherUIHolder")
    local gonggi=U.find(holder,"Gonggi")
    local jegi=U.find(holder,"Jegi")
    local gonggiActive=gonggi and U.visible(gonggi,context.pg)
    local jegiActive=jegi and U.visible(jegi,context.pg)
    if not gonggiActive and not jegiActive then return end
    if not self.lastWorldScan or os.clock()-self.lastWorldScan>=0.6 then
        self.lastWorldScan=os.clock() self.pieces={} self.jegiBall=nil self.jegiRoot=nil
        local effects=U.find(context.world,"Effects")
        for o in pairs(self.worldIndex.items) do
            if not o.Parent then continue end
            if o.Name=="GrabHighlight" and o.Parent:IsA("BasePart") then self.pieces[#self.pieces+1]=o.Parent end
            if o.Name=="Ball" and U.find(o,"Trail") then self.jegiBall=o end
            if o.Name==self.characterName and o:IsA("Model") then self.jegiRoot=U.find(o,"Right Leg") end
        end
    end
    if gonggiActive then
        local qte=U.find(gonggi,"QTEScreen")
        if qte and U.visible(qte,context.pg) then return end
        local camera=context.world.CurrentCamera
        if not camera then return end
        for _,p in ipairs(self.pieces or {}) do
            if not p.Parent or not U.find(p,"GrabHighlight") then continue end
            local row=self.states[p] or {last=-10} self.states[p]=row
            if os.clock()-row.last<0.8 then continue end
            local screen,visible=camera:WorldToScreenPoint(p.Position)
            if visible and screen.Z>0 and self.sender:move("pentathlon",screen.X,screen.Y) and self.sender:pulse("pentathlon","Mouse1") then
                row.last=os.clock() self.telemetry:record("pentathlon","gonggi_piece_input",{})
                self.status.pentathlon="Gonggi · selecting highlighted piece"
                return
            end
        end
    elseif jegiActive and self.jegiBall and self.jegiRoot and self.jegiBall.Parent and self.jegiRoot.Parent then
        local ball,now=self.jegiBall,os.clock()
        local foot=self.jegiRoot.CFrame:PointToWorldSpace(Vector3.new(0,-1,-0.5))
        local distance=(ball.Position-foot).Magnitude
        local falling=self.jegiPosition and ball.Position.Y<self.jegiPosition.Y
        self.jegiPosition=ball.Position
        local trail=U.find(ball,"Trail")
        local waiting=trail and trail.Enabled==false or U.get(ball,"Transparency")==1
        if distance<0.82 and (falling or waiting) and now-(self.lastJegi or -10)>0.72 then
            if self.sender:pulse("pentathlon","Space") then
                self.lastJegi=now self.telemetry:record("pentathlon","jegi_kick_input",{distance=distance})
            end
        end
        self.status.pentathlon="Jegi · watching the kick window"
    end
end
function Checks:Destroy() self.index:Destroy() self.worldIndex:Destroy() for _,owner in ipairs({"tug","recovery","pentathlon"}) do self.sender:releaseOwner(owner) end self.states={} end
return Checks

end)()
local Assists=(function()
local Assists={}
Assists.__index=Assists
function Assists.new(world,rep,sender,telemetry,actions)
    return setmetatable({world=world,rep=rep,sender=sender,telemetry=telemetry,actions=actions,
        balance=U.weak(),lastBreath=-10,red=nil,redAt=-10,braking=false,status={},lastJump=-10},Assists)
end
function Assists:effect(packet)
    if type(packet)~="table" then return end
    if packet.EffectName=="TrafficLight" then
        if packet.RedLight then self.red=true self.redAt=os.clock() end
        if packet.GreenLight or packet.Over or packet.Setup then self.red=false self.redAt=os.clock() end
    end
    if typeof(packet.Rope)=="Instance" and U.find(packet.Rope,"Yowut") then self.rope=packet.Rope self.previousRope=nil end
end
function Assists:brake(value)
    if self.braking==value then return end self.braking=value
    if value then
        self.actions:BindActionAtPriority("VexedInkBrakeV2",function() return Enum.ContextActionResult.Sink end,false,5000,
            Enum.PlayerActions.CharacterForward,Enum.PlayerActions.CharacterBackward,Enum.PlayerActions.CharacterLeft,
            Enum.PlayerActions.CharacterRight,Enum.PlayerActions.CharacterJump,Enum.KeyCode.Q,Enum.KeyCode.LeftShift)
    else self.actions:UnbindAction("VexedInkBrakeV2") end
end
function Assists:manual(key)
    if key==Enum.KeyCode.Q then self.manualBreath=os.clock() end
end
function Assists:step(context,config,qteBusy,cookie,checks)
    self.status.breathing=config.breathing and "Waiting for Dalgona" or "Off"
    self.status.balance=config.balance and "Waiting for Jump Rope" or "Off"
    self.status.jump=config.jump and "Waiting for rope trajectory" or "Off"
    self.status.redlight=config.redlight and "Waiting for traffic signal" or "Off"
    local impact=U.find(context.pg,"ImpactFrames")
    if context.round~=self.previousRound then
        if context.round~="RedLightGreenLight" then self.red=nil self.redAt=-10 end
        self.previousRound=context.round
    end
    if context.round=="RedLightGreenLight" then
        local indicator=U.find(impact,"TrafficLightEmpty")
        local images=U.path(self.rep,"Effects","Images","TrafficLights")
        if indicator and images and U.visible(indicator,context.pg) then
            local red,green=U.find(images,"RedLight"),U.find(images,"GreenLight")
            if red and indicator.Image==red.Image then self.red=true self.redAt=os.clock()
            elseif green and indicator.Image==green.Image then self.red=false self.redAt=os.clock() end
        end
    end
    local stop=config.redlight and context.round=="RedLightGreenLight" and context.alive and context.started and self.red==true and os.clock()-self.redAt<12
    self:brake(stop)
    if stop then
        context.humanoid:Move(Vector3.zero,false)
        local velocity=context.root and context.root.AssemblyLinearVelocity
        self.status.redlight=velocity and Vector3.new(velocity.X,0,velocity.Z).Magnitude>0.5 and "Input held · motion still detected" or "Red · movement input held"
    end
    if not context.alive or qteBusy then return end
    if context.round=="Dalgona" and config.breathing then
        local breathing=U.path(context.pg,"DalgonaUI","Breathing")
        if breathing and U.visible(breathing,context.pg) then
            local fear=cookie:fear(context)
            if self.lastFear and fear<self.lastFear-2 then self.lastBreath=os.clock() self.breathPending=nil end
            self.lastFear=fear
            local since=math.max(self.lastBreath,self.manualBreath or -10,self.breathPending or -10)
            if fear>=config.fearTarget and os.clock()-since>=2.08 then
                if self.sender:pulse("breathing","Q") then self.breathPending=os.clock() self.telemetry:record("breathing","input_sent",{fear=fear}) end
            end
            self.status.breathing=("Fear %.0f%% · breath backup"):format(fear)
        end
    end
    local activeBalance=false
    if context.round=="JumpRope" and config.balance and impact and U.find(context.character,"PlayingJumpRope") then
        for indicator in pairs(checks.index.items) do
            if indicator.Name~="Indicator" then continue end
            local panel=indicator.Parent
            if not panel then continue end
            if not indicator or not U.find(panel,"ArrowLeft") or not U.find(panel,"ArrowRight") or not U.visible(panel,context.pg) then continue end
            if checks.balanceActive==false then continue end
            local row=self.balance[panel]
            if not row then row={sign=indicator.Rotation>0 and 1 or -1,last=-10,started=os.clock()} self.balance[panel]=row end
            if checks.balanceEnd and checks.balanceEnd>=row.started then continue end
            activeBalance=true
            self.status.balance="Correcting native balance prompt"
            if indicator.Rotation*row.sign<=0 then continue end
            if os.clock()-row.last>=0.15 then
                if self.sender:pulse("balance",row.sign>0 and "A" or "D") then row.last=os.clock() self.telemetry:record("balance","input_sent",{}) end
            end
        end
    end
    if config.jump and context.round=="JumpRope" and not activeBalance then self:jump(context) end
end
function Assists:jump(context)
    local rope=self.rope
    local part=rope and U.find(rope,"Yowut")
    if not part or not part.Parent or not part:IsA("BasePart") or not context.root then return end
    local now=os.clock() local current=part.CFrame
    local old=self.previousRope
    self.previousRope={cf=current,t=now}
    if not old or now-old.t<0.005 or now-old.t>0.15 then return end
    if not context.character:GetAttribute("JumpRopeZone") or not U.find(context.character,"PlayingJumpRope") or U.find(context.character,"Stun") then return end
    if context.humanoid.FloorMaterial==Enum.Material.Air or now-self.lastJump<0.65 then return end
    local dt=now-old.t
    local axis,angle=old.cf:ToObjectSpace(current):ToAxisAngle()
    if math.abs(angle)/dt>35 then self.status.jump="Rope movement discontinuity" return end
    local velocity=(current.Position-old.cf.Position)/dt
    if velocity.Magnitude<0.3 and math.abs(angle)<0.0001 then return end
    local feet=context.root.Position-Vector3.new(0,context.humanoid.HipHeight+context.root.Size.Y/2,0)
    for _,ahead in ipairs({0.18,0.24,0.3}) do
        local orientation=(current-current.Position)*CFrame.fromAxisAngle(axis,angle*ahead/dt)
        local predicted=orientation+(current.Position+velocity*ahead)
        local point=predicted:PointToObjectSpace(feet+context.root.AssemblyLinearVelocity*ahead)
        local size=part.Size/2
        if math.abs(point.X)<size.X+0.8 and math.abs(point.Z)<size.Z+0.8 and math.abs(point.Y)<size.Y+1 then
            if self.sender:pulse("jump","Space") then
                self.lastJump=now self.status.jump="Jump sent · prediction unverified"
                self.telemetry:record("jump","input_sent",{lead=ahead})
            end
            return
        end
    end
    self.status.jump="Watching native rope trajectory"
end
function Assists:Destroy()
    self:brake(false)
    for _,owner in ipairs({"breathing","balance","jump"}) do self.sender:releaseOwner(owner) end
end
return Assists

end)()
local Navigation=(function()
local Navigation={}
Navigation.__index=Navigation
function Navigation.new(world,telemetry)
    local self=setmetatable({world=world,telemetry=telemetry,roofs=U.weak(),doors=U.weak(),running=true,
        mingle={},hns={},cooldowns={},status={},connections={},last=-10},Navigation)
    self.index=Index.new(function(object)
        return object.Name=="InsideRoomRayCheck" and object:IsA("BasePart") or object.Name=="FullDoorAnimated" and object:IsA("Model")
    end,512)
    return self
end
function Navigation:effect(packet)
    if type(packet)=="table" and packet.EffectName=="MingleGUI" and U.finite(packet.RoomAmountRequired) then
        self.required=packet.RoomAmountRequired
        self.mingleUntil=os.clock()+(tonumber(packet.CountdownTime) or 0)
    end
end
local function belowRoof(roof,position)
    local p=roof.CFrame:PointToObjectSpace(position)
    return math.abs(p.X)<=roof.Size.X/2 and math.abs(p.Z)<=roof.Size.Z/2 and p.Y<=4 and p.Y>=-24
end
function Navigation:prepare(context,config)
    local map=config.mingle and context.round=="Mingle" and U.find(self.world,"MingleMap")
        or config.hns and context.round=="HideAndSeek" and U.find(self.world,"HideAndSeekMap") or nil
    local root=map and (context.round=="Mingle" and (U.find(map,"AllMingleDoors") or map) or U.find(map,"NEWFIXEDDOORS") or map)
    self.index:setRoots(root and {root} or {})
    if not self.externalPump then self.index:step(64,0.0004) end
    self.roofs={} self.doors={}
    for object in pairs(self.index.items) do
        if object.Name=="InsideRoomRayCheck" then self.roofs[object]=true else self.doors[object]=true end
    end
end
function Navigation:update(context,config)
    self:prepare(context,config)
    if os.clock()-self.last<0.35 then return end self.last=os.clock()
    self.mingle={} self.hns={}
    self.status.mingle=config.mingle and "Waiting for Mingle" or "Off"
    self.status.hns=config.hns and "Waiting for Hide and Seek" or "Off"
    self.threat=nil self.cooldowns={}
    if not context.root then return end
    if config.mingle and context.round=="Mingle" then
        local required=self.required
        local gui=U.path(context.pg,"OtherUIHolder","Mingle")
        if not required and gui then
            local text=U.get(U.find(gui,"PlayersInRoom"),"Text")
            required=type(text)=="string" and tonumber(text:match("/%s*(%d+)")) or nil
        end
        local left=self.mingleUntil and self.mingleUntil-os.clock() or nil
        if left and left<=0 then self.status.mingle="Waiting for next room count" return end
        local rooms={}
        for roof in pairs(self.roofs) do
            if not roof.Parent then self.roofs[roof]=nil continue end
            local row={object=roof.Parent,part=roof,count=0,distance=(roof.Position-context.root.Position).Magnitude,localInside=false}
            local carried=U.find(context.character,"BeingPowerHeld")
            local owner=carried and U.get(carried,"Value")
            local root=owner and U.find(owner,"HumanoidRootPart") or context.root
            row.localInside=belowRoof(roof,root.Position)
            for _,person in ipairs(context:people()) do
                if not context:contestant(person) then continue end
                local c=person.Character
                local h=U.find(c,"BeingPowerHeld") local holder=h and U.get(h,"Value")
                local p=holder and U.find(holder,"HumanoidRootPart") or U.find(c,"HumanoidRootPart")
                if p and belowRoof(roof,p.Position) then row.count+=1 end
            end
            local opened=row.object:GetAttribute("STATEOPENED")
            local closed=row.object:GetAttribute("STATECLOSED")
            row.doorKnown=opened~=nil or closed~=nil
            row.blocked=closed==true and opened~=true and not row.localInside
            if required then row.score,row.eta=Logic.roomScore(row,required,left,context.humanoid.WalkSpeed) end
            rooms[#rooms+1]=row
        end
        table.sort(rooms,function(a,b) return (a.score or -math.huge)>(b.score or -math.huge) end)
        local selected=0
        for _,row in ipairs(rooms) do
            if row.localInside or row.score and selected<2 then
                if not row.localInside then selected+=1 end
                row.recommended=not row.localInside and selected==1
                row.text=("%s %d/%s"):format(row.localInside and "HERE" or row.recommended and "ROOM" or "BACKUP",row.count,tostring(required or "?"))
                row.good=required and row.count==required and row.localInside or row.recommended
                self.mingle[#self.mingle+1]=row
                if row.localInside and required then
                    local delta=required-row.count
                    self.status.mingle=delta==0 and "Room count matches · keep checking" or delta>0 and ("Need %d more"):format(delta) or ("Room overcrowded by %d"):format(-delta)
                end
            end
        end
        if self.status.mingle=="Waiting for Mingle" then
            self.status.mingle=required and (#self.mingle>0 and "Room suggestions are estimates" or "No reachable room classified") or "Waiting for required room count"
        end
    elseif context.round~="Mingle" then self.required=nil self.mingleUntil=nil end
    if config.hns and context.round=="HideAndSeek" then
        local keys=U.find(context.player,"CurrentKeys")
        for door in pairs(self.doors) do
            if not door.Parent then self.doors[door]=nil continue end
            local part=U.part(door)
            if not part then continue end
            local needed=door:GetAttribute("KeyNeeded")
            local unlocked=door:GetAttribute("UNLOCKED")==true
            local canEscape=door:GetAttribute("CANESCAPE")==true
            local working=door:GetAttribute("ActuallyWorks")==true
            local hasKey=needed and U.find(keys,tostring(needed))~=nil
            local usable=unlocked or hasKey or canEscape
            local d=(part.Position-context.root.Position).Magnitude
            if d<=config.distance then self.hns[#self.hns+1]={object=door,part=part,distance=d,good=usable,exit=canEscape or working,
                text=canEscape and "EXIT" or working and "EXIT · CHECK KEYS" or unlocked and "OPENABLE" or hasKey and "KEY MATCH" or needed and ("NEEDS "..tostring(needed)) or "DOOR"} end
        end
        table.sort(self.hns,function(a,b)
            if a.exit~=b.exit then return a.exit end
            if a.good~=b.good then return a.good end
            return a.distance<b.distance
        end)
        while #self.hns>12 do table.remove(self.hns) end
        self.status.hns=context.hider and "Hider · matching keys and doors" or context.hunter and "Hunter · exits and role outlines" or "Reading current role"
    end
    if config.threats and context.alive and ({LightsOut=true,Dinner=true,HideAndSeek=true,SkySquidGame=true,SquidGame=true,Rebel=true})[context.round] then
        local nearest
        for _,person in ipairs(context:people()) do
            local guard=person:GetAttribute("IsGuard")==true
            if person==context.player or not (context:contestant(person) or context.round=="Rebel" and guard and not context.guard and context:living(person)) then continue end
            local hostile=context.round~="HideAndSeek" or context.hider and person:GetAttribute("IsHunter")==true or context.hunter and person:GetAttribute("IsHider")==true
            local p=U.find(person.Character,"HumanoidRootPart")
            if hostile and p then
                local d=(p.Position-context.root.Position).Magnitude
                if d<22 and (not nearest or d<nearest.distance) then nearest={object=person.Character,part=p,distance=d,name=person.Name} end
            end
        end
        self.threat=nearest
    end
    if config.threats and context.serverNow then
        for _,tool in ipairs(context.character:GetChildren()) do
            local duration,start=tool:GetAttribute("CDTimer"),tool:GetAttribute("CDTimeTick")
            if U.finite(duration) and U.finite(start) then
                local remaining=start+duration-context.serverNow
                if remaining>0 and remaining<600 then self.cooldowns[#self.cooldowns+1]={name=tool.Name,remaining=remaining} end
            end
        end
    end
end
function Navigation:Destroy()
    self.running=false self.index:Destroy()
    for _,c in ipairs(self.connections) do c:Disconnect() end
    self.roofs={} self.doors={} self.mingle={} self.hns={}
end
return Navigation

end)()
local Visuals=(function()
local green,red,yellow=Color3.fromRGB(174,218,154),Color3.fromRGB(232,125,119),Color3.fromRGB(237,195,111)
local blue=Color3.fromRGB(133,194,230)
local Visuals={}
Visuals.__index=Visuals
function Visuals.new(world)
    local folder=Instance.new("Folder") folder.Name="VexedInkVisualsV3" folder.Parent=world
    return setmetatable({world=world,folder=folder,records={}},Visuals)
end
function Visuals:mark(object,part,text,colour,labels,seen,labelsOnly)
    if not object or not object.Parent then return end
    seen[object]=true
    local row=self.records[object]
    if not row then
        local h=not labelsOnly and Instance.new("Highlight")
        if h then h.Adornee=object h.FillTransparency=1 h.OutlineTransparency=0.08
        h.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop h.Parent=self.folder
        end
        row={highlight=h} self.records[object]=row
    end
    if row.highlight then U.set(row.highlight,"OutlineColor",colour) U.set(row.highlight,"Enabled",true) end
    row.showTag=labels==true
    if labels and part then
        if not row.tag then
            local tag=Instance.new("BillboardGui") tag.AlwaysOnTop=true tag.Size=UDim2.fromOffset(180,20) tag.StudsOffsetWorldSpace=Vector3.new(0,2.5,0) tag.LightInfluence=0 tag.MaxDistance=500
            tag.Parent=self.folder
            local label=Instance.new("TextLabel") label.Size=UDim2.fromScale(1,1) label.BackgroundTransparency=1 label.Font=Enum.Font.GothamMedium label.TextSize=12
            label.TextStrokeTransparency=0.35 label.TextStrokeColor3=Color3.new(0,0,0) label.Parent=tag row.tag=tag row.label=label
        end
        U.set(row.tag,"Adornee",part) U.set(row.tag,"Enabled",true) U.set(row.label,"Text",text) U.set(row.label,"TextColor3",colour)
    elseif row.tag then U.set(row.tag,"Enabled",false) end
end
function Visuals:update(context,config,navigation,glass)
    if self.suspended then return end
    local seen={}
    local inGame=context.round~="" and context.round~="Lobby" and context.alive~=false
    if config.players>0 and inGame then
        local nearby={}
        for _,person in ipairs(context:people()) do
            local part=U.find(person.Character,"HumanoidRootPart")
            if part then nearby[#nearby+1]={person=person,distance=context.root and (part.Position-context.root.Position).Magnitude or 0} end
        end
        table.sort(nearby,function(a,b) return a.distance<b.distance end)
        local shown=0
        for _,candidate in ipairs(nearby) do
            if shown>=(self.limit or config.visualLimit or 12) then break end
            local person=candidate.person
            local c=person.Character local part=U.find(c,"HumanoidRootPart")
            local guard=person:GetAttribute("IsGuard")==true
            local relevant=context:contestant(person) or config.guards and guard and context:living(person)
            local hunter=person:GetAttribute("IsHunter")==true
            local hider=person:GetAttribute("IsHider")==true
            if context.round=="HideAndSeek" and config.hnsFocus==1 then relevant=relevant and (context.hider and hunter or context.hunter and hider) end
            if person~=context.player and relevant and part and (not context.root or (part.Position-context.root.Position).Magnitude<=config.distance) then
                local hum=c:FindFirstChildOfClass("Humanoid")
                local colour=Logic.health(hum.Health,hum.MaxHealth)
                if config.roleColours and context.round=="HideAndSeek" then
                    if hunter then colour=red elseif hider then colour=blue elseif guard then colour=yellow end
                end
                local names=(config.players==2 or context.round=="HideAndSeek" and config.hnsNames) and candidate.distance<=180 and shown<6
                shown+=1
                self:mark(c,U.find(c,"Head") or part,person.Name,colour,names,seen)
            end
        end
    end
    if glass and config.glass>0 then
        local nearest={}
        for _,tile in ipairs(glass.rows) do
            if tile.kind~="broken" and tile.part.Parent then
                tile.visualDistance=context.root and (tile.part.Position-context.root.Position).Magnitude or 0
                nearest[#nearest+1]=tile
            end
        end
        table.sort(nearest,function(a,b)
            if (a.next==true)~=(b.next==true) then return a.next==true end
            return a.visualDistance<b.visualDistance
        end)
        for i,tile in ipairs(nearest) do
            if i>(self.objectLimit or 18) then break end
            local colour=tile.kind=="clear" and green or tile.kind=="break" and red or yellow
            self:mark(tile.object,tile.part,tile.text,colour,config.glass==2 or tile.next==true,seen)
            local row=self.records[tile.object]
            if row and row.highlight then U.set(row.highlight,"OutlineTransparency",tile.next and 0 or 0.08) end
        end
    end
    for _,row in ipairs(navigation.mingle) do self:mark(row.object,row.part,row.text,row.good and green or yellow,true,seen,true) end
    for i,row in ipairs(navigation.hns) do if i>8 then break end self:mark(row.object,row.part,row.text,row.good and green or row.exit and yellow or red,config.objectNames,seen) end
    for object,row in pairs(self.records) do
        if not seen[object] or not object.Parent then if row.highlight then row.highlight:Destroy() end if row.tag then row.tag:Destroy() end self.records[object]=nil end
    end
end
function Visuals:suspend(paused)
    if self.suspended==paused then return end self.suspended=paused
    if not paused then return end
    for _,row in pairs(self.records) do
        if row.highlight then U.set(row.highlight,"Enabled",not paused) end
        if row.tag then U.set(row.tag,"Enabled",not paused and row.showTag==true) end
    end
end
function Visuals:Destroy() self.folder:Destroy() self.records={} end
return Visuals

end)()
local Discovery=(function()
-- Small snapshots of already indexed, active controls. No whole-GUI traversal.
local Discovery={}
Discovery.__index=Discovery
function Discovery.new(telemetry) return setmetatable({telemetry=telemetry,last=-30},Discovery) end
function Discovery:step(context,checks,cookie)
    if not self.telemetry.enabled then return end
    if not ({TugOfWar=true,Pentathlon=true,Dalgona=true,JumpRope=true})[context.round] then self.queue=nil return end
    if self.round~=context.round then self.round=context.round self.last=-30 self.queue=nil end
    if not self.queue then
        if os.clock()-self.last<30 then return end
        self.last=os.clock() self.queue={} self.cursor=1 self.nodes={}
        for node in pairs(checks.index.items) do
            if #self.queue>=8 then break end
            if U.visible(node,context.pg) then self.queue[#self.queue+1]=node end
        end
        local recovery=U.find(context.pg,"LunchboxRecoveryCheck")
        if recovery and U.visible(recovery,context.pg) then self.queue[#self.queue+1]=recovery end
    end
    local started,work=os.clock(),0
    while self.queue[self.cursor] and work<12 and os.clock()-started<0.0003 and #self.nodes<40 do
        local node=self.queue[self.cursor] self.cursor+=1 work+=1
        if not node.Parent or node:IsA("TextBox") or not U.visible(node,context.pg) then continue end
        if node:IsA("GuiObject") then
            local pos,size=node.AbsolutePosition,node.AbsoluteSize
            local row={name=node.Name,class=node.ClassName,parent=node.Parent.Name,x=pos.X,y=pos.Y,w=size.X,h=size.Y}
            local rotation=U.get(node,"Rotation") if U.finite(rotation) then row.rotation=rotation end
            local text=U.get(node,"Text") if type(text)=="string" then row.text=text:sub(1,60) end
            self.nodes[#self.nodes+1]=row
        end
        if #self.queue<64 then for _,child in ipairs(node:GetChildren()) do
            if #self.queue>=64 then break end self.queue[#self.queue+1]=child
        end end
    end
    if not self.queue[self.cursor] or #self.nodes>=40 then
        if context.round=="Dalgona" and cookie.outline then
            self.nodes[#self.nodes+1]={name="CookieTrace",shape=cookie.outline.Name,points=cookie.index.count,status=cookie.status:sub(1,100)}
        end
        if #self.nodes>0 then self.telemetry:snapshot(context.round,self.nodes) end
        self.queue=nil
    end
end
return Discovery

end)()
local UI=(function()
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

end)()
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

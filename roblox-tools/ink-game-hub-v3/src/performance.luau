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

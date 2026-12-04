-- Constant-space frame/adapter timing. These are observations, not a causal diagnosis.
local Performance={}
Performance.__index=Performance
local bins={1/240,1/144,1/90,1/60,1/45,1/30,1/20,1/10,1}
function Performance.new(telemetry)
    return setmetatable({telemetry=telemetry,adapters={},hist=table.create(#bins,0),frames=0,seconds=0,last=os.clock(),
        slow=0,worstFrame=0,throttleUntil=0,throttled=false,current={fps=0,p95ms=0,hubMeanMs=0,hubMaxMs=0},skipped=0},Performance)
end
function Performance:cost(name,seconds)
    local row=self.adapters[name]
    if not row then row={n=0,total=0,max=0} self.adapters[name]=row end
    row.n+=1 row.total+=seconds row.max=math.max(row.max,seconds)
end
function Performance:frame(dt,automatic)
    if not U.finite(dt) or dt<=0 then return end
    self.frames+=1 self.seconds+=dt self.worstFrame=math.max(self.worstFrame,dt)
    local bucket=#bins
    for i,bound in ipairs(bins) do if dt<=bound+0.000001 then bucket=i break end end
    self.hist[bucket]+=1
    self.slow=dt>1/30 and self.slow+1 or math.max(0,self.slow-1)
    if automatic and dt>1/30 and self.slow>=4 then self.throttleUntil=os.clock()+5 end
    self.throttled=automatic==true and os.clock()<self.throttleUntil
end
function Performance:report(force)
    if not force and os.clock()-self.last<10 then return end
    if self.frames==0 then return end
    local p95,n=0,0
    for i,count in ipairs(self.hist) do n+=count if n>=self.frames*0.95 then p95=(i==#bins and math.max(bins[i],self.worstFrame) or bins[i])*1000 break end end
    local total,maximum=0,0
    for _,row in pairs(self.adapters) do total+=row.total maximum=math.max(maximum,row.max) end
    self.current={fps=self.frames/math.max(self.seconds,0.001),p95ms=p95,hubMeanMs=total/self.frames*1000,hubMaxMs=maximum*1000}
    self.telemetry:record("performance","frames",{fps=self.current.fps,p95_ms=p95,hub_mean_ms=self.current.hubMeanMs,
        adapter_max_ms=self.current.hubMaxMs,worst_frame_ms=self.worstFrame*1000,slow_frames=self.hist[7]+self.hist[8]+self.hist[9],frames=self.frames,
        reduced=self.throttled,background_skips=self.skipped})
    for name,row in pairs(self.adapters) do
        if row.max>=0.001 or name=="indexing" or name=="diagnostics" then
            self.telemetry:record("performance","adapter",{name=name,mean_ms=row.total/row.n*1000,max_ms=row.max*1000,calls=row.n})
        end
    end
    self.last=os.clock() self.frames=0 self.seconds=0 self.worstFrame=0 self.hist=table.create(#bins,0) self.adapters={} self.skipped=0
end
return Performance

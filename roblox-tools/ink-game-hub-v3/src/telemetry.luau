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

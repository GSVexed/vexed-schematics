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
    local read=env.readfile or readfile
    if type(read)=="function" then
      for _,filename in ipairs({"VEXED_INK_DIAGNOSTICS_v2.json","VEXED_INK_DIAGNOSTICS_v2.backup.json"}) do
        local ok,data,raw=pcall(function()
            local bytes=read(filename)
            if type(bytes)~="string" or #bytes>1024*1024 then return nil end
            return http:JSONDecode(bytes),bytes
        end)
        if ok and type(data)=="table" and data.schema=="VEXED_INK_DIAGNOSTICS_V2" and data.universe==7008097940
            and U.finite(data.updated) and os.time()-data.updated>=0 and os.time()-data.updated<12*3600 then
            self.started=U.finite(data.started) and data.started or self.started
            self.sequence=U.finite(data.sequence) and math.clamp(data.sequence,0,1e10) or 0
            self.segment=U.finite(data.segment) and math.clamp(data.segment+1,1,10000) or 1
            if type(data.events)=="table" then
                for i=math.max(1,#data.events-self.maxRows+1),#data.events do
                    local row=data.events[i]
                    if type(row)=="table" and type(row.feature)=="string" and type(row.event)=="string" then
                        local copy,n={},0
                        for k,v in pairs(row) do
                            if type(k)=="string" and #k<40 and n<24 then
                                if type(v)=="string" then copy[k]=v:sub(1,120) n+=1
                                elseif type(v)=="boolean" or U.finite(v) then copy[k]=v n+=1 end
                            end
                        end
                        self.rows[#self.rows+1]=copy
                    end
                end
            end
            if type(data.counts)=="table" then
                local n=0 for k,v in pairs(data.counts) do
                    if n<300 and type(k)=="string" and #k<80 and U.finite(v) and v>=0 then self.counts[k]=v n+=1 end
                end
            end
            if type(data.snapshots)=="table" then
                for i=math.max(1,#data.snapshots-7),#data.snapshots do
                    local snap=data.snapshots[i]
                    if type(snap)=="table" and type(snap.kind)=="string" and type(snap.nodes)=="table" then
                        local nodes={}
                        for n=1,math.min(80,#snap.nodes) do
                            if type(snap.nodes[n])=="table" then
                                local node,fields={},0
                                for key,value in pairs(snap.nodes[n]) do
                                    if type(key)=="string" and #key<=30 and fields<18 then
                                        if type(value)=="string" then node[key]=value:sub(1,100) fields+=1
                                        elseif U.finite(value) or type(value)=="boolean" then node[key]=value fields+=1 end
                                    end
                                end
                                nodes[#nodes+1]=node
                            end
                        end
                        self.snapshots[#self.snapshots+1]={kind=snap.kind:sub(1,60),at=U.finite(snap.at) and snap.at or 0,nodes=nodes}
                    end
                end
            end
            self.lastEncoded=raw
            break
        end
      end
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
    if self.flushing or not self.enabled or not self.dirty or not force and os.clock()-self.lastFlush<20 then return end
    self.lastFlush=os.clock()
    local write=self.env.writefile or writefile
    if type(write)~="function" then self.storage="unavailable" return end
    self.flushing=true
    local sequence=self.sequence
    local ok=pcall(function()
        local bytes=self.http:JSONEncode({schema="VEXED_INK_DIAGNOSTICS_V2",version=self.version,universe=7008097940,
            started=self.started,updated=os.time(),segment=self.segment,sequence=self.sequence,counts=self.counts,events=self.rows,snapshots=self.snapshots,in_game_decompilation=false})
        if self.lastEncoded and (force or not self.lastBackup or os.clock()-self.lastBackup>=120) then
            write("VEXED_INK_DIAGNOSTICS_v2.backup.json",self.lastEncoded) self.lastBackup=os.clock()
        end
        write("VEXED_INK_DIAGNOSTICS_v2.json",bytes)
        self.lastEncoded=bytes
    end)
    self.flushing=false self.storage=ok and "saved" or "failed"
    if ok and self.sequence==sequence then self.dirty=false end
end
return Telemetry

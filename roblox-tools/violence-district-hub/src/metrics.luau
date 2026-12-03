-- Fixed-size timing samples. No world scans or per-frame sorting.
local Metrics={}
local limits={.000025,.00005,.0001,.00025,.0005,.001,.002,.004,.008,.016,.033,.05,.1,.25,1}
function Metrics.new()
    local self={frames=table.create(240),frameAt=0,frameCount=0,modules={},calls=0,maxFrame=0}
    function self:frame(delta)
        if type(delta)~="number" or delta~=delta or delta<=0 or delta==math.huge then return end
        self.frameAt=self.frameAt%240+1 self.frames[self.frameAt]=delta
        self.frameCount=math.min(240,self.frameCount+1) self.maxFrame=math.max(self.maxFrame,delta)
    end
    function self:observe(name,elapsed)
        if type(elapsed)~="number" or elapsed~=elapsed or elapsed<0 or elapsed==math.huge then return end
        local entry=self.modules[name]
        if not entry then
            -- Only the finite module names supplied by runtime use this registry.
            entry={count=0,total=0,max=0,bins=table.create(#limits+1,0)} self.modules[name]=entry
        end
        entry.count+=1 entry.total+=elapsed entry.max=math.max(entry.max,elapsed)
        local bucket=#limits+1
        for i,limit in ipairs(limits) do if elapsed<=limit then bucket=i break end end
        entry.bins[bucket]+=1 self.calls+=1
    end
    local function percentile(entry,q)
        local need=math.ceil(entry.count*q) local n=0
        for i,count in ipairs(entry.bins) do n+=count if n>=need then return limits[i] or entry.max end end
        return 0
    end
    function self:snapshot()
        local frames=table.create(self.frameCount)
        for i=1,self.frameCount do frames[i]=self.frames[i] end
        table.sort(frames)
        local output={frameSamples=self.frameCount,frameWindow=240,frameMax=self.maxFrame,modules={}}
        if #frames>0 then output.frameP50=frames[math.ceil(#frames*.5)] output.frameP95=frames[math.ceil(#frames*.95)] end
        for name,entry in pairs(self.modules) do
            output.modules[name]={calls=entry.count,total=entry.total,max=entry.max,
                p50Upper=percentile(entry,.5),p95Upper=percentile(entry,.95)}
        end
        if type(gcinfo)=="function" then local ok,kb=pcall(gcinfo) if ok then output.luaMemoryKB=kb end end
        return output
    end
    return self
end
return Metrics

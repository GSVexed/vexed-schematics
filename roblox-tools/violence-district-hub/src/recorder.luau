local Recorder = {}
Recorder.schema = "VD_HUB_DIAG_MANIFEST_V1"
local function finite(value) return type(value) == "number" and value == value and math.abs(value) < math.huge end
local privateKeys={token=true,password=true,secret=true,authorization=true,cookie=true,
    script_key=true,api_key=true,apikey=true,access_token=true,refresh_token=true}
local function boundedString(value,limit)
    local text = value:sub(1,limit)
    local ok,length = pcall(utf8.len,text)
    if not ok or not length then
        -- A truncated UTF-8 sequence (or executor error bytes) must never poison JSON.
        text = text:gsub("[\128-\255]",function(c) return string.format("\\x%02x",string.byte(c)) end)
    end
    return text
end
function Recorder.clean(value, depth, seen)
    depth,seen = depth or 0,seen or {}
    local kind = typeof(value)
    if kind == "nil" or kind == "boolean" then return value end
    if kind == "number" then return finite(value) and value or tostring(value) end
    if kind == "string" then return boundedString(value,512) end
    if kind == "Vector3" then return {x = Recorder.clean(value.X),y = Recorder.clean(value.Y),z = Recorder.clean(value.Z)} end
    if kind == "Instance" then
        local ok,name=pcall(function() return value.ClassName end)
        return boundedString(ok and ("<instance:"..name..">") or "<inaccessible-instance>",80)
    end
    if kind ~= "table" then return boundedString(tostring(value),120) end
    if depth >= 5 or seen[value] then return "<bounded>" end
    seen[value] = true
    local out,count = {},0
    -- String keys avoid Roblox JSON's ambiguous sparse/mixed numeric tables.
    for key,v in pairs(value) do
        count += 1 if count > 64 then out._omitted = true break end
        if type(key) == "string" or type(key) == "number" then
            local name=boundedString(tostring(key),64)
            if privateKeys[name:lower()] then out[name]="<redacted>"
            else out[name]=Recorder.clean(v,depth+1,seen) end
        end
    end
    seen[value] = nil return out
end
function Recorder.adler(text)
    local a,b = 1,0
    for i=1,#text do a = (a+string.byte(text,i))%65521 b = (b+a)%65521 end
    return string.format("%08x",b*65536+a)
end
function Recorder.mount(hub)
    local S,scope = hub.S,hub.scope:child()
    local self = {queue = {},ring = {},parts = {},bytes = 0,events = 0,dropped = 0,coalesced = 0,failures = 0,
        start = os.clock(),nextSample = 0,nextFlush = 0,burstUntil = 0,nextBurst = 0,backoff = 1,cpu = 0,maxCpu = 0,totalFailures=0,
        maxQueue = 0,recordCpu = 0,flushSeconds = 0,maxFlushSeconds = 0,busy = false,closed = false,storage = true,throttled = false,seq = 0}
    local write,read,list,delete = hub:api("writefile"),hub:api("readfile"),hub:api("listfiles"),hub:api("delfile")
    local encode = function(value) return S.Http:JSONEncode(value) end
    local guid = S.Http:GenerateGUID(false):gsub("[^%x]",""):sub(1,12)
    self.prefix = "VD_HUB_DIAG_v1_"..os.date("!%Y%m%d_%H%M%S").."_"..guid
    self.manifest = self.prefix.."_manifest.json"
    local maxBytes,maxParts = 16*1024*1024,2048
    self.storage = write ~= nil
    -- Retain the four most recent completed/session checkpoints in this namespace.
    -- Only basenames from validated owned manifests are eligible for removal.
    if list and read and delete then
        task.spawn(function()
            local ok,files = pcall(list,"") if not ok or type(files) ~= "table" then return end
            local manifests = {}
            for _,file in ipairs(files) do
                local name = tostring(file):match("([^/\\]+)$")
                if name and name:match("^VD_HUB_DIAG_v1_%d%d%d%d%d%d%d%d_%d%d%d%d%d%d_%x+_manifest%.json$") then manifests[#manifests+1] = name end
            end
            table.sort(manifests)
            for i=1,math.max(0,#manifests-3) do
                if not scope.alive then return end
                local name = manifests[i]
                pcall(function()
                    local text = read(name) if #text > 1024*1024 then return end
                    local m = S.Http:JSONDecode(text)
                    local prefix = name:gsub("_manifest%.json$","")
                    if m.schema ~= Recorder.schema or m.universe ~= 6739698191 or m.prefix ~= prefix or type(m.parts) ~= "table" or #m.parts > maxParts then return end
                    for _,part in ipairs(m.parts) do
                        if type(part.name) ~= "string" or not part.name:match("^"..prefix.."_%d%d%d%d%.jsonl$") then return end
                    end
                    for _,part in ipairs(m.parts) do pcall(delete,part.name) end
                    pcall(delete,name..".backup") pcall(delete,name)
                end)
            end
        end)
    end
    function self:record(kind,data,important)
        if self.closed then return end
        if self.bytes > maxBytes-65536 and not important then self.dropped += 1 return end
        local now = os.clock()
        if important and now >= self.nextBurst then
            self.nextBurst,self.burstUntil = now+1,now+2
            for _,sample in ipairs(self.ring) do
                if not sample.emitted and #self.queue < 360 then
                    self.queue[#self.queue+1]={t=sample.t,kind=sample.kind,data=sample.data}
                    sample.emitted=true
                end
            end
            table.clear(self.ring)
        end
        if #self.queue >= 384 then
            if important then
                local at
                for i,event in ipairs(self.queue) do if not event.important then at = i break end end
                if at then table.remove(self.queue,at) else self.dropped += 1 return end
            else self.dropped += 1 return end
            self.dropped += 1
        end
        self.seq += 1
        self.queue[#self.queue+1] = {seq = self.seq,t = now-self.start,kind = kind,data = Recorder.clean(data),important = important == true}
        self.maxQueue = math.max(self.maxQueue,#self.queue)
        self.recordCpu += os.clock()-now
    end
    local function metadata(state)
        return {schema = Recorder.schema,recordSchema = "VD_HUB_DIAG_EVENT_V1",prefix = self.prefix,universe = game.GameId,
            place = game.PlaceId,placeVersion = game.PlaceVersion,version = hub.version,build=hub.build,job = game.JobId,
            parts = self.parts,bytes = self.bytes,events = self.events,state = state or "checkpoint",duration = os.clock()-self.start,
            dropped = self.dropped,coalesced = self.coalesced,failures = self.failures,totalFailures=self.totalFailures,backoff = self.backoff,
            cpuSeconds = self.cpu,recordCpuSeconds = self.recordCpu,flushSeconds = self.flushSeconds,maxFlushSeconds = self.maxFlushSeconds,maxStepSeconds = self.maxCpu,maxQueue = self.maxQueue,
            coverage=hub.coverage,processingErrors=hub.errors,sampleErrors=self.sampleErrors,limits = {bytes = maxBytes,parts = maxParts,queue = 384,sessions = 4},
            retentionAvailable = list ~= nil and delete ~= nil,noDecompile = true}
    end
    function self:flush(state)
        if self.closed and self.finalState then state=self.finalState end
        if state then self.pendingState = state end
        if self.busy or not self.storage then return end
        self.busy = true
        task.spawn(function()
            local started = os.clock()
            local batch,lines,size,count = {},{},0,0
            -- Encode and detach before any executor file API can yield. Newly
            -- arriving records then belong solely to the live bounded queue.
            for _,event in ipairs(self.queue) do
                local good,line = pcall(encode,event)
                if good and #line <= 16384 then
                    if size+#line+1 > 65536 then break end
                    batch[#batch+1],lines[#lines+1] = event,line
                    size += #line+1
                else self.dropped += 1 end
                count += 1
            end
            local remaining = {}
            for i=count+1,#self.queue do remaining[#remaining+1] = self.queue[i] end
            self.queue = remaining
            local partCommitted = false
            local ok,err = pcall(function()
                if #lines > 0 and self.bytes+size <= maxBytes and #self.parts < maxParts then
                    local body = table.concat(lines,"\n").."\n"
                    local index = #self.parts+1
                    local name = self.prefix.."_"..string.format("%04d",index)..".jsonl"
                    write(name,body)
                    local hash = Recorder.adler(body)
                    if read then local check = read(name) assert(#check == #body and Recorder.adler(check) == hash,"Checkpoint readback mismatch") end
                    self.parts[index] = {name = name,bytes = #body,adler32 = hash,events = #lines}
                    self.bytes,self.events = self.bytes+#body,self.events+#lines
                    partCommitted = true
                elseif #lines > 0 then
                    self.dropped += #batch self.throttled = true partCommitted = true
                end
                local stateNow = self.pendingState
                local body = encode(metadata(#self.queue == 0 and stateNow or "draining"))
                write(self.manifest..".backup",body) write(self.manifest,body)
                if #self.queue == 0 then self.pendingState = nil end
                self.failures = 0
            end)
            if not ok then
                if not partCommitted then
                    -- Requeue failed records within the same fixed capacity. Existing
                    -- live important events are retained; omissions are counted.
                    for _,event in ipairs(batch) do
                        if #self.queue < 384 then self.queue[#self.queue+1] = event
                        else self.dropped += 1 end
                    end
                end
                self.failures += 1 self.totalFailures+=1
                if self.failures <= 2 then hub:report("diagnostic-storage",tostring(err)) end
                self.backoff = math.min(8,math.max(self.backoff,self.failures))
                if self.failures >= 4 then self.storage = false end
            end
            local elapsed = os.clock()-started
            self.flushSeconds += elapsed self.maxFlushSeconds = math.max(self.maxFlushSeconds,elapsed)
            self.busy = false self.nextFlush = os.clock()+8*self.backoff
            if (self.pendingState or (self.closed and #self.queue > 0)) and self.storage then
                -- Yield between continuation batches, including bounded failure retries.
                task.delay(ok and 0 or math.min(8,self.failures),function() self:flush() end)
            end
        end)
    end
    function self:sample(now)
        self.sampleId=(self.sampleId or 0)+1
        local data={sampleId=self.sampleId,movement=hub.evidence and hub.evidence.snapshot,
            menu=hub.cfg.menuVisible,highlights=hub.visuals and hub.visuals.highlightCount,frame=self.frameDelta}
        local function group(name,read)
            local ok,value=pcall(read)
            if ok then for key,v in pairs(value) do data[key]=v end
            else
                self.sampleErrors=self.sampleErrors or {}
                self.sampleErrors[name]=(self.sampleErrors[name] or 0)+1
                hub:report("sample:"..name,value)
                data[name.."Unavailable"]=true
            end
        end
        group("character",function()
            local character=hub.player.Character local root=character and character:FindFirstChild("HumanoidRootPart")
            local humanoid=character and character:FindFirstChildOfClass("Humanoid")
            return {position=root and root.Position,velocity=root and root.AssemblyLinearVelocity,
                health=humanoid and humanoid.Health,walkSpeed=humanoid and humanoid.WalkSpeed,
                speedBoost=character and character:GetAttribute("speedboost"),aiming=hub.player:GetAttribute("TofAimZoom")}
        end)
        group("camera",function()
            local camera=S.Workspace.CurrentCamera
            return {cameraType=camera and tostring(camera.CameraType),cameraPosition=camera and camera.CFrame.Position,
                cameraSubject=camera and camera.CameraSubject,cameraFocus=camera and camera.Focus and camera.Focus.Position,
                zoomMin=hub.player.CameraMinZoomDistance,zoomMax=hub.player.CameraMaxZoomDistance,fov=camera and camera.FieldOfView}
        end)
        group("input",function() return {mouse=tostring(S.Input.MouseBehavior),icon=S.Input.MouseIconEnabled} end)
        local sample={t=now-self.start,kind="sample",data=Recorder.clean(data)}
        self.ring[#self.ring+1]=sample if #self.ring>24 then table.remove(self.ring,1) end
        if now<self.burstUntil or now>=(self.nextIdle or 0) then
            sample.emitted=true self:record("sample",sample.data,false) self.nextIdle=now+3*self.backoff
        end
    end
    function self:step(now,delta)
        local began = os.clock() self.frameDelta = delta
        if self.closed then return end
        if delta and delta>.1 and now>=(self.nextGap or 0) then
            self.nextGap=now+3
            self:record("performance.frame-gap",{seconds=delta,movement=hub.evidence and hub.evidence.snapshot,
                recorderBusy=self.busy,queued=#self.queue,backoff=self.backoff},true)
        end
        if now >= self.nextSample then self.nextSample = now+.2*self.backoff self:sample(now) end
        if now >= self.nextFlush or #self.queue >= 300 then self:flush() end
        local elapsed = os.clock()-began self.cpu += elapsed self.maxCpu = math.max(self.maxCpu,elapsed)
        if elapsed > .003 or (delta and delta > .08) then self.backoff = math.min(8,self.backoff+1)
        elseif now >= (self.nextRecovery or 0) then self.nextRecovery = now+15 self.backoff = math.max(1,self.backoff-1) end
    end
    function self:finish(reason)
        if self.closed then return end
        self:record("coverage.final",{coverage=hub.coverage,errors=hub.errors},true)
        self:record("session.end",{reason = reason},true) self.finalState=reason self.closed = true self:flush(reason)
    end
    scope:connect(hub.player.AttributeChanged,function(name)
        if name == "HasEscaped" or name == "IsDead" or name == "RankedFinishOrder" then
            self:record("round.flag",{name = name,value = hub.player:GetAttribute(name)},true)
            self:flush("checkpoint") -- Cleanup death flags alone never stop recording.
            if name~="IsDead" and hub.player:GetAttribute(name) then
                task.delay(2,function()
                    if not self.closed then self:record("coverage.match-tail",{coverage=hub.coverage,errors=hub.errors},true) self:flush("match-tail") end
                end)
            end
        end
    end)
    scope:connect(hub.player.CharacterAdded,function(character) self:record("character.added",{character = character},true) end)
    self:record("session.start",{version=hub.version,build=hub.build,settings = hub.cfg,source = hub.configSource},true)
    self:flush()
    return self
end
return Recorder

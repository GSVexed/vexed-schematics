-- Violence District Hub 2.0.0-rc.26
-- Generated from violence-district-hub/src.

local Config = (function()
local Config = {}
Config.file = "VEXED_VD_HUB_CONFIG_v1.json"
Config.categories = {"killer", "survivors", "generators", "pallets", "windows", "hooks", "exits", "traps", "zombies"}
local function clone(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for k, v in pairs(value) do result[k] = clone(v) end
    return result
end
local defaults = {
    schema = 3, page = "Overview", menuVisible = true, menuKey = "RightShift", position = {x = .5, y = .5}, size = {w = 830, h = 650},
    modes = {killer = 2, survivors = 2, generators = 2, pallets = 1, windows = 1, hooks = 1, exits = 2, traps = 1, zombies = 2},
    colours = {killer = "FF687D", survivors = "70BDFF", generators = "F4CD69", pallets = "E9C95E", windows = "B69B46",
        hooks = "EEA56D", exits = "83E9C1", traps = "FF9369", zombies = "B3D378", carrying = "FFBD55"},
    style = {strength = .24, tagSize = 13, distance = 800, playerDistance = 3000, states = true, carryCue = true},
    assist = {gun = false, flashlight = false, skillCheck = false, pallet = false, parry = false,
        fastVault = false, noFall = false, haste = false, shieldSteer = true,
        shieldCharge = true, shieldChargeSeconds = 1.5, shieldMotion = true,
        abyssCrouch = true, radius = 240},
    camera = {zoom = false, zoomDistance = 100000, fov = false, fovValue = 80, preserveAim = true},
}
function Config.defaults() return clone(defaults) end
local function finite(value, fallback, low, high)
    if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then return fallback end
    return math.clamp(value, low, high)
end
function Config.sanitize(raw)
    local result = Config.defaults()
    if type(raw) ~= "table" then return result end
    for _, category in ipairs(Config.categories) do
        result.modes[category] = math.floor(finite(type(raw.modes) == "table" and raw.modes[category], result.modes[category], 0, 2))
    end
    if raw.page == "Assistance" then result.page = "Combat"
    elseif raw.page == "Overview" or raw.page == "Visuals" or raw.page == "Combat"
        or raw.page == "Movement" or raw.page == "Shield" or raw.page == "Camera"
        or raw.page == "Theme" then result.page = raw.page end
    if type(raw.menuVisible) == "boolean" then result.menuVisible = raw.menuVisible end
    if type(raw.menuKey) == "string" and #raw.menuKey <= 24 and raw.menuKey:match("^[%a%d]+$") then result.menuKey = raw.menuKey end
    if type(raw.position) == "table" then
        result.position.x = finite(raw.position.x, .5, .05, .95)
        result.position.y = finite(raw.position.y, .5, .05, .95)
    end
    if type(raw.size) == "table" then
        result.size.w = finite(raw.size.w, 830, 720, 1180)
        result.size.h = finite(raw.size.h, 650, 600, 920)
    end
    for group, template in pairs({style = defaults.style, assist = defaults.assist, camera = defaults.camera}) do
        local supplied = type(raw[group]) == "table" and raw[group] or {}
        for key, default in pairs(template) do
            if type(default) == "boolean" and type(supplied[key]) == "boolean" then result[group][key] = supplied[key] end
        end
    end
    local s, a, c = type(raw.style) == "table" and raw.style or {}, type(raw.assist) == "table" and raw.assist or {}, type(raw.camera) == "table" and raw.camera or {}
    result.style.strength = finite(s.strength, result.style.strength, .05, 1)
    result.style.tagSize = math.floor(finite(s.tagSize, result.style.tagSize, 10, 24))
    result.style.distance = finite(s.distance, result.style.distance, 50, 1000000)
    result.style.playerDistance = finite(s.playerDistance, finite(s.distance, result.style.playerDistance, 50, 1000000), 50, 1000000)
    if type(a.skillCheck) ~= "boolean" then
        result.assist.skillCheck = a.generator == true or a.healing == true or a.special == true
    end
    result.assist.radius = finite(a.radius, result.assist.radius, 30, 2000)
    result.assist.shieldChargeSeconds = math.floor(finite(a.shieldChargeSeconds, 1.5, 1, 3)*10+.5)/10
    result.camera.zoomDistance = finite(c.zoomDistance, result.camera.zoomDistance, 8, 1000000)
    result.camera.fovValue = finite(c.fovValue, result.camera.fovValue, 40, 120)
    if type(raw.colours) == "table" then
        for key in pairs(result.colours) do
            local value = raw.colours[key]
            if type(value) == "string" then
                value = value:gsub("^#", ""):upper()
                if #value == 6 and value:match("^%x+$") then result.colours[key] = value end
            end
        end
    end
    if raw.schema ~= 3 then
        -- Upgrade the original default window; keep custom sizing and colours.
        if type(raw.size)=="table" and raw.size.w==560 and raw.size.h==500 then
            result.size.w,result.size.h=830,650
        end
        -- Only migrate old stock values. Explicit OFFs and custom colours survive.
        if result.colours.pallets == "78DDB8" then result.colours.pallets = defaults.colours.pallets end
        if result.colours.windows == "AFA4FF" then result.colours.windows = defaults.colours.windows end
        if s.strength == .6 then result.style.strength = defaults.style.strength end
        if s.distance == 3000 then result.style.distance = defaults.style.distance end
    end
    return result
end
function Config.load(io)
    if type(io.read) == "function" and type(io.decode) == "function" then
        for _, path in ipairs({Config.file, Config.file .. ".backup"}) do
            local ok, text = pcall(io.read, path)
            if ok and type(text) == "string" and #text <= 131072 then
                local decoded, value = pcall(io.decode, text)
                if decoded and type(value) == "table" and (value.schema == 1 or value.schema == 2 or value.schema == 3) then return Config.sanitize(value), path end
            end
        end
    end
    return Config.defaults(), "defaults"
end
function Config.save(io, value)
    if type(io.write) ~= "function" then return false, "File saving is unavailable" end
    local ok, result = pcall(function()
        local text = io.encode(Config.sanitize(value))
        io.write(Config.file .. ".backup", text)
        io.write(Config.file, text)
    end)
    return ok, result
end
return Config

end)()

local Scope = (function()
local Scope = {}
Scope.__index = Scope
function Scope.new() return setmetatable({alive = true, tasks = {}, children = {}}, Scope) end
function Scope:add(dispose)
    if not self.alive then pcall(dispose) return dispose end
    self.tasks[#self.tasks + 1] = dispose
    return dispose
end
function Scope:connect(signal, callback)
    local connection = signal:Connect(function(...)
        if self.alive then callback(...) end
    end)
    self:add(function() connection:Disconnect() end)
    return connection
end
function Scope:child()
    local child = Scope.new()
    if not self.alive then child:destroy() return child end
    self.children[child] = true
    child.parent = self
    return child
end
function Scope:patch(target, key, wrapper)
    if not self.alive then return nil end
    local original = target[key]
    target[key] = wrapper
    self:add(function() if target[key] == wrapper then target[key] = original end end)
    return original
end
function Scope:destroy()
    if not self.alive then return end
    self.alive = false
    local children = {}
    for child in pairs(self.children) do children[#children + 1] = child end
    for _, child in ipairs(children) do child:destroy() end
    if self.parent then self.parent.children[self] = nil self.parent = nil end
    for i = #self.tasks, 1, -1 do pcall(self.tasks[i]) end
    table.clear(self.tasks)
    table.clear(self.children)
end
return Scope

end)()

local Rules = (function()
local Rules = {}
function Rules.mode(current, selected) return current == selected and 0 or selected end
function Rules.role(player)
    local ranked = player:GetAttribute("RankedRole")
    local team = player.Team and player.Team.Name
    if team == "Killer" then return "killer" end
    if team == "Survivors" then return "survivors" end
    if team then return nil end
    if ranked == "Killer" then return "killer" end
    if ranked == "Survivor" then return "survivors" end
end
function Rules.percent(value)
    if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then return nil end
    return tostring(math.floor(math.clamp(value, 0, 100) + .5)) .. "%"
end
-- Zombie waves may use generic names and may not carry a Zombie tag.
-- Generic NPC fallback is round-scoped and excludes real player characters.
function Rules.zombie(model, isPlayer, allowGeneric)
    if isPlayer or not model:IsA("Model") then return false end
    local ancestor = model.Parent
    while ancestor do
        if ancestor:IsA("WorldModel") or ancestor:IsA("ViewportFrame") then return false end
        ancestor = ancestor.Parent
    end
    local humanoid = model:FindFirstChildOfClass("Humanoid")
    local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
    if not humanoid and not root then return false end
    local name = string.lower(model.Name)
    local kind = string.lower(tostring(model:GetAttribute("NPCType") or model:GetAttribute("CreatureType")
        or model:GetAttribute("EnemyType") or model:GetAttribute("EntityType") or ""))
    local explicit = name:find("zombie", 1, true) ~= nil or name:find("undead", 1, true) ~= nil
        or name:find("infected", 1, true) ~= nil or kind:find("zombie", 1, true) ~= nil
        or kind:find("undead", 1, true) ~= nil or kind:find("infected", 1, true) ~= nil
        or model:GetAttribute("IsZombie") == true or model:GetAttribute("Zombie") == true or model:HasTag("Zombie")
    if explicit then return true end
    return allowGeneric == true and humanoid ~= nil and humanoid.Health > 0 and root ~= nil
end
function Rules.skill(offset, previous, delta, speed)
    if type(offset) ~= "number" or offset ~= offset then return false end
    if offset >= 102 and offset <= 116 then return true end
    if offset >= 96 and offset < 102 then
        local advance = math.clamp(delta or 1 / 60, 0, .05) * (speed or 360 / 1.3)
        return offset + advance >= 102
    end
    return previous ~= nil and previous < 102 and offset > 116 and offset < 145
end
-- Killer identity is replicated on the *character* model. Confirmed in
-- VD match capture 11007: Workspace.<killer>.MorphedKiller = "Abysswalker".
-- Never infer identity from a username, skin color or guessed roster.
function Rules.text(category, object, player)
    if player then
        if category == "killer" and typeof(object) == "Instance" then
            local raw = object:GetAttribute("MorphedKiller")
            if type(raw) == "string" then
                local chosen = raw:match("^%s*(.-)%s*$")
                if chosen and #chosen > 0 and #chosen <= 36
                    and chosen ~= "None" and chosen ~= "nil" and chosen ~= "Unknown" then
                    return player.Name .. " [" .. chosen .. "]"
                end
            end
        end
        return player.Name
    end
    if category == "generators" then return Rules.percent(object:GetAttribute("RepairProgress")) or "GEN" end
    return ({pallets = "PALLET", windows = "WINDOW", hooks = "HOOK", exits = "EXIT", traps = "TRAP", zombies = "zombie"})[category] or ""
end
return Rules

end)()

local Bootstrap = (function()
local Bootstrap = {}
Bootstrap.source = [==[
-- Vexed Violence District bootstrap v2 (owned autoexec file).
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 6739698191 then return end
local env = type(getgenv) == "function" and getgenv() or _G
local state = env.VEXED_VD_BOOT
if type(state) == "table" and state.job == game.JobId then
    if state.loading or state.unloaded or (state.hub and state.hub.active) then return end
end
state = {job = game.JobId,loading = true,unloaded = false}
env.VEXED_VD_BOOT = state
for attempt=1,3 do
    if state.unloaded then break end
    local ok,body = pcall(function()
        return game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/vd-rc26-premium-ui-overhaul-20261203/roblox-tools/violence-district-hub-v2.0.0-rc.26.lua")
    end)
    if ok and type(body) == "string" and body:sub(1,57):find("Violence District Hub 2.0.0-rc.26",1,true) then
        local chunk,err = loadstring(body)
        if chunk then
            local ran,result = pcall(chunk)
            if ran and type(result) == "table" and result.active then state.hub = result break end
            warn("[VD HUB] Startup failed; no automatic re-execution in this client.")
            break
        else warn("[VD HUB] Download could not compile: "..tostring(err)) break end
    end
    if attempt < 3 then task.wait(attempt) end
end
state.loading = false
]==]
return Bootstrap

end)()

local Recorder = (function()
local Recorder = {}
Recorder.schema = "VD_HUB_DIAG_MANIFEST_V1"
local function finite(value) return type(value) == "number" and value == value and math.abs(value) < math.huge end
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
        local ok,name=pcall(function() return value:GetFullName() end)
        return boundedString(ok and name or "<inaccessible-instance>",240)
    end
    if kind ~= "table" then return boundedString(tostring(value),120) end
    if depth >= 5 or seen[value] then return "<bounded>" end
    seen[value] = true
    local out,count = {},0
    -- String keys avoid Roblox JSON's ambiguous sparse/mixed numeric tables.
    for key,v in pairs(value) do
        count += 1 if count > 64 then out._omitted = true break end
        if type(key) == "string" or type(key) == "number" then out[boundedString(tostring(key),64)] = Recorder.clean(v,depth+1,seen) end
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
        start = os.clock(),nextSample = 0,nextFlush = 0,burstUntil = 0,nextBurst = 0,backoff = 1,cpu = 0,maxCpu = 0,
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
            dropped = self.dropped,coalesced = self.coalesced,failures = self.failures,backoff = self.backoff,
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
                self.failures += 1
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
            self:record("performance.frame-gap",{seconds=delta,movement=hub.evidence and hub.evidence.snapshot},true)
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

end)()

local Cursor = (function()
-- Mouse ownership is independent of GuiButton.Modal (which changes native mouse behaviour).
local Cursor = {}
function Cursor.mount(hub)
    local S, scope = hub.S, hub.scope:child()
    local self = {open = false, held = false, nativeEmote = false, nextScan = 0, nativeModal = false}
    local input = S.Input
    local function gameplay()
        local camera=S.Workspace.CurrentCamera
        return hub:roundActive() and (not camera or camera.CameraType ~= Enum.CameraType.Scriptable)
    end
    self.gameplay = gameplay
    local function nativeMenu(ignoreHubText)
        if S.Gui and S.Gui.MenuIsOpen then return true end
        local focused = input:GetFocusedTextBox()
        if focused and not (ignoreHubText and hub.ui and focused:IsDescendantOf(hub.ui.gui)) then return true end
        if self.nativeEmote then return true end
        -- Only the small set of actual native modal controls is retained.
        for button in pairs(self.modals) do
            if not button.Parent then self.modals[button] = nil
            elseif button.Modal then
                local node, visible = button, true
                while node and node ~= hub.player do
                    if node:IsA("GuiObject") and not node.Visible then visible = false break end
                    if node:IsA("LayerCollector") and not node.Enabled then visible = false break end
                    node = node.Parent
                end
                if visible then return true end
            end
        end
        return false
    end
    self.nativeMenu = nativeMenu
    self.modals = setmetatable({}, {__mode = "k"})
    local pg = hub.player:FindFirstChildOfClass("PlayerGui")
    local function inspect(object)
        if object:IsA("GuiButton") and object.Modal and not (hub.ui and object:IsDescendantOf(hub.ui.gui)) then self.modals[object] = true end
    end
    if pg then
        for _, object in ipairs(pg:GetDescendants()) do inspect(object) end
        scope:connect(pg.DescendantAdded, inspect)
    end
    -- Refresh GUI modal membership infrequently; no world scan or per-frame descendants walk.
    local function refreshModals(now)
        if now < self.nextScan then return end
        self.nextScan = now + 2
        if pg then for _, object in ipairs(pg:GetDescendants()) do inspect(object) end end
    end
    local function write(behavior, icon)
        if input.MouseBehavior ~= behavior then input.MouseBehavior = behavior end
        if input.MouseIconEnabled ~= icon then input.MouseIconEnabled = icon end
        self.lastBehavior, self.lastIcon = behavior, icon
    end
    function self:release()
        if not self.held then return end
        self.held = false
        if nativeMenu() then
            -- Native UI owns the pointer now. Never restore a game lock over it.
            if input.MouseBehavior == self.lastBehavior then input.MouseBehavior = Enum.MouseBehavior.Default end
            if input.MouseIconEnabled == self.lastIcon then input.MouseIconEnabled = true end
        elseif gameplay() then
            write(Enum.MouseBehavior.LockCenter, false)
        else
            if input.MouseBehavior == self.lastBehavior then input.MouseBehavior = self.originalBehavior end
            if input.MouseIconEnabled == self.lastIcon then input.MouseIconEnabled = self.originalIcon end
        end
    end
    function self:cameraHold()
        local camera = S.Workspace.CurrentCamera
        return hub.active and hub.ui and hub.ui.window.Visible and hub:isFocused()
            and camera and camera.CameraType ~= Enum.CameraType.Scriptable and not nativeMenu(true)
            and input:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
    end
    function self:step()
        refreshModals(os.clock())
        local open = hub.active and hub.ui and hub.ui.window.Visible
        if open then
            if not self.held then
                self.originalBehavior, self.originalIcon = input.MouseBehavior, input.MouseIconEnabled
                self.held = true
            end
            local looking = self:cameraHold() == true
            if hub.ui.setCameraLooking then hub.ui:setCameraLooking(looking) end
            if looking then write(gameplay() and Enum.MouseBehavior.LockCenter or Enum.MouseBehavior.LockCurrentPosition,false)
            else write(Enum.MouseBehavior.Default,true) end
        else
            if hub.ui and hub.ui.setCameraLooking then hub.ui:setCameraLooking(false) end
            self:release()
            -- The game's camera utility can cache a temporary unlocked state. Reassert
            -- its documented round lock while playing, but yield to native UI/focus.
            if hub.active and hub:isFocused() and not nativeMenu() and gameplay() then
                write(Enum.MouseBehavior.LockCenter, false)
            end
        end
        if open ~= self.open then
            self.open = open
            hub:record("cursor.transition", {open = open, gameplay = gameplay(), nativeMenu = nativeMenu(),
                behavior = tostring(input.MouseBehavior), icon = input.MouseIconEnabled}, true)
        end
    end
    local function emote(inputObject, down)
        local keys = hub.assist and hub.assist.modules.keybinds
        if keys and type(keys.matches) == "function" then
            local ok, matched = pcall(keys.matches, "emote", inputObject)
            if ok and matched then self.nativeEmote = down end
        end
    end
    scope:connect(input.InputBegan, function(object, processed)
        if not processed then emote(object,true) end
        if object.UserInputType == Enum.UserInputType.MouseButton2 then self:step() end
    end)
    scope:connect(input.InputEnded, function(object)
        emote(object,false)
        if object.UserInputType == Enum.UserInputType.MouseButton2 then self:step() end
    end)
    scope:connect(input.WindowFocusReleased, function() self.nativeEmote = false end)
    scope:add(function() self:release() end)
    return self
end
return Cursor

end)()

local Camera = (function()
-- Native camera callbacks may run in a different script/security context.
-- Their wrappers read plain cached values only; all hub/UI/engine inspection
-- happens in our isolated pre-camera step, never inside the native update.
local Camera = {}
function Camera.mount(hub)
    local S,scope = hub.S,hub.scope:child()
    local self={scope=scope,wheel=0,ready=false,state={hold=false,zoom=false},stableSince=nil,lastCamera=nil}
    local function calculate()
        local camera=S.Workspace.CurrentCamera
        local character=hub.player.Character
        local root=character and character:FindFirstChild("HumanoidRootPart")
        local custom=camera and camera.CameraType~=Enum.CameraType.Scriptable
        local subject=camera and camera.CameraSubject
        if not hub.active or not hub:roundActive() or not custom or not subject or not subject.Parent or not root then
            self.stableSince=nil self.wheel=0 self.state.hold,self.state.zoom=false,false return
        end
        if self.lastCamera~=camera or self.lastCharacter~=character then
            self.lastCamera,self.lastCharacter,self.stableSince=camera,character,nil
        end
        self.stableSince=self.stableSince or os.clock()
        local focused=hub:isFocused()
        local menu=S.Gui and S.Gui.MenuIsOpen
        local typing=S.Input:GetFocusedTextBox()~=nil
        local aiming=hub.cfg.camera.preserveAim and hub.player:GetAttribute("TofAimZoom")==true
        self.state.hold=not menu and focused and hub.cursor and hub.cursor:cameraHold()==true or false
        self.state.zoom=hub.cfg.camera.zoom==true and Rules.role(hub.player)=="survivors" and focused
            and not menu and not typing and not aiming and (not hub.cfg.menuVisible or self.state.hold)
        if not self.state.zoom then self.wheel=0 end
    end
    function self:update()
        local ok,err=pcall(calculate)
        if not ok then
            self.state.hold,self.state.zoom=false,false self.stableSince=nil self.wheel=0
            hub:report("camera-state",err)
        end
    end
    function self:canApply()
        return self.stableSince~=nil and os.clock()-self.stableSince>=1
    end
    scope:connect(S.Input.InputChanged,function(input,processed)
        if input.UserInputType~=Enum.UserInputType.MouseWheel or processed then return end
        self:update()
        if not self.state.zoom then return end
        local z=input.Position.Z
        if type(z)=="number" and z==z and math.abs(z)<100 then self.wheel=math.clamp(self.wheel-z,-12,12) end
    end)
    scope:connect(S.Input.WindowFocusReleased,function()
        self.wheel=0 self.state.hold,self.state.zoom=false,false
    end)
    local renderName="VexedVD_CameraState"
    S.Run:BindToRenderStep(renderName,Enum.RenderPriority.Camera.Value-2,function() self:update() end)
    scope:add(function()
        self.state.hold,self.state.zoom=false,false self.wheel=0
        S.Run:UnbindFromRenderStep(renderName)
    end)
    function self:mountModule()
        if not scope.alive or not self:canApply() then return end
        local scripts=hub.player:FindFirstChild("PlayerScripts")
        local module=scripts and hub:module("PlayerModule.CameraModule.CameraInput",scripts)
        if not scope.alive then return end
        if not module or type(module.getZoomDelta)~="function" or type(module.getRotationActivated)~="function"
            or type(module.resetInputForFrameEnd)~="function" then return end
        if self.module==module then return end
        if self.patchScope then self.patchScope:destroy() end
        local own=scope:child() self.patchScope,self.module=own,module
        local zoom,rotation,reset,panning=module.getZoomDelta,module.getRotationActivated,module.resetInputForFrameEnd,module.getPanning
        own:patch(module,"getZoomDelta",function(...)
            local amount=zoom(...)
            if self.state.zoom and amount==0 then return self.wheel end
            return amount
        end)
        own:patch(module,"getRotationActivated",function(...)
            if self.state.hold then return true end
            return rotation(...)
        end)
        if type(panning)=="function" then
            own:patch(module,"getPanning",function(...)
                if self.state.hold then return true end
                return panning(...)
            end)
        end
        own:patch(module,"resetInputForFrameEnd",function(...)
            self.wheel=0 return reset(...)
        end)
        self.ready=true
        hub:record("camera.native-input-attached",{cachedState=true,zoom=true,rightMouse=true},true)
    end
    return self
end
return Camera

end)()

local Visuals = (function()
local Visuals = {}
local awakeFlags={"IsAwake","Awake","Awakened","IsAwakened","ZombieAwake","ZombieActive","IsZombieActive","Activated","IsActive","Active"}
-- A Zombie-tagged or humanoid model can be an inert sleeper/statue.
-- Do not create an aura/tag until it has an explicit awake signal OR
-- replicated, sustained locomotion. Once it has awakened, idle pauses
-- should not make it disappear from ESP.
local sleepingFlags={"Dormant","IsDormant","ZombieDormant","Sleeping","IsSleeping","Asleep"}
local stateFlags={"ZombieState","AIState","NPCState","State","Status"}
local awakeStates={awake=true,awakened=true,active=true,activated=true,alerted=true,aggro=true,aggressive=true,
    chasing=true,pursuing=true,hunting=true,moving=true,walking=true,attacking=true}
local sleepingStates={dormant=true,asleep=true,sleeping=true,inactive=true,disabled=true,unawakened=true}
local function zombieSignal(model,humanoid,root)
    local awake=false
    for _,node in ipairs({model,humanoid,root}) do
        for _,name in ipairs(sleepingFlags) do
            if node:GetAttribute(name)==true then return false,"dormant-attribute" end
        end
        for _,name in ipairs(awakeFlags) do
            local value=node:GetAttribute(name)
            if value==false then return false,"not-awakened-attribute" end
            if value==true then awake=true end
        end
        for _,name in ipairs(stateFlags) do
            local value=node:GetAttribute(name)
            if type(value)=="string" then
                local normalized=value:lower():gsub("[%s_%-]","")
                if sleepingStates[normalized] then return false,"dormant-state" end
                if awakeStates[normalized] then awake=true end
            end
        end
    end
    return awake and true or nil,awake and "awake-attribute" or "unknown-state"
end
local function zombieAwake(entry,now)
    local model=entry.object
    local humanoid=model:FindFirstChildOfClass("Humanoid")
    local root=model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
    if not humanoid or humanoid.Health<=0 or not root or not root:IsA("BasePart") then
        entry.zombieMotion=nil
        return false,"no-live-mover"
    end
    local memory=entry.zombieMotion
    if not memory or memory.root~=root then
        memory={root=root,position=root.Position,at=now,continuous=0,awakened=false}
        entry.zombieMotion=memory
    end
    local signal,reason=zombieSignal(model,humanoid,root)
    if signal==false then
        memory.awakened=false
        memory.continuous=0
    elseif signal==true then
        memory.awakened=true
    elseif not memory.awakened then
        local dt=now-memory.at
        if dt>=.12 and dt<=.7 then
            local displacement=root.Position-memory.position
            local horizontal=Vector3.new(displacement.X,0,displacement.Z).Magnitude
            local speed=horizontal/dt
            local velocity=root.AssemblyLinearVelocity
            local physical=Vector3.new(velocity.X,0,velocity.Z).Magnitude
            -- Ignore stationary dormant rigs and isolated spawn/reposition
            -- jumps; require two consecutive plausible walking samples.
            local walking=not root.Anchored and humanoid.WalkSpeed>.1 and
                speed>=1.15 and speed<=34 and (physical>=.5 or humanoid.MoveDirection.Magnitude>.1)
            memory.continuous=walking and math.min(memory.continuous+1,2) or 0
            if memory.continuous>=2 then memory.awakened=true reason="locomotion-confirmed" end
        elseif dt>.7 then
            memory.continuous=0
        end
    end
    memory.position,memory.at=root.Position,now
    return memory.awakened,reason
end
local tags = {Generator = "generators", GeneratorPoint = "generators", pallet = "pallets", PalletPoint = "pallets",
    window = "windows", VaultPoint = "windows", Spike = "hooks", HookPoint = "hooks", UnhookPoint = "hooks",
    Exit = "exits", BearTrap = "traps", Zombie = "zombies"}
local priority = {killer = 1, survivors = 2, traps = 3, zombies = 4, generators = 5, exits = 6, pallets = 7, windows = 8, hooks = 9}
local function part(object)
    if object:IsA("BasePart") then return object end
    if object:IsA("Model") and object.PrimaryPart then return object.PrimaryPart end
    return object:FindFirstChild("Head") or object:FindFirstChild("HookPoint", true)
        or object:FindFirstChild("Main", true) or object:FindFirstChildWhichIsA("BasePart", true)
end
-- Player ownership must override inferred NPC type even while a character is
-- spawning or its Player.Character reference has not been assigned yet.
local function playerFor(services, object)
    local node = object
    while node and node ~= services.Workspace do
        if node:IsA("Model") then
            local mapped = services.Players:GetPlayerFromCharacter(node)
            if mapped then return mapped end
            for _, player in ipairs(services.Players:GetPlayers()) do
                if player.Character == node or player.Name == node.Name then return player end
            end
        end
        node = node.Parent
    end
    return nil
end
local function owner(services, object) return playerFor(services, object) ~= nil end
local function previewRig(services, object)
    local node = object
    while node and node ~= services.Workspace do
        local name = node.Name:lower()
        if name == "lobby" or name == "template" or name == "preview" then return true end
        node = node.Parent
    end
    return false
end
local function logical(services, object, category)
    if not object:IsDescendantOf(services.Workspace) then return nil end
    if category == "traps" and owner(services, object) then return nil end
    if category == "zombies" and (owner(services, object) or previewRig(services, object)) then return nil end
    local node, closest = object, nil
    while node and node ~= services.Workspace do
        if node:IsA("Model") then
            closest = closest or node
            local name = string.lower(node.Name)
            if category == "generators" and (node:HasTag("Generator") or node:GetAttribute("RepairProgress") ~= nil) then return node end
            if category == "pallets" and (node:HasTag("pallet") or name == "newpallet" or name == "pallet") then return node end
            if category == "windows" and name == "window" then return node end
            if category == "hooks" and (node:HasTag("Spike") or name == "hook") then return node end
            if category == "traps" and (node:HasTag("BearTrap") or name == "beartrap") then return node end
            if category == "zombies" then return node end
            if category == "exits" and (name == "gate" or name == "exitgate") then return node end
        end
        node = node.Parent
    end
    return closest and closest.Name ~= "Map" and closest.Name ~= "Workspace" and closest or object
end
function Visuals.mount(hub)
    local S, scope = hub.S, hub.scope:child()
    local self = {entries = {}, scope = scope, next = 0, highlightCount = 0}
    local folder = Instance.new("Folder")
    folder.Name, folder.Parent = "VexedVD_Visuals", S.Workspace
    self.folder = folder
    scope:add(function() folder:Destroy() end)
    local function destroyView(entry)
        if entry.highlight then entry.highlight:Destroy() entry.highlight = nil end
        if entry.aura then entry.aura:Destroy() entry.aura = nil end
        if entry.billboard then entry.billboard:Destroy() entry.billboard, entry.label = nil, nil end
    end
    local function remove(object)
        local entry = self.entries[object]
        if entry then
            self.entries[object] = nil
            entry.scope:destroy()
            destroyView(entry)
        end
    end
    local function add(object, category, player)
        if not object or not object:IsDescendantOf(S.Workspace) then return end
        if category == "zombies" then
            if previewRig(S, object) then return end
            local realPlayer = playerFor(S, object)
            if realPlayer then
                if realPlayer.Character ~= object or realPlayer == hub.player then return end
                player, category = realPlayer, Rules.role(realPlayer)
                if not category then return end
            end
        end
        if player == hub.player then return end
        local old = self.entries[object]
        if old then
            if old.player and not player then
                old.category = Rules.role(old.player)
            else
                old.category, old.player = category, player or old.player
            end
            return
        end
        local entry = {object = object, category = category, player = player, scope = scope:child()}
        hub:record("visual.discovered", {target = object, category = category}, false)
        self.entries[object] = entry
        entry.scope:connect(object.AncestryChanged, function()
            if not object:IsDescendantOf(S.Workspace) then remove(object) end
        end)
        entry.scope:connect(object.AttributeChanged, function() self.next = 0 end)
    end
    self.add, self.remove = add, remove
    local function tagged(object, category)
        local target = logical(S, object, category)
        if target then add(target, category) end
    end
    for tag, category in pairs(tags) do
        for _, object in ipairs(S.Tags:GetTagged(tag)) do tagged(object, category) end
        scope:connect(S.Tags:GetInstanceAddedSignal(tag), function(object) tagged(object, category) self.next = 0 end)
        scope:connect(S.Tags:GetInstanceRemovedSignal(tag), function() self.next = 0 end)
    end
    local players = {}
    local function watchPlayer(player)
        if players[player] then return end
        local own = scope:child()
        players[player] = own
        local function attach(character)
            local category = Rules.role(player)
            if category then add(character, category, player) else remove(character) end
        end
        if player.Character then attach(player.Character) end
        own:connect(player.CharacterAdded, attach)
        own:connect(player.CharacterRemoving, remove)
        own:connect(player:GetPropertyChangedSignal("Team"), function()
            if player.Character then attach(player.Character) end
            self.next = 0
        end)
        own:connect(player.AttributeChanged, function(name)
            if name == "RankedRole" and player.Character then attach(player.Character) end
            self.next = 0
        end)
    end
    for _, player in ipairs(S.Players:GetPlayers()) do watchPlayer(player) end
    scope:connect(S.Players.PlayerAdded, watchPlayer)
    scope:connect(S.Players.PlayerRemoving, function(player)
        if player.Character then remove(player.Character) end
        if players[player] then players[player]:destroy() players[player] = nil end
    end)
    local function npc(object)
        -- Zombie models can arrive before their Humanoid or HumanoidRootPart.
        if object:IsA("Humanoid") or (object:IsA("BasePart") and
            (object.Name == "HumanoidRootPart" or object.Name == "Head")) then object = object.Parent end
        if not object or not object:IsA("Model") or not object:IsDescendantOf(S.Workspace) then return end
        if owner(S, object) or S.Players:FindFirstChild(object.Name) then return end
        if Rules.zombie(object, false, hub:roundActive()) then add(object, "zombies") end
    end
    scope:connect(S.Workspace.DescendantAdded, npc)
    local scanning, roundScanned = false, false
    local function scanNpcRigs()
        if scanning then return end
        scanning = true
        task.spawn(function()
            local ok, descendants = pcall(S.Workspace.GetDescendants, S.Workspace)
            if ok then
                for i, object in ipairs(descendants) do
                    if not scope.alive then return end
                    if object:IsA("Humanoid") or (object:IsA("Model") and object:HasTag("Zombie")) then npc(object) end
                    if i % 300 == 0 then task.wait() end
                end
            end
            scanning = false
        end)
    end
    scanNpcRigs()
    local function colour(entry)
        local cfg, object = hub.cfg, entry.object
        local hex = cfg.colours[entry.category]
        local bottom = entry.category == "windows" and object:FindFirstChild("Bottom",true)
        if entry.category == "killer" and cfg.style.carryCue and object:GetAttribute("IsCarrying") then hex = cfg.colours.carrying end
        if cfg.style.states then
            if entry.category == "generators" then
                if object:GetAttribute("ProgressPaused") then return Color3.fromRGB(238, 165, 109) end
                if object:GetAttribute("Regressing") or object:GetAttribute("IsRegressing") then return Color3.fromRGB(255, 113, 133) end
            elseif entry.category == "hooks" then
                local hook = object:FindFirstChild("HookPoint", true)
                if object:GetAttribute("Occupied") or object:GetAttribute("IsHooked") or (hook and hook:HasTag("UnhookPoint")) then
                    return Color3.fromRGB(255, 113, 133)
                end
            elseif entry.category == "windows" and (object:HasTag("Blocked") or object:GetAttribute("Blocked") or object:GetAttribute("IsBlocked") or (bottom and bottom:HasTag("Blocked"))) then
                return Color3.fromRGB(255, 113, 133)
            elseif entry.category == "pallets" and (object:GetAttribute("PalletState") == "Dropped" or object:GetAttribute("PalletState") == "Recovering") then
                return Color3.fromRGB(238, 165, 109)
            end
        end
        return Color3.fromHex(hex)
    end
    local function placeTag(entry)
        local anchor, object = entry.anchor, entry.object
        local offset = anchor.Size.Y * .5 + 1
        if entry.category == "windows" then entry.billboard.StudsOffsetWorldSpace = Vector3.new(0,5,0) return end
        if object:IsA("Model") then
            local ok, cf, size = pcall(object.GetBoundingBox, object)
            if ok and size.Y == size.Y and size.Y < 500 and math.abs(cf.Position.Y) < math.huge then
                offset = cf.Position.Y + size.Y * .5 - anchor.Position.Y + 1
            end
        end
        if offset ~= offset or math.abs(offset) == math.huge then offset = 3 end
        entry.billboard.StudsOffsetWorldSpace = Vector3.new(0, math.clamp(offset, .8, 500), 0)
    end
    function self:step(now)
        local activeRound = hub:roundActive()
        if activeRound and not roundScanned then
            roundScanned = true
            scanNpcRigs()
        elseif not activeRound then roundScanned = false end
        if now < self.next then return end
        self.next = now + .2
        local camera = S.Workspace.CurrentCamera
        if not camera then return end
        local candidates = {}
        for object, entry in pairs(self.entries) do
            if entry.category == "zombies" then
                local realPlayer = playerFor(S, object)
                if realPlayer and realPlayer ~= hub.player and realPlayer.Character == object then
                    entry.player, entry.category = realPlayer, Rules.role(realPlayer)
                elseif realPlayer or previewRig(S, object) then
                    remove(object)
                end
            end
            if not self.entries[object] or not object:IsDescendantOf(S.Workspace) then remove(object)
            else
                if entry.player then entry.category = Rules.role(entry.player) end
                local anchor = entry.category == "windows" and object:FindFirstChild("Bottom", true) or part(object)
                local mode = hub.cfg.modes[entry.category] or 0
                local humanoid = object:FindFirstChildOfClass("Humanoid")
                local dead = entry.player and (entry.player:GetAttribute("IsDead") == true or entry.player:GetAttribute("HasEscaped") == true)
                if humanoid and humanoid.Health <= 0 then dead = true end
                if entry.category == "pallets" and object:GetAttribute("PalletState") == "Broken" then dead = true end
                if entry.category == "generators" then
                    local progress = object:GetAttribute("RepairProgress")
                    if object:GetAttribute("Completed") == true or (type(progress) == "number" and progress >= 100) then dead = true end
                end
                local held = entry.category == "traps" and owner(S, object)
                local sleeping=false
                if entry.category == "zombies" then
                    local awake,reason=zombieAwake(entry,now)
                    sleeping=not awake
                    if entry.zombieLastWake ~= awake then
                        if awake or entry.zombieLastWake==true then
                            hub:record("visual.zombie-awake",{target=object,awake=awake,reason=reason},false)
                        end
                        entry.zombieLastWake=awake
                    end
                end
                if mode > 0 and not dead and not held and not sleeping and anchor and anchor:IsA("BasePart") then
                    local distance = (anchor.Position - camera.CFrame.Position).Magnitude
                    entry.maxDistance = entry.player and hub.cfg.style.playerDistance or hub.cfg.style.distance
                    if distance <= entry.maxDistance then
                        entry.anchor, entry.distance, entry.mode = anchor, distance, mode
                        candidates[#candidates + 1] = entry
                    else destroyView(entry) end
                else destroyView(entry) end
            end
        end
        table.sort(candidates, function(a, b)
            local ap,bp = a.player ~= nil,b.player ~= nil
            if ap ~= bp then return ap end
            return a.distance + priority[a.category] * 2 < b.distance + priority[b.category] * 2
        end)
        local active = 0
        for _, entry in ipairs(candidates) do
            local col = colour(entry)
            -- Destroy disabled highlights: even disabled instances use engine slots.
            if active < 96 then
                if entry.category == "windows" then
                    -- Transparent vault markers cannot reliably render with Highlight.
                    -- The adornment follows the actual vault surface dimensions, not an invented opening.
                    if entry.highlight then entry.highlight:Destroy() entry.highlight = nil end
                    if not entry.aura then
                        local aura = Instance.new("BoxHandleAdornment")
                        aura.Name, aura.AlwaysOnTop, aura.ZIndex = "VD_WindowAura", true, 1
                        aura.Parent = folder entry.aura = aura
                        hub:record("visual.window", {target = entry.object, anchor = entry.anchor, transparency = entry.anchor.Transparency,
                            localTransparency = entry.anchor.LocalTransparencyModifier, size = entry.anchor.Size, renderer = "vault-surface"}, false)
                    end
                    local size = entry.anchor.Size
                    entry.aura.Adornee = entry.anchor
                    entry.aura.Size = size + Vector3.new(.025,.025,.025)
                    entry.aura.CFrame = CFrame.new()
                    entry.aura.Color3, entry.aura.Transparency = col, 1-hub.cfg.style.strength
                    active = active + 1
                else
                if not entry.highlight then
                    entry.highlight = Instance.new("Highlight")
                    entry.highlight.Name, entry.highlight.Adornee = "VD_" .. entry.category, entry.object
                    entry.highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                    entry.highlight.Parent = folder
                end
                active = active + 1
                local hollow = entry.category == "killer" or entry.category == "survivors" or entry.category == "zombies"
                entry.highlight.FillTransparency = hollow and 1 or (1 - hub.cfg.style.strength)
                entry.highlight.OutlineTransparency = hollow and (1 - hub.cfg.style.strength) * .35 or 1
                entry.highlight.FillColor, entry.highlight.OutlineColor = col, col
                end
            else
                if entry.highlight then entry.highlight:Destroy() entry.highlight = nil end
                if entry.aura then entry.aura:Destroy() entry.aura = nil end
                if not entry.budgetLogged then hub:record("visual.budget",{target = entry.object,category = entry.category},false) entry.budgetLogged = true end
            end
            if entry.mode == 2 then
                if not entry.billboard then
                    local gui = Instance.new("BillboardGui")
                    gui.Name, gui.AlwaysOnTop, gui.LightInfluence = "VD_Tag", true, 0
                    gui.Size = UDim2.fromOffset(240, 27)
                    gui.Parent = folder
                    local label = Instance.new("TextLabel")
                    label.Size, label.BackgroundTransparency, label.BorderSizePixel = UDim2.fromScale(1, 1), 1, 0
                    label.Font, label.TextStrokeTransparency = Enum.Font.GothamMedium, .45
                    label.TextTruncate = Enum.TextTruncate.AtEnd
                    label.Parent = gui
                    entry.billboard, entry.label = gui, label
                end
                entry.billboard.Adornee, entry.billboard.MaxDistance = entry.anchor, entry.maxDistance
                -- Width only grows for the killer identity; all other tags
                -- and both hollow-outline render modes remain unchanged.
                entry.billboard.Size = UDim2.fromOffset(entry.category == "killer" and 360 or 240, 27)
                entry.label.Text = Rules.text(entry.category, entry.object, entry.player)
                entry.label.TextSize, entry.label.TextColor3 = hub.cfg.style.tagSize, col
                placeTag(entry)
            elseif entry.billboard then
                entry.billboard:Destroy() entry.billboard, entry.label = nil, nil
            end
        end
        self.highlightCount = active
        local counts={}
        for _,entry in pairs(self.entries) do
            local c=entry.category counts[c]=counts[c] or {known=0,rendered=0,tags=0}
            counts[c].known+=1
            if entry.highlight or entry.aura then counts[c].rendered+=1 end
            if entry.label then counts[c].tags+=1 end
        end
        hub:cover("visuals","render-observed",{categories=counts,rendered=active})
    end
    scope:add(function()
        for object in pairs(self.entries) do remove(object) end
        table.clear(players)
    end)
    return self
end
return Visuals

end)()

local Assist = (function()
local Assist = {}
local function path(root, names)
    local object = root
    for name in names:gmatch("[^.]+") do object = object and object:FindFirstChild(name) end
    return object
end
local function down(input, key)
    local ok, value = pcall(function()
        if key == "MouseButton1" then return input:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) end
        if key == "MouseButton2" then return input:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) end
        if key == "MouseButton3" then return input:IsMouseButtonPressed(Enum.UserInputType.MouseButton3) end
        return input:IsKeyDown(Enum.KeyCode[key])
    end)
    return ok and value == true
end
local function vkey(name)
    if type(name) ~= "string" then return nil end
    if #name == 1 then return string.byte(name:upper()) end
    local f = name:match("^F(%d+)$")
    if f then return 111 + tonumber(f) end
    return ({Space = 32, LeftShift = 160, RightShift = 161, LeftControl = 162, RightControl = 163,
        LeftAlt = 164, RightAlt = 165, Return = 13, Tab = 9, Backspace = 8,
        Zero = 48, One = 49, Two = 50, Three = 51, Four = 52, Five = 53, Six = 54, Seven = 55, Eight = 56, Nine = 57,
        Minus = 189, Equals = 187, LeftBracket = 219, RightBracket = 221, BackSlash = 220,
        Semicolon = 186, Quote = 222, Comma = 188, Period = 190, Slash = 191, Backquote = 192})[name]
end
function Assist.mount(hub)
    local S, scope = hub.S, hub.scope:child()
    local self = {scope = scope, remotes = {}, bound = {}, modules = {}, capabilities = {},
        flashPart = nil, challenge = nil, lastGui = nil, lastGoal = nil, previousOffset = nil,
        attempted = false, lastPulse = -10, pressed = {}, native = {}, patches = {}, targetCache = {},
        controllers=setmetatable({},{__mode="k"}),watched=setmetatable({},{__mode="k"}),
        stats = {gun = 0, flashlight = 0, skill = 0, falls = 0}}
    local function enabled(name) return hub.active and hub:roundActive() and hub.cfg.assist[name] == true end
    local function validCharacter()
        local character = hub.player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        -- A wounded 20-HP survivor is still playable; health <= 50 is not a downed-state check.
        if not character or not character.Parent or not humanoid or humanoid.Health <= 0 then return nil end
        if Rules.role(hub.player) ~= "survivors" or hub.player:GetAttribute("IsDead") or hub.player:GetAttribute("HasEscaped") then return nil end
        if character:GetAttribute("IsCarried") or character:GetAttribute("IsHooked") or character:GetAttribute("Trapped")
            or character:GetAttribute("Rooted") or character:GetAttribute("Dying") or character:GetAttribute("IsDowned") then return nil end
        return character
    end
    self.validCharacter = validCharacter
    self.gunShots = {}
    function self:watchGun(item)
        if item == self.trackedGun then return end
        if self.gunWatchScope then self.gunWatchScope:destroy() self.gunWatchScope = nil end
        self.trackedGun = nil
        if typeof(item) ~= "Instance" then return end
        local watch = scope:child()
        self.gunWatchScope, self.trackedGun = watch, item
        local prior = item:GetAttribute("tofHitAt")
        watch:connect(item.AttributeChanged, function(name)
            if name ~= "tofHitAt" then return end
            local value = item:GetAttribute("tofHitAt")
            if value == prior then return end
            prior = value
            local found, elapsed
            for i = #self.gunShots, 1, -1 do
                local candidate = self.gunShots[i]
                local age = os.clock() - candidate.at
                if candidate.item == item and age >= 0 and age <= 5 and not candidate.hitReceipt then
                    found, elapsed = candidate, age
                    candidate.hitReceipt = true
                    break
                end
            end
            hub:record("aim.gun-hit-receipt",{attribute = "tofHitAt",value = value,
                correlated = found ~= nil, elapsed = elapsed,
                target = found and found.details.target or nil,
                charge = found and found.details.charge or nil},true)
        end)
    end
    function self:newGunShot(item, charge)
        self:watchGun(item)
        local shot = {item = item, at = os.clock(), details = {charge = charge,
            route = "native-unassisted"}, hitReceipt = false,
            fireAcknowledged = false, bulletVisualized = false}
        self.lastGunShot = shot
        self.gunShots[#self.gunShots + 1] = shot
        if #self.gunShots > 16 then table.remove(self.gunShots, 1) end
        return shot
    end
    function self:observeController(controller)
        if type(controller)~="table" or controller.character~=hub.player.Character then return end
        self.controller=controller
        if self.controllers[controller] then return end
        self.controllers[controller]=true
        -- This field is used only by the captured native fall-report callback.
        -- A scoped proxy covers colon calls without relying on executor dispatch.
        local fall=controller.fall
        if typeof(fall)=="Instance" and fall==self.remotes.fall then
            local proxy={FireServer=function(_,distance,...)
                if scope.alive and enabled("noFall") and controller.character==validCharacter() then
                    self.stats.falls+=1
                    hub:record("fall.report-filtered",{distance=distance,route="native-controller"},true)
                    hub:cover("noFall","report-filtered",{distance=distance,route="native-controller"})
                    return
                end
                return fall:FireServer(distance,...)
            end}
            scope:patch(controller,"fall",proxy)
            hub:cover("noFall","available",{route="native-controller"})
        end
    end
    function self:target(kind, fresh)
        local camera, own = S.Workspace.CurrentCamera, validCharacter()
        local ownRoot = own and own:FindFirstChild("HumanoidRootPart")
        self.targetAudit = {reason = "no-eligible-killer",seen = 0,screen = 0,radius = 0,range = 0,
            blocked = 0,clear = 0,examined = 0,blocker = nil}
        if not camera or not ownRoot then
            self.targetAudit.reason = "missing-camera-or-character"
            return nil
        end
        local cached = self.targetCache[kind]
        if not fresh and kind == "flashlight" and cached and os.clock() - cached.at < .025 and cached.own == own
            and cached.radius == hub.cfg.assist.radius and cached.part.Parent and cached.player.Character == cached.character
            and Rules.role(cached.player) == "killer" and not cached.player:GetAttribute("IsDead")
            and cached.humanoid.Health > 0 then
            local origin = self.flashPart and self.flashPart.Parent and self.flashPart.Position
            if origin then
                local delta = cached.part.Position - origin
                if delta.Magnitude > .01 then return {part = cached.part,character = cached.character,direction = delta.Unit} end
            end
        end
        local audit, best, bestScore = self.targetAudit, nil, nil
        for _, player in ipairs(S.Players:GetPlayers()) do
            if player ~= hub.player and Rules.role(player) == "killer" and not player:GetAttribute("IsDead") then
                local character = player.Character
                local humanoid = character and character:FindFirstChildOfClass("Humanoid")
                if character and humanoid and humanoid.Health > 0 and character:IsDescendantOf(S.Workspace) then
                    audit.seen += 1
                    -- Prefer the large central hurtbox. If it is covered by map
                    -- geometry, try other real body parts instead of silently
                    -- giving up or shooting through the obstacle.
                    local candidates = kind == "gun" and {"UpperTorso","Torso","HumanoidRootPart","Head"}
                        or {"Head","UpperTorso","Torso","HumanoidRootPart"}
                    for priority, partName in ipairs(candidates) do
                        local aim = character:FindFirstChild(partName)
                        if aim and aim:IsA("BasePart") then
                            audit.examined += 1
                            local point, onScreen = camera:WorldToViewportPoint(aim.Position)
                            local centre = camera.ViewportSize * .5
                            local score = (Vector2.new(point.X, point.Y) - centre).Magnitude
                            local origin = kind == "flashlight" and self.flashPart and self.flashPart.Position
                                or (ownRoot.CFrame * CFrame.new(.7, 1.373, -2.5)).Position
                            local delta = aim.Position - origin
                            local range = kind == "flashlight" and 80 or 1000
                            if not onScreen or point.Z <= 0 then audit.screen += 1
                            elseif score > hub.cfg.assist.radius then audit.radius += 1
                            elseif delta.Magnitude <= .01 or delta.Magnitude > range then audit.range += 1
                            else
                                local params = RaycastParams.new()
                                params.FilterType, params.IgnoreWater = Enum.RaycastFilterType.Exclude, true
                                local ignore = {own}
                                if kind ~= "gun" then
                                    for _, other in ipairs(S.Players:GetPlayers()) do
                                        if other ~= player and other.Character then ignore[#ignore + 1] = other.Character end
                                    end
                                end
                                params.FilterDescendantsInstances = ignore
                                local hit = S.Workspace:Raycast(origin, delta, params)
                                if hit and not hit.Instance:IsDescendantOf(character) then
                                    audit.blocked += 1
                                    audit.blocker = hit.Instance.ClassName
                                    for _, other in ipairs(S.Players:GetPlayers()) do
                                        if other ~= player and other.Character and hit.Instance:IsDescendantOf(other.Character) then
                                            audit.blocker = "another-player"
                                            break
                                        end
                                    end
                                else
                                    audit.clear += 1
                                    local weightedScore = score + (kind == "gun" and (priority-1)*12 or 0)
                                    if not bestScore or weightedScore < bestScore then
                                        best, bestScore = {part = aim,character = character,player = player,
                                            humanoid = humanoid,direction = delta.Unit,origin = origin,
                                            distance = delta.Magnitude,chosenPart = partName,
                                            selectedScore = score,usedFallback = kind == "gun" and priority > 2},weightedScore
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        if best then
            best.at, best.own, best.radius = os.clock(),own,hub.cfg.assist.radius
            self.targetCache[kind] = best
            audit.reason = "selected"
        else
            self.targetCache[kind] = nil
            if audit.seen == 0 then audit.reason = "no-eligible-killer"
            elseif audit.blocked > 0 then audit.reason = "blocked-line-of-sight"
            elseif audit.radius > 0 then audit.reason = "outside-aim-radius"
            elseif audit.screen > 0 then audit.reason = "offscreen"
            elseif audit.range > 0 then audit.reason = "outside-weapon-range"
            else audit.reason = "missing-target-body-parts" end
        end
        return best
    end
    function self:flashlightPose(direction)
        local character = validCharacter()
        local torso = character and character:FindFirstChild("Torso")
        local root = character and character:FindFirstChild("HumanoidRootPart")
        local arm = torso and torso:FindFirstChild("Right Shoulder")
        local joint = root and root:FindFirstChild("RootJoint")
        local neutral = arm and arm:GetAttribute("PortraitNeutralC0")
        if not joint or typeof(neutral) ~= "CFrame" then return nil end
        local basis = joint.C0 * joint.Transform * joint.C1:Inverse()
        local rotation = basis - basis.Position
        local _, yaw = rotation:ToEulerAnglesYXZ()
        local unyaw = CFrame.Angles(0, -yaw, 0) * rotation
        local pitch = math.clamp(math.asin(math.clamp(direction.Y, -1, 1)), -math.pi / 3, math.pi * 5 / 12)
        return arm, unyaw:Inverse() * neutral * CFrame.Angles(0, 0, pitch)
    end
    function self:intercept(remote, args)
        if not hub.active or not hub:roundActive() then return false, false end
        local name=self.watched[remote]
        if name then hub:cover("network","observed",{remote=name}) end
        if remote==self.remotes.parryRequest then hub:record("parry.native-request",{character=args[1]},true) end
        if hub.shieldCharge then
            if remote==self.remotes.shieldRush then hub.shieldCharge:onOutgoing("rush",args)
            elseif remote==self.remotes.shieldCharge then hub.shieldCharge:onOutgoing("charge",args) end
        end
        if remote == self.remotes.genResult or remote == self.remotes.healResult or remote == self.remotes.scourgeHit then
            local special = remote == self.remotes.scourgeHit
            local character = args[special and 4 or remote == self.remotes.genResult and 6 or 5]
            if character == hub.player.Character then
                local result = args[special and 2 or 1]
                hub:cover("skillCheck","native-result-submitted",{result=result})
                hub:record("skill.native-submission",{result = result,kind = special and "special" or remote == self.remotes.genResult and "generator" or "healing",
                    token = args[special and 3 or remote == self.remotes.genResult and 5 or 4],assisted = self.pendingSkill ~= nil and os.clock()-self.pendingSkill.at < .2},true)
                self.pendingSkill = nil
            end
        end
        if remote == self.remotes.fall and enabled("noFall") and validCharacter() then
            self.stats.falls = self.stats.falls + 1
            hub:record("fall.report-filtered",{character = hub.player.Character},true)
            hub:cover("noFall","report-filtered",{route="observed-remote"})
            return true, false
        end
        if remote == self.remotes.flashActivate then
            local character = hub.player.Character
            if typeof(args[1]) == "Instance" and character and args[1]:IsDescendantOf(character) then
                self.flashPart = args[2] == true and args[1] or nil
            end
        elseif remote == self.remotes.gunFire and enabled("gun") and not hub.cfg.menuVisible then
            local character = validCharacter()
            -- Track every physical firing attempt, including unassisted ones,
            -- using the game's own weapon hit-marker attribute.
            local validGun = character and typeof(args[1]) == "Instance"
                and args[1]:IsDescendantOf(character) and typeof(args[2]) == "Vector3"
            local gunShot = validGun and self:newGunShot(args[1],args[3]) or nil
            if validGun then
                local target = self:target("gun")
                if target then
                    local direction = target.direction
                    local camera = S.Workspace.CurrentCamera
                    -- Call the captured ORIGINAL native direction function. The
                    -- patched function reselects a target; invoking it during
                    -- FireServer could silently change the target a second time.
                    local originalAim = self.native.aim
                    if type(originalAim) == "function" and camera then
                        local ok, result = pcall(originalAim, character, CFrame.lookAt(camera.CFrame.Position, target.part.Position))
                        if ok and typeof(result) == "Vector3" and result.Magnitude > .001
                            and result.Magnitude < math.huge then direction = result.Unit end
                    end
                    -- Recheck the exact native direction, not only the
                    -- preliminary origin-to-part line. Native compensation can
                    -- change the real flight path enough to strike nearby cover.
                    local params = RaycastParams.new()
                    params.FilterType, params.IgnoreWater = Enum.RaycastFilterType.Exclude, true
                    params.FilterDescendantsInstances = {character}
                    local actualHit = S.Workspace:Raycast(target.origin, direction * (target.distance + 3), params)
                    if actualHit and not actualHit.Instance:IsDescendantOf(target.character) then
                        hub:record("aim.shot-unassisted",{reason = "native-direction-blocked",
                            blocker = actualHit.Instance.ClassName,part = target.part.Name,
                            distance = target.distance,charge = args[3]},true)
                        return false,false
                    end
                    args[2] = direction self.stats.gun = self.stats.gun + 1
                    self.observedTarget = {object = target.character,untilAt = os.clock()+5,nextAt = 0,kind = "gun"}
                    local details = {target = target.character,part = target.part.Name,charge = args[3],
                        direction = direction,origin = target.origin,distance = target.distance,
                        targetPosition = target.part.Position,targetVelocity = target.part.AssemblyLinearVelocity,
                        carrying = target.character:GetAttribute("IsCarrying"),
                        targetSize = target.part.Size,usedFallback = target.usedFallback == true,
                        estimatedOrigin = target.origin,selectedScore = target.selectedScore,
                        route = "visible-bodypart-and-native-direction-verified"}
                    gunShot.details = details
                    hub:record("aim.shot-submission",details,true)
                    return false, true
                end
                local audit = self.targetAudit or {}
                hub:record("aim.shot-unassisted",{reason = audit.reason or "no-visible-unblocked-killer",
                    charge = args[3],seen = audit.seen,examined = audit.examined,offscreen = audit.screen,
                    outsideRadius = audit.radius,outsideRange = audit.range,blocked = audit.blocked,
                    blocker = audit.blocker},true)
            else
                hub:record("aim.shot-unassisted",{reason = "invalid-weapon-or-character"},true)
            end
        elseif remote == self.remotes.look and enabled("flashlight") and self.flashPart and self.flashPart.Parent then
            if (self.flashPart:GetAttribute("remaining") or 0) > 0 and typeof(args[6]) == "Vector3" then
                local target = self:target("flashlight", true)
                if target then
                    args[6] = target.direction
                    self.observedTarget = self.observedTarget or {object = target.character,untilAt = os.clock()+5,nextAt = 0,kind = "flashlight"}
                    self.observedTarget.untilAt = os.clock()+2
                    local _, pose = self:flashlightPose(target.direction)
                    if pose and typeof(args[5]) == "CFrame" then args[5] = pose end
                    self.stats.flashlight = self.stats.flashlight + 1
                    if os.clock() >= (self.nextFlashLog or 0) then
                        self.nextFlashLog = os.clock()+.5
                        hub:record("aim.beam-submission",{target = target.character,direction = target.direction},false)
                    end
                    return false, true
                end
            end
        end
        return false, false
    end
    function self:mountNetwork()
        if self.networkInstalled or not hub:roundActive() then return self.networkInstalled end
        local hook=hub:api("hookfunction")
        if not hook then self.capabilities.network=false return false end
        local remote=self.remotes.gunFire or self.remotes.fall or self.remotes.look or self.remotes.genResult
        if not remote or type(remote.FireServer) ~= "function" then return false end
        -- Use the typed method, not the global __namecall dispatcher. Nested game
        -- method calls cannot change which native operation the saved method invokes.
        local target=remote.FireServer
        local records=hub.env.VEXED_VD_FIRE_HOOKS
        if type(records) ~= "table" then records={} hub.env.VEXED_VD_FIRE_HOOKS=records end
        local record=records[target]
        local wrap=hub:api("newcclosure") or function(fn) return fn end
        if not record then
            record={target=target}
            local old
            local wrapper=wrap(function(object,...)
                local owner=record.owner
                if owner and owner.scope.alive and owner.watched[object] then
                    local args=table.pack(...)
                    local ok,block,changed=pcall(owner.intercept,owner,object,args)
                    if not ok then owner.hubError("network-intercept",block) end
                    if ok and block then return end
                    if ok and changed then return old(object,table.unpack(args,1,args.n)) end
                end
                return old(object,...)
            end)
            local ok,original=pcall(hook,target,wrapper)
            if not ok or type(original) ~= "function" then self.capabilities.network=false return false end
            old,record.original,record.wrapper=original,original,wrapper
            records[target]=record
        end
        record.owner=self self.networkInstalled=true self.capabilities.network=true
        -- Reuse one inert forwarding hook after unload; restoring a shared method
        -- blindly could remove a hook installed later by another script.
        scope:add(function() if record.owner==self then record.owner=nil end end)
        hub:record("network.typed-method-attached",{},true)
        -- Some executors route native colon calls around a typed function hook.
        -- The bridge touches only our explicit RemoteEvent identity whitelist.
        -- Unknown operations immediately use the untouched namecall dispatcher.
        -- Known FireServer calls use the saved typed method, so nested calls in
        -- interception cannot corrupt which native operation is dispatched.
        local hookMeta,method=hub:api("hookmetamethod"),hub:api("getnamecallmethod")
        if hookMeta and method then
            local bridge=hub.env.VEXED_VD_REMOTE_BRIDGE
            if type(bridge)~="table" then
                bridge={} local oldNamecall
                local bridgeFn=wrap(function(object,...)
                    local owner=bridge.owner
                    if not owner or not owner.scope.alive or method()~="FireServer" or not owner.watched[object] then
                        return oldNamecall(object,...)
                    end
                    local args=table.pack(...)
                    local ok,block,changed=pcall(owner.intercept,owner,object,args)
                    if not ok then owner.hubError("network-intercept",block) end
                    if ok and block then return end
                    if ok and changed then return record.original(object,table.unpack(args,1,args.n)) end
                    return record.original(object,...)
                end)
                local ok,old=pcall(hookMeta,game,"__namecall",bridgeFn)
                if ok and type(old)=="function" then oldNamecall=old bridge.wrapper=bridgeFn hub.env.VEXED_VD_REMOTE_BRIDGE=bridge end
            end
            if bridge.wrapper then
                bridge.owner=self self.capabilities.colonDispatch=true
                scope:add(function() if bridge.owner==self then bridge.owner=nil end end)
                hub:record("network.whitelist-bridge-attached",{},true)
            end
        end
        return true
    end
    self.hubError=function(key,err) hub:report(key,err) end
    self.capabilities.network=hub:api("hookfunction") ~= nil
    local paths = {gunFire = "Items.Twist of Fate.Fire",
        gunVisualize = "Items.Twist of Fate.VisualizeBullet",
        flashActivate = "Items.Flashlight.Activate",
        look = "Game.UpdateCharacterLook", fall = "Mechanics.Fall", generator = "Generator.SkillCheckEvent",
        healing = "Healing.SkillCheckEvent", scourge = "KillerPerks.kingscourge.KingScourgeStart",
        scourgeEnd = "KillerPerks.kingscourge.KingScourgeEnd", genResult = "Generator.SkillCheckResultEvent",
        healResult = "Healing.SkillCheckResultEvent", scourgeHit = "KillerPerks.kingscourge.KingScourgeHit",parryRequest="Items.Parrying Dagger.parry",
        shieldRush="Items.Riot Shield.Rush", shieldCharge="Items.Riot Shield.Charge"}
    local function challenge(kind, token, character)
        if character ~= hub.player.Character then return end
        if self.challenge and self.challenge.kind == kind and self.challenge.token == token then return end
        self.challenge = {kind = kind, token = token, character = character, at = os.clock()}
        hub:record("skill.start",{kind = kind, token = token},true)
        self.attempted, self.previousOffset = false, nil
    end
    function self:refreshRemotes()
        local root = S.Replicated:FindFirstChild("Remotes")
        for key, names in pairs(paths) do
            local remote = path(root, names)
            if remote and not remote:IsA("RemoteEvent") then remote = nil end
            local old = self.bound[key]
            if old and old.remote ~= remote then old.scope:destroy() self.bound[key] = nil end
            self.remotes[key] = remote
            if old and old.remote~=remote then self.watched[old.remote]=nil end
            if remote then self.watched[remote]=key end
            if remote and not self.bound[key] then
                local observer = scope:child()
                self.bound[key] = {remote = remote, scope = observer}
                if key == "generator" then observer:connect(remote.OnClientEvent, function(_, _, token, character) challenge("generator", token, character) end)
                elseif key == "healing" then observer:connect(remote.OnClientEvent, function(_, token, character) challenge("healing", token, character) end)
                elseif key == "scourge" then observer:connect(remote.OnClientEvent, function(_, _, _, token, character) challenge("special", token, character) end)
                elseif key == "gunFire" then observer:connect(remote.OnClientEvent,function(...)
                    local shot = self.lastGunShot
                    local age = shot and (os.clock() - shot.at) or nil
                    local associated = shot and age >= 0 and age <= 2
                    if associated then shot.fireAcknowledged = true end
                    hub:record("aim.gun-feedback",{arguments=table.pack(...),
                        relatedShot = associated and {target = shot.details.target,
                            part = shot.details.part,charge = shot.details.charge,elapsed = age} or nil,
                        note = "Shoot acknowledges firing, not a confirmed hit"},true)
                end)
                elseif key == "gunVisualize" then observer:connect(remote.OnClientEvent,
                    function(startPos,endPos,speed,visualType,gunInstance)
                        local character = hub.player.Character
                        if typeof(gunInstance) ~= "Instance" or not character
                            or not gunInstance:IsDescendantOf(character)
                            or typeof(startPos) ~= "Vector3" or typeof(endPos) ~= "Vector3" then return end
                        local shot = self.lastGunShot
                        local age = shot and os.clock() - shot.at or nil
                        local associated = shot and age >= 0 and age <= 2
                        local distanceToTarget
                        if associated and typeof(shot.details.targetPosition) == "Vector3" then
                            local pathVector = endPos - startPos
                            local lengthSquared = pathVector:Dot(pathVector)
                            if lengthSquared > .0001 then
                                local t = math.clamp((shot.details.targetPosition - startPos):Dot(pathVector) / lengthSquared,0,1)
                                distanceToTarget = (shot.details.targetPosition - (startPos + pathVector*t)).Magnitude
                            end
                        end
                        if associated then shot.bulletVisualized = true end
                        hub:record("aim.bullet-visualized",{start = startPos,finish = endPos,
                            projectileSpeed = speed,visualType = visualType,
                            correlated = associated == true, elapsed = age,
                            distanceToSnapshotTarget = distanceToTarget,
                            target = associated and shot.details.target or nil,
                            charge = associated and shot.details.charge or nil},true)
                    end)
                elseif key == "scourgeEnd" then observer:connect(remote.OnClientEvent, function(_, token, character)
                    if self.challenge and self.challenge.kind == "special" and self.challenge.token == token and character == hub.player.Character then self.challenge = nil end
                end) end
            end
        end
    end
    self:refreshRemotes()
    local function patch(module, key, factory)
        if not scope.alive then return false end
        if not module or type(module[key]) ~= "function" then return false end
        local seen = self.patches[module]
        if seen and seen[key] then return true end
        local original = module[key]
        local wrapper = factory(original)
        local ok = pcall(scope.patch, scope, module, key, wrapper)
        if ok then
            if not seen then seen = {} self.patches[module] = seen end
            seen[key] = true
        end
        return ok
    end
    function self:mountModules()
        if self.modulesReady or not scope.alive or not hub:roundActive() then return end
        self:mountNetwork()
        local animations = hub:module("Survivors.SurvivorAnimationsController")
        local vault = hub:module("Survivors.SurvivorVault")
        local fov = hub:module("FOVController")
        local facing = hub:module("Survivors.SurvivorFacing")
        if fov and self.modules.fov~=fov then
            self.native.override,self.native.tween=fov.IsOverrideActive,fov.IsTweening
        end
        self.modules.fov = fov
        self.modules.keybinds = hub:module("Survivors.KeybindsConfig")
        self.modules.effects = hub:module("Items.TwistOfFate.TwistoffateEffects")
        self.native.aim=self.modules.effects and (self.native.aim or self.modules.effects.aimDirection)
        patch(self.modules.effects,"aimDirection",function(original)
            return function(character,cameraFrame,...)
                if enabled("gun") and not hub.cfg.menuVisible and not hub.inputBlocked and character==validCharacter() then
                    local ok,target=pcall(self.target,self,"gun",true)
                    if ok and target then
                        local aimed=CFrame.lookAt(cameraFrame.Position,target.part.Position)
                        local direction=original(character,aimed,...)
                        hub:cover("gun","direction-produced",{target=target.character,route="native-aim"})
                        self.observedTarget={object=target.character,untilAt=os.clock()+5,nextAt=0,kind="gun"}
                        return direction
                    end
                end
                return original(character,cameraFrame,...)
            end
        end)
        self.capabilities.haste = patch(animations, "_getSpeedBoost", function(original)
            return function(controller, ...)
                local amount = original(controller, ...)
                self:observeController(controller)
                if enabled("haste") and controller.character == validCharacter() then return amount * 1.02 end
                return amount
            end
        end)
        patch(animations,"_checkConditions",function(original)
            return function(controller,...)
                self:observeController(controller)
                if enabled("noFall") and controller.character==validCharacter() and controller.isSlowedFromFall then
                    controller.isSlowedFromFall=false
                    -- These are the captured controller's fall-only base fields.
                    -- Other speedboost, action and killer slow sources remain native.
                    controller.runSpeed,controller.normalWalkSpeed,controller.crouchSpeed=17,10,6
                    hub:cover("noFall","local-fall-state-cleared",{distance=controller.fallDistance})
                end
                return original(controller,...)
            end
        end)
        local validator = patch(vault, "evaluate", function(original)
            return function(samples, snapshot, ...)
                if enabled("fastVault") and validCharacter() and type(snapshot) == "table" and snapshot.sprinting==true and not snapshot.blocked then
                    return true, "ready", 4
                end
                return original(samples, snapshot, ...)
            end
        end)
        local action = patch(animations, "_onVaultAnimation", function(original)
            return function(controller, point, sprinting, ...)
                hub:record("vault.native-action",{point=point,sprinting=sprinting},true)
                hub:cover("fastVault","native-action-observed",{sprinting=sprinting})
                return original(controller, point, sprinting, ...)
            end
        end)
        self.capabilities.fastVault = validator and action
        self.capabilities.flashFacing = patch(facing, "request", function(original)
            return function(root, direction, ...)
                if enabled("flashlight") and self.flashPart and self.flashPart.Parent then
                    local character = validCharacter()
                    if character and root == character:FindFirstChild("HumanoidRootPart") then
                        local target = self:target("flashlight")
                        if target then direction = target.direction end
                    end
                end
                return original(root, direction, ...)
            end
        end)
        self.capabilities.gun=self.modules.effects and type(self.modules.effects.aimDirection)=="function" or false
        self.modulesReady = animations ~= nil and vault ~= nil and fov ~= nil and facing ~= nil
    end
    function self:observeOutcome(now)
        for _, shot in ipairs(self.gunShots) do
            if not shot.outcomeLogged and now - shot.at >= 5 then
                shot.outcomeLogged = true
                hub:record("aim.shot-outcome",{charge=shot.details.charge,
                    target=shot.details.target,route=shot.details.route,
                    fireAcknowledged=shot.fireAcknowledged,
                    bulletVisualized=shot.bulletVisualized,
                    hitReceipt=shot.hitReceipt,
                    meaning="tofHitAt marks native hit feedback; no marker does not prove a miss"},true)
            end
        end
        local target = self.observedTarget
        if not target then return end
        if not target.object.Parent or now > target.untilAt then self.observedTarget = nil return end
        if now < target.nextAt then return end target.nextAt = now+.1
        local object = target.object
        local carrying,blind,stun,speed = object:GetAttribute("IsCarrying"),object:GetAttribute("Blindness"),object:GetAttribute("IsStunned"),object:GetAttribute("speedboost")
        if not target.sampled or carrying ~= target.carrying or blind ~= target.blind or stun ~= target.stun or speed ~= target.speed then
            target.sampled,target.carrying,target.blind,target.stun,target.speed = true,carrying,blind,stun,speed
            hub:record("aim.observed-state",{kind = target.kind,target = object,carrying = carrying,blindness = blind,stunned = stun,speedboost = speed},true)
        end
    end
    function self:flashlightStep()
        local target = enabled("flashlight") and self.flashPart and self.flashPart.Parent
            and (self.flashPart:GetAttribute("remaining") or 0) > 0 and self:target("flashlight")
        if target then
            local arm, pose = self:flashlightPose(target.direction)
            if arm and pose then
                if self.ownedArm and self.ownedArm ~= arm then hub:restoreOwned(self.ownedArm, "C0") end
                self.ownedArm = arm
                hub:writeOwned(arm, "C0", pose)
                return
            end
        end
        if self.ownedArm then hub:restoreOwned(self.ownedArm, "C0") self.ownedArm = nil end
    end
    function self:release()
        for key, release in pairs(self.pressed) do pcall(release) self.pressed[key] = nil end
    end
    scope:add(function() self:release() self.challenge, self.flashPart = nil, nil end)
    function self:pulse(key)
        if not hub:isFocused() or self.pressed[key] or down(S.Input, key) then return false end
        local backends = {}
        local function backend(press, release)
            if press and release then backends[#backends + 1] = {press, release} end
        end
        if key == "MouseButton1" or key == "MouseButton2" then
            local prefix = key == "MouseButton1" and "mouse1" or "mouse2"
            backend(hub:api(prefix .. "press"), hub:api(prefix .. "release"))
        else
            local vk, kp, kr = vkey(key), hub:api("keypress"), hub:api("keyrelease")
            if vk and kp and kr then backend(function() kp(vk) end, function() kr(vk) end) end
            if S.VirtualInput then
                local ok, enum = pcall(function() return Enum.KeyCode[key] end)
                if ok and enum and enum ~= Enum.KeyCode.Unknown then
                    backend(function() S.VirtualInput:SendKeyEvent(true, enum, false, game) end,
                        function() S.VirtualInput:SendKeyEvent(false, enum, false, game) end)
                end
            end
        end
        for _, pair in ipairs(backends) do
            local press, release = pair[1], pair[2]
            local ok, result = pcall(press)
            if ok and result ~= false then
                self.pressed[key] = release
                task.delay(.035, function()
                    if self.pressed[key] == release then pcall(release) self.pressed[key] = nil end
                end)
                return true
            end
            pcall(release)
        end
        return false
    end
    local function visible(object)
        local node = object
        while node and node ~= hub.player do
            if node:IsA("GuiObject") and not node.Visible then return false end
            if node:IsA("LayerCollector") and not node.Enabled then return false end
            node = node.Parent
        end
        return true
    end
    function self:skill(delta, now)
        if not enabled("skillCheck") then self:release() return end
        if hub.cfg.menuVisible or (hub.cursor and hub.cursor.nativeMenu()) then return end
        if not hub:isFocused() then self:release() return end
        local character = validCharacter()
        if not character or S.Input:GetFocusedTextBox() then return end
        local pg = hub.player:FindFirstChildOfClass("PlayerGui")
        local gui = pg and pg:FindFirstChild("SkillCheckPromptGui")
        local check = gui and gui:FindFirstChild("Check")
        local line, goal = check and check:FindFirstChild("Line"), check and check:FindFirstChild("Goal")
        if not line or not goal or not visible(check) then
            if self.challenge and self.challenge.started then self.challenge = nil end
            self.lastGui, self.lastGoal, self.previousOffset, self.attempted = nil, nil, nil, false
            return
        end
        local context = character:FindFirstChild("CheckInterractable")
        local repairing = context and context:GetAttribute("isRepairing")
        local healing = context and context:GetAttribute("isHealing")
        local current = self.challenge and self.challenge.character == character and self.challenge
        if current then current.started = true end
        local kind = healing and "healing" or (repairing and current and current.kind == "special" and "special")
            or (repairing and "generator")
        if not kind then return end
        if self.lastGui ~= check or (kind == "special" and self.lastGoal ~= goal.Rotation) then
            self.attempted, self.previousOffset = false, nil
        end
        self.lastGui, self.lastGoal = check, goal.Rotation
        local offset = line.Rotation - goal.Rotation
        local rotationSpeed = 360 / math.max(1.3 * (character:GetAttribute("skillcheckspeed") or 1), .4)
        if not self.attempted and now - self.lastPulse > .09 and Rules.skill(offset, self.previousOffset, delta, rotationSpeed) then
            -- Stay inside the actual best-result interval while the native key handler runs.
            local previous = line.Rotation
            line.Rotation = goal.Rotation + 109
            local key = hub.player:GetAttribute("kb_skillcheck") or "Space"
            self.pendingSkill = {at = now,kind = kind}
            if self:pulse(key) then
                self.attempted, self.lastPulse = true, now
                self.stats.skill = self.stats.skill + 1
                hub:cover("skillCheck","input-produced",{kind=kind})
                hub:record("skill.input-attempt",{kind = kind,key = key,offset = offset,goal = goal.Rotation},true)
            else
                self.pendingSkill = nil
                line.Rotation = previous
                if now - self.lastPulse > 3 then hub:report("skill-input", "Skill-check input is unavailable or its key is already held") self.lastPulse = now end
            end
        end
        self.previousOffset = offset
    end
    scope:connect(hub.player.CharacterRemoving, function() self:release() self.challenge, self.flashPart, self.lastGui = nil, nil, nil end)
    return self
end
return Assist

end)()

local Pallet = (function()
local Pallet = {}
local function flat(v) return Vector3.new(v.X,0,v.Z) end
local function finite(n) return type(n) == "number" and n == n and math.abs(n) < math.huge end
local function vector(v) return typeof(v) == "Vector3" and finite(v.X) and finite(v.Y) and finite(v.Z) end
-- A conservative client estimate, not the unobserved server stun volume.
-- Intersect a short motion segment with the inner footprint, then require the
-- estimated contact time to lie inside it. Reversals remove speculative entries.
function Pallet.decide(s)
    if not s.available or s.height > s.maxHeight then return false,"unavailable-or-height" end
    if not finite(s.delay) or s.delay > .8 or not finite(s.x) or not finite(s.z) then return false,"invalid-timing" end
    local inside = math.abs(s.x) <= s.hx and math.abs(s.z) <= s.hz
    local enter,leave = 0,math.clamp(s.delay+.15,.32,.7)
    for _,axis in ipairs({{s.x,s.vx,s.hx},{s.z,s.vz,s.hz}}) do
        local p,v,h = axis[1],axis[2],axis[3]
        if math.abs(v) < .15 then if math.abs(p) > h then enter = math.huge break end
        else
            local a,b = (-h-p)/v,(h-p)/v
            if a > b then a,b = b,a end
            enter,leave = math.max(enter,a),math.min(leave,b)
        end
    end
    local stable = s.confidence >= .72 and not s.reversed
    local deep = math.abs(s.x) < s.hx-.35 and math.abs(s.z) < s.hz-.35
    -- In the rc24 trade the pallet dropped in 63ms but damage resolved
    -- 217ms after request and stun only at 418ms. Request earlier whenever
    -- an actually attacking killer approaches the legitimate native footprint.
    local prearmLane=inside or (finite(enter) and enter>=0
        and enter<=math.min(.78,s.delay+.30) and leave>=.10)
    local attackPrearm=stable and s.history>=.075 and s.confidence>=.72
        and s.attacking and s.facing and not s.reversed
        and s.height<=3.2 and s.distance<=13 and s.speed>=7.5
        and finite(s.relativeClosing) and s.relativeClosing>=3.5
        and s.delay<=.63 and prearmLane
    if attackPrearm then
        return true,"committed-attack-early-prearm",{
            enter=enter,leave=leave,delay=s.delay,confidence=s.confidence,
            distance=s.distance,relativeClosing=s.relativeClosing,
            hitTime=s.hitTime}
    end
    -- A fixed 160 ms entry horizon was shorter than the measured drop delay
    -- at higher ping, making the useful early contact window unreachable.
    local horizon=math.clamp(s.delay+.06,.16,.45)
    local predictive=stable and s.history>=.09 and enter>0 and enter<horizon
    if enter>.16 then predictive=predictive and s.history>=.18 and s.confidence>=.85 end
    -- Stable current overlap need not wait another 50 ms just because it is
    -- near an edge. The leave-time test still requires occupancy at impact.
    local settled = stable and s.confidence >= .85 and s.history >= .12
    local credible = (inside and (deep or s.insideFor >= .05 or settled)) or predictive
    local window = credible and s.delay >= enter+.015 and s.delay <= leave-.025
    if inside and s.speed < .4 and deep then window = s.delay < .6 end
    local beforeHit = not s.attacking or s.hitTime == nil or s.delay+.025 < s.hitTime
    if window and beforeHit then return true,"stun-before-hit-window",{enter = enter,leave = leave,delay = s.delay,confidence = s.confidence} end
    -- Recorded fatal encounter: stable fast contact reached the pallet area
    -- before the normal full-delay predictor requested a drop.
    local closeFastContact = inside and stable and s.confidence >= .85 and s.history >= .12
        and s.insideFor >= .02 and s.facing and s.distance <= 6 and s.speed >= 12
        and (not finite(s.relativeClosing) or s.relativeClosing >= 2)
        and s.height <= 3 and leave >= math.max(.07, math.min(s.delay, .10))
    if closeFastContact then
        return true,"close-fast-contact-preemptive",{enter=enter,leave=leave,delay=s.delay,confidence=s.confidence}
    end
    local defensiveReach=math.min(12,7+s.speed*math.min(s.delay,.2))
    local inApproachLane=finite(enter) and enter>=0 and enter<=s.delay+.05 and leave>.06
    if s.attacking and s.facing and s.distance<=defensiveReach and (s.distance<=7 or inApproachLane)
        and s.hitTime and s.hitTime<=s.delay+.10 and s.height<=3 then
        return true,"defensive-imminent-attack",{enter = enter,leave = leave,delay = s.delay,hitTime = s.hitTime}
    end
    return false,s.reversed and "feint-reversal" or (not credible and "outside-confident-window" or "waiting-for-contact-window")
end
local attackIds = { ["101636125032002"] = true,["77081789642514"] = true,["100014992013740"] = true,["136820376940910"] = true }
local holdIds = { ["125430111937587"] = true }
local stunIds = { ["97354662952727"] = true }
function Pallet.cue(character)
    local humanoid=character:FindFirstChildOfClass("Humanoid")
    local animator=humanoid and humanoid:FindFirstChildOfClass("Animator")
    local result={attacking=false,holding=false,stunned=character:GetAttribute("IsStunned")==true}
    if not animator then return result end
    local ok,tracks=pcall(animator.GetPlayingAnimationTracks,animator)
    if not ok then return result end
    for _,track in ipairs(tracks) do
        local animation=track.Animation local id=animation and animation.AnimationId:match("(%d+)$")
        local name=animation and animation.Name:lower() or ""
        local attack=id and (attackIds[id] or name:match("^attack%d*$") or name=="basicattack" or name=="swing" or name=="lunge")
        if attack and (track.WeightCurrent==nil or track.WeightCurrent>.05) then
            result.attacking,result.id,result.track=true,id,track
            result.time,result.speed,result.length=track.TimePosition or 0,track.Speed or 1,track.Length or 0
        end
        if id and holdIds[id] then result.holding=true end
        if id and stunIds[id] then result.stunned=true end
    end
    return result
end
function Pallet.mount(hub)
    local S,scope = hub.S,hub.scope:child()
    local self = {scope = scope,next = 0,nextCandidate = 0,history = {},cooldown = setmetatable({},{__mode="k"}),
        extensionRejected = setmetatable({},{__mode="k"}),ping = .06,nextPing = 0,held = false,stats = {requests = 0,accepted = 0,rejected = 0,stuns = 0,trades = 0},remoteScopes = {}}
    local function record(kind,data,important) hub:record("pallet."..kind,data,important) end
    function self:mountModules()
        if not hub:roundActive() then return end
        self.actions = hub:module("Survivors.SurvivorActions")
        self.proximityModule = hub:module("Survivors.SurvivorProximity")
        self.config = hub:module("Survivors.SurvivorConfig")
        self.capable = self.actions and type(self.actions.startPalletDrop) == "function" and self.proximityModule and type(self.proximityModule.new) == "function"
    end
    function self:context(character)
        if self.ctx and self.ctx.character == character and self.ctx.script.Parent == character
            and self.ctx.humanoidRootPart.Parent == character and self.ctx.script.Enabled ~= false then return self.ctx end
        local root,humanoid,script = character:FindFirstChild("HumanoidRootPart"),character:FindFirstChildOfClass("Humanoid"),character:FindFirstChild("CheckInterractable")
        if not root or not humanoid or not script or script.Enabled == false or not self.capable then return nil end
        local ctx = {player = hub.player,character = character,humanoidRootPart = root,humanoid = humanoid,script = script,checkPartDoingAction = true,prompts = {},state = {}}
        local pg = hub.player:FindFirstChildOfClass("PlayerGui") local prompts = pg and pg:FindFirstChild("pcprompts")
        ctx.prompts.palletDrop = prompts and prompts:FindFirstChild("PalletDropPromptGui",true)
        ctx.proximity = self.proximityModule.new(ctx)
        local nativeFind = ctx.proximity.findBestPalletDropPoint
        -- One-stud edge allowance only after the ordinary native search fails.
        -- Pass the real position/motion to the native request; server acceptance
        -- is observed separately. No global reach patch or survivor relocation.
        ctx.proximity.findBestPalletDropPoint = function(proximity,radius,preferred)
            ctx.extraReach = false
            local ordinary = nativeFind(proximity,radius,preferred)
            if ordinary then return ordinary end
            local base = self.config and self.config.TRAVERSAL_DETECTION_RADIUS or 5
            local expanded = nativeFind(proximity,base+1,preferred)
            if not expanded or (expanded.Position-root.Position).Magnitude > base+1 then return nil end
            local model = expanded.Parent
            if model and model.Name == "Intact" then model = model.Parent end
            if not model or self.extensionRejected[model] then return nil end
            ctx.extraReach = true return expanded
        end
        self.ctx = ctx return ctx
    end
    local blocked = {"Trapped","Rooted","Immobile","IsStunned","IsCarried","IsHooked","Dying","lock_palletdrop","Aiming"}
    local busy = {"isVaulting","isSliding","isDroppingPallet","isRepairing","isHealing","isUnhooking","isExiting","vaultYield","interactYield"}
    function self:available(ctx)
        if not ctx or hub.player.Character ~= ctx.character or ctx.humanoid.Health <= 0 or ctx.humanoidRootPart.Anchored or ctx.humanoidRootPart:HasTag("doing action") then return false end
        for _,name in ipairs(blocked) do if ctx.character:GetAttribute(name) then return false end end
        for _,name in ipairs(busy) do if ctx.script:GetAttribute(name) then return false end end
        if (ctx.character:GetAttribute("HookCount") or 0) >= 3 then return false end
        local ragdoll = ctx.character:FindFirstChild("RagdollTrigger") if ragdoll and ragdoll.Value then return false end
        if hub.player:GetAttribute("TofAimZoom") or (hub.assist and hub.assist.flashPart) then return false end
        -- Item scripts explicitly yield interactions while aiming/using items.
        if ctx.character:GetAttribute("overridelookscript") or S.Input:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then return false end
        return true
    end
    function self:armed()
        if not hub.active or not hub:roundActive() or not hub.cfg.assist.pallet or not hub:isFocused() or hub.cfg.menuVisible or S.Input:GetFocusedTextBox() then return false end
        if hub.inputBlocked or hub.actionOwner and hub.actionOwner.untilAt>os.clock() then return false end
        return self.held and S.Input:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
    end
    scope:connect(S.Input.InputBegan,function(input,processed)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            self.held = not processed and not hub.cfg.menuVisible
            if self.held then self.next = 0 end
            record("armed-input",{held=self.held,processed=processed==true},false)
        end
    end)
    scope:connect(S.Input.InputEnded,function(input) if input.UserInputType == Enum.UserInputType.MouseButton1 then self.held = false self.rejectedUntilRelease = nil end end)
    scope:connect(S.Input.WindowFocusReleased,function() self.held = false end)
    local function modelFor(point)
        local node = point and point.Parent
        if node and node.Name == "Intact" then node = node.Parent end
        return node and node:IsA("Model") and node or nil
    end
    local function upright(model)
        local state = model:GetAttribute("PalletState")
        return (state == nil or state == "Upright") and not model:GetAttribute("BreakthroughSmashed") and not model:GetAttribute("PursuitSmashed") and not model:HasTag("Blocked")
    end
    local function cues(character)
        local cue=Pallet.cue(character)
        return cue.attacking,cue.holding,cue.stunned,cue.id
    end
    function self:nearest(ctx,now)
        local best,bestDistance
        for _,player in ipairs(S.Players:GetPlayers()) do
            if player ~= hub.player and Rules.role(player) == "killer" and not player:GetAttribute("IsDead") then
                local character = player.Character local root = character and character:FindFirstChild("HumanoidRootPart")
                local hum = character and character:FindFirstChildOfClass("Humanoid")
                if root and hum and hum.Health > 0 then
                    local distance = (root.Position-ctx.humanoidRootPart.Position).Magnitude
                    if distance <= 24 and (not bestDistance or distance < bestDistance) then best,bestDistance = {character = character,root = root,humanoid = hum},distance end
                end
            end
        end
        if not best then return nil end
        local old = self.history[best.character]
        local velocity = vector(best.root.AssemblyLinearVelocity) and flat(best.root.AssemblyLinearVelocity) or Vector3.new()
        local reversed,confidence,history = false,.4,0
        if old and now-old.at <= .2 and now > old.at then
            local measured = flat(best.root.Position-old.position)/(now-old.at)
            if measured.Magnitude <= 65 then
                velocity = velocity.Magnitude < .1 and measured or velocity:Lerp(measured,.4)
                reversed = velocity.Magnitude > 1 and old.velocity.Magnitude > 1 and velocity.Unit:Dot(old.velocity.Unit) < .25
                if reversed then self.reversalUntil = now+.22 end
                local variance = (velocity-old.velocity).Magnitude
                confidence = math.clamp(1-variance/18,.1,1)
                -- A straight acceleration into a lunge is different from a
                -- turn or brake. Keep those uncertain; do not reject a stable
                -- heading solely because its speed increased.
                local before,after = old.velocity.Magnitude,velocity.Magnitude
                if not reversed and before>=2 and after>=before and velocity.Unit:Dot(old.velocity.Unit)>=.97 then
                    confidence = math.max(confidence,math.clamp(1-(after-before)/math.max(after*3,1),.1,.94))
                end
                history = math.min(.5,old.history+now-old.at)
            end
        end
        best.velocity,best.reversed,best.confidence,best.history,best.distance = velocity,reversed or now<(self.reversalUntil or 0),confidence,history,bestDistance
        self.history = {[best.character] = {at = now,position = best.root.Position,velocity = velocity,history = history}}
        best.attacking,best.holding,best.stunned,best.cue = cues(best.character)
        return best
    end
    function self:estimate(ctx,point,enemy,now)
        local model = modelFor(point)
        if not model or model == self.rejectedUntilRelease or not upright(model) or (self.cooldown[model] or 0) > now then return nil end
        local box = model:FindFirstChild("hitbox")
        if not box or not box:IsA("BasePart") or box.Size.X > 24 or box.Size.Z > 24 or box.Size.Y > 18 then return nil end
        local localPosition = box.CFrame:PointToObjectSpace(enemy.root.Position)
        local localVelocity = box.CFrame:VectorToObjectSpace(enemy.velocity)
        local hx,hz = math.max(.5,box.Size.X*.5-.25),math.max(.5,box.Size.Z*.5-.25)
        local inside = math.abs(localPosition.X)<=hx and math.abs(localPosition.Z)<=hz
        if self.insideModel ~= model or self.insideEnemy ~= enemy.character or not inside then self.insideAt = now end
        self.insideModel,self.insideEnemy = model,enemy.character
        local target = (point.CFrame*CFrame.new(.05,1.4,.4)).Position
        local approach = flat(ctx.humanoidRootPart.Position-target).Magnitude
        local speed = math.clamp(ctx.humanoid.WalkSpeed,1,40)
        -- Match SurvivorAnimationsController:_onPalletDrop: its windup uses
        -- run/walk base * native boost, rather than the smoothed/turn-capped
        -- Humanoid.WalkSpeed which can still be catching up at the request.
        local controller = hub.assist and hub.assist.controller
        if controller and controller.character == ctx.character and type(controller._getSpeedBoost)=="function" then
            local base = ctx.character:GetAttribute("Sprinting") and controller.runSpeed or controller.normalWalkSpeed
            local ok,boost = pcall(controller._getSpeedBoost,controller)
            if ok and finite(base) and finite(boost) and base>0 and boost>0 then speed = math.clamp(base*boost,1,40) end
        end
        local config = self.config or {}
        local delay = math.max(approach/speed-math.max(config.PALLET_DROP_LEAD or .15,(config.PALLET_DROP_START_RADIUS or 2)/speed),0)
            +(config.PALLET_STUN_ARM or .1)+self.ping+.035
        local toOwn = flat(ctx.humanoidRootPart.Position-enemy.root.Position)
        local facing = toOwn.Magnitude > .01 and flat(enemy.root.CFrame.LookVector):Dot(toOwn.Unit) > .25
        local ownVelocity = vector(ctx.humanoidRootPart.AssemblyLinearVelocity) and flat(ctx.humanoidRootPart.AssemblyLinearVelocity) or Vector3.new()
        if ownVelocity.Magnitude>65 then ownVelocity=Vector3.new() end
        local closing = toOwn.Magnitude > .01 and (enemy.velocity-ownVelocity):Dot(toOwn.Unit) or 0
        -- Attack contact timing is explicitly an estimate; no invented per-killer
        -- windup constants or assumption of access to the killer's private input.
        local hitTime = enemy.attacking and facing and math.max(0,(enemy.distance-5.5)/math.max(closing,1)) or nil
        local state = {available = true,x = localPosition.X,z = localPosition.Z,vx = localVelocity.X,vz = localVelocity.Z,hx = hx,hz = hz,
            height = math.abs(enemy.root.Position.Y-ctx.humanoidRootPart.Position.Y),maxHeight = 3.5,delay = delay,
            confidence = enemy.confidence,reversed = enemy.reversed,history = enemy.history,speed = enemy.velocity.Magnitude,
            ownVelocity = ownVelocity,relativeClosing = closing,windupSpeed = speed,holding = enemy.holding,
            insideFor = now-(self.insideAt or now),attacking = enemy.attacking,facing = facing,distance = enemy.distance,hitTime = hitTime}
        local drop,reason,window = Pallet.decide(state)
        return {drop = drop,reason = reason,window = window,state = state,model = model,point = point,enemy = enemy,geometry = "client-hitbox-estimate",cue = enemy.cue}
    end
    function self:observe(now)
        local attempt = self.pending if not attempt then return end
        if hub.player.Character ~= attempt.character then self:finishAttempt("character-changed") return end
        if not attempt.model.Parent then self:finishAttempt("target-removed") return end
        local health = attempt.humanoid.Health
        if health < attempt.health then attempt.damage = true record("damage",{id = attempt.id,health = health,delta = health-attempt.health},true) attempt.health = health end
        local state = attempt.model:GetAttribute("PalletState")
        if state == "Dropped" and not attempt.dropped then
            attempt.dropped = true self.stats.accepted += 1
            record("confirmed-drop",{id = attempt.id,elapsed = now-attempt.at,state = state},true)
        end
        local _,_,stunned = cues(attempt.enemy.character)
        if stunned and not attempt.stun then attempt.stun = true record("observed-stun",{id = attempt.id,elapsed = now-attempt.at},true) end
        if now-attempt.at > 1.5+attempt.delay or state == "Broken" then self:finishAttempt("observation-complete") end
    end
    function self:finishAttempt(reason)
        local a = self.pending if not a then return end self.pending = nil
        if hub.actionOwner and hub.actionOwner.kind=="pallet" then hub.actionOwner=nil end
        if not a.dropped then self.rejectedUntilRelease = a.model end
        local outcome = a.dropped and (a.stun and (a.damage and "stun-with-damage" or a.recentDamage and "stun-after-recent-damage" or "stun-no-damage-observed") or "drop-stun-unconfirmed") or "drop-unconfirmed"
        if a.stun and a.dropped then self.stats.stuns += 1 if a.damage then self.stats.trades += 1 end end
        record("outcome",{id = a.id,reason = reason,outcome = outcome,acceptedAnimation = a.animationAck,dropped = a.dropped,stun = a.stun,
            damage = a.damage,healthAtRequest=a.healthAtRequest,recentDamage=a.recentDamage},true)
    end
    function self:refreshRemotes()
        local root = S.Replicated:FindFirstChild("Remotes") local folder = root and root:FindFirstChild("Pallet")
        for _,name in ipairs({"PalletDropEvent","PalletDropAnim"}) do
            local remote = folder and folder:FindFirstChild(name) local old = self.remoteScopes[name]
            if old and old.remote ~= remote then old.scope:destroy() self.remoteScopes[name] = nil end
            if remote and remote:IsA("RemoteEvent") and not self.remoteScopes[name] then
                local observer = scope:child() self.remoteScopes[name] = {remote = remote,scope = observer}
                observer:connect(remote.OnClientEvent,function(...)
                    local args = table.pack(...) local a = self.pending if not a then return end
                    if name == "PalletDropEvent" then
                        if args[1] == a.id and (args[2] == nil or args[2] == a.character) then
                            if a.extraReach then self.extensionRejected[a.model] = true end
                            self.stats.rejected += 1
                            record("rejected",{id=a.id,reason="native-PalletDropEvent",
                                elapsed=os.clock()-a.at,extraReach=a.extraReach,
                                distanceAtRequest=a.distanceAtRequest},true)
                            self.cooldown[a.model] = os.clock()+1 self:finishAttempt("rejected")
                        end
                    elseif args[3] == a.id and (args[4] == nil or args[4] == a.character) then a.animationAck = true record("animation-ack",{id = a.id},true) end
                end)
            end
        end
    end
    function self:step(now)
        if now < self.next then return end self.next = now+1/30
        self:observe(now)
        if not self:armed() or self.pending then
            hub:cover("pallet",self.pending and "pending" or hub.cfg.assist.pallet and "not-armed" or "disabled")
            -- Keep cheap nearby motion history warm before the button press.
            -- No proximity/action path or input is invoked in this branch.
            if not self.pending and hub.cfg.assist.pallet and hub:roundActive() and hub:isFocused()
                and not hub.cfg.menuVisible and not hub.inputBlocked and now >= (self.nextWarm or 0) then
                self.nextWarm=now+.1
                local character=hub.assist and hub.assist.validCharacter()
                local root=character and character:FindFirstChild("HumanoidRootPart")
                if root then self:nearest({humanoidRootPart=root},now) end
            end
            return
        end
        local character = hub.assist and hub.assist.validCharacter()
        local ctx = character and self:context(character)
        if not self:available(ctx) then hub:cover("pallet","blocked",{context=ctx~=nil,reason="native-action-or-item-state"}) return end
        if now >= self.nextPing then
            self.nextPing = now+1
            local ok,ping = pcall(hub.player.GetNetworkPing,hub.player)
            if ok and finite(ping) then self.ping = math.clamp(ping,.015,.25) end
        end
        local enemy = self:nearest(ctx,now) if not enemy or enemy.stunned then hub:cover("pallet","no-eligible-killer") return end
        if enemy.distance<=15 then self.next=now+1/60 end
        -- Refresh the native drop side each nearby frame: at lunge speed an
        -- 80-ms cached point can already be a full two studs out of date.
        local urgent = enemy.distance <= 12
        if now >= self.nextCandidate or not self.candidate or not self.candidate.Parent
            or (urgent and now >= (self.nextNearCandidate or 0)) then
            self.nextCandidate = now+.05
            self.nextNearCandidate = now+1/60
            self.candidate = ctx.proximity:findBestPalletDropPoint()
        end
        local point = self.candidate if not point or not point:IsDescendantOf(S.Workspace) then hub:cover("pallet","no-native-drop-side") return end
        local decision = self:estimate(ctx,point,enemy,now) if not decision then return end
        self.lastDecision={at=now,reason=decision.reason,armed=self.held,distance=enemy.distance,
            confidence=decision.state.confidence,delay=decision.state.delay}
        hub:cover("pallet",decision.drop and "opportunity" or "waiting",{reason=decision.reason})
        if decision.reason ~= self.lastReason or now >= (self.nextDecisionLog or 0) then
            self.lastReason,self.nextDecisionLog = decision.reason,now+.5
            record("decision",{reason = decision.reason,state = decision.state,pallet = decision.model,point = point,cue = decision.cue,geometry = decision.geometry},decision.drop)
        end
        if not decision.drop then return end
        -- Re-evaluate native availability and side immediately before the one request.
        local fresh = ctx.proximity:findBestPalletDropPoint(nil,point)
        if fresh ~= point or not self:armed() or not self:available(ctx) or not upright(decision.model) then self.candidate = nil return end
        self.cooldown[decision.model] = now+2
        local a = {at = now,character = character,model = decision.model,enemy = enemy,humanoid = ctx.humanoid,health = ctx.humanoid.Health,delay = decision.state.delay,extraReach = ctx.extraReach}
        a.healthAtRequest=a.health
        a.distanceAtRequest=(point.Position-ctx.humanoidRootPart.Position).Magnitude
        local damage=hub.evidence and hub.evidence.lastDamage
        if damage and damage.character==character and now-damage.at<.6 then
            a.recentDamage={secondsBeforeRequest=now-damage.at,amount=damage.amount}
        end
        self.pending = a
        hub.actionOwner={kind="pallet",untilAt=now+2}
        record("action-start",{point=point,reason=decision.reason},true)
        local ok,err = xpcall(function() self.actions.startPalletDrop(ctx,point) end,function(e) return tostring(e).."\n"..debug.traceback() end)
        a.id = ctx.script:GetAttribute("PalletDropRequestId")
        if not ok or not a.id or not ctx.script:GetAttribute("isDroppingPallet") then
            record("request-error",{error = tostring(err),id = a.id,stage="native-action"},true)
            if not a.id then ctx.script:SetAttribute("isDroppingPallet",false) end
            hub.actionOwner=nil self:finishAttempt("native-action-did-not-start") return
        end
        self.stats.requests += 1 record("request",{id = a.id,point = point,reason = decision.reason,delay = a.delay,ping = self.ping,extraReach = a.extraReach,
            healthAtRequest=a.healthAtRequest,recentDamage=a.recentDamage,distanceToPoint = (point.Position-ctx.humanoidRootPart.Position).Magnitude,
            killerDistance=enemy.distance,killerSpeed=enemy.velocity.Magnitude,
            killerAttacking=enemy.attacking,relativeClosing=decision.state.relativeClosing,
            estimatedHitTime=decision.state.hitTime},true)
    end
    scope:connect(hub.player.CharacterRemoving,function() self:finishAttempt("character-removing") self.ctx,self.candidate,self.held = nil,nil,false table.clear(self.history) end)
    scope:add(function() self:finishAttempt("unload") end)
    self:refreshRemotes()
    return self
end
return Pallet

end)()

local Evidence = (function()
-- Runtime evidence uses game state and primitive UI caches, never protected GUI.
local Evidence={}
local actionNames={"isVaulting","isSliding","isDroppingPallet","isRepairing","isHealing","isUnhooking","isExiting"}
local lockNames={"Rooted","MovementLocked","IsBeingHealed","IsCarried","IsHooked","Trapped","Ragdolled","Immobile","Aiming","PaceCap","PullPace","Sprinting"}
function Evidence.mount(hub)
    local S,scope=hub.S,hub.scope:child()
    local self={next=0,phase=nil,match=0,flashCandidates={},observers={},lastSlow=nil}
    function self:gate()
        -- The UI publishes visibility into config as a plain boolean. Native
        -- callbacks cannot read a protected ScreenGui even when hidden.
        local ok,blocked=pcall(function()
            return (S.Gui and S.Gui.MenuIsOpen==true) or S.Input:GetFocusedTextBox()~=nil
                or (hub.cursor and hub.cursor.nativeMenu and hub.cursor.nativeMenu()==true)
        end)
        hub.inputBlocked=not ok or blocked==true
        if not ok then hub:report("input-state",blocked) end
    end
    local renderName="VexedVD_InputState"
    S.Run:BindToRenderStep(renderName,Enum.RenderPriority.Camera.Value-3,function() self:gate() end)
    scope:add(function() S.Run:UnbindFromRenderStep(renderName) end)
    local function flashlightPart(object)
        return object:IsA("BasePart") and type(object:GetAttribute("remaining"))=="number"
            and (object:HasTag("FocusBeam") or object.Name:lower():find("flashlight",1,true)~=nil)
    end
    function self:attach(character)
        if self.charScope then self.charScope:destroy() end
        self.charScope=scope:child() self.character=character self.flashCandidates={} self.previous=nil self.stall=nil self.lastDamage=nil
        if not character then return end
        local function inspect(object)
            if flashlightPart(object) then self.flashCandidates[object]=true end
        end
        for _,object in ipairs(character:GetDescendants()) do inspect(object) end
        self.charScope:connect(character.DescendantAdded,inspect)
        local humanoid=character:FindFirstChildOfClass("Humanoid")
        if humanoid then
            local health=humanoid.Health
            self.charScope:connect(humanoid:GetPropertyChangedSignal("Health"),function()
                local current=humanoid.Health
                if current<health then
                    self.lastDamage={at=os.clock(),amount=health-current,character=character}
                    local last=hub.pallet and hub.pallet.lastDecision
                    local age=last and os.clock()-last.at
                    local context=age and age<=1 and {reason=last.reason,secondsAgo=age,armed=last.armed,
                        distance=last.distance,confidence=last.confidence,delay=last.delay} or nil
                    hub:record("movement.damage-observed",{previous=health,health=current,amount=health-current,
                        pendingPallet=hub.pallet and hub.pallet.pending~=nil,
                        pendingParry=hub.parry and hub.parry.pending~=nil,
                        palletDecision=context,
                        parryToolEquipped=hub.parry and hub.parry.tool~=nil},true)
                end
                health=current
            end)
        end
        self.charScope:connect(character.AttributeChanged,function(name)
            if table.find(lockNames,name) or name=="speedboost" or name=="ParryLands" then
                hub:record("movement.flag",{name=name,value=character:GetAttribute(name)},true)
            end
        end)
        local context=character:FindFirstChild("CheckInterractable")
        if context then self.charScope:connect(context.AttributeChanged,function(name)
            if table.find(actionNames,name) or name=="VaultTier" or name=="VaultReason" then
                hub:record("action.state",{name=name,value=context:GetAttribute(name)},true)
            end
        end) end
    end
    function self:observeSlows()
        local root=S.Replicated:FindFirstChild("Remotes") local mechanics=root and root:FindFirstChild("Mechanics")
        for _,name in ipairs({"Slow","Slowserver"}) do
            local object=mechanics and mechanics:FindFirstChild(name)
            if object and not self.observers[object] then
                local event=object:IsA("BindableEvent") and object.Event or object:IsA("RemoteEvent") and object.OnClientEvent
                if event then
                    self.observers[object]=true
                    scope:connect(event,function(speed,duration,tail)
                        self.lastSlow={source=name,speed=speed,duration=duration,tail=tail,at=os.clock()}
                        hub:record("movement.slow-observed",self.lastSlow,true)
                    end)
                end
            end
        end
    end
    function self:step(now)
        if now<self.next then return end self.next=now+.1
        local active=hub:roundActive()
        if active~=self.phase then
            self.phase=active if active then self.match+=1 end
            hub:record(active and "match.start" or "match.waiting",{match=self.match,coverage=hub.coverage},true)
            if not hub.recorder.closed then hub.recorder:flush(active and "match-start" or "match-boundary") end
        end
        if hub.player.Character~=self.character then self:attach(hub.player.Character) end
        for part in pairs(self.flashCandidates) do
            if not self.character or not part:IsDescendantOf(self.character) then self.flashCandidates[part]=nil
            else
                local light=part:FindFirstChildWhichIsA("SpotLight",true)
                if light then
                    local on=light.Enabled==true and (part:GetAttribute("remaining") or 0)>0
                    if on then hub.assist.flashPart=part elseif hub.assist.flashPart==part then hub.assist.flashPart=nil end
                    hub:cover("flashlight",on and "active-observed" or "equipped-idle",{part=part,fuel=part:GetAttribute("remaining"),route="native-light"})
                end
            end
        end
        if not active then return end
        local character=self.character local root=character and character:FindFirstChild("HumanoidRootPart")
        local hum=character and character:FindFirstChildOfClass("Humanoid")
        if not root or not hum then return end
        local context=character:FindFirstChild("CheckInterractable")
        local flags,busy={},false
        for _,name in ipairs(actionNames) do local value=context and context:GetAttribute(name) flags[name]=value if value then busy=true end end
        for _,name in ipairs(lockNames) do local value=character:GetAttribute(name) flags[name]=value end
        local state={position=root.Position,velocity=root.AssemblyLinearVelocity,move=hum.MoveDirection,walkSpeed=hum.WalkSpeed,
            health=hum.Health,anchored=root.Anchored,autoRotate=hum.AutoRotate,grounded=hum.FloorMaterial~=Enum.Material.Air,
            flags=flags,boost=character:GetAttribute("speedboost"),slow=self.lastSlow,action=hub.actionOwner}
        self.snapshot=state
        local controller=hub.assist.controller
        if controller then state.controller={target=controller.targetBaseWalkSpeed,smoothed=controller.smoothedBaseWalkSpeed,
            cantUpdate=controller.cantupdatespeed,turnFactor=controller.currentTurnSlowFactor,fallSlow=controller.isSlowedFromFall,
            vaulting=controller.isVaulting,hitAnimation=controller.isHitAnimating} end
        local moving=hum.MoveDirection.Magnitude>.1
        local speed=Vector3.new(state.velocity.X,0,state.velocity.Z).Magnitude
        local restricted=state.anchored or flags.IsHooked or flags.IsCarried or flags.Rooted or flags.Ragdolled or flags.MovementLocked or flags.IsBeingHealed
        local stopped=moving and speed<.3 and not busy and not restricted and hum.Health>50 and not hub.cfg.menuVisible
        if stopped then
            self.stall=self.stall or {at=now,logged=false}
            if not self.stall.logged and now-self.stall.at>=.15 then
                self.stall.logged=true hub:record("movement.stall",{duration=now-self.stall.at,state=state},true)
            end
            -- Resume only a stranded native target when the native controller
            -- reports no lock. Do not override slows, actions or movement flags.
            local c=controller
            local locked=flags.Rooted or flags.MovementLocked or flags.IsBeingHealed or flags.IsCarried or flags.IsHooked
                or flags.Trapped or flags.Ragdolled or flags.Immobile or root.Anchored or root:HasTag("doing action")
                or type(flags.PaceCap)=="number" and flags.PaceCap<=.1
            if c and now-self.stall.at>.4 and now>=(self.nextRecovery or 0) and hum.WalkSpeed<.1 and not locked
                and not c.cantupdatespeed and not c.isVaulting and not c.isSlideingPallet and not c.isDroppingPallet
                and not c.isHitAnimating and not c.isEmoting and type(c._movementLocked)=="function"
                and type(c._getDesiredBaseSpeed)=="function" and type(c._setWalkSpeedSmooth)=="function" then
                self.nextRecovery=now+2
                if c:_movementLocked()==false then
                    local desired=c:_getDesiredBaseSpeed()
                    if type(desired)=="number" and desired>0 and desired<60 then
                        c:_setWalkSpeedSmooth(desired)
                        hub:record("movement.native-recovery",{desired=desired,state=state},true)
                    end
                end
            end
        elseif self.stall then
            if self.stall.logged then hub:record("movement.stall-ended",{duration=now-self.stall.at,state=state},true) end
            self.stall=nil
        end
        if self.previous and now-self.previous.at<1 then
            local delta=(root.Position-self.previous.position).Magnitude
            if delta>math.max(8,hum.WalkSpeed*(now-self.previous.at)*2.5) and not busy then
                hub:record("movement.abrupt-displacement",{distance=delta,elapsed=now-self.previous.at,state=state},true)
            end
            if state.grounded and not self.previous.grounded and self.fallTop then
                local distance=self.fallTop-root.Position.Y
                if distance>=3 then hub:record("fall.landing-observed",{distance=distance,state=state},true) end
                self.fallTop=nil
            end
        end
        if not state.grounded then self.fallTop=math.max(self.fallTop or root.Position.Y,root.Position.Y) end
        self.previous={at=now,position=root.Position,grounded=state.grounded}
        hub:cover("haste",hub.cfg.assist.haste and "movement-observed" or "disabled",{walkSpeed=hum.WalkSpeed,velocity=speed,boost=state.boost})
        if now>=(self.nextSummary or 0) then
            self.nextSummary=now+15
            hub:record("coverage.summary",{coverage=hub.coverage,errors=hub.errors,capabilities=hub.assist.capabilities},false)
        end
    end
    self:attach(hub.player.Character)
    self:observeSlows() self:gate()
    return self
end
return Evidence

end)()

local Parry = (function()
-- One item-aware saved switch. Never instantiate a second native item client.
local Parry={}
function Parry.mount(hub)
    local S,scope=hub.S,hub.scope:child()
    local self={next=0,motion={history={}},actors=setmetatable({},{__mode="k"}),controllers=setmetatable({},{__mode="k"}),attempts=setmetatable({},{__mode="k"}),stats={attempts=0,results=0,success=0,damage=0},bindings={}}
    local busy={"isVaulting","isSliding","isDroppingPallet","isRepairing","isHealing","isUnhooking","isExiting"}
    local function item()
        local character=hub.player.Character
        if not character then return nil end
        for _,object in ipairs(character:GetChildren()) do
            local name=object.Name:lower():gsub("[%s_%-]","")
            if name=="parryingdagger" or object:FindFirstChild("parrying_dagger",true) then return object end
        end
    end
    function self:mountModule()
        if not scope.alive or not hub:roundActive() then return end
        local module=hub:module("Items.ParryingDagger.ParryClient")
        if not scope.alive or not module or self.module==module then return end
        if type(module.CanUse)~="function" or type(module.Parry)~="function" then return end
        self.module=module local original=module.CanUse
        scope:patch(module,"CanUse",function(controller,...)
            if scope.alive and controller.player==hub.player and controller.character==hub.player.Character then self.controllers[controller.tool]=controller end
            return original(controller,...)
        end)
        self.capable=true hub:cover("parry","adapter-available")
    end
    function self:remotes()
        local root=S.Replicated:FindFirstChild("Remotes") local items=root and root:FindFirstChild("Items")
        local folder=items and items:FindFirstChild("Parrying Dagger")
        local remote=folder and folder:FindFirstChild("parryResult")
        if not remote or self.bindings[remote] then return end self.bindings[remote]=true
        scope:connect(remote.OnClientEvent,function(success,cooldown,permanent,reset,character)
            if character~=hub.player.Character or not item() then return end
            self.stats.results+=1
            if success==true then self.stats.success+=1 end
            if reset==true then self.locked=false self.nextReady=0 self.unknown=false
            else self.locked=permanent==true self.nextReady=os.clock()+math.max(tonumber(cooldown) or 0,0) end
            hub:record("parry.server-result",{success=success,cooldown=cooldown,permanent=permanent,reset=reset,pending=self.pending~=nil},true)
            if self.pending then self.pending.result=success self.pending.resultAt=os.clock() end
        end)
    end
    function self:finish(reason)
        local a=self.pending if not a then return end self.pending=nil
        local character=hub.player.Character local hum=character and character:FindFirstChildOfClass("Humanoid")
        local lands=character and (character:GetAttribute("ParryLands") or 0)>a.lands or false
        local damage=hum and hum.Health<a.health or false
        if damage then self.stats.damage+=1 end
        hub:record("parry.outcome",{reason=reason,serverSuccess=a.result,lands=lands,damage=damage,elapsed=os.clock()-a.at},true)
        if hub.actionOwner and hub.actionOwner.kind=="parry" then hub.actionOwner=nil end
    end
    function self:step(now)
        if now<self.next then return end self.next=now+(hub.cfg.assist.parry and self.tool and 1/45 or .2)
        local tool=item()
        if tool~=self.tool then
            self:finish("item-changed") self.tool=tool self.nextReady=0 self.locked=false self.unknown=false self.attempts=setmetatable({},{__mode="k"})
            hub:record("parry.item",{equipped=tool~=nil,item=tool},false)
        end
        if self.pending then
            if self.pending.character~=hub.player.Character or not tool then self:finish("character-or-item-changed")
            elseif now-self.pending.at>1.4 then
                if self.pending.result==nil and not self.controllers[tool] then self.unknown=true end
                self:finish("observation-complete")
            end
        end
        local function blocked(reason) hub:cover("parry",reason) end
        if not hub.cfg.assist.parry then blocked("disabled") return end
        if not tool then blocked("not-equipped") return end
        if not hub:roundActive() or hub.cfg.menuVisible or hub.inputBlocked or not hub:isFocused() then blocked("input-or-round-blocked") return end
        if self.pending or self.locked or now<(self.nextReady or 0) or self.unknown then blocked("cooldown-or-resolving") return end
        if hub.actionOwner and hub.actionOwner.untilAt>now then blocked("another-action") return end
        local character=hub.assist.validCharacter() local root=character and character:FindFirstChild("HumanoidRootPart")
        local hum=character and character:FindFirstChildOfClass("Humanoid")
        if not root or not hum or root.Anchored or root:HasTag("doing action") or character:HasTag("Silenced") then blocked("character-state") return end
        local context=character:FindFirstChild("CheckInterractable")
        for _,name in ipairs(busy) do if context and context:GetAttribute(name) then blocked(name) return end end
        local controller=self.controllers[tool]
        if controller then
            local ok,ready=pcall(self.module.CanUse,controller)
            if not ok or not ready then blocked("native-not-ready") return end
        end
        local enemy=hub.pallet.nearest(self.motion,{humanoidRootPart=root},now)
        if not enemy or enemy.stunned then blocked("no-eligible-killer") return end
        local animator=enemy.humanoid:FindFirstChildOfClass("Animator")
        if animator and not self.actors[animator] then
            self.actors[animator]=true
            scope:connect(animator.AnimationPlayed,function(track) self.attempts[track]=nil end)
        end
        local cue=Pallet.cue(enemy.character)
        if not cue.attacking or not cue.track or cue.speed<=0 or cue.time/math.max(cue.speed,.1)>.4 then blocked("no-supported-attack-cue") return end
        local toOwn=root.Position-enemy.root.Position
        if math.abs(toOwn.Y)>3.5 or toOwn.Magnitude<.01 then blocked("height") return end
        local direction=Vector3.new(toOwn.X,0,toOwn.Z)
        local look=Vector3.new(enemy.root.CFrame.LookVector.X,0,enemy.root.CFrame.LookVector.Z)
        if direction.Magnitude<.01 or look.Magnitude<.01 or look.Unit:Dot(direction.Unit)<.4 then blocked("attack-facing-away") return end
        local closing=enemy.velocity:Dot(direction.Unit)
        local reach=7+math.clamp(closing,0,30)*math.clamp(hub.pallet.ping,.015,.12)
        if enemy.distance>reach or closing < -3 or self.attempts[cue.track] then blocked("outside-threat-window") return end
        local params=RaycastParams.new() params.FilterType=Enum.RaycastFilterType.Exclude params.FilterDescendantsInstances={character,enemy.character} params.IgnoreWater=true
        if S.Workspace:Raycast(root.Position,enemy.root.Position-root.Position,params) then blocked("obstructed") return end
        self.attempts[cue.track]=true
        hub.actionOwner={kind="parry",untilAt=now+1.4}
        self.pending={at=now,character=character,health=hum.Health,lands=character:GetAttribute("ParryLands") or 0}
        self.nextReady=now+1.4
        local ok,result
        if controller then
            -- Scheduling preserves the native animation's yields and cleanup.
            task.spawn(function()
                if not scope.alive or self.tool~=tool or hub.player.Character~=character then return end
                local good,err=pcall(self.module.Parry,controller)
                if not good then hub:report("parry-native",err) end
            end)
            ok,result=true,true
        else
            local key=hub.player:GetAttribute("kb_item") or "MouseButton2"
            ok,result=pcall(hub.assist.pulse,hub.assist,key)
        end
        if not ok or not result then self:finish("input-unavailable") blocked("input-unavailable") return end
        self.stats.attempts+=1
        hub:record("parry.attempt",{cue=cue.id,time=cue.time,distance=enemy.distance,closing=closing,route=controller and "native-controller" or "native-item-input"},true)
    end
    self:remotes()
    scope:add(function() self:finish("unload") end)
    return self
end
return Parry

end)()

local ShieldSteer = (function()
-- Small, bounded changes to native RiotShieldClient's *local* rush vector.
-- Player-led turning only. No targeting, teleport, stun/cooldown, remote,
-- hitbox, animation, camera-rotation or velocity-force changes.
local ShieldSteer={}
local function flat(v) return Vector3.new(v.X,0,v.Z) end
function ShieldSteer.mount(hub)
    local S,scope=hub.S,hub.scope:child()
    local self={scope=scope,next=0,nextSearch=0,nextLog=0,nextRemote=0,nextChargeUi=0,root=nil,velocity=nil,rushSince=nil,
        bound=setmetatable({},{__mode="k"}),lastApplied=nil,nativeSpeed=nil,charge=false,
        serverStopped=false,serverStopAt=nil,stallSince=nil,collisionHold=false,
        stats={rushes=0,turnCorrections=0,speedCorrections=0,failedWrites=0,signals=0,
            serverStopGuards=0,collisionGuards=0,
            barObservations=0,barFound=0,lastAge=0,lastBarScale=0,
            lastErrorDegrees=0,lastBaseSpeed=0,lastRequestedSpeed=0}}

    -- Restore the original speed magnitude only when our last write is still
    -- the current vector. Never overwrite newer native velocity updates.
    local function clearCorrection(restore)
        local constraint=self.velocity
        if restore and constraint and constraint.Parent and self.lastApplied and self.nativeSpeed then
            local ok,native=pcall(function() return constraint.VectorVelocity end)
            if ok and (native-self.lastApplied).Magnitude<.1 then
                local heading=flat(native)
                if heading.Magnitude>.1 then
                    pcall(function()
                        constraint.VectorVelocity=heading.Unit*self.nativeSpeed+Vector3.new(0,native.Y,0)
                    end)
                end
            end
        end
        self.lastApplied,self.nativeSpeed,self.charge=nil,nil,false
    end
    local function finish(reason)
        if self.velocity then
            clearCorrection(true)
            hub:record("shield.rush-ended",{reason=reason,age=self.rushSince and os.clock()-self.rushSince},true)
        end
        self.velocity,self.rushSince=nil,nil
        self.stallSince,self.collisionHold=nil,false
    end
    -- Observe the game's *real* shield GUI. Don't make this progress bar
    -- faster unless a shortened stun-ready time is actually server-accepted.
    function self:observeChargeUi(now)
        if not self.velocity or now<self.nextChargeUi then return end
        self.nextChargeUi=now+.7
        local playerGui=hub.player:FindFirstChildOfClass("PlayerGui")
        local item=playerGui and playerGui:FindFirstChild("ItemFrame",true)
        local gui=item and (item:FindFirstChild("Gui",true) or item:FindFirstChild("Gui-mob",true))
        local bar=gui and gui:FindFirstChild("Bar",true)
        self.stats.barObservations+=1
        if not bar or not bar:IsA("GuiObject") then
            if self.stats.barObservations<=2 then
                hub:record("shield.native-bar-missing",{age=self.rushSince and now-self.rushSince},false)
            end
            return
        end
        self.stats.barFound+=1
        self.stats.lastAge=self.rushSince and now-self.rushSince or 0
        self.stats.lastBarScale=bar.Size.X.Scale
        hub:record("shield.native-bar",{age=self.stats.lastAge,scale=bar.Size.X.Scale,
            offset=bar.Size.X.Offset,visible=bar.Visible,
            parentVisible=gui:IsA("GuiObject") and gui.Visible or nil,
            source="ItemFrame.Gui.Bar",purpose="observed-not-assumed"},false)
    end
    function self:observeRemotes(now)
        if now<self.nextRemote then return end
        self.nextRemote=now+2
        local r=S.Replicated:FindFirstChild("Remotes")
        local items=r and r:FindFirstChild("Items")
        local group=items and items:FindFirstChild("Riot Shield")
        if not group then return end
        for _,name in ipairs({"RushResult","RushStop","Charge"}) do
            local remote=group:FindFirstChild(name)
            if remote and remote:IsA("RemoteEvent") and not self.bound[remote] then
                self.bound[remote]=true
                scope:connect(remote.OnClientEvent,function(...)
                    self.stats.signals+=1
                    local received=table.pack(...)
                    if name=="RushStop" and received[2]==hub.player.Character then
                        -- The rc23 server stop preceded removal of the native
                        -- rush constraint by ~2.57s. Do not keep correcting it.
                        self.serverStopped=true
                        self.serverStopAt=os.clock()
                        self.stats.serverStopGuards+=1
                        clearCorrection(true)
                        local physical=self.root and flat(self.root.AssemblyLinearVelocity).Magnitude or nil
                        hub:record("shield.server-stop-guard",{
                            reason=type(received[1])=="string" and received[1] or "unknown",
                            physicalSpeed=physical,nativeConstraintPresent=self.velocity~=nil,
                            elapsedSinceObserved=self.rushSince and os.clock()-self.rushSince},true)
                    elseif name=="RushResult" and received[1]==true
                        and received[3]==hub.player.Character then
                        -- Only genuine server acceptance releases the previous
                        -- stop guard, never a leftover RushVelocity object.
                        self.serverStopped,self.serverStopAt=false,nil
                        self.stallSince,self.collisionHold=nil,false
                    end
                    local args={}
                    for i=1,math.min(select("#",...),3) do
                        local value=select(i,...)
                        if type(value)=="boolean" or type(value)=="number" or type(value)=="string" then
                            args[tostring(i)]=value
                        end
                    end
                    hub:record("shield.server-signal",{name=name,
                        age=self.rushSince and os.clock()-self.rushSince,
                        args=args},true)
                end)
            end
        end
    end
    function self:step(now)
        if now<self.next then return end
        local dt=math.clamp(now-(self.lastStep or now),0,.06)
        self.lastStep,self.next=now,now+1/45
        self:observeRemotes(now)
        local character=hub.player.Character
        local root=character and character:FindFirstChild("HumanoidRootPart")
        if not root or not hub:roundActive() then
            finish("round-ended") self.root=nil
            hub:cover("shieldSteer","waiting-for-round") return
        end
        if root~=self.root then finish("character-changed") self.root=root end
        local constraint=self.velocity
        if not constraint or not constraint:IsDescendantOf(character) then
            if constraint then finish("rush-ended") end
            if now<self.nextSearch then return end
            self.nextSearch=now+.12
            local found=character:FindFirstChild("RushVelocity",true)
            if not found or not found:IsA("LinearVelocity")
                or found.RelativeTo~=Enum.ActuatorRelativeTo.World
                or found.VelocityConstraintMode~=Enum.VelocityConstraintMode.Vector then
                hub:cover("shieldSteer","waiting-for-native-rush") return
            end
            self.velocity=found constraint=found self.stats.rushes+=1
            self.rushSince=now
            self.nextChargeUi=0
            self.stats.barObservations=0
            self.stallSince,self.collisionHold=nil,false
            clearCorrection(false)
            hub:record("shield.rush-observed",{native="RiotShieldClient.RushVelocity",
                source="actual-native-constraint",stunReadyTime="unverified-3s-client-reference"},true)
        end
        self:observeChargeUi(now)
        local nativeRush=hub.shieldCharge and hub.shieldCharge.rush
        if self.serverStopped or (nativeRush and nativeRush.character==character and nativeRush.ended) then
            if not self.serverStopped then
                self.serverStopped,self.serverStopAt=true,now
                self.stats.serverStopGuards+=1
                hub:record("shield.server-stop-guard",{
                    reason="charge-module-end",nativeConstraintPresent=constraint~=nil,
                    elapsedSinceObserved=self.rushSince and now-self.rushSince},true)
            end
            clearCorrection(true)
            hub:cover("shieldSteer","server-ended-native-constraint-lingering")
            return
        end
        if not hub.cfg.assist.shieldSteer then
            clearCorrection(true)
            hub:cover("shieldSteer","disabled") return
        end
        if hub.cfg.menuVisible or hub.inputBlocked or not hub:isFocused()
            or S.Input:GetFocusedTextBox() or (hub.actionOwner and hub.actionOwner.untilAt>now) then
            hub:cover("shieldSteer","paused-input") return
        end
        local humanoid=character:FindFirstChildOfClass("Humanoid")
        if not humanoid or humanoid.Health<=0 or root.Anchored then return end

        local native=constraint.VectorVelocity
        local horizontal=flat(native)
        local observedSpeed=horizontal.Magnitude
        if observedSpeed<9 or observedSpeed>25 then
            clearCorrection(false) return -- native cooldown / anomalous movement
        end
        -- Collision/stall guard: do not keep asking for 17-23 studs/s
        -- while the avatar moves under 3.25 studs/s against a body/wall.
        -- Return motion control to native, never teleport or fake a hit.
        local physicalSpeed=flat(root.AssemblyLinearVelocity).Magnitude
        if self.rushSince and now-self.rushSince>.55
            and observedSpeed>=10.5 and physicalSpeed<3.25 then
            self.stallSince=self.stallSince or now
            if not self.collisionHold and now-self.stallSince>=.12 then
                self.collisionHold=true
                self.stats.collisionGuards+=1
                hub:record("shield.collision-guard",{
                    physicalSpeed=physicalSpeed,nativeDesiredSpeed=observedSpeed,
                    rushAge=now-self.rushSince,serverStopSeen=self.serverStopped},true)
                clearCorrection(true)
            end
        else
            self.stallSince=nil
        end
        if self.collisionHold then
            hub:cover("shieldSteer","collision-hold-native-control-restored")
            return
        end

        -- Detect whether the game's controller supplied a fresh speed. If
        -- this is our own previously written vector, retain the original
        -- baseline instead of compounding a percentage boost every frame.
        -- A direction or Y change alone does not imply a fresh native
        -- speed. Compare horizontal magnitudes so a changed heading cannot
        -- accidentally compound the previously requested boost.
        local previousRequested=self.lastApplied and flat(self.lastApplied).Magnitude
        if not previousRequested or math.abs(observedSpeed-previousRequested)>=.09 then
            self.nativeSpeed=observedSpeed
            self.charge=observedSpeed>=19
        end
        local baseSpeed=self.nativeSpeed or observedSpeed
        local charged=self.charge
        local desired=flat(humanoid.MoveDirection)
        if desired.Magnitude<.2 then
            local camera=S.Workspace.CurrentCamera
            if camera and camera.CameraType~=Enum.CameraType.Scriptable then
                desired=flat(camera.CFrame.LookVector)
            end
        end
        if desired.Magnitude<.05 then desired=horizontal end
        local current,target=horizontal.Unit,desired.Unit
        local dot=math.clamp(current:Dot(target),-1,1)
        if dot<.2 then
            hub:cover("shieldSteer","sharp-turn-suppressed") return
        end

        local yaw=math.acos(dot)
        -- 14 degrees/s normal / 18 degrees/s charged, vs rc15's 10/14.
        local rate=math.rad(charged and 18 or 14)
        local heading=current
        local turned=false
        if yaw>=math.rad(.75) and dt>0 then
            local alpha=math.min(1,rate*dt/yaw)
            local blended=current:Lerp(target,alpha)
            if blended.Magnitude>.1 then
                heading=blended.Unit
                turned=true
            end
        end

        -- Conservative +4% normal / +3% charged, capped by phase. The
        -- server may reject or reconcile this local-only movement request.
        local maxSpeed=charged and 23 or 18.2
        local rampCorrectedSpeed
        local boosted=math.min(baseSpeed*(charged and 1.03 or 1.04),maxSpeed)
        -- rc21: request the native 10 -> 17 stud/s normal rush ramp over
        -- 3 seconds, with the existing conservative 4% handling correction.
        -- This affects a local RushVelocity constraint, not server ownership.
        if hub.cfg.assist.shieldMotion and not charged then
            local activeRush=hub.shieldCharge and hub.shieldCharge.rush
            -- A recovery/coast constraint can also be called RushVelocity.
            -- Do not accelerate it: only an acknowledged, ongoing native rush
            -- can receive the 3-second ramp request.
            local accepted=activeRush and activeRush.character==character
                and activeRush.ackAt and not activeRush.ended
            local age=accepted and math.max(0,now-activeRush.ackAt) or nil
            if age and age<=4.25 then
                rampCorrectedSpeed=10+7*math.clamp(age/3,0,1)
                boosted=math.min(math.max(baseSpeed,rampCorrectedSpeed)*1.04,maxSpeed)
            end
        end
        if not turned and math.abs(boosted-observedSpeed)<.025 then return end
        local proposed=heading*boosted+Vector3.new(0,native.Y,0)
        local ok=pcall(function() constraint.VectorVelocity=proposed end)
        if not ok then
            self.stats.failedWrites+=1
            clearCorrection(false)
            hub:cover("shieldSteer","write-unavailable")
            return
        end
        self.lastApplied=proposed
        if turned then self.stats.turnCorrections+=1 end
        if math.abs(boosted-observedSpeed)>.025 then self.stats.speedCorrections+=1 end
        self.stats.lastErrorDegrees,self.stats.lastBaseSpeed,self.stats.lastRequestedSpeed=math.deg(yaw),baseSpeed,boosted
        hub:cover("shieldSteer","manual-course-adjustment")
        if now>=self.nextLog then
            self.nextLog=now+1.75
            hub:record("shield.manual-turn",{nativeSpeed=baseSpeed,requestedSpeed=boosted,
                errorDegrees=math.deg(yaw),addedDegrees=math.deg(math.min(yaw,rate*dt)),
                physicalSpeed=flat(root.AssemblyLinearVelocity).Magnitude,
                charged=charged,rampTarget=hub.cfg.assist.shieldMotion and 3 or 4,
                rampCorrectedSpeed=rampCorrectedSpeed,source="native-RushVelocity"},false)
        end
    end
    scope:add(function() finish("unload") end)
    return self
end
return ShieldSteer
end)()

local Ui = (function()
-- VEXED VD / NOVA UI system - rc.26
-- A purpose-built lightweight Roblox interface. Single ScreenGui, no blur,
-- no large assets, no per-frame layout reconstruction or background polling.
local Ui = {}
function Ui.mount(hub,Config)
    local S,scope=hub.S,hub.scope:child()
    local self={scope=scope,layouts={},rows={},navItems={},lastLive=0,
        pageScope=nil,width=540,slider=nil,dragging=nil,resizing=nil,capturing=false}
    local C={
        bg=Color3.fromRGB(12,18,29),nav=Color3.fromRGB(16,23,36),
        head=Color3.fromRGB(18,26,40),panel=Color3.fromRGB(22,31,46),
        raised=Color3.fromRGB(27,38,56),line=Color3.fromRGB(45,61,81),
        accent=Color3.fromRGB(236,192,116),glow=Color3.fromRGB(180,124,55),
        text=Color3.fromRGB(242,245,251),dim=Color3.fromRGB(150,166,184),
        faint=Color3.fromRGB(108,126,149),mint=Color3.fromRGB(105,226,186),
        red=Color3.fromRGB(240,145,141),off=Color3.fromRGB(36,48,66)}
    local pages={"Overview","Visuals","Combat","Movement","Shield","Camera","Theme"}
    local titles={
        Overview={"COMMAND CENTRE","Live status, active systems and quick controls"},
        Visuals={"VISUAL INTELLIGENCE","Hollow outlines and clean contextual labels"},
        Combat={"COMBAT ASSISTS","Timing, precision and chase survival"},
        Movement={"MOVEMENT TUNING","Subtle, responsive movement controls"},
        Shield={"RIOT SHIELD","Server-aware rush diagnostics and controls"},
        Camera={"CAMERA CONTROL","Free look, field of view and normal aiming"},
        Theme={"APPEARANCE","Aura styles, palette and visibility range"}}
    local colorNames={killer="Killer",survivors="Survivors",generators="Generators",
        pallets="Pallets",windows="Windows",hooks="Hooks",exits="Exit gates",
        traps="Traps",zombies="Zombies",carrying="Carry cue"}
    local icons={"01","02","03","04","05","06","07"}
    local function make(class,props,parent)
        local item=Instance.new(class)
        for key,value in pairs(props or {}) do item[key]=value end
        item.Parent=parent
        return item
    end
    local function round(frame,r)
        make("UICorner",{CornerRadius=UDim.new(0,r or 10)},frame)
        return frame
    end
    local function stroke(frame,col,alpha,size)
        return make("UIStroke",{Name="Border",Color=col or C.line,
            Transparency=alpha or 0,Thickness=size or 1,
            ApplyStrokeMode=Enum.ApplyStrokeMode.Border},frame)
    end
    local function grad(frame,a,b,rotation)
        return make("UIGradient",{
            Color=ColorSequence.new({ColorSequenceKeypoint.new(0,a),ColorSequenceKeypoint.new(1,b)}),
            Rotation=rotation or 0},frame)
    end
    local function text(parent,txt,x,y,w,h,size,color,bold)
        local item=make("TextLabel",{Text=txt or "",Position=UDim2.fromOffset(x,y),
            Size=UDim2.fromOffset(w,h),BackgroundTransparency=1,BorderSizePixel=0,
            Font=bold and Enum.Font.GothamBold or Enum.Font.Gotham,
            TextSize=size or 12,TextColor3=color or C.text,
            TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Center,
            TextTruncate=Enum.TextTruncate.AtEnd},parent)
        return item
    end
    local function btn(parent,txt,x,y,w,h,color)
        local b=make("TextButton",{Text=txt or "",Position=UDim2.fromOffset(x,y),
            Size=UDim2.fromOffset(w,h),BackgroundColor3=color or C.panel,
            BorderSizePixel=0,AutoButtonColor=false,Font=Enum.Font.GothamBold,
            TextSize=11,TextColor3=C.text,Modal=false},parent)
        return round(b,9)
    end
    local function rule(parent,x,y,w,h,col)
        return make("Frame",{Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),
            BorderSizePixel=0,BackgroundColor3=col or C.line},parent)
    end
    local function dot(parent,x,y,c,size)
        return round(make("Frame",{Position=UDim2.fromOffset(x,y),
            Size=UDim2.fromOffset(size or 6,size or 6),
            BorderSizePixel=0,BackgroundColor3=c or C.mint},parent),10)
    end
    local function fmt(v,n)
        return type(v)=="number" and string.format(n or "%.1f",v) or "--"
    end
    local host
    local getUI=hub:api("gethui")
    if getUI then local ok,v=pcall(getUI) if ok and typeof(v)=="Instance" then host=v end end
    if not host then
        local ok,v=pcall(game.GetService,game,"CoreGui")
        if ok then host=v end
    end
    assert(host and not host:IsA("PlayerGui"),"VD premium UI: protected host unavailable")
    self.host=host
    local gui=make("ScreenGui",{Name="VexedVD_Hub",ResetOnSpawn=false,
        IgnoreGuiInset=true,DisplayOrder=475,ZIndexBehavior=Enum.ZIndexBehavior.Sibling},host)
    self.gui=gui
    scope:add(function() gui:Destroy() end)
    local shadow=round(make("Frame",{Name="Shadow",AnchorPoint=Vector2.new(.5,.5),
        BackgroundColor3=Color3.fromRGB(0,0,0),BackgroundTransparency=.55,
        BorderSizePixel=0,Active=false,Visible=hub.cfg.menuVisible},gui),20)
    local window=round(make("Frame",{Name="Window",AnchorPoint=Vector2.new(.5,.5),
        BackgroundColor3=C.bg,BorderSizePixel=0,Active=true,
        ClipsDescendants=true,Visible=hub.cfg.menuVisible},gui),17)
    self.window=window
    stroke(window,C.line,.08,1.15)
    local scale=make("UIScale",{},window)
    local nav=make("Frame",{Name="Navigation",Position=UDim2.fromOffset(0,0),
        BackgroundColor3=C.nav,BorderSizePixel=0,Active=true},window)
    grad(nav,Color3.fromRGB(18,29,44),C.nav,90)
    local navEdge=rule(window,193,0,1,600,C.line)
    local header=make("Frame",{Name="Header",Position=UDim2.fromOffset(195,0),
        BackgroundColor3=C.head,BorderSizePixel=0,Active=false},window)
    grad(header,Color3.fromRGB(29,42,59),C.head,0)
    rule(window,195,113,800,1,C.line)
    local sideLight=rule(nav,0,0,3,92,C.accent)
    sideLight.BackgroundTransparency=.2
    local logo=round(make("Frame",{Name="BrandMark",Position=UDim2.fromOffset(20,26),
        Size=UDim2.fromOffset(35,35),BackgroundColor3=C.raised,BorderSizePixel=0},nav),10)
    stroke(logo,C.glow,.15)
    text(logo,"V",10,1,18,32,20,C.accent,true)
    local brand=text(nav,"VEXED",65,21,120,25,20,C.text,true)
    brand.TextXAlignment=Enum.TextXAlignment.Left
    text(nav,"DISTRICT / CONTROL",66,48,123,13,9,C.accent,true)
    rule(nav,20,85,155,1,C.line)
    local menuLabel=text(nav,"WORKSPACE",20,104,145,17,10,C.faint,true)
    local navButtons={}
    local draw
    for i,page in ipairs(pages) do
        local b=round(make("TextButton",{Name="Page_"..page,
            Text="",Position=UDim2.fromOffset(12,128+(i-1)*52),
            Size=UDim2.fromOffset(171,44),BackgroundColor3=C.nav,
            BorderSizePixel=0,AutoButtonColor=false},nav),10)
        local strip=round(make("Frame",{Position=UDim2.fromOffset(0,9),
            Size=UDim2.fromOffset(3,26),BackgroundColor3=C.accent,
            BorderSizePixel=0,Visible=false},b),5)
        local glyph=round(make("Frame",{Name="Glyph",Position=UDim2.fromOffset(12,9),
            Size=UDim2.fromOffset(27,26),BorderSizePixel=0,
            BackgroundColor3=C.off},b),7)
        local index=text(glyph,icons[i],5,0,20,26,10,C.faint,true)
        local label=text(b,page,49,0,115,44,12,C.dim,true)
        local item={button=b,bar=strip,glyph=glyph,index=index,label=label,page=page,hover=false}
        navButtons[page]=item
        scope:connect(b.Activated,function()
            if self.cameraLooking then return end
            if self.capturing then return end
            hub:set({"page"},page)
            if draw then draw() end
        end)
        scope:connect(b.MouseEnter,function()
            item.hover=true
            if hub.cfg.page~=page then b.BackgroundColor3=C.panel end
        end)
        scope:connect(b.MouseLeave,function()
            item.hover=false
            if hub.cfg.page~=page then b.BackgroundColor3=C.nav end
        end)
    end
    self.navItems=navButtons
    local navStatus=round(make("Frame",{Name="RuntimeIndicator",
        BackgroundColor3=C.panel,BorderSizePixel=0,Position=UDim2.fromOffset(15,0),
        Size=UDim2.fromOffset(162,45)},nav),10)
    stroke(navStatus,C.line,.3)
    local navDot=dot(navStatus,11,13,C.mint,8)
    local navStatusText=text(navStatus,"RUNTIME READY",26,5,128,20,10,C.text,true)
    local navStatusSmall=text(navStatus,"VD only / secured",26,24,128,14,9,C.dim)
    local eyebrow=text(header,"VEXED  /  SURVIVOR OPERATIONS",25,14,390,16,10,C.accent,true)
    local headline=text(header,"COMMAND CENTRE",25,33,430,34,25,C.text,true)
    local summary=text(header,"Live status, active systems and quick controls",26,73,475,23,11,C.dim)
    local liveChip=round(make("Frame",{BackgroundColor3=C.panel,BorderSizePixel=0},header),11)
    stroke(liveChip,C.line,.22)
    local liveDot=dot(liveChip,12,11,C.mint,8)
    local liveLabel=text(liveChip,"LIVE",25,0,75,31,10,C.mint,true)
    local version=text(header,"",26,94,450,13,9,C.faint,true)
    self.versionLabel=version
    local body=make("ScrollingFrame",{Name="Content",BackgroundTransparency=1,
        BorderSizePixel=0,ScrollingDirection=Enum.ScrollingDirection.Y,
        ScrollBarThickness=2,ScrollBarImageColor3=C.accent,
        CanvasSize=UDim2.fromOffset(0,0),ScrollBarImageTransparency=.18},window)
    self.body=body
    local footer=make("Frame",{Name="Footer",AnchorPoint=Vector2.new(0,1),
        Position=UDim2.fromScale(0,1),Size=UDim2.new(1,0,0,54),
        BackgroundColor3=C.nav,BorderSizePixel=0},window)
    rule(footer,0,0,1200,1,C.line)
    local keyBtn=btn(footer,"R SHIFT",18,12,93,30,C.raised)
    stroke(keyBtn,C.line,.15)
    local hint=text(footer,"SHOW / HIDE",121,0,140,54,10,C.dim,true)
    local saveBtn=btn(footer,"ALL CHANGES SAVED",0,12,158,30,C.panel)
    saveBtn.TextColor3=C.mint
    stroke(saveBtn,C.line,.3)
    local unloadBtn=btn(footer,"UNLOAD",0,12,84,30,C.panel)
    unloadBtn.TextColor3=C.dim
    stroke(unloadBtn,C.line,.3)
    local toast=round(make("TextLabel",{Name="Toast",Text="",
        BackgroundColor3=C.raised,BorderSizePixel=0,Font=Enum.Font.GothamMedium,
        TextSize=11,TextColor3=C.accent,TextXAlignment=Enum.TextXAlignment.Left,
        TextTruncate=Enum.TextTruncate.AtEnd,ZIndex=50,Visible=false},window),9)
    stroke(toast,C.accent,.6)
    self.toast=function(message)
        if not scope.alive then return end
        toast.Text="     "..tostring(message)
        toast.Visible=true
        local stamp=os.clock()
        self.toastAt=stamp
        task.delay(3.8,function()
            if scope.alive and self.toastAt==stamp then toast.Visible=false end
        end)
    end
    function self:setSaveState(message,failed)
        self.saveFailed=failed
        saveBtn.Text=failed and "SAVE FAILED / RETRY" or
            message=="Saved" and "ALL CHANGES SAVED" or
            message=="Saving…" and "SAVING..." or tostring(message)
        saveBtn.TextColor3=failed and C.red or C.mint
    end
    scope:connect(saveBtn.Activated,function() if self.saveFailed then hub:save() end end)
    scope:connect(unloadBtn.Activated,function()
        if not self.cameraLooking then hub:Destroy() end
    end)
    scope:connect(keyBtn.Activated,function()
        if not self.cameraLooking then self.capturing=true self:refresh() end
    end)
    local function bindLayout(fn)
        self.layouts[#self.layouts+1]=fn
        fn(self.width)
    end
    local function heading(y,title,detail)
        local over=text(body,title:upper(),2,y,450,16,10,C.accent,true)
        local sub=text(body,detail or "",2,y+19,510,19,11,C.dim)
        bindLayout(function(w)
            over.Size=UDim2.fromOffset(w-8,16)
            sub.Size=UDim2.fromOffset(w-8,20)
        end)
    end
    local function section(y,value)
        local l=text(body,value:upper(),3,y,420,18,10,C.faint,true)
        local r=rule(body,0,y+22,400,1,C.line)
        bindLayout(function(w) l.Size=UDim2.fromOffset(w,18) r.Size=UDim2.fromOffset(w-10,1) end)
    end
    local function selectedButton(b,active)
        b.BackgroundColor3=active and C.accent or C.off
        b.TextColor3=active and C.bg or C.dim
        local edge=b:FindFirstChild("Border")
        if edge then edge.Color=active and C.accent or C.line end
    end
    local function addToggle(y,title,detail,path,major)
        local height=detail and 62 or 52
        local row=round(make("TextButton",{Name="Toggle_"..path[#path],
            Text="",BackgroundColor3=C.panel,BorderSizePixel=0,AutoButtonColor=false,
            Position=UDim2.fromOffset(0,y),Size=UDim2.fromOffset(540,height)},body),11)
        stroke(row,C.line,.28)
        local bar=round(make("Frame",{Position=UDim2.fromOffset(0,10),
            Size=UDim2.fromOffset(3,height-20),BackgroundColor3=major and C.accent or C.line,
            BorderSizePixel=0},row),5)
        local name=text(row,title,17,detail and 10 or 8,360,24,13,C.text,true)
        local desc=detail and text(row,detail,18,34,380,15,10,C.dim) or nil
        local badge=round(make("Frame",{Size=UDim2.fromOffset(67,29),
            BackgroundColor3=C.off,BorderSizePixel=0},row),9)
        local bd=dot(badge,10,12,C.faint,6)
        local status=text(badge,"OFF",23,0,42,29,10,C.dim,true)
        bindLayout(function(w)
            row.Size=UDim2.fromOffset(w-6,height)
            name.Size=UDim2.fromOffset(w-115,24)
            if desc then desc.Size=UDim2.fromOffset(w-108,15) end
            badge.Position=UDim2.fromOffset(w-87,(height-29)/2)
        end)
        local function refresh()
            local on=hub:get(path)==true
            badge.BackgroundColor3=on and Color3.fromRGB(26,65,58) or C.off
            bd.BackgroundColor3=on and C.mint or C.faint
            status.Text=on and "ON" or "OFF"
            status.TextColor3=on and C.mint or C.dim
            row.BackgroundColor3=on and C.raised or C.panel
            bar.BackgroundColor3=on and (major and C.accent or C.mint) or C.line
        end
        self.rows[#self.rows+1]=refresh
        self.pageScope:connect(row.Activated,function()
            if self.cameraLooking then return end
            local v=not hub:get(path)
            local ok,reason=hub:canEnable(path,v)
            if not ok then self.toast(reason) return end
            hub:set(path,v)
        end)
        return row
    end
    local function addCard(y,title,detail,path,column,columns,height)
        local b=round(make("TextButton",{Name="Card_"..path[#path],Text="",
            BackgroundColor3=C.panel,BorderSizePixel=0,
            AutoButtonColor=false},body),12)
        stroke(b,C.line,.22)
        local light=round(make("Frame",{Position=UDim2.fromOffset(14,14),
            Size=UDim2.fromOffset(26,26),BackgroundColor3=C.off,
            BorderSizePixel=0},b),8)
        local glyph=text(light,column==1 and "01" or "02",5,0,24,26,10,C.accent,true)
        local name=text(b,title,49,12,205,25,12,C.text,true)
        local desc=text(b,detail or "",15,46,230,27,10,C.dim)
        local sw=round(make("Frame",{BackgroundColor3=C.off,BorderSizePixel=0},b),8)
        local state=text(sw,"OFF",0,0,58,27,10,C.dim,true)
        state.TextXAlignment=Enum.TextXAlignment.Center
        bindLayout(function(w)
            local cw=(w-6-(columns-1)*9)/columns
            b.Position,b.Size=UDim2.fromOffset((column-1)*(cw+9),y),UDim2.fromOffset(cw,height)
            name.Size=UDim2.fromOffset(cw-117,25)
            desc.Size=UDim2.fromOffset(cw-27,math.min(33,height-57))
            sw.Position,sw.Size=UDim2.fromOffset(cw-68,13),UDim2.fromOffset(54,27)
            state.Size=UDim2.fromOffset(54,27)
        end)
        self.rows[#self.rows+1]=function()
            local on=hub:get(path)==true
            b.BackgroundColor3=on and C.raised or C.panel
            sw.BackgroundColor3=on and Color3.fromRGB(28,66,58) or C.off
            state.Text=on and "ON" or "OFF"
            state.TextColor3=on and C.mint or C.dim
        end
        self.pageScope:connect(b.Activated,function()
            if self.cameraLooking then return end
            local desired=not hub:get(path)
            local ok,reason=hub:canEnable(path,desired)
            if not ok then self.toast(reason) return end
            hub:set(path,desired)
        end)
    end
    local function slider(y,title,path,low,high,step,suffix,logScale)
        local frame=round(make("Frame",{Position=UDim2.fromOffset(0,y),
            BackgroundColor3=C.panel,BorderSizePixel=0},body),11)
        stroke(frame,C.line,.24)
        local name=text(frame,title,15,8,310,25,12,C.text,true)
        local numeric=round(make("TextBox",{Text="",BackgroundColor3=C.off,
            BorderSizePixel=0,ClearTextOnFocus=false,TextColor3=C.accent,
            Font=Enum.Font.GothamBold,TextSize=12,TextXAlignment=Enum.TextXAlignment.Center,
            Size=UDim2.fromOffset(108,29)},frame),8)
        local hit=make("Frame",{Name="SliderHitArea",Position=UDim2.fromOffset(14,40),
            BackgroundTransparency=1,Size=UDim2.new(1,-28,0,25),Active=true},frame)
        local track=round(make("Frame",{Position=UDim2.fromOffset(4,10),
            Size=UDim2.new(1,-8,0,5),BackgroundColor3=C.off,
            BorderSizePixel=0},hit),4)
        local fill=round(make("Frame",{Size=UDim2.fromScale(.5,1),
            BackgroundColor3=C.accent,BorderSizePixel=0},track),4)
        grad(fill,C.glow,C.accent,0)
        local handle=round(make("Frame",{AnchorPoint=Vector2.new(.5,.5),
            Size=UDim2.fromOffset(12,12),Position=UDim2.fromScale(.5,.5),
            BackgroundColor3=C.text,BorderSizePixel=0},track),8)
        bindLayout(function(w)
            frame.Size=UDim2.fromOffset(w-6,73)
            name.Size=UDim2.fromOffset(w-141,25)
            numeric.Position=UDim2.fromOffset(w-126,8)
        end)
        local function refresh()
            local value=hub:get(path)
            local ratio=logScale and math.log(value/low)/math.log(high/low) or (value-low)/(high-low)
            ratio=math.clamp(ratio,0,1)
            fill.Size=UDim2.fromScale(ratio,1)
            handle.Position=UDim2.fromScale(ratio,.5)
            if not numeric:IsFocused() then
                numeric.Text=string.format(step<.1 and "%.2f" or step<1 and "%.1f" or "%.0f",value)..(suffix or "")
            end
        end
        self.rows[#self.rows+1]=refresh
        local function change(x)
            local ratio=math.clamp((x-track.AbsolutePosition.X)/math.max(track.AbsoluteSize.X,1),0,1)
            local value=logScale and low*(high/low)^ratio or low+(high-low)*ratio
            value=math.clamp(math.floor(value/step+.5)*step,low,high)
            hub:set(path,value,true)
        end
        self.pageScope:connect(hit.InputBegan,function(input)
            if not self.cameraLooking and (input.UserInputType==Enum.UserInputType.MouseButton1
                or input.UserInputType==Enum.UserInputType.Touch) then
                self.slider=change
                change(input.Position.X)
            end
        end)
        self.pageScope:connect(numeric.FocusLost,function()
            local v=tonumber(numeric.Text) or tonumber(numeric.Text:gsub("[^%d%.%-]",""))
            if v and v==v then hub:set(path,math.clamp(v,low,high))
            else refresh() end
        end)
    end
    local function note(y,heading,detail,color)
        local panel=round(make("Frame",{Position=UDim2.fromOffset(0,y),
            Size=UDim2.fromOffset(530,59),BackgroundColor3=C.panel,BorderSizePixel=0},body),10)
        stroke(panel,C.line,.4)
        dot(panel,15,13,color or C.accent,6)
        local h=text(panel,heading,28,5,490,24,12,C.text,true)
        local d=text(panel,detail,15,30,500,20,10,C.dim)
        bindLayout(function(w)
            panel.Size=UDim2.fromOffset(w-6,59)
            h.Size=UDim2.fromOffset(w-50,24)
            d.Size=UDim2.fromOffset(w-38,20)
        end)
        return panel
    end
    local function metric(y,col,count,title,value,desc)
        local box=round(make("Frame",{Name="Metric_"..title,
            BackgroundColor3=C.panel,BorderSizePixel=0},body),12)
        stroke(box,C.line,.3)
        local top=text(box,title:upper(),13,8,170,19,9,C.faint,true)
        local number=text(box,value,14,29,145,34,21,C.text,true)
        local caption=text(box,desc or "",14,66,155,17,9,C.dim)
        bindLayout(function(w)
            local cw=(w-6-(count-1)*9)/count
            box.Position,box.Size=UDim2.fromOffset((col-1)*(cw+9),y),
                UDim2.fromOffset(cw,93)
            top.Size=UDim2.fromOffset(cw-20,19)
            number.Size=UDim2.fromOffset(cw-23,34)
            caption.Size=UDim2.fromOffset(cw-23,17)
        end)
        return {value=number,desc=caption,box=box}
    end
    local function setCanvas(h) body.CanvasSize=UDim2.fromOffset(0,h) end
    local function modalPalette(category,swatch,hexbox)
        if self.paletteScope then self.paletteScope:destroy() self.paletteScope=nil end
        local ps=self.pageScope:child()
        self.paletteScope=ps
        local panel=round(make("Frame",{Name="Palette",Size=UDim2.fromOffset(312,132),
            AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),
            BackgroundColor3=C.raised,BorderSizePixel=0,ZIndex=35},window),12)
        stroke(panel,C.accent,.3)
        ps:add(function() panel:Destroy() end)
        local caption=text(panel,"CHOOSE "..(colorNames[category] or category):upper().." COLOUR",14,10,278,20,11,C.accent,true)
        local variants={"FF687D","70BDFF","E9C95E","B69B46","83E9C1",
            "B3D378","F2F5FA","FF9369","F4CD69","C5ABF5"}
        for i,hex in ipairs(variants) do
            local b=round(make("TextButton",{Name="Swatch_"..hex,Text="",
                Position=UDim2.fromOffset(14+(i-1)%5*59,44+math.floor((i-1)/5)*37),
                Size=UDim2.fromOffset(48,27),BackgroundColor3=Color3.fromHex(hex),
                BorderSizePixel=0,AutoButtonColor=false,ZIndex=36},panel),8)
            stroke(b,C.line,.3)
            ps:connect(b.Activated,function()
                hub:set({"colours",category},hex)
                swatch.BackgroundColor3=Color3.fromHex(hex)
                hexbox.Text="#"..hex
                self:closePalette()
            end)
        end
        local close=btn(panel,"X",280,6,23,23,C.panel)
        close.ZIndex=36
        ps:connect(close.Activated,function() self:closePalette() end)
    end
    function self:closePalette()
        if self.paletteScope then self.paletteScope:destroy() self.paletteScope=nil end
    end
    local function makeColour(y,category,col)
        local tile=round(make("Frame",{Name="Colour_"..category,
            BackgroundColor3=C.panel,BorderSizePixel=0},body),10)
        stroke(tile,C.line,.35)
        local swatch=btn(tile,"",12,14,26,26,Color3.fromHex(hub.cfg.colours[category]))
        stroke(swatch,C.line,.2)
        local name=text(tile,colorNames[category],47,6,132,20,11,C.text,true)
        local hex=round(make("TextBox",{Text="#"..hub.cfg.colours[category],
            ClearTextOnFocus=false,BackgroundColor3=C.off,BorderSizePixel=0,
            TextColor3=C.accent,Font=Enum.Font.GothamBold,TextSize=10,
            TextXAlignment=Enum.TextXAlignment.Center,Size=UDim2.fromOffset(95,24)},tile),7)
        bindLayout(function(w)
            local cw=(w-15)/2
            local left=(col-1)*(cw+9)
            tile.Position,tile.Size=UDim2.fromOffset(left,y),UDim2.fromOffset(cw,56)
            name.Size=UDim2.fromOffset(cw-60,20)
            hex.Position=UDim2.fromOffset(cw-106,27)
            if cw<265 then hex.Size=UDim2.fromOffset(85,23) end
        end)
        self.rows[#self.rows+1]=function()
            swatch.BackgroundColor3=Color3.fromHex(hub.cfg.colours[category])
            if not hex:IsFocused() then hex.Text="#"..hub.cfg.colours[category] end
        end
        self.pageScope:connect(swatch.Activated,function()
            if not self.cameraLooking then modalPalette(category,swatch,hex) end
        end)
        self.pageScope:connect(hex.FocusLost,function()
            local v=hex.Text:gsub("^#",""):upper()
            if #v==6 and v:match("^%x+$") then hub:set({"colours",category},v) end
            hex.Text="#"..hub.cfg.colours[category]
        end)
    end
    local function makeMode(y,category,col)
        local tile=round(make("Frame",{Name="Mode_"..category,
            BackgroundColor3=C.panel,BorderSizePixel=0},body),11)
        stroke(tile,C.line,.33)
        local swatch=round(make("Frame",{Position=UDim2.fromOffset(12,13),
            Size=UDim2.fromOffset(18,18),BackgroundColor3=Color3.fromHex(hub.cfg.colours[category]),
            BorderSizePixel=0},tile),5)
        local title=text(tile,colorNames[category],39,9,200,26,12,C.text,true)
        local modeArea=round(make("Frame",{BackgroundColor3=C.off,BorderSizePixel=0},tile),7)
        local choices={}
        for i,words in ipairs({"OFF","AURA","+ TAG"}) do
            local b=btn(modeArea,words,0,1,55,24,C.off)
            b.Name="Mode_"..category.."_"..(i-1)
            b.TextSize=10
            choices[i]=b
            self.pageScope:connect(b.Activated,function()
                if not self.cameraLooking then hub:set({"modes",category},i-1) end
            end)
        end
        bindLayout(function(w)
            local cw=(w-15)/2
            tile.Position,tile.Size=UDim2.fromOffset((col-1)*(cw+9),y),
                UDim2.fromOffset(cw,70)
            title.Size=UDim2.fromOffset(cw-52,26)
            modeArea.Position,modeArea.Size=UDim2.fromOffset(12,40),
                UDim2.fromOffset(cw-24,26)
            local sw=(cw-28)/3
            for i,b in ipairs(choices) do
                b.Position,b.Size=UDim2.fromOffset(2+(i-1)*sw,1),
                    UDim2.fromOffset(sw-2,24)
            end
        end)
        self.rows[#self.rows+1]=function()
            local mode=hub.cfg.modes[category]
            for i,b in ipairs(choices) do
                local active=mode==i-1
                b.BackgroundColor3=active and C.accent or C.off
                b.TextColor3=active and C.bg or C.dim
            end
            swatch.BackgroundColor3=Color3.fromHex(hub.cfg.colours[category])
        end
    end
    local function overview()
        heading(0,"AT A GLANCE","Your current VD session, without leaving the match")
        self.liveMetrics={
            match=metric(45,1,3,"Match","LOBBY","Current round"),
            features=metric(45,2,3,"Enabled","--","Assistance toggles"),
            errors=metric(45,3,3,"Errors","0","Hub runtime")}
        section(156,"Quick actions")
        addToggle(192,"Auto pallet","Hold left mouse to arm. Native drop with early attack anticipation.",
            {"assist","pallet"},true)
        addToggle(261,"Auto skill checks","Perfect-timing attempts on supported checks.",
            {"assist","skillCheck"},false)
        addToggle(330,"Abysswalker counter","Dark Severance only. Uses Left Ctrl; other killers ignored.",
            {"assist","abyssCrouch"},false)
        self.abyssStatusLabel=text(body,"Crouch status: waiting for target",4,405,510,18,10,C.dim)
        bindLayout(function(w) self.abyssStatusLabel.Size=UDim2.fromOffset(w-10,18) end)
        setCanvas(435)
    end
    local function visuals()
        heading(0,"TARGET DISPLAY","OFF hides it. AURA is outline-only. + TAG adds a small label.")
        local list=Config.categories
        for i,c in ipairs(list) do
            local col=(i-1)%2+1
            local row=math.floor((i-1)/2)
            makeMode(46+row*80,c,col)
        end
        setCanvas(462)
    end
    local function combat()
        heading(0,"CHASE PROTECTION","Precise and deliberate; your movement remains yours")
        section(49,"Defence & timing")
        addToggle(81,"Auto pallet","Hold left mouse near pallets; committed attacks trigger earlier.",
            {"assist","pallet"},true)
        addToggle(150,"Auto parry","Parrying Dagger only; inactive without the dagger.",
            {"assist","parry"},true)
        addToggle(219,"Auto skill checks","Generators, healing and supported unique checks.",
            {"assist","skillCheck"},false)
        addToggle(288,"Auto-crouch / Abysswalker","Dark Severance only. Uses Left Ctrl and native crouch acknowledgement.",
            {"assist","abyssCrouch"},true)
        self.abyssStatusLabel=text(body,"Abysswalker: waiting for native attack cue",5,354,505,20,10,C.dim)
        bindLayout(function(w) self.abyssStatusLabel.Size=UDim2.fromOffset(w-10,20) end)
        section(390,"Aim & equipment")
        addCard(427,"Twist of Fate","Aim correction and hit receipt monitoring.",
            {"assist","gun"},1,2,103)
        addCard(427,"Flashlight","Item-specific aim and interaction checks.",
            {"assist","flashlight"},2,2,103)
        setCanvas(547)
    end
    local function movement()
        heading(0,"MOTION & CONTROL","Low-overhead quality-of-life and careful handling")
        addCard(46,"Fast sprint vault","Shift sprint vaults; normal slow vaults preserved.",
            {"assist","fastVault"},1,2,105)
        addCard(46,"No fall slowdown","Experimental; native server behaviour applies.",
            {"assist","noFall"},2,2,105)
        addCard(161,"2% haste","A small movement correction; server acceptance varies.",
            {"assist","haste"},1,2,105)
        addCard(161,"Shield steering +","Modest manual turn and speed assist, with stall guard.",
            {"assist","shieldSteer"},2,2,105)
        slider(282,"Aim selection radius",{"assist","radius"},30,2000,1," px")
        note(370,"RUSH SAFETY","After a server stop or physical stall, shield assist yields to native control.",C.mint)
        setCanvas(449)
    end
    local function shield()
        heading(0,"RIOT SHIELD TELEMETRY","Experimental buffs, native rush and server confirmation")
        self.liveMetrics={
            cooldown=metric(43,1,3,"Cooldown","50s","Server reported"),
            ramp=metric(43,2,3,"Top speed","3s","Local ramp target"),
            burst=metric(43,3,3,"Burst","4s","Server unverified")}
        addToggle(149,"Faster shield motion","3s ramp + 4s burst target. Native source patch monitored.",
            {"assist","shieldMotion"},true)
        addToggle(218,"Faster stun readiness","1.5s default request; server acceptance remains unverified.",
            {"assist","shieldCharge"},true)
        slider(291,"Stun-ready target",{"assist","shieldChargeSeconds"},1,3,.1," s")
        section(381,"Live verification")
        self.shieldStatusLabel=text(body,"Rush: observing native state",5,407,505,20,11,C.accent,true)
        self.shieldEvidenceLabel=text(body,"Stun-ready: server verification pending",5,432,505,18,10,C.dim)
        self.shieldMotionLabel=text(body,"Burst: 4-second target; native outcome pending",5,457,505,18,10,C.dim)
        self.shieldCooldownLabel=text(body,"Cooldown: native response pending",5,480,505,18,10,C.dim)
        bindLayout(function(w)
            for _,v in ipairs({self.shieldStatusLabel,self.shieldEvidenceLabel,
                self.shieldMotionLabel,self.shieldCooldownLabel}) do
                v.Size=UDim2.fromOffset(w-10,v.Size.Y.Offset)
            end
        end)
        note(515,"SERVER FIRST","A longer UI animation alone is not proof of extra stun or burst duration.",C.accent)
        setCanvas(587)
    end
    local function camera()
        heading(0,"YOUR CAMERA","All changes are local and revert on unload")
        addToggle(46,"Zoom unlocker","Increase the camera's maximum permitted distance.",
            {"camera","zoom"},true)
        slider(120,"Maximum zoom",{"camera","zoomDistance"},8,1000000,1," studs",true)
        addToggle(213,"Field of view","Use a personally adjustable field of view.",
            {"camera","fov"},true)
        slider(287,"Field of view",{"camera","fovValue"},40,120,1," deg")
        addToggle(379,"Preserve native item aiming","Temporarily respect normal ADS zoom and aiming behaviour.",
            {"camera","preserveAim"},false)
        setCanvas(454)
    end
    local function theme()
        heading(0,"TINT & CLARITY","Individual ESP colours, outline strength and label size")
        section(46,"Aura palette")
        for i,c in ipairs({"killer","survivors","generators","pallets","windows",
            "hooks","exits","traps","zombies","carrying"}) do
            local col=(i-1)%2+1
            makeColour(77+math.floor((i-1)/2)*64,c,col)
        end
        section(408,"Readability")
        addToggle(440,"Objective state colours","Automatically colour live, completed and opened objectives.",
            {"style","states"},false)
        addToggle(501,"Killer carrying cue","Show the real carry state in the killer's tag.",
            {"style","carryCue"},false)
        slider(575,"Aura outline strength",{"style","strength"},.05,1,.01,"")
        slider(655,"Tag text size",{"style","tagSize"},10,24,1," px")
        slider(735,"Object ESP range",{"style","distance"},50,1000000,1," studs",true)
        slider(815,"Player ESP range",{"style","playerDistance"},50,1000000,1," studs",true)
        setCanvas(905)
    end
    local drawers={Overview=overview,Visuals=visuals,Combat=combat,
        Movement=movement,Shield=shield,Camera=camera,Theme=theme}
    draw=function()
        self:closePalette()
        if self.pageScope then self.pageScope:destroy() end
        self.pageScope=scope:child()
        table.clear(self.layouts)
        table.clear(self.rows)
        self.shieldStatusLabel,self.shieldEvidenceLabel=nil,nil
        self.shieldMotionLabel,self.shieldCooldownLabel,self.abyssStatusLabel=nil,nil,nil
        self.liveMetrics=nil
        for _,child in ipairs(body:GetChildren()) do child:Destroy() end
        body.CanvasPosition=Vector2.zero
        local page=hub.cfg.page
        if not drawers[page] then page="Overview" end
        local title=titles[page] or titles.Overview
        headline.Text=title[1]
        summary.Text=title[2]
        drawers[page]()
        self:refresh()
        self:fit()
    end
    local function navRefresh()
        for page,item in pairs(navButtons) do
            local active=hub.cfg.page==page
            item.button.BackgroundColor3=active and C.raised or item.hover and C.panel or C.nav
            item.bar.Visible=active
            item.label.TextColor3=active and C.text or C.dim
            item.glyph.BackgroundColor3=active and C.panel or C.off
            item.index.TextColor3=active and C.accent or C.faint
        end
    end
    function self:updateLive()
        if not scope.alive then return end
        local roundActive=hub:roundActive()
        navDot.BackgroundColor3=roundActive and C.mint or C.accent
        navStatusText.Text=roundActive and "MATCH ACTIVE" or "LOBBY / IDLE"
        navStatusSmall.Text=roundActive and "Monitoring this round" or "Waiting for a round"
        liveDot.BackgroundColor3=roundActive and C.mint or C.accent
        liveLabel.Text=roundActive and "IN MATCH" or "LOBBY"
        liveLabel.TextColor3=roundActive and C.mint or C.accent
        if not self.liveMetrics then return end
        local m=self.liveMetrics
        if m.match then
            m.match.value.Text=roundActive and "LIVE" or "IDLE"
            m.match.value.TextColor3=roundActive and C.mint or C.text
        end
        if m.features then
            local count=0
            for _,value in pairs(hub.cfg.assist) do
                if type(value)=="boolean" and value then count+=1 end
            end
            m.features.value.Text=tostring(count)
            m.features.desc.Text="Assist features enabled"
        end
        if m.errors then
            local count=0
            for _,value in pairs(hub.errors or {}) do count+=value end
            m.errors.value.Text=tostring(count)
            m.errors.value.TextColor3=count>0 and C.red or C.mint
            m.errors.desc.Text=count==0 and "No recorded errors" or "Review diagnostics"
        end
        if m.cooldown then
            local r=hub.shieldCharge and hub.shieldCharge:status()
            local cd=r and r.serverCooldownValue
            m.cooldown.value.Text=type(cd)=="number" and fmt(cd,"%.0fs") or "50s"
            m.cooldown.desc.Text=type(cd)=="number" and "Server response" or "Listed baseline"
        end
        if m.burst then
            local r=hub.shieldCharge and hub.shieldCharge:status()
            m.burst.value.Text=r and r.burstVerifiedByServer and "4s ✓" or "4s"
            m.burst.desc.Text=r and r.burstVerifiedByServer and "Observed server duration"
                or "Requested / unverified"
        end
    end
    function self:refresh()
        if not scope.alive then return end
        for _,fn in ipairs(self.rows) do fn() end
        version.Text="VERSION  "..hub.version:upper().." / "..tostring(hub.build):upper()
        keyBtn.Text=self.capturing and "PRESS A KEY" or
            hub.cfg.menuKey=="RightShift" and "R SHIFT" or hub.cfg.menuKey:upper()
        navRefresh()
        self:updateLive()
        self:updateScrolling()
    end
    function self:updateScrolling()
        local content=body.CanvasSize.Y.Offset
        local visible=body.Size.Y.Offset
        local needed=content>visible+1
        body.ScrollingEnabled=needed
        body.ScrollBarThickness=needed and 2 or 0
        if not needed then body.CanvasPosition=Vector2.zero
        elseif body.CanvasPosition.Y>content-visible then
            body.CanvasPosition=Vector2.new(0,math.max(0,content-visible))
        end
    end
    function self:fit()
        local camera=S.Workspace.CurrentCamera
        local viewport=camera and camera.ViewportSize or Vector2.new(1280,720)
        local w=math.clamp(hub.cfg.size.w,720,1180)
        local h=math.clamp(hub.cfg.size.h,600,920)
        local factor=math.max(.1,math.min(1,(viewport.X-18)/w,(viewport.Y-18)/h))
        scale.Scale=factor
        window.Size=UDim2.fromOffset(w,h)
        local x=math.clamp(hub.cfg.position.x*viewport.X,w*factor*.5+8,
            math.max(w*factor*.5+8,viewport.X-w*factor*.5-8))
        local y=math.clamp(hub.cfg.position.y*viewport.Y,h*factor*.5+8,
            math.max(h*factor*.5+8,viewport.Y-h*factor*.5-8))
        window.Position=UDim2.fromOffset(x,y)
        shadow.Position=UDim2.fromOffset(x,y+5*factor)
        shadow.Size=UDim2.fromOffset((w+15)*factor,(h+15)*factor)
        nav.Size=UDim2.fromOffset(194,h-54)
        navEdge.Size=UDim2.fromOffset(1,h-54)
        navStatus.Position=UDim2.fromOffset(15,h-112)
        header.Size=UDim2.fromOffset(w-195,114)
        liveChip.Position=UDim2.fromOffset(w-305,38)
        liveChip.Size=UDim2.fromOffset(102,31)
        eyebrow.Size=UDim2.fromOffset(w-340,16)
        headline.Size=UDim2.fromOffset(w-344,34)
        summary.Size=UDim2.fromOffset(w-350,23)
        body.Position=UDim2.fromOffset(216,129)
        body.Size=UDim2.fromOffset(w-240,h-195)
        footer.Size=UDim2.new(1,0,0,54)
        saveBtn.Position=UDim2.fromOffset(w-272,12)
        unloadBtn.Position=UDim2.fromOffset(w-103,12)
        hint.Visible=w>=760
        version.Size=UDim2.fromOffset(w-348,13)
        self.width=w-242
        for _,fn in ipairs(self.layouts) do fn(self.width) end
        self:updateScrolling()
        toast.Position=UDim2.fromOffset(216,h-101)
        toast.Size=UDim2.fromOffset(w-240,35)
    end
    function self:finishInteractions()
        self.slider=nil
        self.dragging=nil
        self.resizing=nil
        self.capturing=false
        self:closePalette()
        local focused=S.Input:GetFocusedTextBox()
        if focused and focused:IsDescendantOf(gui) then pcall(focused.ReleaseFocus,focused) end
        if hub.dirty then hub:save() end
        self:refresh()
    end
    local mouseShield=make("Frame",{Name="MouseLookShield",Size=UDim2.fromScale(1,1),
        BackgroundTransparency=1,Active=true,Visible=false,ZIndex=42},window)
    function self:setCameraLooking(value)
        if self.cameraLooking==value then return end
        if value then self:finishInteractions() end
        self.cameraLooking=value
        mouseShield.Visible=value
        summary.Text=value and "Release right mouse to edit the hub." or
            (titles[hub.cfg.page] or titles.Overview)[2]
    end
    function self:updateMouse()
        if hub.cursor then hub.cursor:step() end
    end
    function self:setVisible(value)
        if not value then self:finishInteractions() end
        window.Visible,shadow.Visible=value,value
        self:updateMouse()
        hub:set({"menuVisible"},value)
    end
    local function pointer(input)
        return Vector2.new(input.Position.X,input.Position.Y)
    end
    local function startResize(input,dx,dy)
        if input.UserInputType~=Enum.UserInputType.MouseButton1
            and input.UserInputType~=Enum.UserInputType.Touch then return end
        if self.cameraLooking then return end
        self:closePalette()
        self.resizing={at=pointer(input),w=window.Size.X.Offset,
            h=window.Size.Y.Offset,x=window.Position.X.Offset,
            y=window.Position.Y.Offset,dx=dx,dy=dy,factor=scale.Scale}
        self.dragging=nil
    end
    for _,edge in ipairs({{-1,0},{1,0},{0,-1},{0,1},{-1,-1},{1,-1},{-1,1},{1,1}}) do
        local dx,dy=edge[1],edge[2]
        local grip=make("Frame",{Name="Resize_"..dx.."_"..dy,
            BackgroundTransparency=1,BorderSizePixel=0,Active=true,ZIndex=6,
            AnchorPoint=Vector2.new(dx==1 and 1 or 0,dy==1 and 1 or 0),
            Position=UDim2.new(dx==1 and 1 or 0,0,dy==1 and 1 or 0,0),
            Size=UDim2.new(dx==0 and 1 or 0,dx==0 and -20 or (dy==0 and 7 or 13),
                dy==0 and 1 or 0,dy==0 and -20 or (dx==0 and 7 or 13))},window)
        scope:connect(grip.InputBegan,function(input) startResize(input,dx,dy) end)
    end
    scope:connect(window.InputBegan,function(input)
        if input.UserInputType~=Enum.UserInputType.MouseButton1
            and input.UserInputType~=Enum.UserInputType.Touch then return end
        local point=pointer(input)
        local offset=(point-window.AbsolutePosition)/scale.Scale
        if self.cameraLooking or self.resizing or offset.Y<5 or offset.Y>90
            or offset.X<198 or offset.X>window.Size.X.Offset-137 then return end
        self.dragging={at=point,x=window.Position.X.Offset,y=window.Position.Y.Offset}
    end)
    scope:connect(S.Input.InputChanged,function(input)
        if input.UserInputType~=Enum.UserInputType.MouseMovement
            and input.UserInputType~=Enum.UserInputType.Touch then return end
        local camera=S.Workspace.CurrentCamera
        local viewport=camera and camera.ViewportSize or Vector2.new(1280,720)
        if self.slider then self.slider(input.Position.X)
        elseif self.resizing then
            local r=self.resizing
            local delta=(pointer(input)-r.at)/r.factor
            local w=math.clamp(r.w+delta.X*r.dx,720,math.max(720,math.min(1180,viewport.X-24)))
            local h=math.clamp(r.h+delta.Y*r.dy,600,math.max(600,math.min(920,viewport.Y-24)))
            hub:set({"size"},{w=w,h=h},true)
            hub:set({"position"},{x=(r.x+(w-r.w)*r.dx*r.factor*.5)/viewport.X,
                y=(r.y+(h-r.h)*r.dy*r.factor*.5)/viewport.Y},true)
            self:fit()
        elseif self.dragging then
            local delta=pointer(input)-self.dragging.at
            hub:set({"position"},{x=(self.dragging.x+delta.X)/viewport.X,
                y=(self.dragging.y+delta.Y)/viewport.Y},true)
            self:fit()
        end
    end)
    scope:connect(S.Input.InputEnded,function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1
            or input.UserInputType==Enum.UserInputType.Touch then
            if self.slider or self.dragging or self.resizing then
                self:finishInteractions()
            end
        end
    end)
    self:fit()
    draw()
    return self
end
return Ui

end)()

if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 6739698191 then return end
local env = type(getgenv) == "function" and getgenv() or _G
local globals = getfenv(0)
local previous = env.VEXED_VD_HUB
if type(previous) == "table" and type(previous.Destroy) == "function" then pcall(previous.Destroy, previous, "reexecute") end
local S = {Players = game:GetService("Players"), Replicated = game:GetService("ReplicatedStorage"),
    Workspace = game:GetService("Workspace"), Run = game:GetService("RunService"), Tags = game:GetService("CollectionService"),
    Input = game:GetService("UserInputService"), Http = game:GetService("HttpService"), Actions = game:GetService("ContextActionService")}
pcall(function() S.Gui = game:GetService("GuiService") end)
pcall(function() S.VirtualInput = game:GetService("VirtualInputManager") end)
local player = S.Players.LocalPlayer
if not player then return end
local hub = {version = "2.0.0-rc.26", build="20261203d", active = true, S = S, player = player, env = env, scope = Scope.new(),coverage={},inputBlocked=false,
    errors = {}, errorMessages = {}, modules = {}, owned = {}, nextMaintenance = 0, lastViewport = nil, focused = false, dirty = false}
env.VEXED_VD_HUB = hub
local boot = env.VEXED_VD_BOOT
if type(boot) ~= "table" or boot.job ~= game.JobId then boot = {job = game.JobId} env.VEXED_VD_BOOT = boot end
boot.unloaded, boot.hub = false, hub
function hub:record(kind,data,important)
    if self.recorder then
        local ok = pcall(self.recorder.record,self.recorder,kind,data,important)
        if not ok then self.errors.recorder = (self.errors.recorder or 0)+1 end
    end
end
function hub:api(name)
    local value = self.env[name] or globals[name]
    return type(value) == "function" and value or nil
end
function hub:cover(feature,stage,data)
    local state=self.coverage[feature]
    if not state then state={counts={}} self.coverage[feature]=state end
    state.counts[stage]=(state.counts[stage] or 0)+1
    local now=os.clock() local reason=type(data)=="table" and data.reason or nil
    if stage~=state.last or reason~=state.reason or now>=(state.next or 0) then
        state.last,state.reason,state.next=stage,reason,now+10
        self:record("feature."..feature,{stage=stage,detail=data},false)
    end
end
function hub:guard(key,fn,...)
    local args=table.pack(...)
    local ok,err=xpcall(function() return fn(table.unpack(args,1,args.n)) end,function(e) return tostring(e).."\n"..debug.traceback() end)
    if not ok then self:report(key,err) end
    return ok
end
local io = {read = hub:api("readfile"), write = hub:api("writefile"),
    encode = function(value) return S.Http:JSONEncode(value) end,
    decode = function(value) return S.Http:JSONDecode(value) end}
hub.cfg, hub.configSource = Config.load(io)
function hub:report(key, message)
    self.errors[key] = (self.errors[key] or 0) + 1
    self.errorMessages[key] = tostring(message):sub(1,1500)
    if self.errors[key] <= 3 then
        warn("[VD HUB] " .. tostring(key) .. ": " .. tostring(message))
        self:record("hub.error",{key=tostring(key),message=self.errorMessages[key]:sub(1,512),stack={self.errorMessages[key]:sub(1,500),self.errorMessages[key]:sub(501,1000),self.errorMessages[key]:sub(1001,1500)},count=self.errors[key]},true)
    end
end
function hub:save()
    self.saveDue = nil
    local ok, reason = Config.save(io, self.cfg)
    self.dirty = not ok
    local changed = self.saveState ~= ok
    self.saveState = ok
    if self.ui then self.ui:setSaveState(ok and "Saved" or "Not saved · retry", not ok) end
    if not ok then
        self:report("settings", reason)
        if changed and self.ui then self.ui.toast("Settings could not be saved. Click the save indicator to retry.") end
    end
    return ok
end
function hub:get(keys)
    local value = self.cfg
    for _, key in ipairs(keys) do value = value[key] end
    return value
end
function hub:set(keys, value, deferred)
    local cursor = self.cfg
    for i = 1, #keys - 1 do cursor = cursor[keys[i]] end
    cursor[keys[#keys]] = value
    self.cfg = Config.sanitize(self.cfg)
    if not deferred then self:record("setting",{path = table.concat(keys,"."),value = value},false) end
    self.dirty = true
    if deferred then
        self.saveDue = os.clock() + .3
        if self.ui then self.ui:setSaveState("Saving…", false) end
    else self:save() end
    if self.ui then self.ui:refresh() end
    if self.visuals then self.visuals.next = 0 end
end
function hub:isFocused()
    local probe = self:api("isrbxactive") or self:api("isgameactive")
    if probe then
        local ok, value = pcall(probe)
        if ok and type(value) == "boolean" then return value end
    end
    return self.focused
end
function hub:roundActive()
    local character=self.player.Character
    if not character or not character.Parent or self.player:GetAttribute("spectate") or self.player:GetAttribute("IsDead")
        or self.player:GetAttribute("HasEscaped") or self.player:GetAttribute("RankedFinishOrder") then return false end
    if not Rules.role(self.player) then return false end
    if S.Replicated:GetAttribute("RoundInProgress") == false then return false end
    return character:GetAttribute("RoundScriptsActive") == true or character:HasTag("PlayingRound")
end
function hub:module(names,root)
    local object = root or S.Replicated:FindFirstChild("Modules")
    for name in names:gmatch("[^.]+") do object = object and object:FindFirstChild(name) end
    if not object or not object:IsA("ModuleScript") then return nil end
    local record = self.modules[names]
    if record and record.object == object then return record.value end
    local ok, value = pcall(require, object)
    if ok and type(value) == "table" then self.modules[names] = {object = object, value = value} return value end
    self:report("module:" .. names, ok and "Unexpected module value" or value)
end
function hub:canEnable(keys, wanted)
    if not wanted or keys[1] ~= "assist" then return true end
    if not self.assist then return false, "Assistance is preparing. Try again in a moment." end
    local name, cap = keys[2], self.assist.capabilities
    if name == "gun" or name == "noFall" then
        if not self:roundActive() then return true end
        return name=="gun" and cap.gun==true or name=="noFall" and cap.haste==true, "Native item / movement support is still preparing."
    end
    if name == "flashlight" then
        if not self:roundActive() then return cap.network == true,"The executor aim hook is unavailable." end
        return cap.flashFacing == true, "Flashlight support is unavailable or still preparing."
    end
    if name == "haste" or name == "fastVault" then
        if not self:roundActive() then return true end
        return cap[name] == true, "Movement support is unavailable or still preparing."
    end
    if name == "pallet" and not self:roundActive() then return true end
    if name == "pallet" then return self.pallet and self.pallet.capable == true, "Pallet support is unavailable or still preparing." end
    if name=="parry" then return true end -- Item-aware support waits quietly for the dagger.
    if name == "skillCheck" then
        local supported = S.VirtualInput ~= nil or (self:api("keypress") and self:api("keyrelease"))
        return not not supported, "This executor needs a working keyboard input API."
    end
    return true
end
function hub:writeOwned(object, key, value)
    local fields = self.owned[object]
    if not fields then fields = {} self.owned[object] = fields end
    local record = fields[key]
    if not record then record = {original = object[key]} fields[key] = record end
    if object[key] ~= value then object[key] = value end
    record.last = value
end
function hub:restoreOwned(object, key)
    local fields = self.owned[object]
    local record = fields and fields[key]
    if not record then return end
    pcall(function() if object[key] == record.last then object[key] = record.original end end)
    fields[key] = nil
    if not next(fields) then self.owned[object] = nil end
end
function hub:cameraStep()
    local camera = S.Workspace.CurrentCamera
    if not camera then return end
    if self.lastOwnedCamera and self.lastOwnedCamera ~= camera then self:restoreOwned(self.lastOwnedCamera, "FieldOfView") end
    self.lastOwnedCamera = camera
    if not self:roundActive() or camera.CameraType == Enum.CameraType.Scriptable or not self.camera or not self.camera:canApply() then
        self:restoreOwned(player,"CameraMaxZoomDistance")
        self:restoreOwned(camera,"FieldOfView")
        return
    end
    if self.cfg.camera.zoom then self:writeOwned(player, "CameraMaxZoomDistance", math.max(player.CameraMinZoomDistance, self.cfg.camera.zoomDistance)) self:cover("camera.zoom","applied",{maximum=player.CameraMaxZoomDistance})
    else self:restoreOwned(player, "CameraMaxZoomDistance") end
    local native, modules = self.assist and self.assist.native, self.assist and self.assist.modules
    local fovModule = modules and modules.fov
    local override = native and native.override and native.override(fovModule)
    local tweening = native and native.tween and native.tween(fovModule)
    local aiming = player:GetAttribute("TofAimZoom") == true or (self.assist and self.assist.flashPart ~= nil) or override
    if self.cfg.camera.fov then
        if not self.cfg.camera.preserveAim or (not aiming and not tweening) then self:writeOwned(camera, "FieldOfView", self.cfg.camera.fovValue) self:cover("camera.fov","applied",{fov=camera.FieldOfView}) end
    else self:restoreOwned(camera, "FieldOfView") end
end
function hub:queueTeleport()
    if self.teleportQueued or boot.unloaded then return end
    local queue = self:api("queue_on_teleport") or self:api("queueonteleport")
    if not queue and type(env.syn) == "table" then queue = env.syn.queue_on_teleport end
    if not queue then return end
    local ok = pcall(queue, Bootstrap.source)
    if ok then self.teleportQueued = true end
end
local menuAction, captureAction = "VexedVD_MenuKey", "VexedVD_CaptureKey"
function hub:bindMenuKey()
    S.Actions:UnbindAction(menuAction)
    local ok, key = pcall(function() return Enum.KeyCode[self.cfg.menuKey] end)
    if not ok or not key or key == Enum.KeyCode.Unknown then
        key = Enum.KeyCode.RightShift
        self:set({"menuKey"}, "RightShift")
    end
    S.Actions:BindActionAtPriority(menuAction, function(_, state)
        if not self.active or not self.ui or self.ui.capturing or S.Input:GetFocusedTextBox() then return Enum.ContextActionResult.Pass end
        if state == Enum.UserInputState.Begin then self.ui:setVisible(not self.ui.window.Visible) end
        return Enum.ContextActionResult.Sink
    end, false, 4000, key)
end
function hub:GetReport()
    return {version = self.version, build=self.build, running = self.active, settings_source = self.configSource,
        capabilities = self.assist and self.assist.capabilities, actions = self.assist and self.assist.stats,
        highlights = self.visuals and self.visuals.highlightCount, errors = self.errors, errorMessages = self.errorMessages,
        parry=self.parry and self.parry.stats,shieldSteer=self.shieldSteer and self.shieldSteer.stats,
        shieldCharge=self.shieldCharge and self.shieldCharge:status(),
        abyssCrouch=self.abyssCrouch and self.abyssCrouch:status(),coverage=self.coverage,
        pallet = self.pallet and self.pallet.stats, palletSupported = self.pallet and self.pallet.capable == true, cameraInputSupported = self.camera and self.camera.ready == true, roundActive = self:roundActive(), uiHost = self.ui and self.ui.host.ClassName, diagnostic = self.recorder and {manifest = self.recorder.manifest,bytes = self.recorder.bytes,storage = self.recorder.storage,dropped = self.recorder.dropped,failures = self.recorder.failures,
            backoff = self.recorder.backoff,events = self.recorder.events,queue = #self.recorder.queue,
            stepSeconds = self.recorder.cpu,recordSeconds = self.recorder.recordCpu,flushSeconds = self.recorder.flushSeconds,
            maxStepSeconds = self.recorder.maxCpu,maxFlushSeconds = self.recorder.maxFlushSeconds}}
end
function hub:Destroy(reason)
    if not self.active then return end
    if self.ui then self.ui:finishInteractions() end
    self:save()
    if self.pallet then self.pallet:finishAttempt(reason or "unload") end
    if self.recorder then self.recorder:finish(reason or "unload") end
    self.active = false
    if reason ~= "reexecute" then boot.unloaded = true end
    self.scope:destroy()
    local objects = {}
    for object in pairs(self.owned) do objects[#objects + 1] = object end
    for _, object in ipairs(objects) do
        local keys = {}
        for key in pairs(self.owned[object]) do keys[#keys + 1] = key end
        for _, key in ipairs(keys) do self:restoreOwned(object, key) end
    end
    self.ui, self.visuals, self.assist = nil, nil, nil
end
hub.scope:add(function() S.Actions:UnbindAction(menuAction) S.Actions:UnbindAction(captureAction) end)
local ok, failure = xpcall(function()
    hub.recorder = Recorder.mount(hub)
    hub.ui = Ui.mount(hub,Config)
    hub.cursor = Cursor.mount(hub)
    hub.cursor:step()
    hub.camera = Camera.mount(hub)
    hub.visuals = Visuals.mount(hub)
    hub.assist = Assist.mount(hub)
    hub.pallet = Pallet.mount(hub)
    hub.evidence=Evidence.mount(hub)
    hub.parry=Parry.mount(hub)
    hub.shieldSteer=ShieldSteer.mount(hub)
    -- Isolated experimental module. If unavailable, retain every rc18 feature.
    do
        local okModule,moduleText=pcall(function()
            return game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/69cd1a736ba46d5b7e1b0be18aa665b403cbcc3f/roblox-tools/violence-district-shield-motion-rc25-module.lua")
        end)
        if okModule and type(moduleText)=="string" then
            local chunk,compileErr=loadstring(moduleText,"VD-shield-motion-rc25")
            if chunk then
                local loaded,ShieldCharge=pcall(chunk)
                if loaded and type(ShieldCharge)=="table" and type(ShieldCharge.mount)=="function" then
                    local ready,inst=pcall(ShieldCharge.mount,hub)
                    if ready then hub.shieldCharge=inst
                    else hub:report("shield-charge-module",inst) end
                else hub:report("shield-charge-module",ShieldCharge) end
            else hub:report("shield-charge-compile",compileErr) end
        else hub:report("shield-charge-fetch",okModule and "Unexpected module body" or moduleText) end
    end
    -- Exact-asset, killer-only crouch assist. No generic dash guessing,
    -- no hitbox/attribute writes and no server remotes.
    do
        local okModule,moduleText=pcall(function()
            return game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/4e219abf744b09078e6724676e22b4e7ee59affa/roblox-tools/violence-district-abysswalker-crouch-rc24-leftctrl-module.lua")
        end)
        if okModule and type(moduleText)=="string" then
            local chunk,compileError=loadstring(moduleText,"VD-Abysswalker-crouch-rc23")
            if chunk then
                local okPackage,AutoCrouch=pcall(chunk)
                if okPackage and type(AutoCrouch)=="table" and type(AutoCrouch.mount)=="function" then
                    local ready,inst=pcall(AutoCrouch.mount,hub)
                    if ready then hub.abyssCrouch=inst
                    else hub:report("abyss-crouch-mount",inst) end
                else hub:report("abyss-crouch-module",AutoCrouch) end
            else hub:report("abyss-crouch-compile",compileError) end
        else hub:report("abyss-crouch-fetch",okModule and "Unexpected module body" or moduleText) end
    end
    for name,on in pairs(hub.cfg.assist) do if type(on)=="boolean" then hub:cover(name,on and "not-yet-observed" or "disabled") end end
    for name,on in pairs(hub.cfg.camera) do if type(on)=="boolean" then hub:cover("camera."..name,on and "configured" or "disabled") end end
    hub.scope:connect(S.Input.WindowFocused, function() hub.focused = true end)
    hub.scope:connect(S.Input.WindowFocusReleased, function()
        hub.focused = false
        hub.assist:release()
        hub.ui:finishInteractions()
        if hub.dirty then hub:save() end
    end)
    hub.scope:connect(S.Input.InputBegan, function() hub.focused = true end)
    hub:bindMenuKey()
    S.Actions:BindActionAtPriority(captureAction, function(_, state, input)
        if not hub.active or not hub.ui.capturing then return Enum.ContextActionResult.Pass end
        if state == Enum.UserInputState.Begin then
            hub.ui.capturing = false
            if input.KeyCode ~= Enum.KeyCode.Unknown and input.KeyCode ~= Enum.KeyCode.Escape then
                hub:set({"menuKey"}, input.KeyCode.Name) hub:bindMenuKey()
            end
            hub.ui:refresh()
        end
        return Enum.ContextActionResult.Sink
    end, false, 4500, Enum.UserInputType.Keyboard)
    local renderName = "VexedVD_Render"
    local function prepareModules()
        if not hub:roundActive() then return end
        if hub.assist.moduleTask or (hub.assist.modulesReady and hub.pallet.capable and hub.camera.ready) then return end
        hub.assist.moduleTask = true
        task.spawn(function()
            local owner = hub.assist
            if not owner then return end
            local ready, err = pcall(owner.mountModules, owner)
            local inputOk,inputErr = pcall(hub.camera.mountModule,hub.camera)
            if not inputOk then hub:report("camera-input",inputErr) end
            local palletOk,palletErr = pcall(hub.pallet.mountModules,hub.pallet)
            if not palletOk then hub:report("pallet-modules",palletErr) end
            hub:guard("parry-modules",hub.parry.mountModule,hub.parry)
            owner.moduleTask = false
            if not ready then hub:report("assistance-modules", err) end
        end)
    end
    S.Run:BindToRenderStep(renderName, Enum.RenderPriority.Last.Value + 5, function(delta)
        if not hub.active then return end
        local mouseOk, mouseErr = pcall(hub.ui.updateMouse, hub.ui)
        if not mouseOk then hub:report("menu-cursor", mouseErr) end
        local cameraOk, err = pcall(hub.cameraStep, hub)
        if not cameraOk then hub:report("camera", err) end
        if hub.shieldCharge then
            hub:guard("shield-charge-gui",hub.shieldCharge.draw,hub.shieldCharge,os.clock())
            if hub.ui and hub.ui.shieldStatusLabel then
                local report=hub.shieldCharge:status()
                hub.ui.shieldStatusLabel.Text="Shield: "..tostring(report.lastOutcome or report.stage):sub(1,85)
                hub.ui.shieldEvidenceLabel.Text=report.earlyServerFeedback
                    and "SERVER: sub-3s killerstun signal; confirm survivor release"
                    or ("SERVER: early stun unverified  |  client gate: "..(report.activeNativeGatePatched and "PATCHED" or "NOT CONFIRMED"))
                if hub.ui.shieldMotionLabel then
                    local observed=report.lastBurstFeedbackAge
                    local feedback=observed and string.format("%.2fs",observed) or "not observed"
                    hub.ui.shieldMotionLabel.Text=report.motionConfigured
                        and ("Motion: 3s ramp / 4s burst target  |  native: "..
                            tostring(report.nativeBurstConstantPatches or 0)..
                            "  | observed stop: "..feedback..
                            (report.burstVerifiedByServer and "  [4s OBSERVED]" or "  [UNVERIFIED]"))
                        or "Motion boost disabled: standard 4s ramp / 3s burst"
                end
                if hub.ui.shieldCooldownLabel then
                    local raw=report.serverCooldownValue
                    hub.ui.shieldCooldownLabel.Text=type(raw)=="number"
                        and ("Server Riot Shield cooldown: "..string.format("%.0f",raw).."s (native response)")
                        or "Cooldown: 50s in-game description  |  server feedback pending"
                end
            end
        end
        if hub.ui.abyssStatusLabel then
            local crouch=hub.abyssCrouch and hub.abyssCrouch:status()
            if crouch then
                hub.ui.abyssStatusLabel.Text=crouch.correctMorph
            and ("Abysswalker: "..tostring(crouch.state):sub(1,64)..
                " | crouches: "..tostring(crouch.stats.crouched))
            or "Auto-crouch dormant: no Abysswalker killer"
            else
                hub.ui.abyssStatusLabel.Text="Auto-crouch module unavailable (check hub errors)"
            end
        end
        local skillOk, skillErr = pcall(hub.assist.skill, hub.assist, delta, os.clock())
        if not skillOk then hub:report("skill", skillErr) end
        local flashOk, flashErr = pcall(hub.assist.flashlightStep, hub.assist)
        if not flashOk then hub:report("flashlight", flashErr) end
    end)
    hub.scope:add(function() S.Run:UnbindFromRenderStep(renderName) end)
    hub.scope:connect(S.Run.Heartbeat, function(delta)
        local now = os.clock()
        if hub.dirty and hub.saveDue and now >= hub.saveDue then hub:save() end
        local good, err = pcall(hub.visuals.step, hub.visuals, now)
        if not good then hub:report("visuals", err) end
        pcall(hub.assist.observeOutcome,hub.assist,now)
        hub:guard("evidence",hub.evidence.step,hub.evidence,now)
        hub:guard("pallet",hub.pallet.step,hub.pallet,now)
        hub:guard("parry",hub.parry.step,hub.parry,now)
        hub:guard("shieldSteer",hub.shieldSteer.step,hub.shieldSteer,now)
        if hub.shieldCharge then hub:guard("shieldCharge",hub.shieldCharge.step,hub.shieldCharge,now) end
        if hub.abyssCrouch then hub:guard("abyssCrouch",hub.abyssCrouch.step,hub.abyssCrouch,now) end
        hub:guard("recorder",hub.recorder.step,hub.recorder,now,delta)
        if hub.ui and hub.ui.window.Visible and now>=(hub.ui.lastLive or 0) then
            hub.ui.lastLive=now+.75
            hub:guard("ui-live",hub.ui.updateLive,hub.ui)
        end
        if now >= hub.nextMaintenance then
            hub.nextMaintenance = now + 1
            hub.assist:refreshRemotes()
            hub.assist:mountNetwork()
            hub.pallet:refreshRemotes()
            hub.evidence:observeSlows() hub.parry:remotes()
            if not hub.parry.capable then hub:guard("parry-modules",hub.parry.mountModule,hub.parry) end
            prepareModules()
            local camera = S.Workspace.CurrentCamera
            if camera and camera.ViewportSize ~= hub.lastViewport then hub.lastViewport = camera.ViewportSize hub.ui:fit() end
        end
    end)
    hub.scope:connect(player.OnTeleport, function(state)
        hub:save()
        hub:record("teleport",{state = tostring(state)},true)
        hub.recorder:flush("teleport-checkpoint")
        if state == Enum.TeleportState.Started or state == Enum.TeleportState.InProgress then hub:queueTeleport() end
    end)
    hub:queueTeleport()
    prepareModules()
end, function(err) return tostring(err) .. "\n" .. debug.traceback() end)
if not ok then
    hub:report("startup", failure)
    hub:Destroy("startup-failed")
    return hub
end
print("[VD HUB] " .. hub.version .. " ready. " .. hub.cfg.menuKey .. " opens the menu. Settings save automatically.")
return hub

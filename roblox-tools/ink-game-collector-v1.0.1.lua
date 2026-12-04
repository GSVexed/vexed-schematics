-- Ink Game background collector v1.0.1
-- Self-contained: local bytecode recording and local teleport continuation.
-- Generated; edit ink-game-collector-v1/src.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 7008097940 then return end
local e = type(getgenv)=="function" and getgenv() or _G
if type(e.VEXED_INK_CAPTURE)=="table" and e.VEXED_INK_CAPTURE.running then
    local previous=e.VEXED_INK_CAPTURE
    if previous.version=="1.0.1" then return previous end
    if type(previous.stop)=="function" then previous.stop() end
    local deadline=os.clock()+10
    while previous.running and os.clock()<deadline do task.wait(0.05) end
    if previous.running then warn("[INK CAPTURE] Existing recorder is still closing; run again after it finishes.") return previous end
end
local core = [========[
local Serializer = (function()
-- Normalize arbitrary observations to the value shapes accepted by Roblox JSON.
-- Bytecode is already Base64 text and passes through without truncation.
local Serializer = {}
function Serializer.new(encode)
    local stats = {nonfinite_numbers = 0, invalid_utf8 = 0, mixed_tables = 0,
        cyclic_values = 0, unsupported_values = 0, depth_limits = 0}
    local function text(value)
        local ok, length = pcall(utf8.len, value)
        if ok and length then return value end
        stats.invalid_utf8 = stats.invalid_utf8 + 1
        return (string.gsub(value, "[\128-\255]", function(c)
            return string.format("\\x%02X", string.byte(c))
        end))
    end
    local function normalize(value, seen, depth)
        local kind = type(value)
        if kind == "nil" or kind == "boolean" then return value end
        if kind == "string" then return text(value) end
        if kind == "number" then
            if value == value and value ~= math.huge and value ~= -math.huge then return value end
            stats.nonfinite_numbers = stats.nonfinite_numbers + 1
            return value ~= value and "nan" or value > 0 and "infinity" or "-infinity"
        end
        if kind ~= "table" then
            stats.unsupported_values = stats.unsupported_values + 1
            return {capture_type = typeof(value), text = text(tostring(value))}
        end
        if seen[value] then
            stats.cyclic_values = stats.cyclic_values + 1
            return {capture_cycle = true}
        end
        if depth >= 32 then
            stats.depth_limits = stats.depth_limits + 1
            return {capture_depth_limit = true}
        end
        seen[value] = true
        local numeric, other, count, highest = false, false, 0, 0
        for key in pairs(value) do
            count = count + 1
            if type(key) == "number" and key >= 1 and key % 1 == 0 and key < math.huge then
                numeric = true
                highest = math.max(highest, key)
            else other = true end
        end
        local array = numeric and not other and count == highest
        local result = {}
        if array then
            for i = 1, count do result[i] = normalize(value[i], seen, depth + 1) end
        else
            if numeric then stats.mixed_tables = stats.mixed_tables + 1 end
            for key, item in pairs(value) do
                local name = type(key) == "string" and text(key) or text(tostring(key))
                result[name] = normalize(item, seen, depth + 1)
            end
        end
        seen[value] = nil
        return result
    end
    return function(value) return encode(normalize(value, {}, 0)) end, stats
end
return Serializer

end)()

local Writer = (function()
-- Bounded memory, unlimited sequential parts. No truncating match-duration limit.
local Writer = {}
Writer.__index = Writer
local function call(stage, fn, ...)
    local ok, result = pcall(fn, ...)
    if not ok then error("[INK " .. stage .. "] " .. tostring(result), 0) end
    return result
end
function Writer.adler(bytes, a, b)
    a, b = a or 1, b or 0
    for first = 1, #bytes, 4096 do
        for i = first, math.min(first + 4095, #bytes) do
            a = a + string.byte(bytes, i)
            b = b + a
        end
        a, b = a % 65521, b % 65521
    end
    return b * 65536 + a, a, b
end
function Writer.new(api, prefix, header, clock)
    local self = setmetatable({api = api, prefix = prefix, clock = clock, parts = {},
        pending = {}, pendingBytes = 0, seq = 0, totalBytes = 0, totalRecords = 0,
        maxPartBytes = 2 * 1024 * 1024, flushBytes = 32768, complete = false,
        lastFlush = clock(), lastCheckpoint = -math.huge, closed = false}, Writer)
    self.header = header
    self:emit(header)
    self:checkpoint({phase = "starting"})
    return self
end
function Writer:emit(value)
    if self.closed then return end
    value.seq = self.seq + 1
    local line = call("encode record", self.api.encode, value) .. "\n"
    self.seq = self.seq + 1
    self.pending[#self.pending + 1] = line
    self.pendingBytes = self.pendingBytes + #line
    if self.pendingBytes >= self.flushBytes then self:flush() end
end
function Writer:flush()
    if self.pendingBytes == 0 then return end
    local data = table.concat(self.pending)
    local part = self.parts[#self.parts]
    local newPart = not part or (part.bytes > 0 and part.bytes + #data > self.maxPartBytes)
    if newPart then
        if part then part.closed = true end
        part = {name = self.prefix .. string.format("_p%06d.jsonl", #self.parts + 1),
            bytes = 0, records = 0, adler32 = 1, a = 1, b = 0, closed = false}
        -- Some executor file APIs reject empty writes. Create with real data.
        call("create part", self.api.write, part.name, data)
        self.parts[#self.parts + 1] = part
    else
        -- Do not retry uncertain append failures: an append may have partially succeeded.
        call("append part", self.api.append, part.name, data)
    end
    local checksum, a, b = Writer.adler(data, part.a, part.b)
    part.adler32, part.a, part.b = checksum, a, b
    part.bytes, part.records = part.bytes + #data, part.records + #self.pending
    self.totalBytes, self.totalRecords = self.totalBytes + #data, self.totalRecords + #self.pending
    self.pending, self.pendingBytes, self.lastFlush = {}, 0, self.clock()
end
function Writer:checkpoint(status)
    self:flush()
    local parts = {}
    for _, p in ipairs(self.parts) do
        parts[#parts + 1] = {name = p.name, bytes = p.bytes, records = p.records,
            adler32 = p.adler32, closed = p.closed}
    end
    local document = {schema = "INK_CAPTURE_MANIFEST_V1", prefix = self.prefix,
        header = self.header, complete = self.complete, parts = parts, status = status,
        total_bytes = self.totalBytes, total_records = self.totalRecords, last_seq = self.seq}
    local data = call("encode manifest", self.api.encode, document)
    -- Preserve a separate checkpoint if a later manifest write is interrupted.
    call("write backup manifest", self.api.write, self.prefix .. "_manifest.backup.json", data)
    call("write primary manifest", self.api.write, self.prefix .. "_manifest.json", data)
    self.lastCheckpoint = self.clock()
end
function Writer:tick(status)
    if self.closed then return end
    if self.clock() - self.lastFlush >= 0.5 then self:flush() end
    if self.clock() - self.lastCheckpoint >= 5 then self:checkpoint(status) end
end
function Writer:finish(summary)
    if self.closed then return end
    self:emit(summary)
    self:flush()
    if self.parts[#self.parts] then self.parts[#self.parts].closed = true end
    self.complete = true
    self:checkpoint(summary)
    self.closed = true
end
return Writer

end)()

-- Only client/replicated game data. No UI creation, module execution, remote calls,
-- decompilation, Source reads, hooks, input synthesis or gameplay property writes.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 7008097940 then return end
local Players = game:GetService("Players")
local Replicated = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Run = game:GetService("RunService")
local Http = game:GetService("HttpService")
local Tags = game:GetService("CollectionService")
local Input = game:GetService("UserInputService")
local player = Players.LocalPlayer
local playerDeadline=os.clock()+30
while not player and os.clock()<playerDeadline do task.wait(0.1) player=Players.LocalPlayer end
if not player then warn("[INK CAPTURE] Local player is unavailable; recording did not start.") return end
local env = type(getgenv) == "function" and getgenv() or _G
if type(env.VEXED_INK_CAPTURE) == "table" and env.VEXED_INK_CAPTURE.running then
    return env.VEXED_INK_CAPTURE
end
local function api(name, fallback)
    if type(env[name]) == "function" then return env[name] end
    return type(fallback) == "function" and fallback or nil
end
local write, append = api("writefile", writefile), api("appendfile", appendfile)
local bytecode = api("getscriptbytecode", getscriptbytecode)
if not write or not append then
    warn("[INK CAPTURE] File writing is unavailable. Capture did not start.")
    return
end
local started = os.clock()
local runId = os.date("!%Y%m%d_%H%M%S") .. "_" .. tostring(math.random(100000, 999999))
local chain = type(env.VEXED_INK_CHAIN) == "table" and env.VEXED_INK_CHAIN or {}
if chain.stopped then chain = {} end
if type(chain.id) ~= "string" or #chain.id > 80 or not string.match(chain.id, "^[%w_-]+$") then chain = {id = runId} end
local segment = math.max(0, math.min(999998, math.floor(tonumber(chain.segment) or 0))) + 1
chain.segment = segment
env.VEXED_INK_CHAIN = chain
local stopFile = "INK_CAPTURE_STOP_" .. chain.id .. ".txt"
local prefix = "INK_CAPTURE_v1_" .. tostring(game.PlaceVersion) .. "_" .. chain.id .. string.format("_s%06d", segment)
local guiActive = false
local state = {running = true, version = "1.0.1", phase = "starting", run_id = runId, prefix = prefix,
    manifest = prefix .. "_manifest.json", session_id = chain.id, segment = segment, scripts_discovered = 0, scripts_exported = 0,
    script_failures = 0, programs = 0, bytecode_bytes = 0, world_objects = 0,
    movement_samples = 0, skill_frames = 0, trigger_inputs = 0, remote_events = 0,
    nodes_scanned = 0, scan_passes = 0, errors = {}, missing = {}, coverage = {},
    baseline_expected = true, stopping = false, export_busy = false}
env.VEXED_INK_CAPTURE = state
local connections, writer = {}, nil
local safeEncode, serialization = Serializer.new(function(value) return Http:JSONEncode(value) end)
state.coverage.serialization = serialization
local function read(object, name)
    if not object then return nil end
    local ok, value = pcall(function() return object[name] end)
    if ok then return value end
    return nil
end
local function children(object)
    local ok, value = pcall(function() return object:GetChildren() end)
    return ok and value or {}
end
local function find(object, name)
    if not object then return nil end
    local ok, value = pcall(function() return object:FindFirstChild(name) end)
    return ok and value or nil
end
local function class(object, name)
    if not object then return false end
    local ok, value = pcall(function() return object:IsA(name) end)
    return ok and value or false
end
local function path(object)
    if not object then return nil end
    local ok, value = pcall(function() return object:GetFullName() end)
    return ok and string.sub(value, 1, 1200) or nil
end
local function attribute(object, name)
    if not object then return nil end
    local ok, value = pcall(function() return object:GetAttribute(name) end)
    if ok then return value end
end
local function vector(value)
    if not value then return nil end
    return {value.X, value.Y, value.Z}
end
local base64
local function scalar(value)
    if value == nil then return nil end
    local kind = typeof(value)
    if kind == "number" then
        if value ~= value then return "nan" end
        if value == math.huge then return "infinity" end
        if value == -math.huge then return "-infinity" end
        return value
    end
    if kind == "boolean" then return value end
    if kind == "string" then return string.sub(value, 1, 768) end
    if kind == "Vector3" then return vector(value) end
    if kind == "Vector2" then return {value.X, value.Y} end
    if kind == "Color3" then return {value.R, value.G, value.B} end
    if kind == "CFrame" then return {datatype = kind, components = {value:GetComponents()}} end
    if kind == "UDim2" then return {datatype = kind, x = {value.X.Scale, value.X.Offset}, y = {value.Y.Scale, value.Y.Offset}} end
    if kind == "UDim" then return {datatype = kind, scale = value.Scale, offset = value.Offset} end
    if kind == "Rect" then return {datatype = kind, min = {value.Min.X, value.Min.Y}, max = {value.Max.X, value.Max.Y}} end
    if kind == "NumberRange" then return {datatype = kind, min = value.Min, max = value.Max} end
    if kind == "BrickColor" then return {datatype = kind, number = value.Number, name = value.Name} end
    if kind == "EnumItem" then return tostring(value) end
    if kind == "NumberSequence" or kind == "ColorSequence" then
        local points = {}
        for _, point in ipairs(value.Keypoints) do
            local item = {time = point.Time, value = scalar(point.Value)}
            if kind == "NumberSequence" then item.envelope = point.Envelope end
            points[#points + 1] = item
        end
        return {datatype = kind, keypoints = points}
    end
    if kind == "buffer" and type(buffer) == "table" and base64 then
        local raw = buffer.tostring(value)
        return {datatype = kind, encoding = "base64", bytes = #raw,
            truncated = #raw > 65536, data = base64(string.sub(raw, 1, 65536))}
    end
    if kind == "Instance" then return {instance = path(value), class = value.ClassName} end
    state.coverage.unsupported_value_types = state.coverage.unsupported_value_types or {}
    state.coverage.unsupported_value_types[kind] = (state.coverage.unsupported_value_types[kind] or 0) + 1
    return {datatype = kind, text = string.sub(tostring(value), 1, 512)}
end
local function attrs(object)
    local ok, values = pcall(function() return object:GetAttributes() end)
    if not ok then return {} end
    local result = {}
    for name, value in pairs(values) do
        if not string.find(string.lower(name), "password", 1, true)
            and not string.find(string.lower(name), "script_key", 1, true)
            and not string.find(string.lower(name), "token", 1, true) then
            result[name] = scalar(value)
        end
    end
    return result
end
local function pack(value, depth)
    if type(value) ~= "table" then return scalar(value) end
    if depth >= 3 then
        state.coverage.remote_table_depth_limits = (state.coverage.remote_table_depth_limits or 0) + 1
        return "table_depth_limit"
    end
    local result, count = {}, 0
    for key, item in pairs(value) do
        if count >= 64 then
            state.coverage.remote_table_size_limits = (state.coverage.remote_table_size_limits or 0) + 1
            return {items = result, truncated = true}
        end
        if type(key) == "string" or type(key) == "number" then
            local name = string.lower(tostring(key))
            if not string.find(name, "password", 1, true) and not string.find(name, "token", 1, true)
                and not string.find(name, "script_key", 1, true) then
                result[key], count = pack(item, depth + 1), count + 1
            end
        end
    end
    return result
end
local function disconnectAll()
    for connection in pairs(connections) do pcall(function() connection:Disconnect() end) end
    connections = {}
end
local function storageFailure(reason)
    state.running, state.stopping, state.phase = false, true, "storage_error"
    state.storage_error = tostring(reason)
    disconnectAll()
    warn("[INK CAPTURE] Capture write/encoding failure: " .. string.sub(tostring(reason), 1, 500)
        .. " | Checkpoint: " .. state.manifest)
end
local function emit(row)
    if not state.running or not writer then return end
    row.t = math.floor((os.clock() - started) * 10000) / 10000
    local ok, reason = pcall(function() writer:emit(row) end)
    if not ok then storageFailure(reason) end
end
local function errorAt(where, reason)
    state.errors[where] = (state.errors[where] or 0) + 1
    if state.errors[where] <= 3 then
        emit({kind = "observer_error", observer = where, detail = string.sub(tostring(reason), 1, 240)})
    end
end
local function connect(signal, where, fn)
    if not signal then return end
    local ok, value = pcall(function()
        return signal:Connect(function(...)
            if not state.running then return end
            local began = os.clock()
            local success, reason = pcall(fn, ...)
            state.coverage.max_callback_seconds = math.max(state.coverage.max_callback_seconds or 0, os.clock() - began)
            if not success then errorAt(where, reason) end
        end)
    end)
    if ok then connections[value] = true return value else errorAt(where, value) end
end
local header = {kind = "header", schema = "INK_CLIENT_CAPTURE_V1", collector_version = "1.0.1",
    run_id = runId, prefix = prefix, session_id = chain.id, segment = segment, universe_id = game.GameId, place_id = game.PlaceId,
    place_version = game.PlaceVersion, captured_utc = os.date("!%Y-%m-%dT%H:%M:%SZ"),
    baseline_expected = true, in_game_decompilation = false, source_reads = false,
    remote_calls = false, gameplay_writes = false, ui_created = false,
    duration_limit = "none_until_manual_stop_or_teleport_segment_end", format = "ordered_jsonl_parts",
    scope = "Replicated bytecode, round state, world objects, QTE GUI timing, game action inputs and received feedback"}
local created, result = pcall(function()
    return Writer.new({write = write, append = append,
        encode = safeEncode}, prefix, header, os.clock)
end)
if not created then storageFailure(result) return state end
writer = result
if not bytecode then state.missing.bytecode_api = true end

local objectIds, nextId = setmetatable({}, {__mode = "k"}), 0
local function objectId(object)
    if not object then return nil end
    if not objectIds[object] then nextId = nextId + 1 objectIds[object] = nextId end
    return objectIds[object]
end
local function forbidden(object)
    local name = string.lower(read(object, "Name") or "")
    return string.find(name, "kali", 1, true) or string.find(name, "potassium", 1, true)
        or name == "chat" or name == "experiencechat"
        or string.find(name, "vexed_ink", 1, true)
        or string.find(name, "textchat", 1, true)
        or name == "bubblechat" or name == "chatservice"
end
local function below(object, root)
    if not root then return false end
    if object == root then return true end
    local ok, value = pcall(function() return object:IsDescendantOf(root) end)
    return ok and value or false
end
local function allowedScript(object)
    local node = object
    while node and node ~= game do
        if forbidden(node) then return false end
        node = node.Parent
    end
    return below(object, Replicated) or below(object, game:GetService("ReplicatedFirst"))
        or below(object, game:GetService("StarterPlayer")) or below(object, game:GetService("StarterGui"))
        or below(object, player) or below(object, Workspace)
end
local function allTags(object)
    local ok, list = pcall(function() return Tags:GetTags(object) end)
    return ok and list or {}
end
local interest = {"qte", "quicktime", "quick_time", "mingle", "powerhold", "choke", "duel", "fight",
    "dalgona", "cookie", "fear", "tug", "rope", "balance", "glass", "bridge", "door", "key",
    "hide", "seek", "knife", "guard", "rebel", "squid", "pentathlon", "ddakji", "gonggi", "jegi",
    "stone", "spinning", "light", "round", "gamestate", "gamephase", "timer", "countdown", "vote",
    "ragdoll", "stun", "stamina", "dash", "cooldown", "power", "injur", "alive", "eliminat"}
local function interesting(name)
    name = string.lower(name or "")
    for _, word in ipairs(interest) do if string.find(name, word, 1, true) then return true end end
    return false
end
local function category(object, tagList)
    local words = string.lower(object.Name .. " " .. table.concat(tagList, " "))
    if class(object, "ProximityPrompt") then return "interaction_prompt" end
    if class(object, "Tool") then return "tool" end
    if class(object, "ValueBase") and (below(object, Replicated) or interesting(words)) then return "replicated_value" end
    for _, label in ipairs({"qte", "powerhold", "choke", "duel", "fight", "mingle", "dalgona", "cookie", "rope",
        "glass", "door", "key", "guard", "round", "timer", "stamina", "cooldown", "power"}) do
        if string.find(words, label, 1, true) then return label end
    end
    return interesting(words) and "related_object" or nil
end
local watched = setmetatable({}, {__mode = "k"})
local inventoried = setmetatable({}, {__mode = "k"})
local fingerprints = setmetatable({}, {__mode = "k"})
local observed = setmetatable({}, {__mode = "k"})
local observedCount = 0
local watchedCount, retiredCount = 0, 0
local scripts, scriptQueue, scriptCursor = setmetatable({}, {__mode = "k"}), {}, 1
local guiObjects, guiRoots = setmetatable({}, {__mode = "k"}), setmetatable({}, {__mode = "k"})
local remoteSeen = setmetatable({}, {__mode = "k"})
local function secretName(name)
    name = string.lower(name or "")
    return string.find(name, "password", 1, true) or string.find(name, "script_key", 1, true)
        or string.find(name, "token", 1, true)
end
local function observeChanges(object)
    if observed[object] then return end
    if observedCount >= 8192 then state.coverage.general_observer_limit = true return end
    local owned = {}
    observed[object], observedCount = owned, observedCount + 1
    local function listen(signal, label, fn)
        local c = connect(signal, label, fn)
        if c then owned[#owned + 1] = c end
    end
    listen(read(object, "AttributeChanged"), "general_attribute", function(name)
        if secretName(name) then return end
        emit({kind = "attribute_changed", id = objectId(object), attribute = name, value = scalar(attribute(object, name))})
    end)
    if class(object, "ValueBase") and not secretName(object.Name) then
        listen(read(object, "Changed"), "general_value", function(value)
            emit({kind = "value_changed", id = objectId(object), value = scalar(value)})
        end)
    end
    local pg = player:FindFirstChildOfClass("PlayerGui")
    if below(object, pg) and (class(object, "GuiObject") or class(object, "LayerCollector")) then
        local properties = class(object, "LayerCollector") and {"Enabled"} or {"Visible"}
        if type(read(object, "Text")) == "string" then properties[#properties + 1] = "Text" end
        for _, property in ipairs(properties) do
            local ok, signal = pcall(function() return object:GetPropertyChangedSignal(property) end)
            if ok then
                listen(signal, "general_gui", function()
                    emit({kind = "gui_changed", id = objectId(object), property = property, value = scalar(read(object, property))})
                end)
            end
        end
    end
    if class(object, "Animator") then
        listen(read(object, "AnimationPlayed"), "animation_played", function(track)
            emit({kind = "animation_played", animator = objectId(object), path = path(object), name = read(track, "Name"),
                asset = read(read(track, "Animation"), "AnimationId"), speed = scalar(read(track, "Speed")), time = scalar(read(track, "TimePosition"))})
        end)
    elseif class(object, "Sound") then
        for _, signalName in ipairs({"Played", "Ended", "Stopped"}) do
            listen(read(object, signalName), "sound_state", function()
                emit({kind = "sound_state", id = objectId(object), signal = signalName,
                    asset = read(object, "SoundId"), time = scalar(read(object, "TimePosition")), speed = scalar(read(object, "PlaybackSpeed"))})
            end)
        end
    elseif class(object, "Tool") then
        for _, signalName in ipairs({"Equipped", "Unequipped", "Activated", "Deactivated"}) do
            listen(read(object, signalName), "tool_state", function()
                emit({kind = "tool_state", id = objectId(object), signal = signalName})
            end)
        end
    end
    listen(read(object, "Destroying"), "general_destroying", function()
        for _, c in ipairs(owned) do pcall(function() c:Disconnect() end) connections[c] = nil end
        observed[object], observedCount = nil, math.max(0, observedCount - 1)
    end)
    state.coverage.general_observers = observedCount
end
local guiWords = {"qte", "quicktime", "quick_time", "skillcheck", "skill_check", "minigame", "powerhold", "power_hold",
    "choke", "duel", "mingle", "tugofwar", "tug_of_war", "dalgona", "balance", "gonggi", "ddakji", "jegi", "jumpscare"}
local function guiRoot(object)
    local pg = player:FindFirstChildOfClass("PlayerGui")
    local scope, node = nil, object
    while node and node ~= pg do
        if forbidden(node) then return nil end
        if guiRoots[node] then scope = node end
        local name = string.lower(node.Name)
        for _, word in ipairs(guiWords) do
            if string.find(name, word, 1, true) then scope = node break end
        end
        node = node.Parent
    end
    if not node then return nil end
    if scope then return scope end
    -- A renamed QTE needs both an action key and nearby timing geometry.
    local text = read(object, "Text")
    if type(text) == "string" and ({R=true,G=true,F=true,Q=true,E=true})[string.upper(text)] then
        local parent = object.Parent
        if parent and class(parent, "GuiObject") then
            for i, sibling in ipairs(children(parent)) do
                if i > 32 then break end
                local name = string.lower(sibling.Name)
                if sibling ~= object and (string.find(name, "ring", 1, true) or string.find(name, "timing", 1, true)
                    or string.find(name, "circle", 1, true) or string.find(name, "perfectzone", 1, true)) then return parent end
            end
        end
    end
end
local function guiNode(object)
    return class(object, "GuiObject") or class(object, "UIStroke") or class(object, "UIGradient") or class(object, "UIScale")
end
local function registerGuiScope(root)
    if guiRoots[root] then return end
    guiRoots[root] = true
    local queue, cursor = {root}, 1
    while cursor <= #queue do
        local object = queue[cursor]
        cursor = cursor + 1
        if not forbidden(object) then
            if guiNode(object) then guiObjects[object] = true end
            for _, child in ipairs(children(object)) do queue[#queue + 1] = child end
        end
        if cursor > 4096 then state.coverage.gui_registration_limit = true break end
    end
end
local function snapshotObject(object, label)
    local position = read(object, "Position")
    local size = read(object, "Size")
    if class(object, "Model") then
        local ok, pivot, bounds = pcall(function() return object:GetBoundingBox() end)
        if ok then position, size = pivot.Position, bounds end
    end
    local childInfo = {}
    for i, child in ipairs(children(object)) do
        if i > 64 then break end
        local item = {name = child.Name, class = child.ClassName, attributes = attrs(child)}
        if class(child, "ValueBase") then item.value = scalar(read(child, "Value")) end
        childInfo[#childInfo + 1] = item
    end
    return {kind = "object", id = objectId(object), path = path(object), class = object.ClassName,
        category = label, in_workspace = below(object, Workspace), tags = allTags(object),
        attributes = attrs(object), position = vector(position), size = vector(size), children = childInfo,
        facing = vector(read(read(object, "CFrame"), "LookVector"))}
end
local function watchObject(object, label)
    if watched[object] or forbidden(object) then return end
    if not below(object, Workspace) and not below(object, player) and label~="replicated_value" then return end
    -- Bound live subscriptions, not match length. Retirement frees capacity.
    if watchedCount >= 4096 then
        state.coverage.object_subscription_limit = (state.coverage.object_subscription_limit or 0) + 1
        return
    end
    watched[object], watchedCount = label, watchedCount + 1
    state.world_objects = state.world_objects + 1
    state.coverage[label] = (state.coverage[label] or 0) + 1
    emit(snapshotObject(object, label))
    local destroyConnection
    destroyConnection = connect(read(object, "Destroying"), "object_destroyed", function()
        if watched[object] then
            watched[object], watchedCount, retiredCount = nil, watchedCount - 1, retiredCount + 1
            emit({kind = "object_destroyed", id = objectId(object)})
        end
        if destroyConnection then destroyConnection:Disconnect() connections[destroyConnection] = nil end
    end)
end
local function inspect(object)
    if typeof(object) ~= "Instance" then return end
    local ancestor = object
    while ancestor and ancestor ~= game do
        if forbidden(ancestor) then return end
        ancestor = ancestor.Parent
    end
    do
        local isNew = not inventoried[object]
        inventoried[object] = true
        local row = {id = objectId(object), parent = objectId(object.Parent),
            name = object.Name, class = object.ClassName, attributes = attrs(object)}
        if class(object, "ValueBase") and not secretName(object.Name) then row.value = scalar(read(object, "Value")) end
        if class(object, "BasePart") then
            row.position, row.size = vector(read(object, "Position")), vector(read(object, "Size"))
            row.facing = vector(read(read(object, "CFrame"), "LookVector"))
            row.cframe = scalar(read(object, "CFrame"))
            row.anchored, row.collidable = read(object, "Anchored"), read(object, "CanCollide")
        end
        for _, property in ipairs({"AnimationId", "SoundId", "TextureID", "MeshId", "Image", "ImageTransparency",
            "Visible", "Enabled", "ActionText", "ObjectText", "HoldDuration", "MaxActivationDistance"}) do
            local value = read(object, property)
            if value ~= nil then row[property] = scalar(value) end
        end
        if class(object, "GuiObject") then
            row.text = scalar(read(object, "Text"))
            row.position, row.size = scalar(read(object, "AbsolutePosition")), scalar(read(object, "AbsoluteSize"))
            row.rotation = scalar(read(object, "AbsoluteRotation"))
        end
        local fingerprint = safeEncode(row)
        if fingerprints[object] ~= fingerprint then
            fingerprints[object] = fingerprint
            row.kind = isNew and "instance" or "instance_update"
            emit(row)
            if not isNew then state.coverage.instance_updates = (state.coverage.instance_updates or 0) + 1 end
        end
        observeChanges(object)
    end
    local eligible = class(object, "LocalScript") or class(object, "ModuleScript")
        or (class(object, "Script") and tostring(read(object, "RunContext")) == "Enum.RunContext.Client")
    if eligible and not scripts[object] and allowedScript(object) then
        state.scripts_discovered = state.scripts_discovered + 1
        local entry = {object = object, id = objectId(object), path = path(object), class = object.ClassName, queued = true}
        scripts[object] = entry
        scriptQueue[#scriptQueue + 1] = entry
    elseif eligible and scripts[object] and bytecode then
        local entry = scripts[object]
        if not entry.exported and not entry.queued and os.clock() >= (entry.retryAt or math.huge) then
            entry.queued = true
            scriptQueue[#scriptQueue + 1] = entry
        end
    end
    if guiNode(object) then
        local root = guiRoot(object)
        if root then registerGuiScope(root) guiObjects[object] = true end
    end
    if (class(object, "RemoteEvent") or class(object, "UnreliableRemoteEvent")) and not remoteSeen[object] then
        local full = path(object) or ""
        if below(object, Replicated) and not string.find(string.lower(full), "chat", 1, true) then
            remoteSeen[object] = true
            emit({kind = "remote_inventory", path = full})
            connect(read(object, "OnClientEvent"), "replicated_feedback", function(...)
                state.remote_events = state.remote_events + 1
                emit({kind = "remote_feedback", path = full, args = pack({...}, 0)})
            end)
        end
    end
    if class(object, "Humanoid") and class(object.Parent, "Model") then
        watchObject(object.Parent, "character_or_npc")
    end
    if not class(object, "Model") and not class(object, "BasePart") and not class(object, "ValueBase")
        and not class(object, "ProximityPrompt") and not class(object, "Tool") then return end
    local tagList = allTags(object)
    local label = category(object, tagList)
    if label then
        watchObject(object, label)
        if class(object, "BasePart") and object.Parent and class(object.Parent, "Model") then
            watchObject(object.Parent, label)
        end
    elseif class(object, "Model") and object:FindFirstChildOfClass("Humanoid") then
        watchObject(object, "character_or_npc")
    end
end

local function inspectTree(root)
    local visited = 0
    local function visit(object)
        if not state.running or state.stopping then return end
        if forbidden(object) then return end
        visited = visited + 1
        local ok, reason = pcall(inspect, object)
        if not ok then
            state.coverage.instance_read_failures = (state.coverage.instance_read_failures or 0) + 1
            errorAt("instance_scan", reason)
        end
        state.nodes_scanned = state.nodes_scanned + 1
        if visited % 100 == 0 then task.wait(0.03) end
        for _, child in ipairs(children(object)) do visit(child) end
    end
    visit(root)
end
local roots = {Replicated, game:GetService("ReplicatedFirst"), player,
    game:GetService("StarterPlayer"), game:GetService("StarterGui"), Workspace}
for _, root in ipairs(roots) do
    connect(read(root, "DescendantAdded"), "new_game_object", inspect)
    connect(read(root, "DescendantRemoving"), "game_object_removed", function(object)
        if inventoried[object] then emit({kind = "instance_removed", id = objectId(object)}) end
    end)
end
local subscribedTags = {}
local function refreshTags()
    local ok, list = pcall(function() return Tags:GetAllTags() end)
    if not ok then return end
    for _, name in ipairs(list) do
        if interesting(name) then
            if not subscribedTags[name] then
                subscribedTags[name] = true
                connect(Tags:GetInstanceAddedSignal(name), "tag_added", function(object)
                    inspect(object)
                    emit({kind = "tag_added", id = objectId(object), tag = name})
                end)
                connect(Tags:GetInstanceRemovedSignal(name), "tag_removed", function(object)
                    emit({kind = "tag_removed", id = objectId(object), tag = name})
                end)
            end
            for _, object in ipairs(Tags:GetTagged(name)) do inspect(object) end
        end
    end
end

local trackedPlayers = setmetatable({}, {__mode = "k"})
local function watchPlayer(person)
    if trackedPlayers[person] then return end
    trackedPlayers[person] = true
    emit({kind = "player", id = objectId(person), username = person.Name, local_player = person == player,
        team = person.Team and person.Team.Name, attributes = attrs(person)})
    connect(read(person, "AttributeChanged"), "player_attribute", function(name)
        if secretName(name) then return end
        emit({kind = "player_attribute", id = objectId(person), attribute = name,
            value = scalar(attribute(person, name))})
    end)
    connect(person:GetPropertyChangedSignal("Team"), "player_team", function()
        emit({kind = "player_team", id = objectId(person), team = person.Team and person.Team.Name})
    end)
    local function characterAdded(character)
        emit({kind = "character", player = objectId(person), character = objectId(character), path = path(character)})
        watchObject(character, person == player and "local_character" or "player_character")
        task.spawn(function()
            local ok, reason = pcall(inspectTree, character)
            if not ok then errorAt("character_scan", reason) end
        end)
    end
    connect(read(person, "CharacterAdded"), "character_added", characterAdded)
    connect(read(person, "CharacterRemoving"), "character_removing", function(character)
        emit({kind = "character_removing", player = objectId(person), character = objectId(character)})
    end)
    if person.Character then characterAdded(person.Character) end
end
for _, person in ipairs(Players:GetPlayers()) do watchPlayer(person) end
connect(read(Players, "PlayerAdded"), "player_join", watchPlayer)
connect(read(Players, "PlayerRemoving"), "player_left", function(person)
    emit({kind = "player_left", id = objectId(person)})
end)
connect(read(Replicated, "AttributeChanged"), "match_attribute", function(name)
    if secretName(name) then return end
    emit({kind = "match_attribute", attribute = name, value = scalar(attribute(Replicated, name))})
end)
emit({kind = "match_initial", attributes = attrs(Replicated), workspace = attrs(Workspace),
    streaming_enabled = read(Workspace, "StreamingEnabled")})

local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
base64 = function(bytes)
    local out = {}
    for at = 1, #bytes, 3 do
        local a, b, c = string.byte(bytes, at, at + 2)
        local value = a * 65536 + (b or 0) * 256 + (c or 0)
        local x, y = math.floor(value / 262144), math.floor(value / 4096) % 64
        local z, w = math.floor(value / 64) % 64, value % 64
        out[#out + 1] = string.sub(alphabet, x + 1, x + 1) .. string.sub(alphabet, y + 1, y + 1)
            .. (b and string.sub(alphabet, z + 1, z + 1) or "=")
            .. (c and string.sub(alphabet, w + 1, w + 1) or "=")
    end
    return table.concat(out)
end
local programCache, cacheBytes = {}, 0
local function export(entry)
    if not bytecode then return end
    local deferUntil = os.clock() + 1
    while state.running and not state.stopping and guiActive and os.clock() < deferUntil do task.wait(0.1) end
    if not state.running or state.stopping then return end
    state.export_busy = true
    local row = {kind = "script", id = entry.id, path = entry.path, class = entry.class}
    local ok, bytes = pcall(bytecode, entry.object)
    if not ok or type(bytes) ~= "string" or #bytes == 0 then
        row.status = ok and "empty_bytecode" or "unavailable"
        row.detail = not ok and string.sub(tostring(bytes), 1, 240) or nil
        state.script_failures = state.script_failures + 1
        entry.retryAt = os.clock() + 30
    else
        local checksum = Writer.adler(bytes)
        local key = tostring(#bytes) .. ":" .. tostring(checksum)
        local bucket = programCache[key]
        local id
        if bucket then
            for _, item in ipairs(bucket) do if item.bytes == bytes then id = item.id break end end
        end
        if id then row.status = "deduplicated"
        else
            state.programs = state.programs + 1
            id = state.programs
            local chunks = math.ceil(#bytes / 32768)
            emit({kind = "program", id = id, byte_length = #bytes, adler32 = checksum,
                chunks = chunks, first_byte = string.byte(bytes, 1), encoding = "base64_chunks"})
            for index = 1, chunks do
                if not state.running then break end
                local chunkDeadline = os.clock() + 0.25
                while state.running and not state.stopping and guiActive and os.clock() < chunkDeadline do task.wait(0.05) end
                local first = (index - 1) * 32768 + 1
                emit({kind = "program_chunk", program = id, index = index,
                    data = base64(string.sub(bytes, first, first + 32767))})
                task.wait(0.01)
            end
            if cacheBytes + #bytes <= 8 * 1024 * 1024 then
                if not bucket then bucket = {} programCache[key] = bucket end
                bucket[#bucket + 1] = {id = id, bytes = bytes}
                cacheBytes = cacheBytes + #bytes
            end
            state.bytecode_bytes = state.bytecode_bytes + #bytes
            row.status = "exported"
        end
        row.program_id = id
        entry.exported = true
        state.scripts_exported = state.scripts_exported + 1
    end
    emit(row)
    state.export_busy = false
end
task.spawn(function()
    while state.running and not state.stopping do
        local entry = scriptQueue[scriptCursor]
        if entry then
            scriptQueue[scriptCursor], scriptCursor = false, scriptCursor + 1
            local ok, reason = pcall(export, entry)
            entry.queued = false
            if not ok then entry.retryAt = os.clock() + 30 end
            state.export_busy = false
            if not ok then errorAt("bytecode_export", reason) end
            task.wait(0.015)
        else task.wait(0.25) end
    end
end)
task.spawn(function()
    local inventories = {api("getscripts", getscripts), api("getloadedmodules", getloadedmodules),
        api("getrunningscripts", getrunningscripts)}
    while state.running and not state.stopping do
        state.scan_passes = state.scan_passes + 1
        local tagOK, tagError = pcall(refreshTags)
        if not tagOK then errorAt("tag_inventory", tagError) end
        for _, fn in pairs(inventories) do
            local ok, objects = pcall(fn)
            if ok and type(objects) == "table" then
                for index, object in ipairs(objects) do
                    if typeof(object) == "Instance" and allowedScript(object) then inspect(object) end
                    if index % 100 == 0 then task.wait(0.03) end
                    if not state.running or state.stopping then break end
                end
            end
        end
        local values=find(Workspace,"Values")
        if values then
            local ok, reason=pcall(inspectTree,values)
            if not ok then errorAt("round_value_scan",reason) end
        end
        for _, root in ipairs(roots) do
            local ok, reason = pcall(inspectTree, root)
            if not ok then errorAt("tree_scan", reason) end
            if not state.running or state.stopping then break end
        end
        if state.running and not state.stopping then
            state.coverage.complete_tree_passes = (state.coverage.complete_tree_passes or 0) + 1
        end
        local untilTime = os.clock() + 20
        while state.running and not state.stopping and os.clock() < untilTime do task.wait(0.5) end
    end
end)

local function characterSample(person, detailed)
    local character = person.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local root = find(character, "HumanoidRootPart")
    if not detailed then
        return {player = objectId(person), character = objectId(character),
            position = vector(read(root, "Position")), velocity = vector(read(root, "AssemblyLinearVelocity")),
            facing = vector(read(read(root, "CFrame"), "LookVector")), health = scalar(read(humanoid, "Health"))}
    end
    local animations = {}
    local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
    if animator then
        local ok, playing = pcall(function() return animator:GetPlayingAnimationTracks() end)
        if ok then
            for i, track in ipairs(playing) do
                if i > 12 then break end
                animations[#animations + 1] = {name = track.Name, animation = read(read(track, "Animation"), "AnimationId"),
                    time = scalar(read(track, "TimePosition")), speed = scalar(read(track, "Speed"))}
            end
        end
    end
    local result = {player = objectId(person), character = objectId(character),
        position = vector(read(root, "Position")), velocity = vector(read(root, "AssemblyLinearVelocity")),
        facing = vector(read(read(root, "CFrame"), "LookVector")),
        direction = vector(read(humanoid, "MoveDirection")), walk_speed = scalar(read(humanoid, "WalkSpeed")),
        health = scalar(read(humanoid, "Health")), attributes = character and attrs(character),
        root_attributes = root and attrs(root), animations = animations}
    if humanoid then
        local ok, value = pcall(function() return humanoid:GetState() end)
        if ok then result.state = tostring(value) end
        result.floor_material = tostring(read(humanoid, "FloorMaterial"))
    end
    return result
end
local function visible(object, root)
    if not object.Parent then return false end
    local node = object
    while node do
        if class(node, "GuiObject") and read(node, "Visible") == false then return false end
        if class(node, "LayerCollector") and read(node, "Enabled") == false then return false end
        if node == root then return true end
        node = node.Parent
    end
    return false
end
local lastGui = nil
local qteOpenAt, qteNumber = nil, 0
local function skillSample()
    local list, wasActive = {}, guiActive
    guiActive = false
    for object in pairs(guiObjects) do
        local root = guiRoot(object)
        if root and visible(object, player:FindFirstChildOfClass("PlayerGui")) then
            guiActive = true
            local item = {id = objectId(object), name = object.Name, class = object.ClassName,
                position = scalar(read(object, "AbsolutePosition")), size = scalar(read(object, "AbsoluteSize")),
                rotation = scalar(read(object, "AbsoluteRotation")), attributes = attrs(object)}
            local text = read(object, "Text")
            if type(text) == "string" then item.text = string.sub(text, 1, 160) end
            item.parent = objectId(object.Parent)
            item.scope = objectId(root)
            for _, property in ipairs({"Size", "Position", "AnchorPoint", "Rotation", "BackgroundTransparency", "BackgroundColor3",
                "Image", "ImageColor3", "ImageTransparency", "ImageRectOffset", "ImageRectSize", "TextColor3", "TextTransparency",
                "TextBounds", "TextSize", "Visible", "ZIndex", "Thickness", "Transparency", "Offset", "Color", "Scale", "GroupTransparency"}) do
                local value = read(object, property)
                if value ~= nil then item[property] = scalar(value) end
            end
            list[#list + 1] = item
            if #list >= 256 then state.coverage.skill_gui_node_limit = true break end
        end
    end
    if guiActive and not wasActive then
        qteNumber, qteOpenAt = qteNumber + 1, os.clock()
        emit({kind = "qte_open", qte = qteNumber})
    elseif not guiActive and wasActive then
        emit({kind = "qte_close", qte = qteNumber, duration = os.clock() - (qteOpenAt or os.clock())})
    end
    if not guiActive then lastGui = nil return end
    table.sort(list, function(a, b) return a.id < b.id end)
    local encoded = safeEncode(list)
    if encoded ~= lastGui then
        lastGui = encoded
        state.skill_frames = state.skill_frames + 1
        emit({kind = "skill_frame", qte = qteNumber, objects = list})
    end
end
local actions = {MouseButton1 = true, MouseButton2 = true, Space = true, LeftShift = true,
    LeftControl = true, LeftAlt = true, Q = true, E = true, R = true, F = true, G = true,
    W = true, A = true, S = true, D = true, One = true, Two = true, Three = true, Four = true,
    ButtonA = true, ButtonB = true, ButtonX = true, ButtonY = true, Touch = true}
local lastInputAt = -math.huge
local heldInputs = {}
local function captureInput(input, processed, phase)
    if Input:GetFocusedTextBox() then return end
    local kind, key = read(input, "UserInputType"), read(input, "KeyCode")
    local name = kind and kind.Name
    if not actions[name] then name = key and key.Name end
    if not actions[name] then return end
    if phase == "begin" then skillSample() end
    if not guiActive and not ({MouseButton1=true,MouseButton2=true,Q=true,Space=true,LeftShift=true})[name] then return end
    lastInputAt = os.clock()
    if phase == "begin" then heldInputs[name] = true else heldInputs[name] = nil end
    state.trigger_inputs = state.trigger_inputs + 1
    emit({kind = "action_input", input = name, phase = phase, processed = processed == true,
        qte = guiActive and qteNumber or nil, skill_active = guiActive,
        position = guiActive and scalar(read(input, "Position")) or nil,
        character = objectId(player.Character)})
end
connect(read(Input, "InputBegan"), "action_input_begin", function(input, processed) captureInput(input, processed, "begin") end)
connect(read(Input, "InputEnded"), "action_input_end", function(input, processed) captureInput(input, processed, "end") end)

local manualReason, endingReason = nil, nil
local function summary(reason)
    return {kind = "summary", schema = "INK_CLIENT_CAPTURE_V1", reason = reason,
        session_id = chain.id, segment = segment, phase = state.phase, elapsed_seconds = os.clock() - started,
        scripts_discovered = state.scripts_discovered, scripts_exported = state.scripts_exported, programs = state.programs,
        script_failures = state.script_failures, bytecode_bytes = state.bytecode_bytes,
        unprocessed_scripts = math.max(0, #scriptQueue - scriptCursor + 1),
        movement_samples = state.movement_samples, skill_frames = state.skill_frames, qte_sequences = qteNumber,
        world_objects = state.world_objects, remote_events = state.remote_events,
        input_events = state.trigger_inputs, nodes_scanned = state.nodes_scanned,
        scan_passes = state.scan_passes, coverage = state.coverage, missing = state.missing,
        errors = state.errors, in_game_decompile_calls = 0, source_reads = 0,
        game_remote_calls = 0, gameplay_writes = 0, ui_created = false,
        scope = "client_only", match_completion_verified = false}
end
local function finish(reason)
    if not state.running then return end
    state.stopping, state.phase = true, "segment_closed"
    disconnectAll()
    emit({kind = "segment_final", players = attrs(player), match = attrs(Replicated), workspace = attrs(Workspace)})
    local ok, failure = pcall(function() writer:finish(summary(reason)) end)
    if not ok then storageFailure(failure) return end
    state.running, state.reason = false, reason
    print("[INK CAPTURE] Saved segment: " .. state.manifest)
end
function state.stop()
    local ok, reason = pcall(write, stopFile, "stopped")
    chain.stopped = true
    if not ok then
        state.coverage.stop_marker_error = tostring(reason)
        warn("[INK CAPTURE] Stop marker failed; queued continuation may still run.")
    end
    manualReason, state.stopping = "manual_stop", true
end
function state.checkpoint()
    if not state.running then return false end
    local ok, reason = pcall(function() writer:checkpoint(summary("manual_checkpoint")) end)
    if not ok then storageFailure(reason) end
    return ok
end
local queueTeleport = api("queue_on_teleport", queue_on_teleport) or api("queueonteleport", queueonteleport)
if not queueTeleport and type(env.syn) == "table" then queueTeleport = env.syn.queue_on_teleport end
local localRead = api("readfile", readfile)
local bootstrapOK, bootstrap = false, nil
if localRead then bootstrapOK, bootstrap = pcall(localRead, "INK_COLLECTOR_CODE_v1.0.1.lua") end
if queueTeleport and bootstrapOK and type(bootstrap) == "string" and #bootstrap > 0 then
    local resume = 'if not game:IsLoaded() then game.Loaded:Wait() end; if game.GameId == 7008097940 then local e = type(getgenv)=="function" and getgenv() or _G; '
        .. 'local r=e.readfile or readfile; local ok,v=pcall(r,' .. string.format("%q", stopFile)
        .. '); if not (ok and v=="stopped") then e.VEXED_INK_CHAIN={id=' .. string.format("%q",chain.id)
        .. ',segment=' .. tostring(segment) .. '}; local loaded,code=pcall(r,"INK_COLLECTOR_CODE_v1.0.1.lua"); '
        .. 'if loaded then local fn,err=loadstring(code); if fn then fn() else warn("[INK CAPTURE] Resume compile failure: "..tostring(err)) end '
        .. 'else warn("[INK CAPTURE] Local resume file unavailable") end end end'
    local ok, reason = pcall(queueTeleport, resume)
    state.teleport_queued = ok
    if not ok then state.missing.teleport_queue = tostring(reason) end
else
    state.missing.teleport_queue = true
    if not bootstrapOK then state.missing.local_resume_file = true end
end
if not state.teleport_queued then
    warn("[INK CAPTURE] Teleport resume unavailable; execute the loader again after a server/place teleport.")
end
emit({kind = "continuation", queued = state.teleport_queued == true, session_id = chain.id, segment = segment})
state.phase = "recording"
print("[INK CAPTURE] v1.0.1 recording | teleport resume: " .. tostring(state.teleport_queued == true)
    .. " | bytecode: " .. tostring(bytecode ~= nil) .. " | " .. state.manifest)
local lastMotion, lastOthers, lastCamera, lastSkill, lastRound = -10, -10, -10, -10, -10
local roundFingerprint,valuesFingerprint = nil,nil
connect(read(Run, "RenderStepped"), "skill_gui", function()
    local now = os.clock()
    if now - lastSkill >= 1 / 60 then lastSkill = now skillSample() end
end)
connect(read(Run, "Heartbeat"), "heartbeat", function()
    local now = os.clock()
    if manualReason then endingReason = manualReason end
    if endingReason and not state.export_busy then finish(endingReason) return end
    local motionInterval = guiActive and 1 / 30 or 0.1
    if now - lastMotion >= motionInterval then
        lastMotion = now
        state.movement_samples = state.movement_samples + 1
        emit({kind = "local_movement", player = characterSample(player, true), qte = guiActive and qteNumber or nil})
    end
    if now - lastOthers >= 0.5 then
        lastOthers = now
        local samples = {}
        for _, person in ipairs(Players:GetPlayers()) do
            if person ~= player then samples[#samples + 1] = characterSample(person) end
        end
        if #samples > 0 then emit({kind = "other_players", players = samples}) end
    end
    if now - lastRound >= 0.5 then
        lastRound = now
        local snapshot = {replicated = attrs(Replicated), workspace = attrs(Workspace), player = attrs(player)}
        local fingerprint = safeEncode(snapshot)
        if fingerprint ~= roundFingerprint then
            roundFingerprint = fingerprint
            emit({kind = "round_state", state = snapshot})
        end
        local values=find(Workspace,"Values")
        if values then
            local data={}
            for _,value in ipairs(children(values)) do
                if class(value,"ValueBase") and not secretName(value.Name) then data[value.Name]=scalar(read(value,"Value")) end
            end
            local encoded=safeEncode(data)
            if encoded~=valuesFingerprint then valuesFingerprint=encoded emit({kind="round_values",values=data}) end
        end
    end
    if now - lastCamera >= 1 then
        lastCamera = now
        local camera = Workspace.CurrentCamera
        local serverOK, serverTime = pcall(function() return Workspace:GetServerTimeNow() end)
        emit({kind = "camera", fov = scalar(read(camera, "FieldOfView")),
            server_time = serverOK and serverTime or nil,
            position = vector(read(read(camera, "CFrame"), "Position")),
            direction = vector(read(read(camera, "CFrame"), "LookVector")),
            camera_type = tostring(read(camera, "CameraType")), viewport = scalar(read(camera, "ViewportSize"))})
    end
    local ok, failure = pcall(function() writer:tick(summary(nil)) end)
    if not ok then storageFailure(failure) end
end)
connect(read(player, "OnTeleport"), "teleport_checkpoint", function(teleportState)
    emit({kind = "teleport", state = tostring(teleportState), resume_queued = state.teleport_queued == true})
    -- Keep recording after failed/cancelled teleport attempts; checkpoints survive VM destruction.
    local ok, reason = pcall(function() writer:checkpoint(summary("teleport_checkpoint")) end)
    if not ok then storageFailure(reason) end
end)
return state

]========]
local write = type(e.writefile)=="function" and e.writefile or writefile
if type(write)=="function" then
    local ok = pcall(write,"INK_COLLECTOR_CODE_v1.0.1.lua",core)
    if not ok then warn("[INK CAPTURE] Could not save local teleport bootstrap") end
end
return loadstring(core)()

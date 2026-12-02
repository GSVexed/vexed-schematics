local function check(value, message) if not value then error(message, 2) end end
local function json(value)
    local t = type(value)
    if t == "nil" then return "null" end
    if t == "number" then
        check(value == value and value ~= math.huge and value ~= -math.huge, "Can't convert to JSON: nonfinite")
        return tostring(value)
    end
    if t == "boolean" then return tostring(value) end
    if t == "string" then
        check(utf8.len(value) ~= nil, "Can't convert to JSON: invalid UTF-8")
        local escaped = value:gsub('[%z\1-\31\\"]', function(c)
            return c == '"' and '\\"' or c == '\\' and '\\\\' or string.format('\\u%04x', string.byte(c))
        end)
        return '"' .. escaped .. '"'
    end
    check(t == "table", "Unexpected JSON value " .. t)
    local entries, isArray, count = {}, true, 0
    for k in pairs(value) do count += 1 if type(k) ~= "number" then isArray = false end end
    isArray = isArray and count > 0 and count == #value
    if isArray then
        for _, v in ipairs(value) do entries[#entries + 1] = json(v) end
        return "[" .. table.concat(entries, ",") .. "]"
    end
    for k, v in pairs(value) do entries[#entries + 1] = json(tostring(k)) .. ":" .. json(v) end
    table.sort(entries)
    return "{" .. table.concat(entries, ",") .. "}"
end
local Lifecycle = assert(loadstring(LIFECYCLE))()
local Writer = assert(loadstring(WRITER))()
local Serializer = assert(loadstring(SERIALIZER))()
local safeJSON, corrections = Serializer.new(json)
local bad = {kind = "fixture", coordinate = math.huge, not_a_number = 0/0,
    text = string.char(255), mixed = {[1] = "a", label = "b"}, sparse = {[3] = "c"}}
bad.cycle = bad
local normalized = safeJSON(bad)
check(normalized:find('"coordinate":"infinity"', 1, true) and normalized:find('"capture_cycle":true', 1, true), "JSON normalization lost diagnostics")
check(corrections.nonfinite_numbers == 2 and corrections.invalid_utf8 == 1 and corrections.mixed_tables == 2,
    "JSON normalization counters incorrect")

-- No duration limit, no false terminal event while waiting, and stable final flags.
local lifecycle = Lifecycle.new()
check(Lifecycle.step(lifecycle, {ranked = true, phase = "Completed", character = true, dead = true}, 0) == "waiting_for_live_match", "Stale flags stopped startup")
local live = {ranked = true, phase = "Live", character = true, token = "match-a"}
check(Lifecycle.step(lifecycle, live, 1) == "active", "Live match did not arm")
for second = 2, 3600 do
    live.character = second % 47 ~= 0
    live.phase = second % 59 == 0 and "Loading" or "Live"
    check(Lifecycle.step(lifecycle, live, second) == "active", "Long round or character replacement stopped recording")
end
live.dead = true
check(Lifecycle.step(lifecycle, live, 3601) == "settling", "No end grace")
live.dead = false
check(Lifecycle.step(lifecycle, live, 3605) == "active", "A transient end flag was not cancelled")
live.escaped = true
Lifecycle.step(lifecycle, live, 3606)
local status, reason = Lifecycle.step(lifecycle, live, 3612)
check(status == "finish" and reason == "escaped", "Escape finalization failed")
for _, test in ipairs({{dead = true, reason = "eliminated"}, {phase = "Completed", reason = "round_completed"},
    {phase = "Cancelled", reason = "round_cancelled"}, {token = "match-b", reason = "match_changed"}}) do
    local machine = Lifecycle.new()
    Lifecycle.step(machine, {ranked = true, phase = "Live", character = true, token = "match-a"}, 0)
    Lifecycle.step(machine, test, 1)
    local result, why = Lifecycle.step(machine, test, 7)
    check(result == "finish" and why == test.reason, "Incorrect terminal reason")
end

-- Actual writer bytes, rotation, checksums, checkpoints and post-finalization lock.
local fixtureFiles, fixtureClock = {}, 0
local io = {encode = json, write = function(p, s) fixtureFiles[p] = s end,
    append = function(p, s) fixtureFiles[p] = fixtureFiles[p] .. s end}
local writer = Writer.new(io, "VD_MATCH_v2_1_20261202_000000_123456", {kind = "header"}, function() return fixtureClock end)
writer.maxPartBytes, writer.flushBytes = 4096, 1000
for i = 1, 80 do
    writer:emit({kind = "fixture", n = i, data = string.rep("chunk", 80)})
    fixtureClock += 1
    writer:tick({phase = "active"})
end
writer:finish({kind = "summary"})
check(#writer.parts > 3 and writer.complete and writer.pendingBytes == 0, "Part rotation failed")
local records = writer.totalRecords
writer:emit({kind = "late"})
check(writer.totalRecords == records, "Records were written after completion")
for _, part in ipairs(writer.parts) do
    check(#fixtureFiles[part.name] == part.bytes and Writer.adler(fixtureFiles[part.name]) == part.adler32, "Writer integrity changed")
end

local function signal()
    local self = {handlers = {}}
    function self:Connect(fn)
        local connection = {Connected = true, fn = fn}
        function connection:Disconnect() self.Connected = false end
        self.handlers[#self.handlers + 1] = connection
        return connection
    end
    function self:Fire(...)
        for _, connection in ipairs(table.clone(self.handlers)) do
            if connection.Connected then connection.fn(...) end
        end
    end
    return self
end
local methods = {}
local function object(className, name, parent, properties)
    local self = properties or {}
    self.ClassName, self.Name, self.Parent = className, name, parent
    self.children, self.attributes, self.properties = {}, self.attributes or {}, {}
    for _, key in ipairs({"AttributeChanged", "Destroying", "DescendantAdded", "DescendantRemoving",
        "CharacterAdded", "CharacterRemoving", "OnTeleport", "Changed", "OnClientEvent"}) do self[key] = signal() end
    setmetatable(self, {__index = function(_, key)
        if key == "Source" then error("Source reads are forbidden") end
        return methods[key]
    end})
    if parent then table.insert(parent.children, self) end
    return self
end
function methods:IsA(name)
    return name == self.ClassName or name == "Instance"
        or name == "BasePart" and self.ClassName == "Part"
        or name == "ValueBase" and ({NumberValue = true, BoolValue = true})[self.ClassName]
        or name == "GuiObject" and ({Frame = true, TextLabel = true})[self.ClassName]
        or name == "LayerCollector" and self.ClassName == "ScreenGui"
end
function methods:GetChildren() return self.children end
function methods:GetAttributes() return self.attributes end
function methods:GetAttribute(name) return self.attributes[name] end
function methods:GetPropertyChangedSignal(name)
    if not self.properties[name] then self.properties[name] = signal() end
    return self.properties[name]
end
function methods:IsDescendantOf(root)
    local node = self.Parent
    while node do if node == root then return true end node = node.Parent end
    return false
end
function methods:GetFullName() return self.Parent and self.Parent:GetFullName() .. "." .. self.Name or self.Name end
function methods:FindFirstChild(name) for _, child in ipairs(self.children) do if child.Name == name then return child end end end
function methods:FindFirstChildOfClass(name) for _, child in ipairs(self.children) do if child:IsA(name) then return child end end end
function methods:GetBoundingBox() return {Position = {X = 0, Y = 0, Z = 0}}, {X = 2, Y = 4, Z = 2} end
function methods:GetState() return "Running" end
local function forbidden() error("Forbidden game mutation or fallback", 2) end
methods.SetAttribute, methods.FireServer, methods.InvokeServer = forbidden, forbidden, forbidden

local function scenario(options)
    options = options or {}
    local clock, scheduled, files, appendCalls = 0, {}, {}, 0
    local function spawn(fn)
        local co = coroutine.create(fn)
        scheduled[#scheduled + 1] = {co = co, at = clock}
    end
    local gameObject = object("DataModel", "game")
    gameObject.GameId, gameObject.PlaceId, gameObject.PlaceVersion = options.wrong_game and 1 or 6739698191, 93978595733734, 11007
    function gameObject:IsLoaded() return true end
    local services = {}
    for _, name in ipairs({"Players", "ReplicatedStorage", "Workspace", "RunService", "HttpService",
        "CollectionService", "UserInputService", "ReplicatedFirst", "StarterPlayer", "StarterGui", "CoreGui"}) do
        services[name] = object(name, name, gameObject)
    end
    function gameObject:GetService(name) return services[name] end
    services.RunService.Heartbeat, services.RunService.RenderStepped = signal(), signal()
    local players = services.Players
    local player = object("Player", "TestUsername", players, {CameraMaxZoomDistance = 128, CameraMinZoomDistance = 0.5})
    players.LocalPlayer = player
    function players:GetPlayers() return {player} end
    players.PlayerAdded, players.PlayerRemoving = signal(), signal()
    local pg = object("PlayerGui", "PlayerGui", player)
    object("PlayerScripts", "PlayerScripts", player)
    local character = object("Model", "TestCharacter", services.Workspace)
    player.Character = character
    object("Humanoid", "Humanoid", character, {Health = 100, WalkSpeed = 17, MoveDirection = {X = 1, Y = 0, Z = 0}})
    object("Part", "HumanoidRootPart", character, {Position = {X = 0, Y = 0, Z = 0}, AssemblyLinearVelocity = {X = 17, Y = 0, Z = 0}})
    services.Workspace.CurrentCamera = object("Camera", "Camera", services.Workspace,
        {FieldOfView = 70, CFrame = {LookVector = {X = 0, Y = 0, Z = -1}}})
    local gui = object("ScreenGui", "SkillCheckPromptGui", pg, {Enabled = true})
    local frame = object("Frame", "PerfectZone", gui, {Visible = false, AbsoluteRotation = 20})
    local label = object("TextLabel", "Grade", frame, {Visible = true, Text = "Perfect"})
    local rep = services.ReplicatedStorage
    rep.attributes = {RankedMode = true, RankedState = "Live"}
    player.attributes = {IsDead = false, HasEscaped = false, RankedMatchId = "match-a", kb_itemtrigger = "MouseButton3"}
    local gen = object("Model", "Generator", services.Workspace, {attributes = {RepairProgress = 12.5}})
    if options.invalid_geometry then
        gen.GetBoundingBox = function() return {Position = {X = 0/0, Y = math.huge, Z = 0}}, {X = 1, Y = 2, Z = -math.huge} end
        gen.attributes.Description = string.char(255)
    end
    local hook = object("Model", "Hook", services.Workspace)
    local trap = object("Model", "BearTrap", services.Workspace)
    local remotes = object("Folder", "Remotes", rep)
    local unknownEvent = object("RemoteEvent", "UnexpectedCheckFeedback", remotes)
    local tagLists = {GeneratorPoint = {gen}, HookPoint = {hook}, BearTrap = {trap}}
    local tags = services.CollectionService
    function tags:GetTags(obj)
        local values = {}
        for name, list in pairs(tagLists) do if table.find(list, obj) then table.insert(values, name) end end
        return values
    end
    function tags:GetAllTags() local result = {} for name in pairs(tagLists) do table.insert(result, name) end return result end
    function tags:GetTagged(name) return tagLists[name] or {} end
    tags.added, tags.removed = {}, {}
    function tags:GetInstanceAddedSignal(name) self.added[name] = self.added[name] or signal() return self.added[name] end
    function tags:GetInstanceRemovedSignal(name) self.removed[name] = self.removed[name] or signal() return self.removed[name] end
    local input = services.UserInputService
    input.InputBegan, input.InputEnded = signal(), signal()
    function input:GetFocusedTextBox() return nil end
    local modules = {}
    local fixture = {string.char(14,1,2,3), string.char(14,1,2,3), string.char(14,2,0,4), string.rep("x",50000)..string.char(0,255)}
    for i, bytes in ipairs(fixture) do modules[i] = object("ModuleScript", "Fixture"..i, rep, {bytes = bytes}) end
    local foreign = object("ModuleScript", "Foreign", services.CoreGui, {bytes = "private"})
    local server = object("Script", "ServerOnly", rep, {bytes = "server", RunContext = "Enum.RunContext.Server"})
    local env = setmetatable({}, {__index = getfenv()})
    env.game, env.getgenv = gameObject, function() return env end
    env.typeof = function(value)
        if type(value) == "table" and value.ClassName then return "Instance" end
        return typeof(value)
    end
    env.os = {clock = function() return clock end, date = function() return "20261202_000000" end}
    env.task = {spawn = spawn, wait = function(dt) return coroutine.yield(dt or 1/60) end}
    env.print, env.warn = function() end, function() end
    env.decompile, env.require, env.getscriptclosure, env.hookfunction = forbidden, forbidden, forbidden, forbidden
    env.getscripts = function() local list = table.clone(modules) table.insert(list, foreign) table.insert(list, server) return list end
    env.getloadedmodules, env.getrunningscripts = nil, nil
    env.getscriptbytecode = function(script)
        check(script ~= foreign and script ~= server, "Exported excluded script")
        return script.bytes
    end
    if options.missing_bytecode then env.getscriptbytecode = false end
    env.writefile = function(p, s)
        if options.no_storage then error("disk unavailable") end
        if options.reject_empty and #s == 0 then error("empty content unsupported") end
        files[p] = s
    end
    env.appendfile = function(p, s)
        appendCalls += 1
        if options.fail_after and appendCalls >= options.fail_after then error("disk full") end
        check(files[p] ~= nil, "Append without create") files[p] ..= s
    end
    function services.HttpService:JSONEncode(v) return json(v) end
    local fn = assert(loadstring(SOURCE))
    setfenv(fn, env)
    local state = fn()
    local function advance(to)
        while clock < to do
            clock = math.min(clock + 0.25, to)
            for _ = 1, 50 do
                local resumed = false
                for _, job in ipairs(scheduled) do
                    if coroutine.status(job.co) ~= "dead" and job.at <= clock then
                        local ok, delay = coroutine.resume(job.co)
                        check(ok, tostring(delay))
                        job.at = clock + (delay or 0)
                        resumed = true
                    end
                end
                if not resumed then break end
            end
            services.RunService.Heartbeat:Fire(0.25)
            services.RunService.RenderStepped:Fire(0.25)
        end
    end
    return {state = state, files = files, advance = advance, player = player, rep = rep,
        character = character, frame = frame, input = input, event = unknownEvent, modules = modules,
        services = services, gen = gen, fn = fn, fixture = fixture}
end

local run = scenario()
check(run.state and run.state.running, "Background collector did not start")
run.advance(10)
check(run.state.skill_frames == 0, "Hidden checks marked active")
check(run.fn() == run.state, "Duplicate execution started another collector")
run.frame.Visible = true
run.advance(11)
check(run.state.skill_frames > 0, "Visible skill check was not captured")
run.frame.AbsoluteRotation = 40
run.advance(12)
run.frame.Visible = false
run.gen.attributes.RepairProgress = 99.5
run.gen.AttributeChanged:Fire("RepairProgress")
run.event.OnClientEvent:Fire("Perfect", 1)
run.input.InputBegan:Fire({UserInputType = {Name = "MouseButton3"}, KeyCode = {Name = "Unknown"}}, false)
check(run.state.trigger_inputs == 1, "Remapped trigger input was missed")
local extra = object("ModuleScript", "LateLoadedCheck", run.rep, {bytes = "late"})
table.insert(run.modules, extra)
run.rep.DescendantAdded:Fire(extra)
local delayed = object("ModuleScript", "DelayedReadable", run.rep, {bytes = ""})
table.insert(run.modules, delayed)
run.rep.DescendantAdded:Fire(delayed)
run.advance(20)
delayed.bytes = "delayed"
run.character.attributes.IsHooked = true
run.advance(145)
check(run.state.running and run.state.phase == "active", "Hook or 2-minute duration ended capture")
run.player.Character = nil
run.advance(160)
check(run.state.running, "Character removal ended capture")
run.player.Character = run.character
run.player.attributes.IsDead = true
run.advance(163)
check(run.state.running, "Terminal flag ended capture without settling")
run.player.attributes.IsDead = false
run.advance(170)
check(run.state.running and run.state.phase == "active", "Transient terminal state was not recovered")
run.rep.attributes.RankedState = "Completed"
run.advance(178)
check(not run.state.running and run.state.reason == "round_completed", "Round completion did not finalize")
check(run.state.scripts_exported == 6 and run.state.programs == 5, "Code integrity/dedup/late discovery/retry counts incorrect")
check(run.state.remote_events == 1 and run.state.coverage.hook and run.state.coverage.trap, "Feedback or world coverage missing")
for _, signalValue in ipairs({run.services.RunService.Heartbeat, run.services.RunService.RenderStepped, run.input.InputBegan}) do
    for _, connection in ipairs(signalValue.handlers) do check(not connection.Connected, "Listener leaked after completion") end
end
local noStorage = scenario({no_storage = true})
check(noStorage.state.phase == "storage_error" and not noStorage.state.running, "Storage startup error left a running lock")
check(noStorage.state.storage_error:find("create part", 1, true), "Missing exact failure stage")
local nonempty = scenario({reject_empty = true})
nonempty.advance(5)
check(nonempty.state.running, "Executor that rejects empty writes cannot start capture")
nonempty.state.stop()
nonempty.advance(6)
local invalid = scenario({invalid_geometry = true})
invalid.advance(10)
check(invalid.state.running and invalid.state.movement_samples > 0 and
    invalid.state.coverage.serialization.nonfinite_numbers > 0 and invalid.state.coverage.serialization.invalid_utf8 > 0,
    "Native-incompatible geometry/text stopped the recorder")
invalid.state.stop()
invalid.advance(11)
local full = scenario({fail_after = 3})
full.advance(20)
check(full.state.phase == "storage_error" and not full.state.running, "Disk failure was silent")
check(scenario({wrong_game = true}).state == nil, "Game guard failed")
local missing = scenario({missing_bytecode = true})
missing.advance(3)
check(missing.state.running and missing.state.missing.bytecode_api and missing.state.movement_samples > 0,
    "Missing bytecode API prevented observation or was not reported")
missing.state.stop()
missing.advance(4)
check(not missing.state.running and missing.state.reason == "manual_stop", "Manual recovery stop failed")
print("PASS: lifecycle across one hour; stable final flags; downed/hooked/replaced characters; complete/background capture;")
print("      rotating integrity-checked files, checkpoints, binary dedup/collisions, late scripts, skill GUI, hooks/traps,")
print("      remapped inputs, replicated events, excluded code, no forbidden calls, duplicate load and storage failures.")
print("EXPORT\t" .. json({writer = fixtureFiles, runtime = run.files, prefix = run.state.prefix}))

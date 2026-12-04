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

-- Actual writer bytes, rotation, checksums, checkpoints and post-finalization lock.
local fixtureFiles, fixtureClock = {}, 0
local io = {encode = json, write = function(p, s) fixtureFiles[p] = s end,
    append = function(p, s) fixtureFiles[p] = fixtureFiles[p] .. s end}
local writer = Writer.new(io, "INK_CAPTURE_v1_1_20261204_000000_123456_s000001", {kind = "header"}, function() return fixtureClock end)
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
        "CharacterAdded", "CharacterRemoving", "OnTeleport", "Changed", "OnClientEvent", "AnimationPlayed",
        "Played", "Ended", "Stopped", "Equipped", "Unequipped", "Activated", "Deactivated"}) do self[key] = signal() end
    setmetatable(self, {__index = function(_, key)
        if key == "Source" then error("Source reads are forbidden") end
        if key == "Text" and className ~= "TextLabel" then error("Text is not a valid member of " .. className) end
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
    local clock, scheduled, files, appendCalls, queued = 0, {}, options.files or {}, 0, {}
    local function spawn(fn)
        local co = coroutine.create(fn)
        scheduled[#scheduled + 1] = {co = co, at = clock}
    end
    local gameObject = object("DataModel", "game")
    gameObject.GameId, gameObject.PlaceId, gameObject.PlaceVersion = options.wrong_game and 1 or 7008097940, 99567941238278, 11007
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
    local gui = object("ScreenGui", "MingleQTE", pg, {Enabled = true})
    local frame = object("Frame", "TimingRing", gui, {Visible = false, AbsoluteRotation = 20})
    local label = object("TextLabel", "KeyPrompt", frame, {Visible = true, Text = "F"})
    local rep = services.ReplicatedStorage
    rep.attributes = {RankedMode = true, RankedState = "Live"}
    player.attributes = {IsDead = false, HasEscaped = false, RankedMatchId = "match-a", kb_itemtrigger = "MouseButton3"}
    local gen = object("Model", "GlassBridge", services.Workspace, {attributes = {RepairProgress = 12.5}})
    if options.invalid_geometry then
        gen.GetBoundingBox = function() return {Position = {X = 0/0, Y = math.huge, Z = 0}}, {X = 1, Y = 2, Z = -math.huge} end
        gen.attributes.Description = string.char(255)
    end
    local hook = object("Model", "MingleDoor", services.Workspace)
    local trap = object("Model", "Key", services.Workspace)
    local remotes = object("Folder", "Remotes", rep)
    local unknownEvent = object("RemoteEvent", "UnexpectedCheckFeedback", remotes)
    local tagLists = {GlassBridge = {gen}, MingleDoor = {hook}, Key = {trap}}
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
        if type(value) == "table" and value.capture_fixture_type then return value.capture_fixture_type end
        if type(value) == "table" and value.ClassName then return "Instance" end
        return typeof(value)
    end
    env.os = {clock = function() return clock end, date = function() return "20261202_000000" end}
    env.task = {spawn = spawn, wait = function(dt) return coroutine.yield(dt or 1/60) end}
    env.print, env.warn = function() end, function() end
    env.queue_on_teleport = function(code)
        if options.queue_failure then error("queue failed") end
        queued[#queued + 1] = code
    end
    if options.no_queue then env.queue_on_teleport = false end
    env.isfile = function(path) return files[path] ~= nil end
    env.readfile = function(path) check(files[path] ~= nil, "Missing local file") return files[path] end
    env.VEXED_INK_CHAIN = options.chain
    env.loadstring = function(source) local f = assert(loadstring(source)) setfenv(f, env) return f end
    gameObject.HttpGet = forbidden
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
    local state
    if options.resume_code then
        env.loadstring(options.resume_code)()
        state = env.VEXED_INK_CAPTURE
    else state = fn() end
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
        services = services, gen = gen, fn = fn, fixture = fixture, env = env, queued = queued, gui = gui, label = label, pg = pg,
        jump = function(t) clock=t services.RunService.Heartbeat:Fire(0.25) end}
end

local run = scenario()
check(run.state and run.state.running and run.state.teleport_queued, "Background collector/resume did not start")
check(#run.queued == 1, "Teleport queue missing or duplicated")
run.advance(10)
check(run.state.skill_frames == 0, "Hidden checks marked active")
check(run.fn() == run.state and #run.queued == 1, "Duplicate execution started another collector")
run.frame.Visible = true
run.advance(11)
check(run.state.skill_frames > 0, "Visible QTE was not captured")
run.label.Text = "R"
run.label:GetPropertyChangedSignal("Text"):Fire()
run.frame.AbsoluteRotation = 40
run.input.InputBegan:Fire({UserInputType = {Name = "Keyboard"}, KeyCode = {Name = "F"}}, true)
run.input.InputEnded:Fire({UserInputType = {Name = "Keyboard"}, KeyCode = {Name = "F"}}, true)
check(run.state.trigger_inputs == 2, "Processed QTE input must be retained")
run.advance(12)
run.gui.Enabled = false
local framesBefore = run.state.skill_frames
run.advance(13)
check(run.state.skill_frames == framesBefore, "Disabled ancestor was ignored")
run.input.InputBegan:Fire({UserInputType = {Name = "Keyboard"}, KeyCode = {Name = "F"}}, false)
check(run.state.trigger_inputs == 2, "Irrelevant typing outside QTE recorded")
run.gui.Enabled = true
run.frame.Visible = false
run.gen.attributes.RepairProgress = 99.5
run.gen.AttributeChanged:Fire("RepairProgress")
run.event.OnClientEvent:Fire("Perfect", 1)
local general = object("NumberValue", "UnrecognizedNewMechanic", run.rep, {Value = 2})
run.rep.DescendantAdded:Fire(general)
general.Value = 3
general.Changed:Fire(3)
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
check(run.state.running and run.state.phase == "recording", "A 2-minute cutoff ended recording")
run.player.Character = nil
run.advance(160)
check(run.state.running, "Character removal ended recording")
run.player.Character = run.character
run.player.attributes.IsDead = true
run.rep.attributes.RankedState = "Completed"
run.advance(178)
check(run.state.running, "Death/foreign stale round flags ended session")
check(run.state.scripts_exported == 6 and run.state.programs == 5, "Code integrity/dedup/late discovery/retry counts incorrect")
check(run.state.remote_events == 1 and run.state.coverage.glass and run.state.coverage.mingle, "Feedback or world coverage missing")
run.player.OnTeleport:Fire("Enum.TeleportState.Started")
run.player.OnTeleport:Fire("Enum.TeleportState.Failed")
run.advance(180)
check(run.state.running, "Failed teleport stopped recording")
check(run.state.checkpoint(), "Explicit checkpoint failed")
local resumedQueued = scenario({resume_code = run.queued[1], files = table.clone(run.files)})
check(resumedQueued.state.session_id == run.state.session_id and resumedQueued.state.segment == 2 and #resumedQueued.queued == 1,
    "Actual queued local loader failed to resume in a fresh environment")
resumedQueued.state.stop() resumedQueued.advance(1)
run.jump(7200)
check(run.state.running, "Two-hour clock progression stopped recording")
run.state.stop()
run.advance(7201)
check(not run.state.running and run.state.reason == "manual_stop", "Explicit stop failed")
local stoppedState = run.env.VEXED_INK_CAPTURE
assert(run.env.loadstring(run.queued[1]))()
check(run.env.VEXED_INK_CAPTURE == stoppedState, "Queued loader ignored persisted stop marker")
for _, sig in ipairs({run.services.RunService.Heartbeat, run.services.RunService.RenderStepped, run.input.InputBegan}) do
    for _, connection in ipairs(sig.handlers) do check(not connection.Connected, "Listener leaked after stop") end
end
local noStorage = scenario({no_storage = true})
check(noStorage.state.phase == "storage_error" and not noStorage.state.running, "Storage startup error left a running lock")
check(noStorage.state.storage_error:find("create part", 1, true), "Missing exact failure stage")
local nonempty = scenario({reject_empty = true})
nonempty.advance(5)
check(nonempty.state.running, "Executor rejecting empty writes cannot start capture")
nonempty.state.stop() nonempty.advance(6)
local invalid = scenario({invalid_geometry = true})
invalid.advance(10)
check(invalid.state.running and invalid.state.movement_samples > 0 and
    invalid.state.coverage.serialization.nonfinite_numbers > 0 and invalid.state.coverage.serialization.invalid_utf8 > 0,
    "Native-incompatible geometry/text stopped recording")
invalid.state.stop() invalid.advance(11)
local full = scenario({fail_after = 3})
full.advance(20)
check(full.state.phase == "storage_error" and not full.state.running, "Disk failure was silent")
check(scenario({wrong_game = true}).state == nil, "Ink-only guard failed")
local missing = scenario({missing_bytecode = true, no_queue = true})
missing.advance(3)
check(missing.state.running and missing.state.missing.bytecode_api and missing.state.missing.teleport_queue and missing.state.movement_samples > 0,
    "Missing optional APIs prevented observation or were unreported")
missing.state.stop() missing.advance(4)
local failQueue = scenario({queue_failure = true})
check(failQueue.state.running and failQueue.state.missing.teleport_queue, "Queue failure stopped capture")
failQueue.state.stop() failQueue.advance(1)
local resumed = scenario({chain = {id = run.state.session_id, segment = 1}})
check(resumed.state.session_id == run.state.session_id and resumed.state.segment == 2 and resumed.state.prefix ~= run.state.prefix,
    "Teleport segment chain identity or filenames invalid")
resumed.advance(3)
resumed.state.stop() resumed.advance(4)
local renamed = scenario()
renamed.gui.Name = "HUD"
renamed.frame.Name = "Container"
renamed.frame.Visible = true
object("Frame", "ShrinkingRing", renamed.frame, {Visible = true})
renamed.advance(5)
check(renamed.state.skill_frames > 0, "Renamed prompt/key fallback was missed")
renamed.state.stop() renamed.advance(6)
local focused = scenario()
focused.frame.Visible = true focused.advance(2)
function focused.input:GetFocusedTextBox() return true end
focused.input.InputBegan:Fire({UserInputType = {Name = "Keyboard"}, KeyCode = {Name = "F"}}, false)
check(focused.state.trigger_inputs == 0, "Focused textbox input was recorded")
focused.state.stop() focused.advance(3)
local ordinary = scenario()
ordinary.gui.Name = "HUD"
ordinary.frame.Name = "AbilityButton"
ordinary.frame.Visible = true
ordinary.advance(5)
check(ordinary.state.skill_frames == 0 and ordinary.state.scripts_exported > 0, "Ordinary ability key was mistaken for a QTE")
ordinary.state.stop() ordinary.advance(6)
local gradient = scenario()
local point = setmetatable({Time=0,Value={capture_fixture_type="Color3",R=1,G=0,B=0}}, {
    __index=function(_,key) if key=="Envelope" then error("Envelope is not a valid member of ColorSequenceKeypoint") end end})
local colour = {capture_fixture_type="ColorSequence",Keypoints={point}}
local number = {capture_fixture_type="NumberSequence",Keypoints={{Time=0,Value=0.5,Envelope=0.1}}}
local effect = object("UIGradient", "Gradient", gradient.frame, {Color=colour,Transparency=number})
gradient.frame.Visible = true
gradient.player.DescendantAdded:Fire(effect)
gradient.advance(8)
check(gradient.state.skill_frames > 0 and not gradient.state.errors.skill_gui and not gradient.state.errors.new_game_object,
    "Real ColorSequence or unsupported GUI properties broke recording")
gradient.state.stop() gradient.advance(9)
print("PASS: Ink-only guard; duplicate load; queued continuation and stop marker; failed teleports; late scripts and bytecode retries;")
print("      QTE geometry and processed inputs; hidden ancestors; renamed-key fallback; textbox exclusion; listener cleanup;")
print("      empty-write compatibility; explicit disk/queue errors; invalid JSON normalization; segment IDs; binary dedup/collisions.")
print("EXPORT\t" .. json({writer = fixtureFiles, runtime = run.files, prefix = run.state.prefix}))

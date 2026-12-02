-- SOURCE and EXPECTED are supplied by run_collector_tests.py.
local function check(value, detail)
    if not value then error(detail, 2) end
end
local methods = {}
local function object(class, name, parent, properties)
    local value = properties or {}
    value.ClassName, value.Name, value.Parent = class, name, parent
    value.children = {}
    setmetatable(value, {__index = function(_, key)
        if key == "Source" then error("Source access is forbidden in this test") end
        return methods[key]
    end})
    if parent then table.insert(parent.children, value) end
    return value
end
function methods:IsA(class)
    return self.ClassName == class or (class == "BasePart" and self.ClassName == "Part")
end
function methods:GetChildren() return self.children end
function methods:GetDescendants()
    local found = {}
    local function visit(node)
        for _, child in ipairs(node.children) do table.insert(found, child) visit(child) end
    end
    visit(self)
    return found
end
function methods:IsDescendantOf(ancestor)
    local node = self.Parent
    while node do if node == ancestor then return true end node = node.Parent end
    return false
end
function methods:GetFullName()
    return self.Parent and (self.Parent:GetFullName() .. "." .. self.Name) or self.Name
end
function methods:GetAttributes() return self.attrs or {} end
function methods:GetState() return "Running" end
function methods:FindFirstChild(name)
    for _, child in ipairs(self.children) do if child.Name == name then return child end end
end
function methods:FindFirstChildOfClass(class)
    for _, child in ipairs(self.children) do if child:IsA(class) then return child end end
end

local fixtureBytes = {
    string.char(14, 1, 2, 3), string.char(14, 1, 2, 3),
    string.char(14, 2, 0, 4), "", "a", "ab", "abc",
    string.rep("x", 50000) .. string.char(0, 255), false, "client",
}
for i = 0, 255 do fixtureBytes[4] = fixtureBytes[4] .. string.char(i) end

local function scenario(options)
    options = options or {}
    local records, files, calls, logs = {}, {}, {}, {}
    local clock = 0
    local gameObject = object("DataModel", "game")
    gameObject.GameId = options.wrong_game and 1 or 6739698191
    gameObject.PlaceId, gameObject.PlaceVersion = 93978595733734, 123
    if options.wrong_game then gameObject.PlaceId = 1 end
    function gameObject:IsLoaded() return true end
    local services = {}
    for _, name in ipairs({"Players", "HttpService", "Workspace", "Teams", "ReplicatedStorage",
        "ReplicatedFirst", "StarterPlayer", "StarterGui", "CoreGui"}) do
        services[name] = object(name, name, gameObject)
    end
    function gameObject:GetService(name) return services[name] end
    local color = {R = 0.2, G = 0.4, B = 0.8}
    local team = object("Team", "Police", services.Teams, {TeamColor = {Color = color}})
    function services.Teams:GetTeams() return {team} end
    local localPlayer = object("Player", "CollectorTest", services.Players, {
        DisplayName = "CollectorTest", Team = team, TeamColor = {Color = color}, Neutral = false,
        CameraMaxZoomDistance = math.huge, CameraMinZoomDistance = 0.5, CameraMode = "Classic"})
    services.Players.LocalPlayer = localPlayer
    function services.Players:GetPlayers() return {localPlayer} end
    object("PlayerScripts", "PlayerScripts", localPlayer)
    object("PlayerGui", "PlayerGui", localPlayer)
    local character = object("Model", "CollectorTest", services.Workspace, {ModelStreamingMode = "Atomic"})
    localPlayer.Character = character
    local rootPart = object("Part", "HumanoidRootPart", character, {
        Position = {X = 0, Y = 0, Z = 0}, AssemblyLinearVelocity = {X = 10, Y = 0, Z = 0}})
    local humanoid = object("Humanoid", "Humanoid", character, {
        WalkSpeed = 16.48, Health = 100, MoveDirection = {X = 1, Y = 0, Z = 0},
        FloorMaterial = "Ground", RootPart = rootPart, Sit = false, PlatformStand = false})
    localPlayer.attrs = {Haste = 0.03, IsSprinting = false, Unrelated = "excluded"}
    object("BoolValue", "SprintEnabled", localPlayer, {Value = false})
    object("Part", "Head", character, {Size = {X = 2, Y = 1, Z = 1}, Transparency = 0})
    object("BillboardGui", "Name", character, {AlwaysOnTop = true, MaxDistance = math.huge})
    services.Workspace.CurrentCamera = object("Camera", "Camera", services.Workspace,
        {CameraType = "Custom", CameraSubject = character, FieldOfView = 70})
    local scripts = {}
    for i, bytes in ipairs(fixtureBytes) do
        scripts[i] = object(i == 10 and "Script" or "ModuleScript", "CameraFixture" .. i,
            services.ReplicatedStorage, {bytes = bytes, RunContext = "Enum.RunContext.Client"})
    end
    local foreign = object("ModuleScript", "ExcludedExecutorScript", services.CoreGui, {bytes = "private"})
    local server = object("Script", "ExcludedServerScript", services.ReplicatedStorage,
        {bytes = "server", RunContext = "Enum.RunContext.Server"})
    local env = setmetatable({}, {__index = getfenv()})
    local function forbidden() error("Forbidden fallback was called", 2) end
    env.decompile, env.require, env.getscriptclosure, env.hookfunction = forbidden, forbidden, forbidden, forbidden
    env.game = gameObject
    env.getgenv = function() return env end
    env.typeof = function(value)
        return type(value) == "table" and value.ClassName and "Instance" or typeof(value)
    end
    env.os = {clock = function() return clock end, date = function() return "20261130_120000" end}
    env.task = {wait = function(dt)
        local delta = options.yield_time or dt or 0.001
        clock = clock + delta
        rootPart.Position = {X = rootPart.Position.X + 10 * delta, Y = 0, Z = 0}
        if options.late_module and clock >= 25 and not options.added then
            options.added = true
            table.insert(scripts, object("ModuleScript", "LateHaste", services.ReplicatedStorage, {bytes = "late"}))
        end
        if options.respawn and clock >= 45 and not options.respawned then
            options.respawned = true
            character = object("Model", "Replacement", services.Workspace)
            localPlayer.Character = character
            rootPart = object("Part", "HumanoidRootPart", character, {
                Position = {X = 10000, Y = 0, Z = 0}, AssemblyLinearVelocity = {X = 10, Y = 0, Z = 0}})
            humanoid = object("Humanoid", "Humanoid", character, {
                WalkSpeed = 20.6, Health = 100, MoveDirection = {X = 1, Y = 0, Z = 0},
                FloorMaterial = "Ground", RootPart = rootPart, Sit = false, PlatformStand = false})
        end
    end}
    env.print = function(value) table.insert(logs, value) end
    env.warn = env.print
    env.getscripts = function()
        if options.inventory_error then error("inventory unavailable") end
        local result = table.clone(scripts)
        table.insert(result, scripts[1]) table.insert(result, foreign) table.insert(result, server)
        return result
    end
    env.getloadedmodules, env.getrunningscripts = nil, nil
    env.getscriptbytecode = function(script)
        calls[script] = (calls[script] or 0) + 1
        if options.slow_api then clock = clock + 120 end
        if script.bytes == false then error("bytecode not readable") end
        return script.bytes
    end
    if options.missing_api then env.getscriptbytecode = false end
    env.writefile = function(path, contents)
        if options.storage_error then error("disk unavailable") end
        files[path] = contents
    end
    env.appendfile = function(path, contents)
        if options.storage_error then error("disk unavailable") end
        check(files[path] ~= nil, "Cannot append before creating header")
        files[path] = files[path] .. contents
    end
    function services.HttpService:JSONEncode(value)
        table.insert(records, value)
        return "record:" .. #records
    end
    local execute = assert(loadstring(SOURCE))
    setfenv(execute, env)
    local state = execute()
    return {env = env, state = state, records = records, scripts = scripts,
        calls = calls, files = files, logs = logs, execute = execute, foreign = foreign, server = server}
end

local happy = scenario()
check(happy.state.phase == "finished" and not happy.state.running, "Normal capture did not finish")
check(happy.state.candidates == 10 and happy.state.exported == 9, "Incorrect script counts")
check(happy.state.unique_programs == 8 and happy.state.failures == 1, "Deduplication or failure handling")
check(happy.state.samples >= 145 and happy.state.samples <= 185, "Movement sampler did not cover 90 seconds")
check(happy.state.discovery_passes >= 4, "Late script rescans missing")
local samples, hasFalseValue = {}, false
for _, record in ipairs(happy.records) do
    if record.kind == "movement_sample" then
        table.insert(samples, record)
        check(record.walk_speed == 16.48, "WalkSpeed metadata lost precision")
        check(record.player_attributes.IsSprinting == false, "False attribute was omitted")
        check(record.player_attributes.Unrelated == nil, "Unrelated attribute captured")
        check(record.sitting == false and record.platform_stand == false, "False properties lost")
        check(record.horizontal_velocity == 10, "Velocity magnitude incorrect")
        if record.measured_horizontal_speed then
            check(math.abs(record.measured_horizontal_speed - 10) < 0.00001, "Measured movement incorrect")
        end
        for _, item in ipairs(record.local_values) do
            if item.path:match("SprintEnabled$") and item.value == false then hasFalseValue = true end
        end
    end
end
check(samples[1].measured_horizontal_speed == nil and hasFalseValue, "Initial delta or false ValueBase incorrect")
check(not happy.calls[happy.foreign] and not happy.calls[happy.server], "Captured excluded scripts")
for _, count in pairs(happy.calls) do check(count == 1, "Script getter called repeatedly") end
local programs, scriptRecords = {}, {}
for _, record in ipairs(happy.records) do
    if record.kind == "program" then programs[record.id] = record end
    if record.kind == "script" then scriptRecords[record.path:match("CameraFixture(%d+)$")] = record end
    
end
for i, expected in pairs(EXPECTED) do
    local scriptRecord = scriptRecords[tostring(i)]
    check(scriptRecord and scriptRecord.program_id, "Missing script export " .. i)
    local program = programs[scriptRecord.program_id]
    check(program.data == expected.base64, "Base64 bytes changed for fixture " .. i)
    check(program.adler32 == expected.adler32, "Checksum mismatch for fixture " .. i)
    check(program.byte_length == expected.bytes, "Byte length mismatch")
end
check(scriptRecords["1"].program_id == scriptRecords["2"].program_id, "Duplicate not reused")
check(scriptRecords["1"].program_id ~= scriptRecords["3"].program_id, "Adler collision lost a program")
happy.state.running = true
local recordCount = #happy.records
check(happy.execute() == happy.state and #happy.records == recordCount, "Concurrent run not rejected")
happy.state.running = false
check(scenario({wrong_game = true}).state == nil, "Wrong game guard failed")
check(scenario({missing_api = true}).state == nil, "Missing getter did not stop")
local storage = scenario({storage_error = true})
check(storage.state.phase == "failed_partial" and not storage.state.running, "Storage failure left a running lock")
local partial = scenario({slow_api = true})
check(partial.state.phase == "bounded_partial" and partial.state.processed == 1,
    "Budget did not retain a partial capture after a slow API call")
check(scenario({inventory_error = true}).state.exported == 9, "Discovery fallback lost modules")
local late = scenario({late_module = true, respawn = true})
check(late.state.candidates == 11 and late.state.exported == 10, "Missed a late-loaded module")
local sawRespawn = false
for _, record in ipairs(late.records) do
    if record.kind == "movement_sample" and record.character and record.character:match("Replacement$") then
        if not sawRespawn then
            check(record.measured_horizontal_speed == nil, "Respawn was counted as a speed spike")
            sawRespawn = true
        end
        check(record.walk_speed == 20.6, "Respawn humanoid was not followed")
    end
end
check(sawRespawn, "No respawn samples captured")
print("PASS: 90-second movement sampling, false attributes and values, late-loaded code, respawn delta reset;")
print("      exact binary and Base64, padding, large chunks, checksum collisions, duplicate programs,")
print("      excluded roots/server scripts, inaccessible code, wrong game, missing API, storage failures,")
print("      repeated execution, cooperative time budget, metadata normalisation and inventory fallback.")

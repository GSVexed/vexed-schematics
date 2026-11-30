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
    gameObject.GameId = options.wrong_game and 1 or 245662005
    gameObject.PlaceId, gameObject.PlaceVersion = 606849621, 123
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
    object("Humanoid", "Humanoid", character, {RigType = "R15", NameDisplayDistance = 100})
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
    env.task = {wait = function() clock = clock + (options.yield_time or 0.001) end}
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
        if options.slow_api then clock = clock + 60 end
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
check(not happy.calls[happy.foreign] and not happy.calls[happy.server], "Captured excluded scripts")
for _, count in pairs(happy.calls) do check(count == 1, "Script getter called repeatedly") end
local programs, scriptRecords = {}, {}
for _, record in ipairs(happy.records) do
    if record.kind == "program" then programs[record.id] = record end
    if record.kind == "script" then scriptRecords[record.path:match("CameraFixture(%d+)$")] = record end
    if record.kind == "visual_metadata" then
        check(record.data.camera.max_zoom == "infinity", "Non-finite metadata not normalised")
    end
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
print("PASS: exact binary and Base64, padding, large chunks, checksum collisions, duplicate programs,")
print("      excluded roots/server scripts, inaccessible code, wrong game, missing API, storage failures,")
print("      repeated execution, cooperative time budget, metadata normalisation and inventory fallback.")

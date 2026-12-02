-- Violence District collector v1.0.0. Manual execution, client reads only.
-- Saves exact bytecode for offline analysis and observes local movement for 90s.
-- No decompiler, Source reads, game module execution, hooks or gameplay writes.

if game.GameId ~= 6739698191 and game.PlaceId ~= 93978595733734 then
    warn("[VD CAPTURE] Join Violence District before running this collector.")
    return
end
if not game:IsLoaded() then game.Loaded:Wait() end

local Players = game:GetService("Players")
local Http = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")
local player = Players.LocalPlayer
if not player then warn("[VD CAPTURE] Local player is not ready.") return end
local env = type(getgenv) == "function" and getgenv() or _G
local function api(name, fallback)
    return type(env[name]) == "function" and env[name] or (type(fallback) == "function" and fallback or nil)
end
local bytecode = api("getscriptbytecode", getscriptbytecode)
local write = api("writefile", writefile)
local append = api("appendfile", appendfile)
if not bytecode or not write or not append then
    warn("[VD CAPTURE] Needs getscriptbytecode, writefile and appendfile. Nothing collected.")
    return
end
local previous = env.VEXED_VD_CAPTURE
if type(previous) == "table" and previous.running then
    warn("[VD CAPTURE] Already collecting; wait for the completion notification.")
    return previous
end

local started = os.clock()
local limits = {seconds = 90, discovery_seconds = 6, nodes = 25000, scripts = 2000,
    program_bytes = 2 * 1024 * 1024, total_bytes = 24 * 1024 * 1024,
    sample_interval = 0.5, samples = 200, values = 256}
local runId = os.date("!%Y%m%d_%H%M%S") .. "_" .. tostring(math.random(100000, 999999))
local output = "VD_CAPTURE_v" .. tostring(game.PlaceVersion) .. "_" .. runId .. ".jsonl"
local state = {running = true, stop = false, phase = "starting", output_file = output,
    candidates = 0, processed = 0, exported = 0, unique_programs = 0,
    failures = 0, bytecode_bytes = 0, nodes_visited = 0, samples = 0,
    discovery_partial = false, value_count = 0, discovery_passes = 0}
env.VEXED_VD_CAPTURE = state
local function elapsed() return math.floor((os.clock() - started) * 100) / 100 end
local function short(value) return string.sub(tostring(value), 1, 240) end
local function read(object, property)
    if not object then return nil end
    local ok, value = pcall(function() return object[property] end)
    if ok then return value end
    return nil
end
local function pathOf(object)
    if not object then return nil end
    local ok, path = pcall(function() return object:GetFullName() end)
    return ok and string.sub(path, 1, 1024) or nil
end
local keywords = {"haste", "speed", "sprint", "movement", "modifier", "stamina", "slow",
    "buff", "exhaust", "surviv", "killer", "round", "chase", "effect", "status", "velocity"}
local function relevant(name)
    local lower = string.lower(name or "")
    for _, key in ipairs(keywords) do
        if string.find(lower, key, 1, true) then return true end
    end
    return false
end
local function scalar(value)
    local kind = type(value)
    if kind == "number" then
        if value ~= value then return "nan" end
        if value == math.huge then return "infinity" end
        if value == -math.huge then return "-infinity" end
        return value
    end
    if kind == "boolean" then return value end
    if kind == "string" then return string.sub(value, 1, 256) end
    return nil
end
local function safe(value)
    if type(value) ~= "table" then
        if type(value) == "number" then return scalar(value) end
        return value
    end
    local result = {}
    for key, item in pairs(value) do result[key] = safe(item) end
    return result
end
local function attributes(object)
    if not object then return {} end
    local ok, values = pcall(function() return object:GetAttributes() end)
    if not ok then return {} end
    local result, count = {}, 0
    for key, value in pairs(values) do
        if relevant(key) and count < 64 then
            local converted = scalar(value)
            if converted ~= nil then result[key], count = converted, count + 1 end
        end
    end
    return result
end
local function record(value) append(output, Http:JSONEncode(safe(value)) .. "\n") end
local function notify(text)
    print("[VD CAPTURE] " .. text)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {
            Title = "Violence District capture", Text = text, Duration = 8})
    end)
end

-- Encode all binary strings losslessly, including zero bytes and new formats.
local alphabet, chars = {}, "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
for i = 1, 64 do alphabet[i] = string.sub(chars, i, i) end
local function encode64(bytes)
    local chunks, block = {}, {}
    for at = 1, #bytes, 3 do
        local a, b, c = string.byte(bytes, at, at + 2)
        local n = a * 65536 + (b or 0) * 256 + (c or 0)
        block[#block + 1] = alphabet[math.floor(n / 262144) + 1]
            .. alphabet[math.floor(n / 4096) % 64 + 1]
            .. (b and alphabet[math.floor(n / 64) % 64 + 1] or "=")
            .. (c and alphabet[n % 64 + 1] or "=")
        if #block == 2048 then
            chunks[#chunks + 1], block = table.concat(block), {}
            task.wait()
        end
    end
    if #block > 0 then chunks[#chunks + 1] = table.concat(block) end
    return table.concat(chunks)
end
local function adler32(bytes)
    local a, b = 1, 0
    for first = 1, #bytes, 4096 do
        for i = first, math.min(first + 4095, #bytes) do
            a = a + string.byte(bytes, i)
            b = b + a
        end
        a, b = a % 65521, b % 65521
        if first % 65536 == 1 and first > 1 then task.wait() end
    end
    return b * 65536 + a
end

local watched, watchedSet = {}, {}
local lastSample, lastPosition, lastAt, lastCharacter = -math.huge, nil, nil, nil
local function sample()
    if os.clock() - lastSample < limits.sample_interval or state.samples >= limits.samples then return end
    lastSample = os.clock()
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if not root and humanoid then root = read(humanoid, "RootPart") end
    local position, velocity = read(root, "Position"), read(root, "AssemblyLinearVelocity")
    local direction = read(humanoid, "MoveDirection")
    local measured, interval
    if character == lastCharacter and position and lastPosition and lastAt then
        interval = os.clock() - lastAt
        local dx, dz = position.X - lastPosition.X, position.Z - lastPosition.Z
        if interval > 0 then measured = math.sqrt(dx * dx + dz * dz) / interval end
    end
    lastPosition, lastAt, lastCharacter = position, os.clock(), character
    local localValues = {}
    for _, item in ipairs(watched) do
        if item.object.Parent then
            local value = scalar(read(item.object, "Value"))
            if value ~= nil then localValues[#localValues + 1] = {path = item.path, value = value} end
        end
    end
    local humanoidState
    if humanoid then
        local ok, value = pcall(function() return humanoid:GetState() end)
        if ok then humanoidState = tostring(value) end
    end
    state.samples = state.samples + 1
    record({kind = "movement_sample", t = elapsed(), character_present = character ~= nil,
        character = pathOf(character), humanoid_state = humanoidState,
        walk_speed = read(humanoid, "WalkSpeed"), health = read(humanoid, "Health"),
        floor_material = humanoid and tostring(read(humanoid, "FloorMaterial")),
        sitting = read(humanoid, "Sit"), platform_stand = read(humanoid, "PlatformStand"),
        move_magnitude = direction and math.sqrt(direction.X ^ 2 + direction.Z ^ 2),
        horizontal_velocity = velocity and math.sqrt(velocity.X ^ 2 + velocity.Z ^ 2),
        vertical_velocity = velocity and velocity.Y,
        measured_horizontal_speed = measured, measured_interval = interval,
        player_attributes = attributes(player), character_attributes = attributes(character),
        humanoid_attributes = attributes(humanoid), workspace_attributes = attributes(Workspace),
        local_values = localValues})
end

local inventoryApis = {
    {name = "getscripts", fn = api("getscripts", getscripts)},
    {name = "getloadedmodules", fn = api("getloadedmodules", getloadedmodules)},
    {name = "getrunningscripts", fn = api("getrunningscripts", getrunningscripts)},
}
local seen, scripts, programs, metadataSeen = {}, {}, {}, {}
local function rootsNow()
    local result = {}
    local function add(object, label)
        if object then result[#result + 1] = {object = object, label = label} end
    end
    add(player:FindFirstChildOfClass("PlayerScripts"), "LocalPlayer.PlayerScripts")
    add(game:GetService("ReplicatedStorage"), "ReplicatedStorage")
    add(game:GetService("ReplicatedFirst"), "ReplicatedFirst")
    add(game:GetService("StarterPlayer"), "StarterPlayer")
    add(game:GetService("StarterGui"), "StarterGui")
    add(player:FindFirstChildOfClass("PlayerGui"), "LocalPlayer.PlayerGui")
    add(player:FindFirstChildOfClass("Backpack"), "LocalPlayer.Backpack")
    add(player.Character, "LocalPlayer.Character")
    add(player, "LocalPlayer")
    add(Workspace, "Workspace")
    return result
end
local function discover()
    state.discovery_passes = state.discovery_passes + 1
    local since, nodes = os.clock(), 0
    local roots = rootsNow()
    local function expired()
        return state.stop or os.clock() - started >= limits.seconds
            or os.clock() - since >= limits.discovery_seconds
            or nodes >= limits.nodes or #scripts >= limits.scripts
    end
    local function inspect(object)
        if typeof(object) ~= "Instance" then return end
        local eligible = object:IsA("LocalScript") or object:IsA("ModuleScript")
            or (object:IsA("Script") and tostring(read(object, "RunContext")) == "Enum.RunContext.Client")
        if eligible and not seen[object] and #scripts < limits.scripts then
            for _, item in ipairs(roots) do
                if object:IsDescendantOf(item.object) then
                    seen[object] = true
                    local path = pathOf(object) or object.Name
                    local priority = relevant(path) and 10 or 0
                    if item.label == "LocalPlayer.PlayerScripts" or item.label == "LocalPlayer.Character" then
                        priority = priority + 5
                    end
                    scripts[#scripts + 1] = {instance = object, path = path,
                        class = object.ClassName, root = item.label, priority = priority}
                    break
                end
            end
        end
        if not metadataSeen[object] and relevant(object.Name) and state.value_count < limits.values then
            metadataSeen[object] = true
            local path = pathOf(object)
            local isValue = object:IsA("NumberValue") or object:IsA("IntValue")
                or object:IsA("BoolValue") or object:IsA("StringValue")
            local value
            if isValue then value = scalar(read(object, "Value")) end
            record({kind = "movement_metadata", path = path, class = object.ClassName,
                attributes = attributes(object), value = value})
            state.value_count = state.value_count + 1
            local inLocal = object:IsDescendantOf(player)
                or (player.Character and object:IsDescendantOf(player.Character))
            if isValue and inLocal and not watchedSet[object] then
                watchedSet[object] = true
                watched[#watched + 1] = {object = object, path = path}
            end
        end
    end
    for _, item in ipairs(inventoryApis) do
        if expired() then break end
        if item.fn then
            local ok, objects = pcall(item.fn)
            if ok and type(objects) == "table" then
                for index, object in ipairs(objects) do
                    -- Restrict API inventory results to replicated game roots before inspecting.
                    if typeof(object) == "Instance" then
                        for _, root in ipairs(roots) do
                            if object:IsDescendantOf(root.object) then inspect(object) break end
                        end
                    end
                    if index % 150 == 0 then sample() task.wait() end
                    if expired() then break end
                end
            else record({kind = "inventory_error", api = item.name, detail = short(objects)}) end
        end
    end
    local walked = {}
    for _, item in ipairs(roots) do
        local queue, cursor = {item.object}, 1
        while cursor <= #queue and not expired() do
            local object = queue[cursor]
            cursor = cursor + 1
            if not walked[object] then
                walked[object] = true
                nodes = nodes + 1
                inspect(object)
                local ok, children = pcall(function() return object:GetChildren() end)
                if ok then for _, child in ipairs(children) do queue[#queue + 1] = child end end
                if nodes % 150 == 0 then sample() task.wait() end
            end
        end
        if cursor <= #queue then state.discovery_partial = true end
        if expired() then state.discovery_partial = true break end
    end
    state.nodes_visited = state.nodes_visited + nodes
    table.sort(scripts, function(a, b)
        if a.priority ~= b.priority then return a.priority > b.priority end
        return a.path < b.path
    end)
    state.candidates = #scripts
    record({kind = "inventory", pass = state.discovery_passes, t = elapsed(),
        candidates = #scripts, nodes_visited = nodes, discovery_partial = state.discovery_partial})
end
local function exportPending()
    for _, entry in ipairs(scripts) do
        if state.stop or os.clock() - started >= limits.seconds then return end
        if not entry.done then
            entry.done = true
            state.processed = state.processed + 1
            local item = {kind = "script", index = state.processed, path = entry.path,
                class = entry.class, root = entry.root, priority = entry.priority}
            local ok, bytes = pcall(bytecode, entry.instance)
            if not ok then item.status, item.detail = "unavailable", short(bytes)
            elseif type(bytes) ~= "string" or #bytes == 0 then item.status = "empty_bytecode"
            elseif #bytes > limits.program_bytes then item.status, item.byte_length = "program_size_limit", #bytes
            else
                local checksum = adler32(bytes)
                local key = tostring(#bytes) .. ":" .. tostring(checksum)
                local known, programId = programs[key], nil
                if known then
                    for _, program in ipairs(known) do
                        if program.bytes == bytes then programId = program.id break end
                    end
                end
                if programId then item.status = "deduplicated"
                elseif state.bytecode_bytes + #bytes <= limits.total_bytes then
                    programId = state.unique_programs + 1
                    record({kind = "program", id = programId, encoding = "base64", byte_length = #bytes,
                        adler32 = checksum, first_byte = string.byte(bytes, 1), data = encode64(bytes)})
                    if not known then known = {} programs[key] = known end
                    known[#known + 1] = {id = programId, bytes = bytes}
                    state.unique_programs, state.bytecode_bytes = programId, state.bytecode_bytes + #bytes
                    item.status = "exported"
                else item.status = "total_size_limit" end
                item.program_id = programId
            end
            record(item)
            if item.program_id then state.exported = state.exported + 1
            else state.failures = state.failures + 1 end
            sample()
            if state.processed % 6 == 0 then task.wait() end
        end
    end
end
local function run()
    write(output, Http:JSONEncode({kind = "header", schema = "VD_CLIENT_CAPTURE_V1",
        collector_version = "1.0.0", run_id = runId, place_id = game.PlaceId,
        universe_id = game.GameId, place_version = game.PlaceVersion,
        captured_utc = os.date("!%Y-%m-%dT%H:%M:%SZ"), limits = limits,
        in_game_decompilation = false, source_reads = false, server_only_code = false,
        purpose = "Offline movement and haste feasibility analysis"}) .. "\n")
    sample()
    local nextScan, nextProgress = 0, 15
    while not state.stop and os.clock() - started < limits.seconds do
        if os.clock() - started >= nextScan then
            state.phase = "discovery"
            discover()
            state.phase = "bytecode"
            exportPending()
            nextScan = os.clock() - started + 20
        end
        state.phase = "observing"
        sample()
        if os.clock() - started >= nextProgress then
            print(string.format("[VD CAPTURE] %.0f/90s | %d scripts | %d movement samples",
                elapsed(), state.exported, state.samples))
            nextProgress = os.clock() - started + 15
        end
        task.wait(0.1)
    end
    state.phase = state.stop and "stopped_partial"
        or ((state.processed < state.candidates or state.discovery_partial) and "bounded_partial" or "finished")
    if state.candidates == 0 then state.phase = "no_scripts_found"
    elseif state.exported == 0 then state.phase = "no_readable_bytecode" end
end

notify("Recording for 90 seconds. Play normally; walk and sprint when possible.")
local ok, failure = xpcall(run, function(reason) return short(reason) end)
state.running, state.elapsed_seconds = false, elapsed()
if not ok then state.phase, state.error = "failed_partial", failure end
local saved, saveError = pcall(record, {kind = "summary", schema = "VD_CLIENT_CAPTURE_V1",
    phase = state.phase, candidates = state.candidates, processed = state.processed,
    exported = state.exported, unique_programs = state.unique_programs, failures = state.failures,
    bytecode_bytes = state.bytecode_bytes, samples = state.samples, discovery_passes = state.discovery_passes,
    elapsed_seconds = state.elapsed_seconds, discovery_partial = state.discovery_partial, error = state.error,
    in_game_decompile_calls = 0, source_reads = 0, game_remote_calls = 0, gameplay_writes = 0})
if not saved then
    warn("[VD CAPTURE] Saving failed: " .. short(saveError))
elseif not ok then
    warn("[VD CAPTURE] Partial export saved; error: " .. failure)
    notify("Partial capture saved. Tell ChatGPT so it can check the results.")
else
    notify(string.format("Capture saved: %d scripts, %d samples. Tell ChatGPT you're done.",
        state.exported, state.samples))
end
return state

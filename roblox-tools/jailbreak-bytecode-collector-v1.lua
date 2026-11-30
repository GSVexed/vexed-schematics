-- Jailbreak bytecode collector v1.0.0, manual execution only.
-- Exports readable client bytecode for OFFLINE analysis. Never calls decompile,
-- reads Source, requires game modules, fires remotes, or changes camera/gameplay.
-- Output: one JSONL file in the executor workspace. No UI or startup installation.

if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 245662005 and game.PlaceId ~= 606849621 then
    warn("[JAILBREAK CAPTURE] Join Jailbreak before running this collector.")
    return
end

local Players = game:GetService("Players")
local Http = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")
local localPlayer = Players.LocalPlayer
if not localPlayer then warn("[JAILBREAK CAPTURE] Local player not ready.") return end

local env = type(getgenv) == "function" and getgenv() or _G
local function api(name, direct)
    if type(direct) == "function" then return direct end
    if type(env) == "table" and type(env[name]) == "function" then return env[name] end
    return nil
end
local bytecode = api("getscriptbytecode", getscriptbytecode)
local write = api("writefile", writefile)
local append = api("appendfile", appendfile)
if not bytecode or not write or not append then
    warn("[JAILBREAK CAPTURE] Needs getscriptbytecode, writefile and appendfile. Nothing collected.")
    return
end
local previous = env.VEXED_JAILBREAK_BYTECODE_CAPTURE
if type(previous) == "table" and previous.running then
    warn("[JAILBREAK CAPTURE] A capture is already running; wait for its completion message.")
    return previous
end

local started = os.clock()
local limits = {seconds = 45, discovery_seconds = 10, nodes = 25000,
    scripts = 2000, program_bytes = 2 * 1024 * 1024, total_bytes = 24 * 1024 * 1024}
local runId = os.date("!%Y%m%d_%H%M%S") .. "_" .. tostring(math.random(100000, 999999))
local output = "JAILBREAK_BYTECODE_v" .. tostring(game.PlaceVersion) .. "_" .. runId .. ".jsonl"
local state = {running = true, stop = false, phase = "starting", output_file = output,
    candidates = 0, processed = 0, exported = 0, unique_programs = 0,
    failures = 0, bytecode_bytes = 0, nodes_visited = 0, discovery_partial = false}
env.VEXED_JAILBREAK_BYTECODE_CAPTURE = state

local function elapsed() return math.floor((os.clock() - started) * 100) / 100 end
local function message(value) return string.sub(tostring(value), 1, 240) end
local function read(object, property)
    local ok, value = pcall(function() return object[property] end)
    if ok then return value end
    return nil
end
local function textProperty(object, property)
    local value = read(object, property)
    return value ~= nil and tostring(value) or nil
end
local function pathOf(object)
    if not object then return nil end
    local ok, path = pcall(function() return object:GetFullName() end)
    return ok and string.sub(path, 1, 1024) or nil
end
local function rgb(color)
    if not color then return nil end
    return {math.floor(color.R * 255 + 0.5), math.floor(color.G * 255 + 0.5),
        math.floor(color.B * 255 + 0.5)}
end
local function vector(value)
    if not value then return nil end
    return {value.X, value.Y, value.Z}
end
local function jsonSafe(value)
    if type(value) == "number" then
        if value ~= value then return "nan" end
        if value == math.huge then return "infinity" end
        if value == -math.huge then return "-infinity" end
    elseif type(value) == "table" then
        local result = {}
        for key, item in pairs(value) do result[key] = jsonSafe(item) end
        return result
    end
    return value
end
local function record(value)
    append(output, Http:JSONEncode(jsonSafe(value)) .. "\n")
end

-- Preserve exact bytes, including unrecognised/new bytecode versions.
local alphabet = {}
local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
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
        if #block == 4096 then
            chunks[#chunks + 1] = table.concat(block)
            block = {}
            if #chunks % 4 == 0 then task.wait() end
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

local function visualMetadata()
    local camera = Workspace.CurrentCamera
    local result = {
        camera = {camera_type = camera and textProperty(camera, "CameraType"),
            subject = camera and pathOf(camera.CameraSubject),
            field_of_view = camera and read(camera, "FieldOfView"),
            min_zoom = read(localPlayer, "CameraMinZoomDistance"),
            max_zoom = read(localPlayer, "CameraMaxZoomDistance"),
            camera_mode = textProperty(localPlayer, "CameraMode")},
        streaming = {enabled = read(Workspace, "StreamingEnabled"),
            min_radius = read(Workspace, "StreamingMinRadius"),
            target_radius = read(Workspace, "StreamingTargetRadius"),
            stream_out_behavior = textProperty(Workspace, "StreamOutBehavior")},
        teams = {}, players = {},
    }
    for _, team in ipairs(game:GetService("Teams"):GetTeams()) do
        result.teams[#result.teams + 1] = {name = team.Name, color = rgb(team.TeamColor.Color)}
    end
    for _, player in ipairs(Players:GetPlayers()) do
        local character = player.Character
        local item = {name = player.Name, display_name = player.DisplayName,
            local_player = player == localPlayer, neutral = player.Neutral,
            team = player.Team and player.Team.Name, team_color = rgb(player.TeamColor.Color),
            character_present = character ~= nil, body_parts = {}, existing_visuals = {}}
        if character then
            item.character_in_workspace = character:IsDescendantOf(Workspace)
            item.streaming_mode = textProperty(character, "ModelStreamingMode")
            local humanoid = character:FindFirstChildOfClass("Humanoid")
            item.rig_type = humanoid and textProperty(humanoid, "RigType")
            item.name_display_distance = humanoid and read(humanoid, "NameDisplayDistance")
            item.name_occlusion = humanoid and textProperty(humanoid, "NameOcclusion")
            for _, child in ipairs(character:GetChildren()) do
                if child:IsA("BasePart") then
                    item.body_parts[#item.body_parts + 1] = {name = child.Name,
                        class = child.ClassName, size = vector(child.Size),
                        transparency = child.Transparency,
                        local_transparency = read(child, "LocalTransparencyModifier")}
                end
            end
            for _, child in ipairs(character:GetDescendants()) do
                if #item.existing_visuals >= 16 then break end
                if child:IsA("Highlight") then
                    item.existing_visuals[#item.existing_visuals + 1] = {class = "Highlight",
                        name = child.Name, enabled = child.Enabled,
                        depth_mode = tostring(child.DepthMode), fill_transparency = child.FillTransparency,
                        outline_transparency = child.OutlineTransparency,
                        outline_color = rgb(child.OutlineColor)}
                elseif child:IsA("BillboardGui") then
                    item.existing_visuals[#item.existing_visuals + 1] = {class = "BillboardGui",
                        name = child.Name, always_on_top = child.AlwaysOnTop,
                        max_distance = child.MaxDistance < math.huge and child.MaxDistance or "infinity"}
                end
            end
        end
        result.players[#result.players + 1] = item
        task.wait()
    end
    return result
end

local function run()
    write(output, Http:JSONEncode({kind = "header", schema = "JAILBREAK_CLIENT_BYTECODE_V1",
        collector_version = "1.0.0", run_id = runId, place_id = game.PlaceId,
        universe_id = game.GameId, place_version = game.PlaceVersion,
        captured_utc = os.date("!%Y-%m-%dT%H:%M:%SZ"), limits = limits,
        in_game_decompilation = false, source_reads = false, server_only_code = false,
        purpose = "Offline camera, team, character and nametag analysis"}) .. "\n")
    state.phase = "metadata"
    record({kind = "visual_metadata", data = visualMetadata()})

    local roots = {}
    local function root(object, label)
        if object then roots[#roots + 1] = {object = object, label = label} end
    end
    root(localPlayer:FindFirstChildOfClass("PlayerScripts"), "LocalPlayer.PlayerScripts")
    root(game:GetService("ReplicatedStorage"), "ReplicatedStorage")
    root(game:GetService("ReplicatedFirst"), "ReplicatedFirst")
    root(game:GetService("StarterPlayer"), "StarterPlayer")
    root(game:GetService("StarterGui"), "StarterGui")
    root(localPlayer:FindFirstChildOfClass("PlayerGui"), "LocalPlayer.PlayerGui")
    root(localPlayer:FindFirstChildOfClass("Backpack"), "LocalPlayer.Backpack")
    root(Workspace, "Workspace")

    local scripts, seen = {}, {}
    local function accept(object)
        if typeof(object) ~= "Instance" or seen[object] then return end
        local eligible = object:IsA("LocalScript") or object:IsA("ModuleScript")
            or (object:IsA("Script") and textProperty(object, "RunContext") == "Enum.RunContext.Client")
        if not eligible then return end
        for _, item in ipairs(roots) do
            if object:IsDescendantOf(item.object) then
                seen[object] = true
                local priority = 0
                local path = pathOf(object) or object.Name
                local lower = string.lower(path)
                for _, key in ipairs({"camera", "zoom", "nametag", "nameplate", "team", "character",
                    "player", "render", "vehicle", "stream", "visibility"}) do
                    if string.find(lower, key, 1, true) then priority = priority + 1 end
                end
                scripts[#scripts + 1] = {instance = object, path = path,
                    class = object.ClassName, root = item.label, priority = priority}
                return
            end
        end
    end

    state.phase = "discovery"
    local discoveryStarted = os.clock()
    local inventoryApis = {
        {name = "getscripts", fn = api("getscripts", getscripts)},
        {name = "getloadedmodules", fn = api("getloadedmodules", getloadedmodules)},
        {name = "getrunningscripts", fn = api("getrunningscripts", getrunningscripts)},
    }
    for _, item in ipairs(inventoryApis) do
        if item.fn then
            local ok, objects = pcall(item.fn)
            if ok and type(objects) == "table" then
                for index, object in ipairs(objects) do
                    accept(object)
                    if index % 300 == 0 then task.wait() end
                    if #scripts >= limits.scripts or os.clock() - discoveryStarted > limits.discovery_seconds then
                        state.discovery_partial = true
                        break
                    end
                end
            else record({kind = "inventory_error", api = item.name, detail = message(objects)}) end
        end
        if state.discovery_partial then break end
    end
    -- Walk selected replicated roots in slices; avoid allocating the entire game's descendants.
    for _, item in ipairs(roots) do
        local queue, cursor = {item.object}, 1
        while cursor <= #queue do
            if state.nodes_visited >= limits.nodes or #scripts >= limits.scripts
                or os.clock() - discoveryStarted > limits.discovery_seconds then
                state.discovery_partial = true
                break
            end
            local object = queue[cursor]
            cursor = cursor + 1
            state.nodes_visited = state.nodes_visited + 1
            accept(object)
            for _, child in ipairs(object:GetChildren()) do queue[#queue + 1] = child end
            if state.nodes_visited % 250 == 0 then task.wait() end
        end
        if state.discovery_partial then break end
    end
    table.sort(scripts, function(a, b)
        if a.priority ~= b.priority then return a.priority > b.priority end
        return a.path < b.path
    end)
    state.candidates = #scripts
    state.phase = "bytecode"
    record({kind = "inventory", candidates = #scripts, nodes_visited = state.nodes_visited,
        discovery_partial = state.discovery_partial})

    local programs, lastProgress = {}, os.clock()
    for _, entry in ipairs(scripts) do
        if state.stop or os.clock() - started > limits.seconds then break end
        state.processed = state.processed + 1
        local scriptRecord = {kind = "script", index = state.processed, path = entry.path,
            class = entry.class, root = entry.root, priority = entry.priority}
        local ok, bytes = pcall(bytecode, entry.instance)
        if not ok then
            scriptRecord.status, scriptRecord.detail = "unavailable", message(bytes)
        elseif type(bytes) ~= "string" or #bytes == 0 then
            scriptRecord.status = "empty_bytecode"
        elseif #bytes > limits.program_bytes then
            scriptRecord.status, scriptRecord.byte_length = "program_size_limit", #bytes
        else
            local checksum = adler32(bytes)
            local key = tostring(#bytes) .. ":" .. tostring(checksum)
            local known = programs[key]
            local programId
            if known then
                for _, program in ipairs(known) do
                    if program.bytes == bytes then programId = program.id break end
                end
            end
            if programId then
                scriptRecord.status = "deduplicated"
            elseif state.bytecode_bytes + #bytes <= limits.total_bytes then
                programId = state.unique_programs + 1
                local first = string.byte(bytes, 1)
                local format = string.sub(bytes, 1, 4) == "RSB1" and "roblox_container"
                    or ((first > 0 and first <= 32) and "luau_bytecode" or "unrecognised_preserved")
                record({kind = "program", id = programId, encoding = "base64", byte_length = #bytes,
                    adler32 = checksum, first_byte = first, format = format, data = encode64(bytes)})
                if not known then known = {} programs[key] = known end
                known[#known + 1] = {id = programId, bytes = bytes}
                state.unique_programs = programId
                state.bytecode_bytes = state.bytecode_bytes + #bytes
                scriptRecord.status = "exported"
            else scriptRecord.status = "total_size_limit" end
            if programId then scriptRecord.program_id = programId end
        end
        record(scriptRecord)
        if scriptRecord.program_id then state.exported = state.exported + 1
        else state.failures = state.failures + 1 end
        if state.processed % 10 == 0 then task.wait() end
        if os.clock() - lastProgress > 2 then
            print(string.format("[JAILBREAK CAPTURE] %d/%d scripts, %d unique programs",
                state.processed, state.candidates, state.unique_programs))
            lastProgress = os.clock()
        end
    end
    local partial = state.processed < state.candidates or state.discovery_partial
    state.phase = state.stop and "stopped_partial" or (partial and "bounded_partial" or "finished")
    if state.candidates == 0 then state.phase = "no_scripts_found"
    elseif state.exported == 0 then state.phase = "no_readable_bytecode" end
end

print("[JAILBREAK CAPTURE] Exporting client bytecode. No in-game decompilation. Please stay in Jailbreak.")
local ok, failure = xpcall(run, function(reason) return message(reason) end)
state.running = false
state.elapsed_seconds = elapsed()
if not ok then state.phase, state.error = "failed_partial", failure end
local saved, saveError = pcall(record, {kind = "summary", phase = state.phase,
    candidates = state.candidates, processed = state.processed, exported = state.exported,
    unique_programs = state.unique_programs, failures = state.failures,
    bytecode_bytes = state.bytecode_bytes, elapsed_seconds = state.elapsed_seconds,
    discovery_partial = state.discovery_partial, error = state.error,
    in_game_decompile_calls = 0, source_reads = 0, game_remote_calls = 0})
if saved then
    print(string.format("[JAILBREAK CAPTURE] %s | %d/%d scripts | %d programs | %.1fs | %s",
        state.phase, state.exported, state.candidates, state.unique_programs, state.elapsed_seconds, output))
else
    warn("[JAILBREAK CAPTURE] Could not finish saving: " .. message(saveError)
        .. ". Earlier records may remain in " .. output)
end
if not ok then warn("[JAILBREAK CAPTURE] Stopped: " .. failure) end
return state

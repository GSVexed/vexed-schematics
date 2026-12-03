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
    schema = 6, page = "Overview", menuVisible = true, menuKey = "RightShift", position = {x = .5, y = .5}, size = {w = 650, h = 485},
    modes = {killer = 2, survivors = 2, generators = 2, pallets = 1, windows = 1, hooks = 1, exits = 2, traps = 1, zombies = 2},
    colours = {killer = "FF687D", survivors = "70BDFF", generators = "F4CD69", pallets = "E9C95E", windows = "B69B46",
        hooks = "EEA56D", exits = "83E9C1", traps = "FF9369", zombies = "B3D378", carrying = "FFBD55"},
    style = {strength = .24, tagSize = 13, distance = 800, playerDistance = 3000, states = true, carryCue = true, health = false},
    assist = {gun = false, flashlight = false, skillCheck = false, pallet = false, parry = false,
        fastVault = false, noFall = false, haste = false, shieldSteer = true, shieldGuide = true,
        shieldCharge = false, shieldChargeSeconds = 1.5, shieldMotion = false,
        shieldFastRamp = true, shieldRampSeconds = 2, shieldBoostAfterRamp = true,
        shieldHoming = true, shieldHomingRange = 160, shieldHomingTurnRate = 160,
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
    if type(raw.menuKey) == "string" and raw.menuKey ~= "LeftControl" and raw.menuKey ~= "LeftAlt" and #raw.menuKey <= 24 and raw.menuKey:match("^[%a%d]+$") then result.menuKey = raw.menuKey end
    if type(raw.position) == "table" then
        result.position.x = finite(raw.position.x, .5, .05, .95)
        result.position.y = finite(raw.position.y, .5, .05, .95)
    end
    if type(raw.size) == "table" then
        local w,h=raw.size.w,raw.size.h
        if type(raw.schema)=="number" and raw.schema<5 and type(w)=="number" and type(h)=="number" then
            -- One-time compact-window migration. The exact previous default
            -- becomes the new stock footprint; resized windows keep their
            -- custom relative proportions, simply at a smaller scale.
            if w==830 and h==650 or (w==560 and h==500 and raw.schema~=4) then
                w,h=650,485
            else
                w,h=w*.82,h*.78
            end
        end
        result.size.w = finite(w, 650, 610, 980)
        result.size.h = finite(h, 485, 465, 740)
    end
    for group, template in pairs({style = defaults.style, assist = defaults.assist, camera = defaults.camera}) do
        local supplied = type(raw[group]) == "table" and raw[group] or {}
        for key, default in pairs(template) do
            if type(default) == "boolean" and type(supplied[key]) == "boolean" then result[group][key] = supplied[key] end
        end
    end
    -- Remove the failed Q feature and reset only the two unverified timer
    -- requests on the first rc30 migration; preserve manual shield steering.
    if type(raw.schema)=="number" and raw.schema<6 then
        result.assist.shieldCharge=false
        result.assist.shieldMotion=false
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
    result.assist.shieldRampSeconds = math.floor(finite(a.shieldRampSeconds, 2, 1.5, 4)*10+.5)/10
    result.assist.shieldHomingRange = math.floor(finite(a.shieldHomingRange,160,40,300)+.5)
    result.assist.shieldHomingTurnRate = math.floor(finite(a.shieldHomingTurnRate,160,80,240)/5+.5)*5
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
    if raw.schema ~= 3 and raw.schema ~= 4 and raw.schema ~= 5 and raw.schema ~= 6 then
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
                if decoded and type(value) == "table" and (value.schema == 1 or value.schema == 2 or value.schema == 3 or value.schema == 4 or value.schema == 5 or value.schema == 6) then return Config.sanitize(value), path end
            end
        end
    end
    return Config.defaults(), "defaults"
end
-- Keep the prior valid configuration until the replacement has been staged and
-- read back. Executor file APIs do not promise atomic rename; a verified backup
-- therefore remains the recovery point if the final write is interrupted.
function Config.save(io, value)
    if type(io.write) ~= "function" or type(io.encode) ~= "function" then
        return false, "File saving is unavailable"
    end
    local ok, result = pcall(function()
        local encoded = io.encode(Config.sanitize(value))
        assert(type(encoded) == "string" and #encoded <= 131072, "Invalid settings payload")
        local previous
        if type(io.read) == "function" and type(io.decode) == "function" then
            local readOk, old = pcall(io.read, Config.file)
            if readOk and type(old) == "string" and #old <= 131072 then
                local decoded, raw = pcall(io.decode, old)
                if decoded and type(raw) == "table" and type(raw.schema) == "number"
                    and raw.schema >= 1 and raw.schema <= 6 then previous = old end
            end
        end
        io.write(Config.file .. ".pending", encoded)
        if type(io.read) == "function" then
            assert(io.read(Config.file .. ".pending") == encoded, "Settings staging verification failed")
        end
        if previous then
            io.write(Config.file .. ".backup", previous)
        else
            -- First save or damaged primary: keep an existing valid backup.
            local keepBackup = false
            if type(io.read) == "function" and type(io.decode) == "function" then
                local readOk, old = pcall(io.read, Config.file .. ".backup")
                if readOk and type(old) == "string" and #old <= 131072 then
                    local decoded, raw = pcall(io.decode, old)
                    keepBackup = decoded and type(raw) == "table" and type(raw.schema) == "number"
                        and raw.schema >= 1 and raw.schema <= 6
                end
            end
            if not keepBackup then io.write(Config.file .. ".backup", encoded) end
        end
        io.write(Config.file, encoded)
        if type(io.read) == "function" then
            assert(io.read(Config.file) == encoded, "Settings write verification failed")
        end
    end)
    return ok, result
end
return Config

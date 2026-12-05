local Core = {}
Core.VERSION = "1.0.0-rc2"
Core.PLACE = 136884392693398
Core.UNIVERSE = 10780119387
Core.OWNER = "VexedBirminghamHub"
Core.SPEED_DIVISOR = 2.73
Core.MAX_TARGETS = 24

function Core.finite(n)
    return type(n) == "number" and n == n and math.abs(n) < math.huge
end

function Core.number(n, fallback, low, high)
    return if Core.finite(n) then math.clamp(n, low, high) else fallback
end

function Core.copy(t)
    local out = {}
    for k, v in pairs(t) do out[k] = if type(v) == "table" then Core.copy(v) else v end
    return out
end

local profileDefault = {
    preset = "Stock", steering = false, acceleration = false, braking = false,
    grip = false, curb = false, speedGain = 6, strength = 1, response = 1.1, handlingRevision = 2,
}
local defaults = {
    schema = 1, radar = true, policy = "Sides", enemyMode = "Tag", allyMode = "Aura",
    neutralMode = "Off", range = 3000, tagScale = 1, hud = true, pursuit = true,
    antiIdle = true, zoom = true, zoomDistance = 750, policeMode = "Tag", policePriority = true,
    policeFinder = true, policeRange = 6000, profileChoice = "Auto", profiles = {volt = profileDefault, estate = profileDefault, other = profileDefault},
}
local modes = {Off = true, Aura = true, Tag = true}

function Core.profile(raw)
    local p = Core.copy(profileDefault)
    if type(raw) ~= "table" then return p end
    for _, k in {"steering", "acceleration", "braking", "grip", "curb"} do
        if type(raw[k]) == "boolean" then p[k] = raw[k] end
    end
    p.speedGain = Core.number(raw.speedGain, if raw.preset == "Pursuit" then 10 else p.speedGain, 0, 12)
    p.strength = Core.number(raw.strength, p.strength, 0.5, 1.25)
    p.response = Core.number(raw.response, p.response, 0.8, 1.25)
    if raw.handlingRevision ~= 2 then
        p.curb = false
        p.response = if raw.preset == "Pursuit" then 1.15 else 1.1
    end
    if raw.preset == "Stock" or raw.preset == "Road" or raw.preset == "Pursuit" or raw.preset == "Custom" then
        p.preset = raw.preset
    end
    return p
end

function Core.config(raw)
    local c = Core.copy(defaults)
    if type(raw) ~= "table" or raw.schema ~= 1 then return c end
    for _, k in {"radar", "hud", "pursuit", "antiIdle", "zoom", "policePriority", "policeFinder"} do
        if type(raw[k]) == "boolean" then c[k] = raw[k] end
    end
    if raw.policy == "Sides" or raw.policy == "Wanted" then c.policy = raw.policy end
    if raw.profileChoice == "Auto" or raw.profileChoice == "volt" or raw.profileChoice == "estate" or raw.profileChoice == "other" then
        c.profileChoice = raw.profileChoice
    end
    for _, k in {"enemyMode", "allyMode", "neutralMode", "policeMode"} do
        if modes[raw[k]] then c[k] = raw[k] end
    end
    c.range = Core.number(raw.range, c.range, 250, 6000)
    c.tagScale = Core.number(raw.tagScale, c.tagScale, 0.75, 1.5)
    c.zoomDistance = Core.number(raw.zoomDistance, c.zoomDistance, 100, 1500)
    c.policeRange = Core.number(raw.policeRange, c.policeRange, 500, 12000)
    if type(raw.profiles) == "table" then
        for _, k in {"volt", "estate", "other"} do c.profiles[k] = Core.profile(raw.profiles[k]) end
    end
    return c
end

function Core.preset(name)
    local p = Core.profile(nil)
    if name == "Road" or name == "Pursuit" then
        p.preset = name
        p.steering, p.acceleration, p.braking, p.grip = true, true, true, true
        if name == "Pursuit" then p.strength, p.response, p.speedGain = 1.15, 1.15, 10 end
    end
    return p
end

function Core.isPolice(team)
    return type(team) == "string" and string.find(string.lower(team), "police", 1, true) ~= nil
end

function Core.approach(current, target, step)
    return current + math.clamp(target - current, -step, step)
end

function Core.speedTarget(nativeMph, p)
    if not Core.finite(nativeMph) or nativeMph <= 0 then return nil end
    return math.min(nativeMph * (1 + p.speedGain / 100), 165)
end

local function emergency(team)
    return Core.isPolice(team) or team == "Paramedic"
end

function Core.relation(localTeam, targetTeam, wanted, policy)
    if not localTeam or not targetTeam then return "neutral" end
    if policy == "Sides" then
        return if emergency(localTeam) == emergency(targetTeam) then "ally" else "enemy"
    end
    if Core.isPolice(localTeam) then
        if emergency(targetTeam) then return "ally" end
        return if Core.finite(wanted) and wanted > 0 then "enemy" else "neutral"
    elseif localTeam == "Paramedic" then
        return if emergency(targetTeam) then "ally" else "neutral"
    end
    if Core.isPolice(targetTeam) then return "enemy" end
    return if targetTeam == "Paramedic" then "neutral" else "ally"
end

function Core.stars(text)
    if type(text) ~= "string" then return nil end
    local _, hollow = string.gsub(text, "☆", "")
    local _, filled = string.gsub(text, "★", "")
    if hollow + filled > 0 then return math.min(3, hollow + filled) end
    return if text == "  " then 0 else nil
end

function Core.profileId(tune, modelName)
    if type(modelName) == "string" then
        if string.find(modelName, "AsurePoliceWMER", 1, true) then return "estate", "Police Valkora Estate" end
        if string.find(modelName, "JavelinVolt_Car", 1, true) then return "volt", "Chancellor Volt" end
    end
    -- A captured Volt signature is independent of the owner's vehicle name.
    -- Never infer the police Estate from the civilian Asure_Car identifier.
    if type(tune) == "table" and tune.Config == "FWD" and tune.Horsepower == 300
        and tune.PeakRPM == 6000 and tune.Redline == 7000 and tune.FinalDrive == 0.8
        and tune.FDMult == 1.07 and type(tune.Ratios) == "table" and #tune.Ratios == 3
        and tune.Ratios[1] == 17.641 and tune.Ratios[2] == 0 and tune.Ratios[3] == 17.641 then
        return "volt", "Chancellor Volt (tune match)"
    end
    return "other", "Current vehicle"
end

function Core.isTune(t)
    if type(t) ~= "table" or type(t.Ratios) ~= "table" then return false end
    for _, k in {"SteerSpeed", "ReturnSpeed", "MinSteer", "SteerDecay", "SteerInner", "SteerOuter"} do
        if not Core.finite(t[k]) then return false end
    end
    return t.SteerSpeed > 0 and t.ReturnSpeed > 0 and t.SteerDecay > 0
        and t.SteerInner > 0 and t.SteerInner <= 60 and t.SteerOuter > 0 and t.SteerOuter <= 60
        and t.MinSteer >= 0 and t.MinSteer <= 100
end

function Core.steering(original, p, dt)
    local step = Core.number(dt, 1 / 60, 1 / 300, 0.05) * 60
    return {
        SteerSpeed = math.min(0.45, original.SteerSpeed * p.response * step),
        ReturnSpeed = math.min(0.65, original.ReturnSpeed * math.sqrt(p.response) * step),
        MinSteer = math.max(original.MinSteer, 14),
        SteerDecay = math.max(original.SteerDecay, math.min(original.SteerDecay * 1.1, 430)),
    }
end

function Core.acceleration(sample, p, dt)
    -- Returns forward and lateral acceleration, never a replacement velocity.
    if not sample.driver or not sample.grounded or not sample.engine or sample.blocked
        or sample.park or sample.up < 0.65 or not Core.finite(sample.forward)
        or not Core.finite(sample.lateral) then return 0, 0 end
    local step = Core.number(dt, 1 / 60, 1 / 300, 0.05)
    local forward, lateral = sample.forward, sample.lateral
    local ax, ay = 0, 0
    local speed = math.sqrt(forward * forward + lateral * lateral)
    local target = Core.speedTarget(sample.nativeCap, p)
    local cap = target and target * Core.SPEED_DIVISOR
    if p.acceleration and cap and sample.gear > 0 and sample.throttle > 0.05 and sample.brake < 0.05
        and forward > -3 and cap > speed then
        local corner = 1 - math.clamp(math.abs(sample.steer) * speed / 280, 0, 0.7)
        local slip = 1 - math.clamp(math.abs(lateral) / math.max(speed, 15), 0, 0.8)
        ax = 4 * p.strength * sample.throttle * math.clamp((cap - speed) / 25, 0, 1) * corner * slip
    end
    if p.braking and speed > 4 then
        local amount = if sample.gear < 0 then sample.throttle else sample.brake
        local decel = math.min(8 * p.strength * amount, math.abs(forward) / step)
        ax -= math.sign(forward) * decel
    end
    -- A soft ceiling leaves margin below the native respawn request. It does not disable that check.
    if p.acceleration and cap and forward > cap then
        ax -= math.min((forward - cap) * 0.75, 12 * p.strength, forward / step)
    end
    if p.grip and speed > 6 then
        ay = -math.sign(lateral) * math.min(math.abs(lateral) * 0.65 * p.strength, 12, math.abs(lateral) / step)
    end
    return ax, ay
end

function Core.project(x, y, z, fov, width, height, radius)
    if width <= 0 or height <= 0 or z >= -0.01 then return nil end
    local halfY = -z * math.tan(math.rad(fov / 2))
    if halfY <= 0 then return nil end
    local px, py = (0.5 + x / (2 * halfY * width / height)) * width, (0.5 - y / (2 * halfY)) * height
    if px < 0 or py < 0 or px > width or py > height then return nil end
    local r = math.clamp(radius or 0, 0, math.min(width, height) / 2)
    local cx, cy = math.clamp(px, r, width - r), math.clamp(py, r, height - r)
    if (px - cx) ^ 2 + (py - cy) ^ 2 > r * r then return nil end
    return px, py
end

function Core.mapDivide(settings)
    if Core.finite(settings.Divide) and settings.Divide > 0 then return settings.Divide end
    local map = settings.Map
    if type(map) ~= "table" then return nil end
    local largest = 0
    if map.mapId and map.size then
        largest = math.max(map.size.X, map.size.Y)
    elseif type(map.images) == "table" then
        for _, image in map.images do
            if image.size then largest = math.max(largest, image.size.X, image.size.Y) end
        end
    end
    return if largest > 0 then math.max(1, largest / 1024) else nil
end

function Core.closing(dx, dz, vx, vz)
    local distance = math.sqrt(dx * dx + dz * dz)
    return distance, if distance > 0.01 then -(dx * vx + dz * vz) / distance else 0
end

return Core

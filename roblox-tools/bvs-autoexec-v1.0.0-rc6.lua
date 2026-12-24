-- Vexed Birmingham bootstrap v1 (owned autoexec file).
-- Self-contained hub v1.0.0-rc6; Birmingham only; no join-time download.
if not game:IsLoaded() then game.Loaded:Wait() end
-- Vexed Birmingham Vehicle Simulator hub v1.0.0-rc6
-- Only the current Birmingham universe and place; no automatic execution installation.
if game.PlaceId ~= 136884392693398 or game.GameId ~= 10780119387 then
    warn("[VEXED BVS] This build is for Birmingham Vehicle Simulator only.")
    return
end

local Core = (function()
local Core = {}
Core.VERSION = "1.0.0-rc6"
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
    grip = false, curb = false, launch = true, speedGain = 6, strength = 1, response = 1.08, handlingRevision = 3,
}
local defaults = {
    schema = 1, menuScale = 1, radar = true, policy = "Sides", enemyMode = "Tag", allyMode = "Aura",
    neutralMode = "Off", range = 3000, tagScale = 1, hud = true, pursuit = true,
    antiIdle = true, zoom = true, zoomDistance = 750, policeMode = "Tag", policePriority = true,
    policeFinder = true, policeRange = 6000, wantedFinder = true, wantedOnly = true,
    hideNativeTags = true, wantedPriority = "Nearest", wantedMode = "Tag", wantedRange = 12000, profileChoice = "Auto", profiles = {volt = profileDefault, estate = profileDefault, other = profileDefault},
}
local modes = {Off = true, Aura = true, Tag = true}

function Core.profile(raw)
    local p = Core.copy(profileDefault)
    if type(raw) ~= "table" then return p end
    for _, k in {"steering", "acceleration", "braking", "grip", "launch"} do
        if type(raw[k]) == "boolean" then p[k] = raw[k] end
    end
    p.speedGain = Core.number(raw.speedGain, if raw.preset == "Pursuit" then 10 else p.speedGain, 0, 12)
    p.strength = Core.number(raw.strength, p.strength, 0.5, 1.25)
    p.response = Core.number(raw.response, p.response, 0.8, 1.25)
    -- Never restore the old impulse-based curb correction from persisted profiles.
    p.curb = false
    if raw.handlingRevision ~= 3 then
        p.response = if raw.preset == "Pursuit" then 1.12 else 1.08
    end
    p.handlingRevision = 3
    if raw.preset == "Stock" or raw.preset == "Road" or raw.preset == "Pursuit" or raw.preset == "Custom" then
        p.preset = raw.preset
    end
    return p
end

function Core.config(raw)
    local c = Core.copy(defaults)
    if type(raw) ~= "table" or raw.schema ~= 1 then return c end
    for _, k in {"radar", "hud", "pursuit", "antiIdle", "zoom", "policePriority", "policeFinder", "wantedFinder", "wantedOnly", "hideNativeTags"} do
        if type(raw[k]) == "boolean" then c[k] = raw[k] end
    end
    if raw.wantedPriority == "Nearest" or raw.wantedPriority == "Most wanted" then c.wantedPriority = raw.wantedPriority end
    if raw.policy == "Sides" or raw.policy == "Wanted" then c.policy = raw.policy end
    if raw.profileChoice == "Auto" or raw.profileChoice == "volt" or raw.profileChoice == "estate" or raw.profileChoice == "other" then
        c.profileChoice = raw.profileChoice
    end
    for _, k in {"enemyMode", "allyMode", "neutralMode", "policeMode", "wantedMode"} do
        if modes[raw[k]] then c[k] = raw[k] end
    end
    c.range = Core.number(raw.range, c.range, 250, 6000)
    c.menuScale = Core.number(raw.menuScale, c.menuScale, 0.75, 1.15)
    c.tagScale = Core.number(raw.tagScale, c.tagScale, 0.75, 1.5)
    c.zoomDistance = Core.number(raw.zoomDistance, c.zoomDistance, 100, 1500)
    c.policeRange = Core.number(raw.policeRange, c.policeRange, 500, 12000)
    c.wantedRange = Core.number(raw.wantedRange, c.wantedRange, 500, 16000)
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
        p.response, p.speedGain = 1.12, 8
        if name == "Pursuit" then p.strength, p.response, p.speedGain = 1.10, 1.16, 12 end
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
    return math.max(nativeMph, math.min(nativeMph * (1 + p.speedGain / 100), 165))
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
    -- Only filled stars are active wanted levels; unfilled stars mean zero.
    if hollow + filled > 0 then return math.min(3, filled) end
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
        SteerSpeed = math.min(0.40, original.SteerSpeed * p.response * step),
        ReturnSpeed = math.min(0.55, original.ReturnSpeed * math.sqrt(p.response) * step),
        -- Keep the game's speed-dependent steering angle; increasing MinSteer caused twitching.
        MinSteer = original.MinSteer,
        SteerDecay = original.SteerDecay,
    }
end

function Core.unstable(sample, jerk)
    if not sample.grounded or not Core.finite(sample.up) or sample.up < 0.82 then return true end
    if not Core.finite(sample.forward) or not Core.finite(sample.lateral) or not Core.finite(sample.yaw) then return true end
    local speed = math.sqrt(sample.forward * sample.forward + sample.lateral * sample.lateral)
    return math.abs(sample.yaw) > 0.9
        or (speed > 20 and math.abs(sample.lateral) > math.max(8, speed * 0.32))
        or (Core.finite(jerk) and jerk > 140)
end

function Core.acceleration(sample, p, dt)
    -- Bounded forward force and corrective lateral damping; never assign velocity.
    if not sample.driver or not sample.grounded or not sample.engine or sample.blocked
        or sample.unstable or sample.park or sample.up < 0.82
        or not Core.finite(sample.forward) or not Core.finite(sample.lateral) then return 0, 0 end
    local step = Core.number(dt, 1 / 60, 1 / 300, 0.05)
    local forward, lateral = sample.forward, sample.lateral
    local ax, ay = 0, 0
    local speed = math.sqrt(forward * forward + lateral * lateral)
    local target = Core.speedTarget(sample.nativeCap, p)
    local cap = target and target * Core.SPEED_DIVISOR
    local yaw = if Core.finite(sample.yaw) then math.abs(sample.yaw) else math.huge
    local steer = if Core.finite(sample.steer) then math.abs(sample.steer) else 1
    if p.acceleration and cap and sample.gear > 0 and sample.throttle > 0.08
        and sample.brake < 0.05 and forward >= -0.5 and speed < cap then
        local corner = 1 - math.clamp(steer * speed / 210, 0, 0.8)
        local slip = 1 - math.clamp(math.abs(lateral) / math.max(speed, 15), 0, 0.85)
        ax = 4.1 * p.strength * sample.throttle * math.clamp((cap - speed) / 25, 0, 1) * corner * slip
        -- A small launch-only benefit, tapering smoothly to zero by 18 measured mph.
        if p.launch and speed < 18 * Core.SPEED_DIVISOR and sample.throttle > 0.25
            and math.abs(lateral) < 3.5 and steer < 0.22 and yaw < 0.3 then
            local fade = 1 - speed / (18 * Core.SPEED_DIVISOR)
            ax += 2.5 * p.strength * sample.throttle * fade * fade
        end
    end
    -- Brake only when actually braking while rolling forward. Leave reverse/neutral native.
    if p.braking and sample.gear > 0 and sample.brake > 0.05 and forward > 3 then
        ax = -math.min(5.8 * p.strength * sample.brake, forward / step)
    end
    -- Never brake merely for crossing a calculated top-speed target.
    if p.grip and forward > 12 and speed > 15 and steer < 0.15 and yaw < 0.22
        and math.abs(lateral) > 3.5 and math.abs(lateral) < 12 then
        ay = -math.sign(lateral) * math.min((math.abs(lateral) - 3.5) * 0.28 * p.strength,
            2.2, math.abs(lateral) / (3 * step))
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


end)()

local Scope = (function()
local Scope = {}
Scope.__index = Scope

function Scope.new()
    return setmetatable({closed = false, cleanups = {}, errors = 0}, Scope)
end

function Scope:add(cleanup)
    if self.closed then pcall(cleanup) else table.insert(self.cleanups, cleanup) end
    return cleanup
end

function Scope:own(object)
    self:add(function() object:Destroy() end)
    return object
end

function Scope:connect(signal, callback)
    local connection = signal:Connect(function(...)
        if not self.closed then callback(...) end
    end)
    self:add(function() connection:Disconnect() end)
    return connection
end

function Scope:close()
    if self.closed then return end
    self.closed = true
    for i = #self.cleanups, 1, -1 do
        local ok = pcall(self.cleanups[i])
        if not ok then self.errors += 1 end
    end
    table.clear(self.cleanups)
end

-- Compare before restoring: a later writer retains ownership of its value.
function Scope.patch(object, keys)
    local originals, writes = {}, {}
    for _, k in keys do originals[k] = object[k] end
    local patch = {}
    function patch:set(k, value)
        if originals[k] == nil then return false end
        local expected = if writes[k] ~= nil then writes[k] else originals[k]
        if object[k] ~= expected then return false end
        object[k], writes[k] = value, value
        return true
    end
    function patch:restore()
        for k, value in pairs(writes) do
            if object[k] == value then object[k] = originals[k] end
        end
        table.clear(writes)
    end
    patch.originals = originals
    return patch
end

return Scope

end)()

local Steering = (function()
local Steering = {}

function Steering.resolve(scriptObject, capabilities)
    if type(capabilities.getsenv) ~= "function" or type(capabilities.getupvalues) ~= "function" then
        return nil, "Native steering access unavailable"
    end
    local ok, env = pcall(capabilities.getsenv, scriptObject)
    if not ok or type(env) ~= "table" or type(env.Steering) ~= "function" or type(env.Engine) ~= "function" then
        return nil, "Waiting for the car controller"
    end
    local readOK, values = pcall(capabilities.getupvalues, env.Steering)
    if not readOK or type(values) ~= "table" then return nil, "Steering inspection unavailable" end
    local found
    for _, value in pairs(values) do
        if Core.isTune(value) then
            if found and found ~= value then return nil, "Ambiguous steering controller" end
            found = value
        end
    end
    if not found then return nil, "Unsupported steering controller" end
    return {env = env, native = env.Steering, tune = found}
end

function Steering.attach(binding, getProfile, isDriver, now)
    local env, native, tune = binding.env, binding.native, binding.tune
    local keys = {"SteerSpeed", "ReturnSpeed", "MinSteer", "SteerDecay"}
    local patch = Scope.patch(tune, keys)
    local adapter = {calls = 0, conflict = false, alive = true, binding = binding}
    local previous = now()
    local wrapper
    wrapper = function(...)
        local current = now()
        local dt = current - previous
        previous = current
        local ok = pcall(function()
            if adapter.alive and isDriver() and getProfile().steering and not adapter.conflict then
                for k, value in pairs(Core.steering(patch.originals, getProfile(), dt)) do
                    if not patch:set(k, value) then adapter.conflict = true end
                end
                adapter.calls += 1
                if adapter.conflict then patch:restore() end
            else
                patch:restore()
            end
        end)
        if not ok then adapter.conflict = true; pcall(function() patch:restore() end) end
        return native(...)
    end
    env.Steering = wrapper
    function adapter:restore()
        self.alive = false
        if env.Steering == wrapper then env.Steering = native end
        patch:restore()
    end
    function adapter:refresh()
        if not getProfile().steering then patch:restore() end
        if env.Steering ~= wrapper then self.conflict = true; patch:restore() end
    end
    return adapter
end

return Steering

end)()

local Drivetrain = (function()
local Drivetrain = {}

local function driven(name, layout)
    local front = name == "FL" or name == "FR" or name == "F"
    local rear = name == "RL" or name == "RR" or name == "R"
    return layout == "AWD" and (front or rear) or layout == "FWD" and front or layout == "RWD" and rear
end

function Drivetrain.new(wheels, layout)
    local api = {entries = {}, nativeMph = nil, changed = 0, scale = 1}
    for _, wheel in wheels do
        local motor = wheel:FindFirstChild("#AV")
        if driven(wheel.Name, layout) and motor and motor:IsA("BodyAngularVelocity") and wheel.Size.X > 0 then
            table.insert(api.entries, {wheel = wheel, motor = motor, radius = wheel.Size.X / 2})
        end
    end
    function api:read()
        local cap
        for _, item in self.entries do
            if item.motor.Parent and item.wheel.Parent then
                local command = item.motor.AngularVelocity
                if item.last and (command - item.last).Magnitude < 0.00001 then command = item.base
                else item.base, item.last = command, nil end
                if command and command.Magnitude > 0.01 then
                    local mph = command.Magnitude * item.radius / Core.SPEED_DIVISOR
                    cap = if cap then math.min(cap, mph) else mph
                end
            end
        end
        self.nativeMph = cap -- Zero/deleted motor commands must not retain a stale speed target.
        return self.nativeMph
    end
    function api:restore()
        for _, item in self.entries do
            if item.last and item.motor.Parent and (item.motor.AngularVelocity - item.last).Magnitude < 0.00001 then
                item.motor.AngularVelocity = item.base
            end
            item.last = nil
        end
        self.scale, self.changed = 1, 0
    end
    function api:step(p, sample, dt)
        self:read()
        local eligible = p.acceleration and sample.driver and sample.grounded and sample.engine
            and not sample.blocked and not sample.unstable and not sample.park
            and sample.up >= 0.82 and sample.gear > 0 and sample.brake < 0.05
            and sample.throttle > 0.1 and sample.forward >= -0.5 and math.abs(sample.yaw) < 0.9
        if not eligible or not self.nativeMph then self:restore(); return end
        local target = Core.speedTarget(self.nativeMph, p)
        local desired = target / self.nativeMph
        self.scale = Core.approach(self.scale, desired, math.clamp(dt, 0, 0.05) * 0.15)
        self.changed = 0
        for _, item in self.entries do
            if item.motor.Parent and item.base and item.base.Magnitude > 0.01 and item.motor.MaxTorque.Magnitude > 0 then
                local command = item.base * self.scale
                item.motor.AngularVelocity, item.last = command, command
                self.changed += 1
            end
        end
    end
    return api
end

return Drivetrain

end)()

local Camera = (function()
local Camera = {}

function Camera.new(ctx)
    local player = ctx.player
    local api = {status = "Zoom ready"}
    local original, last = {}, {}
    local keys = {"CameraMinZoomDistance", "CameraMaxZoomDistance", "CameraMode"}
    local active = false
    local function observe()
        for _, key in keys do
            local value = player[key]
            if last[key] == nil or value ~= last[key] then original[key] = value; last[key] = nil end
        end
    end
    local function write(key, value)
        if player[key] ~= value then player[key] = value end
        last[key] = value
    end
    function api:restore()
        if not active then return end
        observe()
        for _, key in {"CameraMaxZoomDistance", "CameraMinZoomDistance", "CameraMode"} do
            if last[key] ~= nil and player[key] == last[key] and original[key] ~= nil then player[key] = original[key] end
        end
        table.clear(last)
        active = false
    end
    function api:update()
        if not ctx.config.zoom then self:restore(); self.status = "Native zoom range"; return end
        observe()
        active = true
        local camera = ctx.services.Workspace.CurrentCamera
        if camera and camera.CameraType == Enum.CameraType.Scriptable then
            self:restore()
            self.status = "Custom camera active · zoom resumes in normal view"
            return
        end
        write("CameraMinZoomDistance", 0.5)
        write("CameraMaxZoomDistance", ctx.config.zoomDistance)
        write("CameraMode", Enum.CameraMode.Classic)
        self.status = string.format("Zoom unlocked · %.0f studs", ctx.config.zoomDistance)
    end
    ctx.scope:add(function() api:restore() end)
    return api
end

return Camera

end)()

local Vehicle = (function()
local Vehicle = {}

function Vehicle.find(seat)
    local node = seat and seat.Parent
    for _ = 1, 8 do
        if not node or node == workspace then return nil end
        local driverSeat = node:IsA("Model") and node:FindFirstChild("DriveSeat")
        if driverSeat and driverSeat:IsA("VehicleSeat")
            and (node:FindFirstChild("A-Chassis Tune") or node:FindFirstChild("VehicleData")) then return node end
        node = node.Parent
    end
    return nil
end

local function value(parent, name, fallback)
    local item = parent and parent:FindFirstChild(name)
    if item and item:IsA("ValueBase") then return item.Value end
    return fallback
end

function Vehicle.new(ctx)
    local s, player, scope = ctx.services, ctx.player, ctx.scope
    local profileNames = {volt = "Chancellor Volt", estate = "Police Valkora Estate", other = "Other vehicle"}
    local api = {current = nil, key = if ctx.config.profileChoice == "Auto" then "volt" else ctx.config.profileChoice,
        name = "On foot", status = "Enter the driver's seat", speed = 0,
        ground = false, applied = 0, peak = 0, targetSpeed = nil, nativeSpeed = nil, motorAdjusted = 0,
        recoveries = 0, rebinds = 0, steeringStatus = "Not driving"}
    local current, carScope, humanoid
    local discoverAt, groundAt, retryAt = 0, 0, 0
    local lastVelocity, unsafeUntil = nil, 0
    local smoothForward, smoothLateral = 0, 0
    local ray = RaycastParams.new()
    ray.FilterType = Enum.RaycastFilterType.Exclude
    ray.RespectCanCollide = true

    function api:profile() return ctx.config.profiles[self.key] end
    function api:isDriver()
        if not current or not current.seat.Parent or not current.car.Parent or current.car:FindFirstChild("DriveSeat") ~= current.seat then return false end
        local character = player.Character
        local hum = character and character:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 or hum.SeatPart ~= current.seat or current.seat.Occupant ~= hum then return false end
        local driver = value(current.car:FindFirstChild("VehicleData"), "Driver", nil)
        return driver == nil or driver == player.Name
    end
    function api:clear()
        if carScope then carScope:close() end
        carScope, current, self.current = nil, nil, nil
        self.speed, self.ground, self.applied, self.peak = 0, false, 0, 0
        self.targetSpeed, self.nativeSpeed, self.motorAdjusted = nil, nil, 0
        smoothForward, smoothLateral = 0, 0
        lastVelocity, unsafeUntil = nil, 0
        if ctx.config.profileChoice ~= "Auto" then self.key = ctx.config.profileChoice end
        self.name, self.status, self.steeringStatus = "On foot · " .. profileNames[self.key], "Enter the driver's seat", "Not driving"
    end
    scope:add(function() api:clear() end)

    local function interfaceFor(car)
        for _, child in ctx.guiParent:GetChildren() do
            if child.Name == "A-Chassis Interface" and value(child, "Car", nil) == car then
                local drive = child:FindFirstChild("Drive")
                if drive and drive:IsA("LocalScript") then return child, drive end
            end
        end
        return nil
    end

    local function selectProfile()
        if not current then
            if ctx.config.profileChoice ~= "Auto" then api.key = ctx.config.profileChoice end
            api.name = "On foot · " .. profileNames[api.key]
            return
        end
        local tune = current.binding and current.binding.tune or current.detectedTune
        local data = current.car:FindFirstChild("VehicleData")
        local model = current.car:GetAttribute("ModelName") or value(data, "ModelName", nil) or value(data, "Model", nil) or current.car.Name
        api.key, api.name = Core.profileId(tune, model)
        if ctx.config.profileChoice ~= "Auto" then
            api.key = ctx.config.profileChoice
            api.name = ({volt = "Volt profile", estate = "Police Estate profile", other = "Other vehicle profile"})[api.key]
        end
    end

    local function bindSteering()
        if not current or current.steering then return end
        local interface, drive = interfaceFor(current.car)
        if not drive then api.steeringStatus = "Waiting for driving controls"; return end
        current.interface, current.values = interface, interface:FindFirstChild("Values")
        local binding, reason = Steering.resolve(drive, ctx.capabilities)
        if not binding then api.steeringStatus = reason; return end
        current.binding = binding
        local attached, adapter = pcall(Steering.attach, binding, function() return api:profile() end,
            function() return api:isDriver() and not ctx.inputBlocked() end, ctx.now)
        if not attached then api.steeringStatus = "Native steering access unavailable"; selectProfile(); return end
        current.steering = adapter
        local owned = current.steering
        carScope:add(function() owned:restore() end)
        selectProfile()
    end

    local function refreshWheels()
        if not current then return end
        local container = current.car:FindFirstChild("Wheels")
        local fresh = {}
        if container then
            for _, wheel in container:GetChildren() do
                if wheel:IsA("BasePart") and #fresh < 8 then table.insert(fresh, wheel) end
            end
        end
        local tune = current.binding and current.binding.tune or current.detectedTune
        local layout = tune and tune.Config
        local changed = #fresh ~= #current.wheels or layout ~= current.layout or not current.drivetrain
        for i, wheel in fresh do if current.wheels[i] ~= wheel then changed = true end end
        local motors = {}
        for _, wheel in fresh do
            motors[wheel] = wheel:FindFirstChild("#AV")
            if not current.motors or current.motors[wheel] ~= motors[wheel] then changed = true end
        end
        if changed then
            if current.drivetrain then current.drivetrain:restore() end
            current.wheels, current.layout = fresh, layout
            current.drivetrain = Drivetrain.new(fresh, layout)
        end
        current.motors = motors
    end

    local function bind(seat, car)
        api:clear()
        carScope = Scope.new()
        current = {seat = seat, car = car, wheels = {}}
        api.current = current
        api.rebinds += 1
        ray.FilterDescendantsInstances = {car, player.Character}
        carScope:add(function() if current and current.drivetrain then current.drivetrain:restore() end end)
        local attachment = carScope:own(Instance.new("Attachment"))
        attachment.Name, attachment.Parent = "VexedBVSAssist", seat
        local force = carScope:own(Instance.new("VectorForce"))
        force.Name, force.Attachment0 = "VexedBVSForce", attachment
        force.RelativeTo, force.ApplyAtCenterOfMass = Enum.ActuatorRelativeTo.World, true
        force.Force, force.Parent = Vector3.zero, seat
        current.force = force
        -- Identification only: a required copy is never used to claim live steering access.
        local module = car:FindFirstChild("A-Chassis Tune")
        if module and module:IsA("ModuleScript") then
            local ok, tune = pcall(ctx.capabilities.requireModule, module)
            if ok and Core.isTune(tune) then current.detectedTune = tune end
        end
        selectProfile()
        bindSteering()
        refreshWheels()
    end

    function api:refresh()
        selectProfile()
        self:halt()
        if current and current.steering then current.steering:refresh() end
        if current and not self:profile().acceleration and current.drivetrain then current.drivetrain:restore() end
    end

    function api:discover(now)
        if now < discoverAt then return end
        discoverAt = now + 0.35
        local character = player.Character
        humanoid = character and character:FindFirstChildOfClass("Humanoid")
        local seat = humanoid and humanoid.SeatPart
        local car = seat and seat:IsA("VehicleSeat") and Vehicle.find(seat)
        if car and car:FindFirstChild("DriveSeat") ~= seat then car = nil end
        if not car or not humanoid or humanoid.Health <= 0 or seat.Occupant ~= humanoid then
            if current then self:clear() end
            return
        end
        if not current or current.car ~= car or current.seat ~= seat then bind(seat, car) end
        if current.interface and not current.interface.Parent then bind(seat, car) end
        if not self:isDriver() then self:clear(); return end
        if not current.steering and now >= retryAt then
            retryAt = now + 3
            bindSteering()
        end
        refreshWheels()
        if current.steering then
            current.steering:refresh()
            self.steeringStatus = if current.steering.conflict then "Steering changed by another controller"
                elseif not self:profile().steering then "Native steering"
                elseif current.steering.calls > 0 then "Responsive steering active"
                else "Waiting for native steering callback"
        end
    end

    function api:sampleGround(now)
        if not current or now < groundAt then return end
        groundAt = now + 0.12
        local contacts = 0
        for _, wheel in current.wheels do
            if wheel.Parent then
                local radius = math.max(wheel.Size.X, wheel.Size.Y) / 2
                local hit = s.Workspace:Raycast(wheel.Position, Vector3.new(0, -(radius + 0.65), 0), ray)
                if hit and hit.Normal.Y > 0.45 then contacts += 1 end
            end
        end
        self.ground = contacts >= math.min(2, #current.wheels) and #current.wheels >= 2
    end

    function api:step(dt, now)
        if not current then return end
        current.force.Force = Vector3.zero
        self.applied = 0
        if not self:isDriver() then self:clear(); return end
        local seat, p = current.seat, self:profile()
        if seat.Anchored then self:halt(); self.status = "Vehicle anchored"; return end
        local velocity = seat.AssemblyLinearVelocity
        local changeRate = if lastVelocity then (velocity - lastVelocity).Magnitude / math.max(dt, 1 / 300) else 0
        lastVelocity = velocity
        self.speed = velocity.Magnitude / Core.SPEED_DIVISOR
        self.peak = math.max(self.peak, self.speed)
        local look = seat.CFrame.LookVector * Vector3.new(1, 0, 1)
        if look.Magnitude < 0.2 then self:halt(); return end
        local forward = look.Unit
        local right = Vector3.new(-forward.Z, 0, forward.X)
        local values = current.values
        local throttle = Core.number(value(values, "Throttle", math.max(0, seat.ThrottleFloat)), 0, 0, 1)
        local brake = Core.number(value(values, "Brake", math.max(0, -seat.ThrottleFloat)), 0, 0, 1)
        local gear = Core.number(value(values, "Gear", 0), 0, -1, 20)
        local park = value(values, "PBrake", true) == true
        -- No force fallback on unknown transmission/handbrake state.
        local sample = {driver = true, grounded = self.ground, engine = value(current.interface, "IsOn", false) == true,
            blocked = ctx.inputBlocked() or value(current.interface, "ControlsOpen", true) == true,
            park = park, up = seat.CFrame.UpVector.Y, forward = velocity:Dot(forward), lateral = velocity:Dot(right),
            throttle = throttle, brake = brake, gear = gear, steer = Core.number(value(values, "SteerT", seat.SteerFloat), 0, -1, 1),
            yaw = seat.AssemblyAngularVelocity.Y}
        if Core.unstable(sample, changeRate) then unsafeUntil = now + 0.7 end
        sample.unstable = now < unsafeUntil
        self.nativeSpeed = current.drivetrain and current.drivetrain:read()
        self.targetSpeed = if p.acceleration then Core.speedTarget(self.nativeSpeed, p) else nil
        sample.nativeCap = self.nativeSpeed
        if current.drivetrain then
            current.drivetrain:step(p, sample, dt)
            self.motorAdjusted = current.drivetrain.changed
        end
        local ax, ay = Core.acceleration(sample, p, dt)
        if sample.blocked or sample.park or sample.unstable or not sample.engine
            or not sample.grounded or sample.up < 0.82 then
            smoothForward, smoothLateral = 0, 0
        else
            -- Never let the previous throttle/brake force push in the wrong direction.
            if ax == 0 then smoothForward = 0
            else smoothForward = Core.approach(smoothForward, ax, 15 * math.min(dt, 0.05)) end
            if smoothForward * ax < 0 then smoothForward = 0 end
            if brake > 0.05 then smoothForward = math.min(0, smoothForward) end
            -- Discard stale lateral damping immediately on a sign change.
            if ay == 0 or smoothLateral * sample.lateral > 0 then smoothLateral = 0
            else smoothLateral = Core.approach(smoothLateral, ay, 7 * dt) end
        end
        local mass = seat.AssemblyMass
        if Core.finite(mass) and mass > 0 and not seat.Anchored then
            current.force.Force = (forward * smoothForward + right * smoothLateral) * mass
            self.applied = math.sqrt(smoothForward * smoothForward + smoothLateral * smoothLateral)
        end
        self.status = if sample.unstable then "Handling stabilising - assist paused"
            elseif sample.blocked then "Paused while typing or controls are open"
            elseif not sample.engine then "Engine off"
            elseif sample.park then "Parking brake on"
            elseif not sample.grounded then "Waiting for wheel contact"
            elseif self.applied > 0.05 then "Driving assistance active" else "Ready"


    end

    function api:halt()
        if current and current.force then current.force.Force = Vector3.zero end
        if current and current.drivetrain then current.drivetrain:restore() end
        smoothForward, smoothLateral = 0, 0
        lastVelocity, unsafeUntil = nil, 0
        self.applied = 0
    end
    selectProfile()
    return api
end

return Vehicle


end)()

local Nameplates = (function()
-- Read-only handoff to native names. No distance guess and no native GUI writes.
local Nameplates = {}

local function belongs(node, ancestor)
    for _ = 1, 24 do
        if node == ancestor then return true end
        node = node and node.Parent
        if not node then return false end
    end
    return false
end

local function visibleText(label, board)
    if label.Text == "" or label.TextTransparency >= 0.99 then return false end
    local node = label
    for _ = 1, 24 do
        if node == board then return true end
        if not node then return false end
        if node:IsA("GuiObject") and not node.Visible then return false end
        if node:IsA("CanvasGroup") and node.GroupTransparency >= 0.99 then return false end
        node = node.Parent
    end
    return false
end

function Nameplates.new(ctx)
    local boards, characters = {}, setmetatable({}, {__mode = "k"})
    local function consider(node)
        if node:IsA("BillboardGui") and node:GetAttribute("Owner") ~= Core.OWNER then boards[node] = true end
    end
    for _, node in ctx.guiParent:GetDescendants() do consider(node) end
    ctx.scope:connect(ctx.guiParent.DescendantAdded, consider)
    ctx.scope:connect(ctx.guiParent.DescendantRemoving, function(node) boards[node] = nil end)
    ctx.scope:add(function() table.clear(boards); table.clear(characters) end)
    local ray = RaycastParams.new()
    ray.FilterType = Enum.RaycastFilterType.Exclude

    local function clearView(camera, position, character)
        ray.FilterDescendantsInstances = {ctx.player.Character,
            ctx.vehicle.current and ctx.vehicle.current.car}
        local delta = position - camera.CFrame.Position
        if delta.Magnitude < 0.01 then return true end
        local hit = ctx.services.Workspace:Raycast(camera.CFrame.Position, delta, ray)
        return not hit or belongs(hit.Instance, character)
    end

    local function inView(camera, position)
        local point, onScreen = camera:WorldToViewportPoint(position)
        return onScreen and point.Z > 0
    end

    local function boardVisible(board, group, camera)
        if board:GetAttribute("Owner") == Core.OWNER or not board.Parent or not board.Enabled then return false end
        local anchor = board.Adornee or board.Parent
        if not belongs(anchor, group.character) then return false end
        local position = if anchor:IsA("Attachment") then anchor.WorldPosition
            elseif anchor:IsA("BasePart") then anchor.Position else nil
        if not position or not inView(camera, position) then return false end
        local distance = (position - camera.CFrame.Position).Magnitude
        if board.MaxDistance > 0 and distance > board.MaxDistance then return false end
        local node = board.Parent
        while node and node ~= ctx.guiParent and node ~= group.character do
            if node:IsA("ScreenGui") and not node.Enabled then return false end
            if node:IsA("GuiObject") and not node.Visible then return false end
            node = node.Parent
        end
        -- A stars-only WantedBillboard is not a native name label.
        local found = false
        for i, child in board:GetDescendants() do
            if i > 64 then break end
            if (child:IsA("TextLabel") or child:IsA("TextButton")) and visibleText(child, board) then
                local text = string.gsub(child.Text, "<[^>]->", "")
                local username, display = group.player.Name, group.player.DisplayName
                if string.find(text, username, 1, true)
                    or (type(display) == "string" and display ~= "" and string.find(text, display, 1, true)) then
                    found = true; break
                end
            end
        end
        return found and (board.AlwaysOnTop or clearView(camera, position, group.character))
    end

    local api = {}
    function api:visible(group, now)
        if not ctx.config.hideNativeTags then return false end
        local camera = ctx.services.Workspace.CurrentCamera
        local character, humanoid = group.character, group.humanoid
        if not camera or not character or not character.Parent or not humanoid or humanoid.Health <= 0 then return false end
        local cached = characters[character]
        if not cached or now >= cached.nextScan then
            cached = {nextScan = now + 1, boards = {}}
            -- Character-only refresh, capped traversal; never scan Workspace.
            local pending = {character}
            local visited = 0
            while #pending > 0 and visited < 256 do
                local parent = table.remove(pending)
                for _, child in parent:GetChildren() do
                    visited += 1
                    if visited > 256 then break end
                    if child:IsA("BillboardGui") then table.insert(cached.boards, child)
                    else table.insert(pending, child) end
                end
            end
            characters[character] = cached
        end
        for _, board in cached.boards do if boardVisible(board, group, camera) then return true end end
        local checked = 0
        for board in pairs(boards) do
            checked += 1
            if checked > 256 then break end
            if not board.Parent then boards[board] = nil
            elseif boardVisible(board, group, camera) then return true end
        end
        -- Standard Roblox humanoid names, including Viewer/Subject distance semantics.
        if humanoid.DisplayDistanceType == Enum.HumanoidDisplayDistanceType.None then return false end
        local head = character:FindFirstChild("Head")
        if not head or not head:IsA("BasePart") or head.Transparency >= 0.99 or head.LocalTransparencyModifier >= 0.99 then return false end
        local viewer = ctx.player.Character and ctx.player.Character:FindFirstChildOfClass("Humanoid")
        local subject = humanoid.DisplayDistanceType == Enum.HumanoidDisplayDistanceType.Subject
        local source = if subject or not viewer then humanoid else viewer
        local distance = (head.Position - camera.CFrame.Position).Magnitude
        if source.NameDisplayDistance <= 0 or distance > source.NameDisplayDistance or not inView(camera, head.Position) then return false end
        return humanoid.NameOcclusion == Enum.NameOcclusion.NoOcclusion or clearView(camera, head.Position, character)
    end
    return api
end

return Nameplates

end)()

local Visuals = (function()
local Visuals = {}
local fallbackColor = Color3.fromRGB(166, 184, 196)
local priority = {enemy = 3, ally = 2, neutral = 1}
local wantedColors = {Color3.fromRGB(255, 208, 79), Color3.fromRGB(255, 148, 68), Color3.fromRGB(255, 76, 89)}
local function wantedColor(level)
    return wantedColors[math.clamp(math.floor(level), 1, 3)]
end

local function teamColor(player)
    local ok, color = pcall(function() return player.Team and player.Team.TeamColor.Color end)
    return if ok and typeof(color) == "Color3" then color else fallbackColor
end

local function direction(frame, vector)
    local localVector = frame:VectorToObjectSpace(vector)
    local sector = math.floor(math.atan2(localVector.X, -localVector.Z) / (math.pi / 4) + 0.5) % 8
    return ({"ahead", "ahead-right", "right", "behind-right", "behind", "behind-left", "left", "ahead-left"})[sector + 1]
end

local function wanted(player, character)
    local junk = player:FindFirstChild("PlayerJunk")
    local level = junk and junk:FindFirstChild("WantedLevel")
    if level and level:IsA("ValueBase") and Core.finite(level.Value) then return math.clamp(level.Value, 0, 3) end
    local attribute = player:GetAttribute("WantedLevel")
    if Core.finite(attribute) then return math.clamp(attribute, 0, 3) end
    local board = character and character:FindFirstChild("WantedBillboard", true)
    local text = board and board:FindFirstChild("text")
    return if text and text:IsA("TextLabel") then Core.stars(text.Text) else nil
end

local function sequenceAt(sequence, t)
    local points = sequence.Keypoints
    if t <= points[1].Time then return points[1].Value end
    for i = 1, #points - 1 do
        local a, b = points[i], points[i + 1]
        if t <= b.Time then return a.Value + (b.Value - a.Value) * ((t - a.Time) / math.max(0.0001, b.Time - a.Time)) end
    end
    return points[#points].Value
end

function Visuals.new(ctx)
    local s, scope = ctx.services, ctx.scope
    local api = {groups = {}, count = 0, threat = "No streamed opponents nearby", mapStatus = "Waiting for minimap",
        policeTotal = 0, policeContacts = 0, policeCue = "Checking police positions",
        wantedTotal = 0, wantedContacts = 0, wantedCue = "Checking wanted players",
        wantedRosterText = "Police-only wanted roster"}
    local nameplates = Nameplates.new(ctx)
    local roster, mapCandidates, worldPool, mapPool = {}, {}, {}, {}
    local poolRoot = scope:own(Instance.new("Folder"))
    poolRoot.Name, poolRoot.Parent = "VexedBVSTargets", s.Workspace
    poolRoot:SetAttribute("Owner", Core.OWNER)
    local map, host, layer, settings, nextSettings = nil, nil, nil, nil, 0
    local function addPlayer(p) if p ~= ctx.player then roster[p] = true end end
    for _, p in s.Players:GetPlayers() do addPlayer(p) end
    scope:connect(s.Players.PlayerAdded, addPlayer)
    scope:connect(s.Players.PlayerRemoving, function(p) roster[p] = nil end)
    local function consider(node)
        if node:IsA("ViewportFrame") then mapCandidates[node] = true end
    end
    for _, node in ctx.guiParent:GetDescendants() do consider(node) end
    scope:connect(ctx.guiParent.DescendantAdded, consider)
    scope:connect(ctx.guiParent.DescendantRemoving, function(node) mapCandidates[node] = nil end)
    scope:add(function()
        if layer then layer:Destroy() end
        table.clear(roster)
        table.clear(mapCandidates)
    end)

    local function worldItem(index)
        if worldPool[index] then return worldPool[index] end
        local highlight = Instance.new("Highlight")
        highlight.Name = "Outline"
        highlight.FillTransparency = 1
        highlight.OutlineTransparency = 0
        highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        highlight.Enabled, highlight.Parent = false, poolRoot
        local tag = Instance.new("BillboardGui")
        tag.Name, tag.AlwaysOnTop, tag.LightInfluence = "Name", true, 0
        tag.Size, tag.StudsOffsetWorldSpace = UDim2.fromOffset(250, 37), Vector3.new(0, 4, 0)
        tag.Enabled, tag.Parent = false, ctx.guiParent
        tag:SetAttribute("Owner", Core.OWNER)
        scope:own(tag)
        local label = Instance.new("TextLabel")
        label.Size, label.Position, label.BackgroundTransparency = UDim2.new(1, 0, 0, 19), UDim2.fromOffset(0, 15), 1
        label.Font, label.TextSize = Enum.Font.GothamMedium, 12
        label.TextStrokeTransparency, label.Parent = 0, tag
        local role = Instance.new("TextLabel")
        role.Name, role.Size, role.BackgroundTransparency = "Role", UDim2.new(1, 0, 0, 15), 1
        role.Font, role.TextSize, role.TextColor3 = Enum.Font.GothamBold, 10, Color3.fromRGB(245, 248, 252)
        role.TextStrokeTransparency, role.Parent = 0, tag
        local item = {highlight = highlight, tag = tag, label = label, role = role}
        worldPool[index] = item
        return item
    end

    local function clearMap()
        if layer then layer:Destroy() end
        layer, host, map = nil, nil, nil
        table.clear(mapPool)
    end
    local function getMap(now)
        if map and (not map.Parent or not host.Parent or not layer.Parent) then clearMap() end
        if not map then
            for node in pairs(mapCandidates) do
                if not node.Parent then mapCandidates[node] = nil
                elseif node.CurrentCamera and node.CurrentCamera.Name == "MinimapCamera" then
                    local container = node.Parent:FindFirstChild("Blip Container")
                    if container and container:IsA("GuiObject") then
                        map, host = node, container
                        layer = Instance.new("Frame")
                        layer.Name, layer.Size, layer.BackgroundTransparency = "VexedBVSMarkers", UDim2.fromScale(1, 1), 1
                        layer.ClipsDescendants, layer.ZIndex, layer.Parent = true, 30, host
                        break
                    end
                end
            end
        end
        if not settings and now >= nextSettings then
            nextSettings = now + 5
            local scripts = ctx.player:FindFirstChild("PlayerScripts")
            local plum = scripts and scripts:FindFirstChild("PlumsMinimap")
            local module = plum and plum:FindFirstChild("Settings")
            if module and module:IsA("ModuleScript") then
                local ok, data = pcall(ctx.capabilities.requireModule, module)
                if ok and type(data) == "table" and type(data.Technical) == "table" and type(data.Gui) == "table" then settings = data end
            end
        end
        api.mapStatus = if map and settings and Core.mapDivide(settings) then "Minimap layer ready" else "Waiting for native minimap"
    end

    function api:update(now)
        getMap(now)
        local selfRoot = ctx.player.Character and ctx.player.Character:FindFirstChild("HumanoidRootPart")
        local selfPosition = selfRoot and selfRoot.Position
        local selfVelocity = selfRoot and selfRoot.AssemblyLinearVelocity or Vector3.zero
        local myHumanoid = ctx.player.Character and ctx.player.Character:FindFirstChildOfClass("Humanoid")
        local myCar = myHumanoid and myHumanoid.SeatPart and Vehicle.find(myHumanoid.SeatPart)
        local groups, count = {}, 0
        self.policeTotal, self.policeContacts = 0, 0
        self.wantedTotal, self.wantedContacts = 0, 0
        local localTeam = ctx.player.Team and ctx.player.Team.Name
        local policeLocal = Core.isPolice(localTeam)
        local wantedRoster = {}
        for player in pairs(roster) do
            if count >= 128 then break end
            count += 1
            local teamName = player.Team and player.Team.Name
            local police = Core.isPolice(teamName)
            if police then self.policeTotal += 1 end
            local character = player.Character
            -- WantedLevel is replicated player metadata when available; unknown is not zero.
            local level = wanted(player, character)
            local wantedTarget = Core.finite(level) and level >= 1
            local wantedRow
            if policeLocal and wantedTarget then
                self.wantedTotal += 1
                wantedRow = {name = player.Name, level = math.floor(level), distance = nil}
                table.insert(wantedRoster, wantedRow)
            end
            local root = character and character:FindFirstChild("HumanoidRootPart")
            local hum = character and character:FindFirstChildOfClass("Humanoid")
            if root and root.Parent and hum and hum.Health > 0 and selfPosition then
                local seat = hum.SeatPart
                local car = seat and Vehicle.find(seat)
                local target = car or character
                local part = if car then car:FindFirstChild("DriveSeat") else root
                if part and part:IsA("BasePart") and (not car or car ~= myCar) then
                    local distance = (part.Position - selfPosition).Magnitude
                    if wantedRow then wantedRow.distance = distance; self.wantedContacts += 1 end
                    local trackingRange = if policeLocal and wantedTarget then ctx.config.wantedRange
                        elseif police then ctx.config.policeRange else ctx.config.range
                    if ctx.config.radar or distance <= trackingRange then
                        local relation = Core.relation(localTeam, teamName, level, ctx.config.policy)
                        local group = groups[target]
                        if not group then
                            group = {target = target, part = part, relation = relation, distance = distance,
                                name = player.Name, wanted = level, unknownWanted = level == nil, occupants = 0,
                                police = police, team = teamName, color = teamColor(player), primaryScore = -1}
                            groups[target] = group
                        end
                        group.occupants += 1
                        group.police = group.police or police
                        group.unknownWanted = group.unknownWanted or level == nil
                        if level ~= nil then group.wanted = math.max(group.wanted or 0, level) end
                        if priority[relation] > priority[group.relation] then group.relation = relation end
                        local score = (if policeLocal and wantedTarget then 1000 + math.floor(level) * 100 else 0)
                            + (if police then 100 else 0) + (if seat and seat.Name == "DriveSeat" then 10 else 0)
                        if score > group.primaryScore then
                            group.name, group.color, group.team, group.primaryScore, group.mapPart = player.Name, teamColor(player), teamName, score, root
                            group.player, group.character, group.humanoid = player, character, hum
                        end
                    end
                end
            end
        end
        table.sort(wantedRoster, function(a, b)
            if a.level ~= b.level then return a.level > b.level end
            if a.distance == nil then return false end
            if b.distance == nil then return true end
            return a.distance < b.distance
        end)
        if policeLocal then
            local lines = {}
            for i = 1, math.min(7, #wantedRoster) do
                local entry = wantedRoster[i]
                local where = if entry.distance then string.format("%.0f studs", entry.distance) else "location not streamed"
                lines[#lines + 1] = string.format("%d★  %s · %s", entry.level, entry.name, where)
            end
            if #wantedRoster > 7 then lines[#lines + 1] = string.format("+%d more confirmed wanted", #wantedRoster - 7) end
            self.wantedRosterText = if #lines > 0 then table.concat(lines, "\n") else "No confirmed wanted stars in the replicated roster"
        else
            self.wantedRosterText = "Join the police team to see confirmed wanted players"
        end
        local ordered = {}
        for _, group in pairs(groups) do table.insert(ordered, group) end
        local function worldRank(group)
            if policeLocal and Core.finite(group.wanted) and group.wanted >= 1 then return 0 end
            if ctx.config.policePriority and not policeLocal and group.police then return 0 end
            return if group.relation == "enemy" then 1 else 2
        end
        table.sort(ordered, function(a, b)
            local ra, rb = worldRank(a), worldRank(b)
            if ra ~= rb then return ra < rb end
            if ra == 0 and policeLocal and ctx.config.wantedPriority == "Most wanted" and a.wanted ~= b.wanted then
                return (a.wanted or 0) > (b.wanted or 0)
            end
            return a.distance < b.distance
        end)
        self.groups, self.count, self.threat = ordered, #ordered, "No streamed opponents nearby"
        local worldIndex, nearest, nearestPolice, nearestWanted = 0, nil, nil, nil
        for _, group in ordered do
            if (group.wanted or 0) == 0 and group.unknownWanted then group.wanted = nil end
            if group.relation == "enemy" and (not nearest or group.distance < nearest.distance) then nearest = group end
            if policeLocal and Core.finite(group.wanted) and group.wanted >= 1
                and group.distance <= ctx.config.wantedRange then
                local higher = nearestWanted and ctx.config.wantedPriority == "Most wanted" and group.wanted ~= nearestWanted.wanted
                if not nearestWanted or (higher and group.wanted > nearestWanted.wanted)
                    or (not higher and group.distance < nearestWanted.distance) then nearestWanted = group end
            end
            if group.police then
                self.policeContacts += 1
                if not nearestPolice or group.distance < nearestPolice.distance then nearestPolice = group end
            end
            local isWanted = policeLocal and Core.finite(group.wanted) and group.wanted >= 1
            local mode = if isWanted then ctx.config.wantedMode
                elseif policeLocal and ctx.config.wantedOnly and not group.police then "Off"
                elseif group.police then ctx.config.policeMode else ctx.config[group.relation .. "Mode"]
            local worldRange = if isWanted then ctx.config.wantedRange
                elseif group.police then ctx.config.policeRange else ctx.config.range
            local color = if isWanted then wantedColor(group.wanted) else group.color
            if mode ~= "Off" and group.distance <= worldRange and worldIndex < Core.MAX_TARGETS then
                worldIndex += 1
                local item = worldItem(worldIndex)
                item.group = group
                item.highlight.Adornee, item.highlight.OutlineColor, item.highlight.Enabled = group.target, color, true
                item.tag.Adornee, item.tag.MaxDistance, item.tag.Enabled = group.part, worldRange, mode == "Tag" and not nameplates:visible(group, now)
                item.label.TextColor3, item.label.TextSize = color, 12 * ctx.config.tagScale
                item.role.TextSize = 10 * ctx.config.tagScale
                item.role.Text = (if isWanted then "WANTED · " .. tostring(group.wanted) .. " STAR"
                    elseif group.police then "POLICE" else group.team or "TEAM UNKNOWN")
                    .. string.format(" · %.0f studs", group.distance)
                local showUnknown = Core.isPolice(localTeam) and not group.police
                local stars = if group.wanted == nil then (if showUnknown then " · W?" else "")
                    elseif group.wanted > 0 then " · " .. tostring(group.wanted) .. "☆" else ""
                local passengers = if group.occupants > 1 then " +" .. tostring(group.occupants - 1) else ""
                item.label.Text = group.name .. passengers .. (if isWanted then " · " .. string.rep("★", math.floor(group.wanted)) else stars)
            end
        end
        for i = worldIndex + 1, #worldPool do
            local item = worldPool[i]
            item.group, item.highlight.Enabled, item.tag.Enabled = nil, false, false
            item.highlight.Adornee, item.tag.Adornee = nil, nil
        end
        if nearest and selfRoot then
            local relative = nearest.part.Position - selfPosition
            local relativeVelocity = nearest.part.AssemblyLinearVelocity - selfVelocity
            local distance, closing = Core.closing(relative.X, relative.Z, relativeVelocity.X, relativeVelocity.Z)
            local frame = ctx.vehicle.current and ctx.vehicle.current.seat.CFrame or selfRoot.CFrame
            self.threat = string.format("Opponent %s · %.0f studs · %s %.0f", direction(frame, relative), distance,
                if closing >= 0 then "closing" else "opening", math.abs(closing) / Core.SPEED_DIVISOR)
        end
        if policeLocal and nearestWanted and selfRoot then
            local frame = ctx.vehicle.current and ctx.vehicle.current.seat.CFrame or selfRoot.CFrame
            self.wantedCue = string.format("WANTED %d★ %s · %.0f studs · %s · %d/%d located",
                nearestWanted.wanted, nearestWanted.name, nearestWanted.distance,
                direction(frame, nearestWanted.part.Position - selfPosition), self.wantedContacts, self.wantedTotal)
            if ctx.config.pursuit then
                local relative = nearestWanted.part.Position - selfPosition
                local velocity = nearestWanted.part.AssemblyLinearVelocity - selfVelocity
                local _, closing = Core.closing(relative.X, relative.Z, velocity.X, velocity.Z)
                self.wantedCue ..= string.format(" · %s %.0f mph", if closing >= 0 then "closing" else "opening", math.abs(closing) / Core.SPEED_DIVISOR)
            end
        elseif policeLocal then
            self.wantedCue = string.format("WANTED · %d confirmed · %d positions streamed · none within tracking range", self.wantedTotal, self.wantedContacts)
        else
            self.wantedCue = "Wanted finder available on police team"
        end
        if nearestPolice and selfRoot then
            local frame = ctx.vehicle.current and ctx.vehicle.current.seat.CFrame or selfRoot.CFrame
            self.policeCue = string.format("POLICE %s · %.0f studs · %d contacts", direction(frame, nearestPolice.part.Position - selfPosition), nearestPolice.distance, self.policeContacts)
        elseif self.policeTotal > 0 then
            self.policeCue = string.format("POLICE · %d on team · locations not streamed or outside range", self.policeTotal)
        else self.policeCue = "POLICE · none currently on the police team" end
    end

    function api:render()
        for _, item in worldPool do
            if item.group and (not item.group.part.Parent or not item.group.target.Parent) then
                item.highlight.Enabled, item.tag.Enabled = false, false
            end
        end
        if not layer then return end
        layer.Visible = ctx.config.radar
        local divide = settings and Core.mapDivide(settings)
        if not ctx.config.radar or not divide or not map or not map.CurrentCamera then
            for _, item in mapPool do item.dot.Visible = false end
            return
        end
        local camera = map.CurrentCamera
        local size, corner = host.AbsoluteSize, settings.Gui.mapCornerRoundness
        local radius = if typeof(corner) == "UDim" then math.min(size.X, size.Y) * corner.Scale + corner.Offset else 0
        local gradient = map:FindFirstChildOfClass("UIGradient")
        local index = 0
        local policeLocal = Core.isPolice(ctx.player.Team and ctx.player.Team.Name)
        for _, group in self.groups do
            local isWanted = policeLocal and Core.finite(group.wanted) and group.wanted >= 1
            local shouldShow = not policeLocal or not ctx.config.wantedOnly or isWanted or group.police
            if group.part.Parent and shouldShow and (not isWanted or group.distance <= ctx.config.wantedRange) then
                index += 1
                local item = mapPool[index]
                if not item then
                    local dot = Instance.new("Frame")
                    dot.Name, dot.AnchorPoint, dot.Size = "Target", Vector2.new(0.5, 0.5), UDim2.fromOffset(9, 9)
                    dot.BorderSizePixel, dot.ZIndex, dot.Parent = 0, 32, layer
                    local round = Instance.new("UICorner")
                    round.CornerRadius, round.Parent = UDim.new(1, 0), dot
                    local stroke = Instance.new("UIStroke")
                    stroke.Color, stroke.Thickness, stroke.Parent = Color3.fromRGB(15, 23, 42), 1.5, dot
                    local glyph = Instance.new("TextLabel")
                    glyph.Size, glyph.BackgroundTransparency, glyph.Text = UDim2.fromScale(1, 1), 1, "P"
                    glyph.Font, glyph.TextSize, glyph.TextColor3 = Enum.Font.GothamBold, 10, Color3.fromRGB(255, 255, 255)
                    glyph.TextStrokeTransparency, glyph.ZIndex, glyph.Parent = 0, 36, dot
                    item = {dot = dot, stroke = stroke, round = round, glyph = glyph}
                    mapPool[index] = item
                end
                local mapPart = if group.mapPart and group.mapPart.Parent then group.mapPart else group.part
                local position = mapPart.Position
                local localPosition = camera.CFrame:PointToObjectSpace(Vector3.new(position.X, 0, position.Z) / divide)
                local x, y = Core.project(localPosition.X, localPosition.Y, localPosition.Z, camera.FieldOfView, size.X, size.Y, radius)
                item.dot.Visible = x ~= nil
                if x then
                    local viewport = s.Workspace.CurrentCamera and s.Workspace.CurrentCamera.ViewportSize
                    local scale = if viewport then math.clamp(viewport.X / 1920, 0.65, 2) else 1
                    local pixels = (if isWanted then 20 elseif group.police then 16 else 14) * scale
                    item.dot.Size, item.dot.ZIndex = UDim2.fromOffset(pixels, pixels), if isWanted then 38 elseif group.police then 35 else 32
                    item.dot.Position, item.dot.BackgroundColor3 = UDim2.fromOffset(x, y), if isWanted then wantedColor(group.wanted) else group.color
                    item.round.CornerRadius = if isWanted or group.police then UDim.new(0, 3) else UDim.new(1, 0)
                    item.stroke.Color, item.stroke.Thickness = if isWanted or group.police then Color3.fromRGB(245, 248, 252) else Color3.fromRGB(15, 23, 42), if isWanted or group.police then 2 else 1.5
                    item.glyph.Visible, item.glyph.TextSize = isWanted or group.police, 10 * scale
                    item.glyph.Text = if isWanted then tostring(math.floor(group.wanted)) else "P"
                    local alpha = if gradient and size.Y > 0 then math.clamp((1 - sequenceAt(gradient.Transparency, y / size.Y) - 0.25) / 0.75, 0, 1) else 1
                    item.dot.BackgroundTransparency, item.stroke.Transparency = 1 - alpha, 1 - alpha
                    item.glyph.TextTransparency = 1 - alpha
                end
            end
        end
        for i = index + 1, #mapPool do mapPool[i].dot.Visible = false end
    end

    function api:halt()
        for _, item in worldPool do item.highlight.Enabled, item.tag.Enabled = false, false end
        if layer then layer.Visible = false end
        self.mapStatus, self.threat = "Radar paused", "Radar paused"
    end

    return api
end

return Visuals


end)()

local UI = (function()
local UI = {}
local C = {
    bg = Color3.fromRGB(16, 23, 32), panel = Color3.fromRGB(23, 33, 45),
    line = Color3.fromRGB(46, 61, 76), text = Color3.fromRGB(230, 238, 245),
    muted = Color3.fromRGB(141, 158, 177), accent = Color3.fromRGB(85, 217, 181),
    accentBg = Color3.fromRGB(31, 66, 64),
}

function UI.new(ctx)
    local scope, input = ctx.scope, ctx.services.UserInputService
    local function make(class, props, parent)
        local node = Instance.new(class)
        for k, v in pairs(props) do node[k] = v end
        node.Parent = parent
        return node
    end
    local function round(node, radius)
        make("UICorner", {CornerRadius = UDim.new(0, radius or 8)}, node)
    end
    local function text(parent, label, size, color)
        return make("TextLabel", {BackgroundTransparency = 1, Text = label, TextSize = size or 13,
            Font = Enum.Font.Gotham, TextColor3 = color or C.text, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd, BorderSizePixel = 0}, parent)
    end
    local function button(parent, label)
        local node = make("TextButton", {BackgroundColor3 = C.panel, BorderSizePixel = 0,
            Text = label, TextSize = 12, Font = Enum.Font.GothamMedium, TextColor3 = C.muted,
            AutoButtonColor = true}, parent)
        round(node, 6)
        return node
    end

    local api = {open = true}
    local window = make("Frame", {Name = "Window", Size = UDim2.fromOffset(448, 530),
        BackgroundColor3 = C.bg, BorderSizePixel = 0, Active = true}, ctx.gui)
    round(window, 13)
    make("UIStroke", {Color = C.line, Thickness = 1}, window)
    local scale = make("UIScale", {Scale = 1}, window)
    local header = make("Frame", {Size = UDim2.new(1, 0, 0, 65), BackgroundTransparency = 1, Active = true}, window)
    local brand = text(header, "VEXED  /  " .. Core.VERSION, 10, C.accent)
    brand.Position, brand.Size, brand.Font = UDim2.fromOffset(20, 12), UDim2.new(1, -70, 0, 15), Enum.Font.GothamBold
    local title = text(header, "Birmingham", 22)
    title.Position, title.Size, title.Font = UDim2.fromOffset(19, 30), UDim2.new(1, -70, 0, 27), Enum.Font.GothamBold
    local hide = button(header, "−")
    hide.Position, hide.Size, hide.TextSize = UDim2.new(1, -45, 0, 20), UDim2.fromOffset(26, 26), 18
    local tabs = make("Frame", {Position = UDim2.fromOffset(16, 72), Size = UDim2.new(1, -32, 0, 32), BackgroundTransparency = 1}, window)
    local pages, tabButtons, refreshers = {}, {}, {}
    local currentTab = "Drive"
    local activeSlider, drag, dragInput
    local lastViewport, lastScale

    local footer = text(window, "Right Shift · session settings", 10, C.muted)
    footer.Position, footer.Size = UDim2.new(0, 20, 1, -26), UDim2.new(1, -40, 0, 17)

    for i, name in {"Drive", "Radar", "Camera", "Settings"} do
        local tab = button(tabs, name)
        tab.Position, tab.Size = UDim2.new((i - 1) / 4, 3, 0, 0), UDim2.new(1 / 4, -6, 1, 0)
        tabButtons[name] = tab
        local page = make("ScrollingFrame", {Name = name, Position = UDim2.fromOffset(18, 115),
            Size = UDim2.new(1, -36, 1, -149), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollBarThickness = 3, ScrollBarImageColor3 = C.line, BackgroundTransparency = 1, BorderSizePixel = 0,
            Visible = name == currentTab}, window)
        make("UIListLayout", {Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder}, page)
        make("UIPadding", {PaddingRight = UDim.new(0, 7), PaddingBottom = UDim.new(0, 5)}, page)
        pages[name] = page
        scope:connect(tab.Activated, function()
            currentTab = name
            for key, p in pairs(pages) do p.Visible = key == name end
            api:update()
        end)
    end

    local order = 0
    local function row(page, height)
        order += 1
        return make("Frame", {LayoutOrder = order, Size = UDim2.new(1, 0, 0, height), BackgroundTransparency = 1}, page)
    end
    local function note(page, message, height)
        local r = row(page, height or 34)
        local label = text(r, message, 11, C.muted)
        label.Size, label.TextWrapped, label.TextTruncate = UDim2.fromScale(1, 1), true, Enum.TextTruncate.None
        return label
    end
    local function toggle(page, label, getter, setter)
        local r = row(page, 30)
        local caption = text(r, label)
        caption.Size = UDim2.new(1, -70, 1, 0)
        local control = button(r, "OFF")
        control.Position, control.Size = UDim2.new(1, -56, 0, 2), UDim2.fromOffset(56, 26)
        scope:connect(control.Activated, function() setter(not getter()); ctx.changed(); api:update() end)
        table.insert(refreshers, function()
            local enabled = getter()
            control.Text, control.BackgroundColor3, control.TextColor3 = if enabled then "ON" else "OFF",
                if enabled then C.accentBg else C.panel, if enabled then C.accent else C.muted
        end)
    end
    local function cycle(page, label, choices, labels, getter, setter)
        local r = row(page, 34)
        local caption = text(r, label)
        caption.Size = UDim2.new(0.44, -6, 1, 0)
        local control = button(r, "")
        control.Position, control.Size = UDim2.new(0.44, 0, 0, 2), UDim2.new(0.56, 0, 0, 30)
        scope:connect(control.Activated, function()
            local index = table.find(choices, getter()) or 0
            setter(choices[index % #choices + 1]); ctx.changed(); api:update()
        end)
        table.insert(refreshers, function() control.Text = labels[getter()] or tostring(getter()) end)
    end
    local function slider(page, label, low, high, step, getter, setter, format)
        local r = row(page, 48)
        local caption = text(r, label)
        caption.Size = UDim2.new(0.7, 0, 0, 22)
        local number = text(r, "", 12, C.accent)
        number.Position, number.Size, number.TextXAlignment = UDim2.new(0.7, 0, 0, 0), UDim2.new(0.3, 0, 0, 22), Enum.TextXAlignment.Right
        local track = make("Frame", {Position = UDim2.new(0, 5, 0, 29), Size = UDim2.new(1, -10, 0, 12),
            BackgroundTransparency = 1, Active = true}, r)
        local bar = make("Frame", {Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 0, 4),
            BackgroundColor3 = C.panel, BorderSizePixel = 0}, track)
        round(bar, 2)
        local fill = make("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.accent, BorderSizePixel = 0}, bar)
        round(fill, 2)
        local knob = make("Frame", {Size = UDim2.fromOffset(11, 11), AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0, 0.5), BackgroundColor3 = C.accent, BorderSizePixel = 0}, track)
        round(knob, 6)
        local function assign(x)
            if track.AbsoluteSize.X <= 0 then return end
            local a = math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
            setter(math.clamp(math.floor((low + a * (high - low)) / step + 0.5) * step, low, high))
            ctx.changed(); api:update()
        end
        scope:connect(track.InputBegan, function(event)
            if event.UserInputType == Enum.UserInputType.MouseButton1 or event.UserInputType == Enum.UserInputType.Touch then
                activeSlider, dragInput = assign, event
                assign(event.Position.X)
            end
        end)
        table.insert(refreshers, function()
            local value = getter()
            local alpha = math.clamp((value - low) / (high - low), 0, 1)
            number.Text, fill.Size, knob.Position = string.format(format, value), UDim2.fromScale(alpha, 1), UDim2.fromScale(alpha, 0.5)
        end)
    end
    local function profileToggle(label, key)
        toggle(pages.Drive, label, function() return ctx.vehicle:profile()[key] end, function(value)
            local p = ctx.vehicle:profile(); p[key], p.preset = value, "Custom"
        end)
    end
    local status = row(pages.Drive, 80)
    status.BackgroundColor3, status.BackgroundTransparency = C.panel, 0
    round(status)
    local vehicleName, vehicleDetail = text(status, "On foot", 14), text(status, "Enter the driver's seat", 10, C.muted)
    vehicleName.Position, vehicleName.Size = UDim2.fromOffset(11, 8), UDim2.new(1, -22, 0, 20)
    vehicleDetail.Position, vehicleDetail.Size = UDim2.fromOffset(11, 31), UDim2.new(1, -22, 0, 18)
    local speedDetail = text(status, "Measured speed appears while driving", 10, C.accent)
    speedDetail.Position, speedDetail.Size = UDim2.fromOffset(11, 52), UDim2.new(1, -22, 0, 18)
    local presetRow = row(pages.Drive, 32)
    for i, name in {"Stock", "Road", "Pursuit"} do
        local control = button(presetRow, name)
        control.Size, control.Position = UDim2.new(1 / 3, -5, 1, 0), UDim2.new((i - 1) / 3, 2, 0, 0)
        scope:connect(control.Activated, function()
            ctx.config.profiles[ctx.vehicle.key] = Core.preset(name)
            ctx.changed(); api:update()
        end)
        table.insert(refreshers, function()
            local selected = ctx.vehicle:profile().preset == name
            control.BackgroundColor3, control.TextColor3 = if selected then C.accentBg else C.panel, if selected then C.accent else C.muted
        end)
    end
    profileToggle("Responsive steering", "steering")
    profileToggle("Acceleration & higher speed", "acceleration")
    profileToggle("Stronger service braking", "braking")
    profileToggle("Lateral grip assistance", "grip")
    profileToggle("Gentle launch boost", "launch")
    slider(pages.Drive, "Top-speed increase", 0, 12, 1, function() return ctx.vehicle:profile().speedGain end,
        function(v) local p = ctx.vehicle:profile(); p.speedGain, p.preset = v, "Custom" end, "+%.0f%%")
    slider(pages.Drive, "Assist strength", 0.5, 1.25, 0.05, function() return ctx.vehicle:profile().strength end,
        function(v) local p = ctx.vehicle:profile(); p.strength, p.preset = v, "Custom" end, "%.2f×")
    slider(pages.Drive, "Steering response", 0.8, 1.25, 0.05, function() return ctx.vehicle:profile().response end,
        function(v) local p = ctx.vehicle:profile(); p.response, p.preset = v, "Custom" end, "%.2f×")
    note(pages.Drive, "Road +8%; Pursuit +12% wheel targets (~84/87 mph from 78). Saved tuning is preserved. Launch fades by 18 mph; spins pause assistance.", 58)

    local policeSetup = button(row(pages.Radar, 32), "Set up police tracking")
    policeSetup.Size = UDim2.fromScale(1, 1)
    scope:connect(policeSetup.Activated, function()
        ctx.config.policy, ctx.config.wantedOnly, ctx.config.wantedFinder = "Wanted", true, true
        ctx.config.radar, ctx.config.wantedMode = true, "Tag"
        ctx.changed(); api:update()
    end)
    cycle(pages.Radar, "Wanted target priority", {"Nearest", "Most wanted"}, {},
        function() return ctx.config.wantedPriority end, function(v) ctx.config.wantedPriority = v end)
    toggle(pages.Radar, "Hide tags beside native names", function() return ctx.config.hideNativeTags end, function(v) ctx.config.hideNativeTags = v end)
    toggle(pages.Radar, "Wanted finder · police team", function() return ctx.config.wantedFinder end, function(v) ctx.config.wantedFinder = v end)
    toggle(pages.Radar, "Hide non-wanted civilians", function() return ctx.config.wantedOnly end, function(v) ctx.config.wantedOnly = v end)
    cycle(pages.Radar, "Wanted world visuals", {"Off", "Aura", "Tag"}, {Off = "OFF", Aura = "Outline", Tag = "Outline + tag"},
        function() return ctx.config.wantedMode end, function(v) ctx.config.wantedMode = v end)
    slider(pages.Radar, "Wanted display range · studs", 500, 16000, 500, function() return ctx.config.wantedRange end,
        function(v) ctx.config.wantedRange = v end, "%.0f")
    local wantedStatus = note(pages.Radar, "Police wanted finder", 32)
    local wantedRoster = note(pages.Radar, "Waiting for wanted roster", 150)
    toggle(pages.Radar, "Team-colour minimap markers", function() return ctx.config.radar end, function(v) ctx.config.radar = v end)
    toggle(pages.Radar, "Police finder", function() return ctx.config.policeFinder end, function(v) ctx.config.policeFinder = v end)
    toggle(pages.Radar, "Prioritise police outlines", function() return ctx.config.policePriority end, function(v) ctx.config.policePriority = v end)
    cycle(pages.Radar, "Police world visuals", {"Off", "Aura", "Tag"}, {Off = "OFF", Aura = "Outline", Tag = "Outline + tag"},
        function() return ctx.config.policeMode end, function(v) ctx.config.policeMode = v end)
    slider(pages.Radar, "Police range · studs", 500, 12000, 500, function() return ctx.config.policeRange end, function(v) ctx.config.policeRange = v end, "%.0f")
    cycle(pages.Radar, "Target policy", {"Sides", "Wanted"}, {Sides = "Opposing sides", Wanted = "Roles + wanted"},
        function() return ctx.config.policy end, function(v) ctx.config.policy = v end)
    for _, spec in {{"Enemy world visuals", "enemyMode"}, {"Ally world visuals", "allyMode"}, {"Neutral world visuals", "neutralMode"}} do
        local key = spec[2]
        cycle(pages.Radar, spec[1], {"Off", "Aura", "Tag"}, {Off = "OFF", Aura = "Outline", Tag = "Outline + tag"},
            function() return ctx.config[key] end, function(v) ctx.config[key] = v end)
    end
    slider(pages.Radar, "Display range · studs", 250, 6000, 250, function() return ctx.config.range end, function(v) ctx.config.range = v end, "%.0f")
    slider(pages.Radar, "Tag size", 0.75, 1.5, 0.05, function() return ctx.config.tagScale end, function(v) ctx.config.tagScale = v end, "%.2f×")
    toggle(pages.Radar, "Pursuit direction & closing cue", function() return ctx.config.pursuit end, function(v) ctx.config.pursuit = v end)
    local radarStatus = note(pages.Radar, "Waiting for minimap", 24)
    note(pages.Radar, "Actual team colours are used throughout. P marks police on the minimap; POLICE labels and the finder help locate officers. Only available positions are shown.", 64)

    toggle(pages.Camera, "Zoom unlocker", function() return ctx.config.zoom end, function(v) ctx.config.zoom = v end)
    slider(pages.Camera, "Maximum zoom · studs", 100, 1500, 50, function() return ctx.config.zoomDistance end,
        function(v) ctx.config.zoomDistance = v end, "%.0f")
    local cameraStatus = note(pages.Camera, "Zoom ready", 38)
    note(pages.Camera, "Use the mouse wheel to zoom. Cockpit cameras and cutscenes keep their own controls. Disable zoom unlocker to restore the game's zoom range.", 58)

    toggle(pages.Settings, "Compact driving HUD", function() return ctx.config.hud end, function(v) ctx.config.hud = v end)
    toggle(pages.Settings, "Anti-AFK", function() return ctx.config.antiIdle end, function(v) ctx.config.antiIdle = v end)
    cycle(pages.Settings, "Vehicle preset file", {"Auto", "volt", "estate", "other"},
        {Auto = "Automatic detection", volt = "Chancellor Volt", estate = "Police Valkora Estate", other = "Other vehicle"},
        function() return ctx.config.profileChoice end, function(v) ctx.config.profileChoice = v end)
    note(pages.Settings, "Each vehicle profile saves separately. Select Police Valkora Estate here if its spawned model cannot be identified automatically.", 48)
    local function action(label, callback)
        local r = row(pages.Settings, 33)
        local b = button(r, label)
        b.Size, b.TextColor3 = UDim2.fromScale(1, 1), C.text
        scope:connect(b.Activated, callback)
    end
    action("Copy compact status report", function()
        if type(ctx.capabilities.clipboard) == "function" then
            local ok = pcall(ctx.capabilities.clipboard, ctx.report())
            ctx.notice = if ok then "Status report copied" else "Clipboard unavailable"
        else ctx.notice = "Clipboard unavailable" end
        ctx.noticeUntil = ctx.now() + 4
        api:update()
    end)
    slider(pages.Settings, "Menu size", 0.75, 1.15, 0.05, function() return ctx.config.menuScale end,
        function(v) ctx.config.menuScale = v end, "%.2f×")
    action("Reset current driving profile", function()
        ctx.config.profiles[ctx.vehicle.key] = Core.preset("Stock"); ctx.changed(); api:update()
    end)
    action("Unload & restore vehicle", function() ctx.unload() end)
    note(pages.Settings, "Right Shift toggles this window. Driving keys remain yours. Exit the car or unload to remove assistance and restore steering.", 50)

    local hud = make("Frame", {Name = "DrivingHUD", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18),
        Size = UDim2.fromOffset(530, 52), BackgroundColor3 = C.bg, BackgroundTransparency = 0.12, BorderSizePixel = 0}, ctx.gui)
    round(hud, 10)
    local hudScale = make("UIScale", {Scale = 1}, hud)
    local hudTop, hudBottom = text(hud, "", 12), text(hud, "", 10, C.muted)
    hudTop.Position, hudTop.Size = UDim2.fromOffset(13, 7), UDim2.new(1, -26, 0, 18)
    hudBottom.Position, hudBottom.Size = UDim2.fromOffset(13, 28), UDim2.new(1, -26, 0, 16)

    local function place(x, y)
        local viewport = ctx.services.Workspace.CurrentCamera and ctx.services.Workspace.CurrentCamera.ViewportSize
        if not viewport then return end
        window.Position = UDim2.fromOffset(math.clamp(x, 4, math.max(4, viewport.X - window.AbsoluteSize.X - 4)),
            math.clamp(y, 4, math.max(4, viewport.Y - window.AbsoluteSize.Y - 4)))
    end
    function api:setOpen(open)
        self.open, window.Visible = open, open
        activeSlider, drag, dragInput = nil, nil, nil
    end
    scope:connect(hide.Activated, function() api:setOpen(false) end)
    scope:connect(header.InputBegan, function(event)
        if event.UserInputType == Enum.UserInputType.MouseButton1 or event.UserInputType == Enum.UserInputType.Touch then
            if event.Position.X >= hide.AbsolutePosition.X then return end
            drag, dragInput = {x = event.Position.X, y = event.Position.Y, position = window.AbsolutePosition}, event
        end
    end)
    scope:connect(input.InputChanged, function(event)
        if not api.open then return end
        if event.UserInputType ~= Enum.UserInputType.MouseMovement and event ~= dragInput then return end
        if activeSlider then activeSlider(event.Position.X)
        elseif drag then place(drag.position.X + event.Position.X - drag.x, drag.position.Y + event.Position.Y - drag.y) end
    end)
    scope:connect(input.InputEnded, function(event)
        if event.UserInputType == Enum.UserInputType.MouseButton1 or event == dragInput then activeSlider, drag, dragInput = nil, nil, nil end
    end)
    scope:connect(input.WindowFocusReleased, function() activeSlider, drag, dragInput = nil, nil, nil end)
    function api:update()
        if scope.closed then return end
        for _, f in refreshers do f() end
        for name, tab in pairs(tabButtons) do
            tab.BackgroundColor3, tab.TextColor3 = if name == currentTab then C.accentBg else C.panel, if name == currentTab then C.accent else C.muted
        end
        vehicleName.Text = ctx.vehicle.name
        vehicleDetail.Text = ctx.vehicle.status .. " · " .. ctx.vehicle.steeringStatus
        speedDetail.Text = string.format("Actual %.0f mph · peak %.0f · target %s", ctx.vehicle.speed, ctx.vehicle.peak,
            if ctx.vehicle.targetSpeed then string.format("~%.0f mph", ctx.vehicle.targetSpeed) else "unavailable / stock")
        radarStatus.Text = ctx.visuals.mapStatus .. " · " .. tostring(ctx.visuals.count) .. " targets"
        wantedStatus.Text = ctx.visuals.wantedCue
        wantedRoster.Text = ctx.visuals.wantedRosterText
        cameraStatus.Text = ctx.camera.status
        footer.Text = if ctx.notice and ctx.now() < ctx.noticeUntil then ctx.notice else "Right Shift · " .. ctx.persistenceStatus
        hud.Visible = ctx.config.hud
        hudTop.Text = if ctx.vehicle.current then string.format("%.0f mph  ·  %s  ·  %s", ctx.vehicle.speed, ctx.vehicle.name, ctx.vehicle.status)
            else "On foot · " .. (ctx.player.Team and ctx.player.Team.Name or "No team")
        hudBottom.Text = if ctx.config.wantedFinder and Core.isPolice(ctx.player.Team and ctx.player.Team.Name) then ctx.visuals.wantedCue
            elseif ctx.config.policeFinder then ctx.visuals.policeCue
            elseif ctx.config.pursuit then ctx.visuals.threat else ctx.vehicle.steeringStatus
        local camera = ctx.services.Workspace.CurrentCamera
        local viewport = camera and camera.ViewportSize
        if viewport and (viewport ~= lastViewport or lastScale ~= ctx.config.menuScale) then
            local first = lastViewport == nil
            lastViewport = viewport
            lastScale = ctx.config.menuScale
            scale.Scale = math.clamp(math.min((viewport.X - 30) / 448, (viewport.Y - 35) / 530, lastScale), 0.5, 1.15)
            hudScale.Scale = math.clamp((viewport.X - 24) / 530, 0.5, 1)
            if first then place(viewport.X - 448 * scale.Scale - 24, math.max(12, (viewport.Y - 530 * scale.Scale) / 2))
            else place(window.AbsolutePosition.X, window.AbsolutePosition.Y) end
        end
    end
    api:update()
    return api
end

return UI


end)()

if not game:IsLoaded() then game.Loaded:Wait() end
local services = {}
for _, name in {"Players", "RunService", "UserInputService", "Workspace", "HttpService"} do
    services[name] = game:GetService(name)
end
local player = services.Players.LocalPlayer
if not player then warn("[VEXED BVS] Local player unavailable."); return end
local guiParent = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui", 10)
if not guiParent then warn("[VEXED BVS] PlayerGui unavailable."); return end
local previous = guiParent:FindFirstChild("VexedBVSHub")
if previous then
    if previous:GetAttribute("Owner") ~= Core.OWNER then
        warn("[VEXED BVS] Another interface has the same name.")
        return
    end
    local control = previous:FindFirstChild("Control")
    if control and control:IsA("BindableFunction") then
        local ok, status = pcall(function() return control:Invoke("status") end)
        if ok and type(status) == "table" and status.owner == Core.OWNER and status.running then
            if status.version == Core.VERSION then control:Invoke("show"); return status end
            local unloaded, result = pcall(function() return control:Invoke("unload") end)
            if not unloaded or result ~= true then warn("[VEXED BVS] Existing hub could not unload."); return end
        end
    end
    if previous.Parent then previous:Destroy() end
end

local dbg = debug or {}
local capabilities = {
    getsenv = if type(getsenv) == "function" then getsenv else nil,
    getupvalues = if type(getupvalues) == "function" then getupvalues else dbg.getupvalues,
    readfile = if type(readfile) == "function" then readfile else nil,
    writefile = if type(writefile) == "function" then writefile else nil,
    makefolder = if type(makefolder) == "function" then makefolder else nil,
    clipboard = if type(setclipboard) == "function" then setclipboard else nil,
    requireModule = require,
}
local settingsFile = "VexedBVS/settings-v1.json"
local rawSettings
if capabilities.readfile then
    local ok, text = pcall(capabilities.readfile, settingsFile)
    if ok and type(text) == "string" and #text <= 32768 then
        local decoded, data = pcall(function() return services.HttpService:JSONDecode(text) end)
        if decoded then rawSettings = data end
    end
end
local scope = Scope.new()
local ctx = {scope = scope, services = services, player = player, guiParent = guiParent,
    capabilities = capabilities, config = Core.config(rawSettings), now = os.clock,
    persistenceStatus = if capabilities.writefile then "settings ready" else "session settings",
    faults = {}, errors = {}, lastErrors = {}, dirty = false, saveAt = math.huge, focused = true, noticeUntil = 0,
    started = os.clock(), updates = 0, physics = 0, running = true}
local gui = scope:own(Instance.new("ScreenGui"))
gui.Name, gui.ResetOnSpawn, gui.ZIndexBehavior, gui.DisplayOrder = "VexedBVSHub", false, Enum.ZIndexBehavior.Sibling, 90
gui:SetAttribute("Owner", Core.OWNER)
gui:SetAttribute("Version", Core.VERSION)
gui.Parent, ctx.gui = guiParent, gui
local control = Instance.new("BindableFunction")
control.Name, control.Parent = "Control", gui

local function save()
    if not ctx.dirty or not capabilities.writefile then return end
    if capabilities.makefolder then pcall(capabilities.makefolder, "VexedBVS") end
    local ok = pcall(function()
        local encoded = services.HttpService:JSONEncode(Core.config(ctx.config))
        capabilities.writefile(settingsFile, encoded)
        if capabilities.readfile and capabilities.readfile(settingsFile) ~= encoded then error("Settings readback failed") end
    end)
    ctx.persistenceStatus = if ok then "settings saved" else "settings could not save"
    -- A failed write is retried only after another user change.
    ctx.dirty, ctx.saveAt = false, math.huge
end

function ctx.inputBlocked()
    if not ctx.focused or services.UserInputService:GetFocusedTextBox() then return true end
    local ok, focused = pcall(function()
        return game:GetService("TextChatService").ChatInputBarConfiguration.IsFocused
    end)
    return ok and focused == true
end
function ctx.changed()
    ctx.dirty, ctx.saveAt = true, ctx.now() + 0.7
    if ctx.vehicle then ctx.vehicle:refresh() end
    if ctx.camera then ctx.camera:update() end
end
function ctx.report()
    local v = ctx.vehicle
    return services.HttpService:JSONEncode({schema = 1, version = Core.VERSION,
        place = game.PlaceId, placeVersion = game.PlaceVersion, seconds = math.floor(ctx.now() - ctx.started),
        profile = v and v.key, vehicle = v and v.name, driver = v and v:isDriver(),
        speed = v and math.floor(v.speed * 10) / 10, grounded = v and v.ground,
        peakMph = v and v.peak, nativeWheelCapMph = v and v.nativeSpeed, speedTargetMph = v and v.targetSpeed,
        wheelTargetsAdjusted = v and v.motorAdjusted,
        steering = v and v.steeringStatus, state = v and v.status,
        assistAcceleration = v and math.floor(v.applied * 10) / 10,
        recoveries = v and v.recoveries, rebinds = v and v.rebinds,
        handlingGuard = v and v.status == "Handling stabilising - assist paused",
        map = ctx.visuals and ctx.visuals.mapStatus, streamedTargets = ctx.visuals and ctx.visuals.count,
        policeOnTeam = ctx.visuals and ctx.visuals.policeTotal, policeContacts = ctx.visuals and ctx.visuals.policeContacts,
        wantedConfirmed = ctx.visuals and ctx.visuals.wantedTotal, wantedLocated = ctx.visuals and ctx.visuals.wantedContacts,
        wantedCue = ctx.visuals and ctx.visuals.wantedCue,
        colours = "Actual team colours", zoom = ctx.camera and ctx.camera.status,
        profileSettings = v and Core.profile(v:profile()), faults = ctx.faults, errors = ctx.errors, lastErrors = ctx.lastErrors,
        updates = ctx.updates, physicsSteps = ctx.physics, saving = ctx.persistenceStatus,
        serverAcceptance = "unmeasured"})
end
function ctx.unload()
    if not ctx.running then return true end
    ctx.running = false
    save()
    scope:close()
    return true
end
local function guarded(name, callback)
    if ctx.faults[name] then return end
    local ok, message = pcall(callback)
    if not ok then
        ctx.lastErrors[name] = string.sub(tostring(message), 1, 180)
        if name == "driving" and ctx.vehicle then pcall(function() ctx.vehicle:halt() end) end
        ctx.errors[name] = (ctx.errors[name] or 0) + 1
        if ctx.errors[name] >= 3 then
            ctx.faults[name] = true
            if name == "driving" then
                if ctx.vehicle then pcall(function() ctx.vehicle:clear() end) end
                ctx.notice, ctx.noticeUntil = "Driving assistance paused after an error", ctx.now() + 10
            elseif name == "radar" and ctx.visuals then
                pcall(function() ctx.visuals:halt() end)
            end
            warn("[VEXED BVS] " .. name .. " paused: " .. string.sub(tostring(message), 1, 180))
        end
    end
end

local started, failure = pcall(function()
    ctx.vehicle = Vehicle.new(ctx)
    ctx.visuals = Visuals.new(ctx)
    ctx.camera = Camera.new(ctx)
    ctx.camera:update()
    ctx.ui = UI.new(ctx)
    control.OnInvoke = function(command)
        if command == "status" then return {owner = Core.OWNER, version = Core.VERSION, running = ctx.running, schema = 1}
        elseif command == "show" then ctx.ui:setOpen(true); return true
        elseif command == "report" then return ctx.report()
        elseif command == "unload" then return ctx.unload() end
        return nil
    end
    scope:connect(services.UserInputService.InputBegan, function(event, processed)
        if event.KeyCode == Enum.KeyCode.RightShift and not processed and not services.UserInputService:GetFocusedTextBox() then
            ctx.ui:setOpen(not ctx.ui.open)
        end
    end)
    scope:connect(services.UserInputService.WindowFocusReleased, function()
        ctx.focused = false
        ctx.vehicle:halt()
    end)
    scope:connect(services.UserInputService.WindowFocused, function() ctx.focused = true end)
    scope:connect(player.Idled, function()
        if not ctx.config.antiIdle then return end
        pcall(function()
            local virtual = game:GetService("VirtualUser")
            virtual:CaptureController()
            virtual:ClickButton2(Vector2.new(0, 0))
        end)
    end)
    local updateAt, menuAt, renderAt = 0, 0, 0
    scope:connect(services.RunService.Heartbeat, function()
        local now = ctx.now()
        if now >= ctx.saveAt then save() end
        -- Wheel contact is sampled at its own ~8 Hz cadence, not tied to the slower UI update.
        guarded("driving", function() ctx.vehicle:sampleGround(now) end)
        if now < updateAt then return end
        updateAt, ctx.updates = now + 0.1, ctx.updates + 1
        guarded("driving", function() ctx.vehicle:discover(now) end)
        guarded("radar", function() ctx.visuals:update(now) end)
        if now >= menuAt then
            menuAt = now + 0.2
            guarded("camera", function() ctx.camera:update() end)
            guarded("menu", function() ctx.ui:update() end)
        end
    end)
    scope:connect(services.RunService.PreSimulation, function(dt)
        ctx.physics += 1
        if not Core.finite(dt) or dt <= 0 or dt > 0.1 or ctx.faults.driving then ctx.vehicle:halt(); return end
        guarded("driving", function() ctx.vehicle:step(dt, ctx.now()) end)
    end)
    scope:connect(services.RunService.RenderStepped, function()
        local now = ctx.now()
        if now < renderAt then return end
        renderAt = now + 1 / 30
        guarded("radar", function() ctx.visuals:render() end)
    end)
    scope:connect(player.CharacterRemoving, function() ctx.vehicle:clear() end)
    scope:connect(gui.Destroying, function() if ctx.running then ctx.unload() end end)
end)
if not started then
    ctx.unload()
    warn("[VEXED BVS] Startup stopped: " .. string.sub(tostring(failure), 1, 180))
    return
end
print("[VEXED BVS] " .. Core.VERSION .. " ready. Right Shift opens the menu. Choose Road or Pursuit in Drive.")
return {owner = Core.OWNER, version = Core.VERSION, running = true, schema = 1}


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
    local lastCurb, stuckSince, groundPoint = -10, nil, nil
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
        self.speed, self.ground, self.applied = 0, false, 0
        self.targetSpeed, self.nativeSpeed, self.motorAdjusted = nil, nil, 0
        smoothForward, smoothLateral = 0, 0
        if ctx.config.profileChoice ~= "Auto" then self.key = ctx.config.profileChoice end
        self.name, self.status, self.steeringStatus = "On foot · " .. profileNames[self.key], "Enter the driver's seat", "Not driving"
        groundPoint, stuckSince = nil, nil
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
        if changed then
            if current.drivetrain then current.drivetrain:restore() end
            current.wheels, current.layout = fresh, layout
            current.drivetrain = Drivetrain.new(fresh, layout)
        end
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
        local contacts, sum = 0, Vector3.zero
        for _, wheel in current.wheels do
            if wheel.Parent then
                local radius = math.max(wheel.Size.X, wheel.Size.Y) / 2
                local hit = s.Workspace:Raycast(wheel.Position, Vector3.new(0, -(radius + 0.65), 0), ray)
                if hit and hit.Normal.Y > 0.45 then contacts += 1; sum += hit.Position end
            end
        end
        self.ground = contacts >= math.min(2, #current.wheels) and #current.wheels >= 2
        groundPoint = if contacts > 0 then sum / contacts else nil
    end

    function api:step(dt, now)
        if not current then return end
        current.force.Force = Vector3.zero
        self.applied = 0
        if not self:isDriver() then self:clear(); return end
        local seat, p = current.seat, self:profile()
        if seat.Anchored then self:halt(); self.status = "Vehicle anchored"; return end
        local velocity = seat.AssemblyLinearVelocity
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
            throttle = throttle, brake = brake, gear = gear, steer = Core.number(value(values, "SteerT", seat.SteerFloat), 0, -1, 1)}
        self.nativeSpeed = current.drivetrain and current.drivetrain:read()
        self.targetSpeed = if p.acceleration then Core.speedTarget(self.nativeSpeed, p) else nil
        sample.nativeCap = self.nativeSpeed
        if current.drivetrain then
            current.drivetrain:step(p, sample, dt)
            self.motorAdjusted = current.drivetrain.changed
        end
        local ax, ay = Core.acceleration(sample, p, dt)
        if sample.blocked or sample.park or not sample.engine or not sample.grounded or sample.up < 0.65 then
            smoothForward, smoothLateral = 0, 0
        else
            smoothForward = Core.approach(smoothForward, ax, 12 * dt)
            smoothLateral = Core.approach(smoothLateral, ay, 18 * dt)
            if brake > 0.05 and gear > 0 then smoothForward = math.min(0, smoothForward) end
        end
        local mass = seat.AssemblyMass
        if Core.finite(mass) and mass > 0 and not seat.Anchored then
            current.force.Force = (forward * smoothForward + right * smoothLateral) * mass
            self.applied = math.sqrt(smoothForward * smoothForward + smoothLateral * smoothLateral)
        end
        self.status = if sample.blocked then "Paused while typing or controls are open"
            elseif not sample.engine then "Engine off"
            elseif sample.park then "Parking brake on"
            elseif not sample.grounded then "Waiting for wheel contact"
            elseif self.applied > 0.05 then "Driving assistance active" else "Ready"

        if not p.curb or sample.blocked or sample.park or not sample.engine or not self.ground or sample.up < 0.9
            or gear <= 0 or throttle < 0.65 or brake > 0.05 or self.speed > 1.5 then stuckSince = nil; return end
        stuckSince = stuckSince or now
        if now - stuckSince < 1.4 or now - lastCurb < 5 or not groundPoint then return end
        -- A short low obstacle with clear space above it, not an upright wall.
        local front = 0
        for _, wheel in current.wheels do front = math.max(front, (wheel.Position - seat.Position):Dot(forward) + wheel.Size.X / 2) end
        local origin = Vector3.new(seat.Position.X, groundPoint.Y + 0.45, seat.Position.Z) + forward * front
        local low = s.Workspace:Raycast(origin - forward * 0.6, forward * 2.8, ray)
        local high = s.Workspace:Raycast(origin + Vector3.new(0, 1.7, 0) - forward * 0.6, forward * 2.8, ray)
        local ceiling = s.Workspace:Raycast(seat.Position, Vector3.new(0, 4, 0), ray)
        if low and not high and not ceiling and low.Normal.Y < 0.65 and Core.finite(mass) and mass > 0 then
            seat:ApplyImpulse((forward * 2.5 + Vector3.new(0, 2.8, 0)) * mass)
            self.recoveries += 1
            lastCurb, stuckSince = now, nil
        end
    end

    function api:halt()
        if current and current.force then current.force.Force = Vector3.zero end
        if current and current.drivetrain then current.drivetrain:restore() end
        smoothForward, smoothLateral = 0, 0
        self.applied = 0
    end
    selectProfile()
    return api
end

return Vehicle

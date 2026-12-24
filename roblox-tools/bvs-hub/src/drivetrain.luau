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

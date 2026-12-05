local kit = fixture()
local m = kit:load(MODULES)
local Scope, Steering, C = m.Scope, m.Steering, m.Core
local t = {a = 10, b = 20}
local patch = Scope.patch(t, {"a", "b"})
t.a = 11; assert(patch:set("a", 50) == false and t.a == 11)
assert(patch:set("b", 30)); patch:restore(); assert(t.b == 20 and t.a == 11)
local cleanup = Scope.new(); local cleaned = 0
cleanup:add(function() cleaned += 1 end)
cleanup:add(function() error("intentional cleanup failure") end)
cleanup:close(); cleanup:close(); assert(cleaned == 1 and cleanup.errors == 1)

local times = {}
for _, hz in {30, 60, 120, 240} do
    kit:vehicle()
    local position, clock, profile = 0, 0, C.preset("Road")
    local native = function() position = math.min(1, position + kit.tune.SteerSpeed) end
    local env = {Steering = native}
    local binding = {env = env, native = native, tune = kit.tune}
    local adapter = Steering.attach(binding, function() return profile end, function() return true end, function() return clock end)
    while position < 1 do clock += 1 / hz; env.Steering() end
    table.insert(times, clock)
    assert(adapter.calls > 0 and kit.tune.MinSteer == 0 and kit.tune.SteerDecay == 330)
    profile.steering = false; adapter:refresh()
    assert(kit.tune.SteerSpeed == 0.03 and kit.tune.MinSteer == 0)
    profile.steering = true; clock += 1 / hz; env.Steering()
    kit.tune.SteerSpeed = 0.29 -- A later owner must survive cleanup.
    clock += 1 / hz; env.Steering(); assert(adapter.conflict and kit.tune.SteerSpeed == 0.29)
    local replacement = function() end; env.Steering = replacement
    adapter:restore(); assert(env.Steering == replacement and kit.tune.SteerSpeed == 0.29 and kit.tune.MinSteer == 0)
end
local low, high = math.min(unpack(times)), math.max(unpack(times))
assert(high - low < 0.04, "Steering should take similar time at 30–240 callbacks per second")
kit:vehicle()
local drive = kit.interface:FindFirstChild("Drive")
assert(Steering.resolve(drive, {}) == nil)
local resolved = assert(Steering.resolve(drive, {getsenv = kit.env.getsenv, getupvalues = kit.env.getupvalues}))
assert(resolved.tune == kit.tune)
kit.upvalues[kit.native.Steering] = {kit.tune, C.copy(kit.tune)}
local rejected, reason = Steering.resolve(drive, {getsenv = kit.env.getsenv, getupvalues = kit.env.getupvalues})
assert(not rejected and string.find(reason, "Ambiguous"))
print("PASS steering: 30–240 Hz timing, toggle restoration, conflicting owners and unsupported adapters")

local kit = fixture()
local m = kit:load(MODULES)
local C = m.Core
local config = C.config({schema = 1, range = math.huge, tagScale = -99, policy = "bogus", profiles = {
    volt = {speedGain = 9999, strength = 0 / 0, response = 999, acceleration = "true", handlingRevision = 3}, estate = {speedGain = 8}}, unexpected = true})
assert(config.range == 3000 and config.tagScale == 0.75 and config.policy == "Sides")
assert(config.profiles.volt.speedGain == 12 and config.profiles.volt.strength == 1 and config.profiles.volt.response == 1.25)
assert(config.profiles.volt.launch == true and config.profiles.volt.acceleration == false and config.profiles.estate.speedGain == 8 and config.unexpected == nil)
assert(math.abs(C.speedTarget(78, C.preset("Road")) - 84.24) < 1e-8)
assert(math.abs(C.speedTarget(78, C.preset("Pursuit")) - 87.36) < 1e-8)
assert(C.speedTarget(nil, C.preset("Road")) == nil)
local migrated = C.profile({preset="Pursuit",topSpeed=160,curb=true,response=1.55})
assert(migrated.speedGain == 10 and migrated.curb == false and migrated.response == 1.12 and migrated.topSpeed == nil)
config.profiles.volt.steering = true
assert(config.profiles.estate.steering == false and C.config(nil).profiles.volt.steering == false)
assert(C.config({schema = 100, radar = false}).radar == true)
assert(C.relation("Civilian", "Police Officer", nil, "Sides") == "enemy")
assert(C.relation("Police Officer", "Paramedic", nil, "Sides") == "ally")
assert(C.relation("Police Officer", "Civilian", nil, "Wanted") == "neutral")
assert(C.relation("Police Officer", "Civilian", 0, "Wanted") == "neutral")
assert(C.relation("Police Officer", "Civilian", 2, "Wanted") == "enemy")
assert(C.relation("Civilian", "Paramedic", 0, "Wanted") == "neutral")
assert(C.relation(nil, "Police Officer", 0, "Sides") == "neutral")
assert(C.stars("☆☆☆") == 0 and C.stars("★") == 1 and C.stars("☆★☆") == 1 and C.stars("  ") == 0 and C.stars("") == nil)
assert(C.profileId(nil, "AsurePoliceWMER") == "estate")
assert(C.profileId(nil, "Asure_Car") == "other")
kit:vehicle("Owner Vehicle")
assert(C.profileId(kit.tune, "Owner Vehicle") == "volt")
assert(C.isTune(kit.tune))
local invalid = C.copy(kit.tune); invalid.SteerDecay = 0
assert(not C.isTune(invalid))

local p = C.preset("Pursuit")
local sample = {driver = true, grounded = true, engine = true, blocked = false, park = false, up = 1,
    forward = 20, lateral = 5, gear = 1, throttle = 1, brake = 0, steer = 0, yaw = 0, nativeCap = 78}
local ax, ay = C.acceleration(sample, p, 1 / 60)
assert(ax > 0 and ax <= 6.5 and ay < 0 and math.abs(ay) <= 2.2)
for _, gate in {"driver", "grounded", "engine"} do
    local blocked = C.copy(sample); blocked[gate] = false
    local x, y = C.acceleration(blocked, p, 1 / 60); assert(x == 0 and y == 0, gate)
end
for _, gate in {"park", "blocked"} do
    local blocked = C.copy(sample); blocked[gate] = true
    local x, y = C.acceleration(blocked, p, 1 / 60); assert(x == 0 and y == 0, gate)
end
sample.up = 0.4; assert(C.acceleration(sample, p, 1 / 60) == 0); sample.up = 1
sample.forward = 470; assert(C.acceleration(sample, p, 1 / 60) == 0, "No abrupt overspeed brake")
sample.forward, sample.brake = 20, 1; assert(C.acceleration(sample, p, 1 / 60) < 0)
sample.forward, sample.gear, sample.brake, sample.lateral = -20, -1, 0, 0
assert(C.acceleration(sample, p, 1 / 60) == 0, "Reverse stays native")
sample.forward, sample.gear, sample.throttle = 20, 0, 1
assert(C.acceleration(sample, p, 1 / 60) == 0, "Neutral must not receive acceleration")
for _, dt in {1 / 30, 1 / 60, 1 / 144} do
    sample.forward, sample.gear, sample.throttle, sample.brake = 4.01, 1, 0, 1
    local brake = C.acceleration(sample, p, dt)
    assert(sample.forward + brake * dt >= 0, "Assistance must not reverse the car")
end
-- Launch help fades with speed and cannot actuate while cornering or slipping.
local launch = C.preset("Road")
local fromRest = C.copy(sample)
fromRest.forward, fromRest.lateral, fromRest.gear, fromRest.throttle = 0, 0, 1, 1
fromRest.brake, fromRest.steer, fromRest.yaw = 0, 0, 0
local launchAcceleration = C.acceleration(fromRest, launch, 1 / 60)
launch.launch = false
local withoutLaunch = C.acceleration(fromRest, launch, 1 / 60)
assert(launchAcceleration > withoutLaunch and launchAcceleration < 7)
launch.launch = true
fromRest.steer = 0.5
assert(math.abs(C.acceleration(fromRest, launch, 1 / 60) - withoutLaunch * 0.999) < 1)
fromRest.steer = 0
fromRest.yaw = 1.1
assert(C.unstable(fromRest, 0))
fromRest.yaw = 0
fromRest.lateral = 15
assert(C.unstable(fromRest, 0) == false)
fromRest.lateral, fromRest.forward = 0, 35
assert(C.unstable(fromRest, 150))
local noAssist = C.preset("Stock")
local x, y = C.acceleration(sample, noAssist, 1 / 60); assert(x == 0 and y == 0)

local cx, cy = C.project(0, 0, -10, 70, 350, 250, 15)
assert(math.abs(cx - 175) < 1e-8 and math.abs(cy - 125) < 1e-8)
assert(C.project(0, 0, 2, 70, 350, 250, 15) == nil)
assert(C.project(100, 0, -10, 70, 350, 250, 15) == nil)
assert(C.project(0, 0, -10, 70, 0, 250, 15) == nil)
local nearCornerX = -10 * math.tan(math.rad(35)) * 350 / 250 * 0.99
local nearCornerY = 10 * math.tan(math.rad(35)) * 0.99
assert(C.project(nearCornerX, nearCornerY, -10, 70, 350, 250, 20) == nil)
assert(C.mapDivide({Divide = 8}) == 8)
assert(math.abs(C.mapDivide({Map = {images = {{size = {X = 3967.5, Y = 8873.2}}, {size = {X = 5734.7, Y = 8769.2}}}}}) - 8873.2 / 1024) < 1e-8)
assert(C.mapDivide({Map = {mapId = 1, size = {X = 500, Y = 500}}}) == 1)
assert(C.mapDivide({}) == nil)
local distance, closing = C.closing(0, -100, 0, 10)
assert(distance == 100 and closing == 10)
assert(select(2, C.closing(0, -100, 0, -10)) == -10)
print("PASS core: settings, role/wanted policy, vehicle identity, force gates and minimap projection")


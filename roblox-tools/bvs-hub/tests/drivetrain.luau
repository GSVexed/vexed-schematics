local kit = fixture()
kit:vehicle()
local m = kit:load(MODULES)
local wheels = kit.car:FindFirstChild("Wheels"):GetChildren()
local adapter = m.Drivetrain.new(wheels, "FWD")
assert(#adapter.entries == 2)
local native = kit.vec(0,0,103.4)
local p = m.Core.preset("Road")
local s = {driver=true,grounded=true,engine=true,blocked=false,park=false,up=1,gear=1,brake=0,throttle=1,forward=20,yaw=0}
for _ = 1,120 do
    for _, wheel in wheels do wheel:FindFirstChild("#AV").AngularVelocity = native end
    adapter:step(p,s,1/60)
end
for _, wheel in wheels do
    local motor=wheel:FindFirstChild("#AV")
    if wheel.Name=="FL" or wheel.Name=="FR" then
        assert(math.abs(motor.AngularVelocity.Magnitude/native.Magnitude-1.08)<1e-8)
    else assert(motor.AngularVelocity==native,"FWD must retain its actual driven wheels") end
end
local base = adapter.nativeMph
for _=1,120 do adapter:step(p,s,1/60) end
assert(math.abs(adapter.nativeMph-base)<1e-8, "Owned writes must not compound the inferred stock cap")
s.brake=1
adapter:step(p,s,1/60)
assert(adapter.changed==0 and wheels[1]:FindFirstChild("#AV").AngularVelocity==native)
s.brake=0;s.gear=-1
adapter:step(p,s,1/60);assert(adapter.changed==0,"Reverse stays native")
s.gear=1;s.grounded=false
adapter:step(p,s,1/60);assert(adapter.changed==0,"Airborne motion stays native")
s.grounded=true;s.unstable=true
adapter:step(p,s,1/60);assert(adapter.changed==0,"Spins pause wheel assistance")
s.unstable=false;adapter:step(p,s,1/60)
local front=wheels[1]:FindFirstChild("#AV")
local other=kit.vec(0,0,0)
front.AngularVelocity=other
adapter:restore();assert(front.AngularVelocity==other,"Do not overwrite a newer native brake command")
kit:load(BUNDLE);kit:frames(30);kit:click("Road")
local before = kit.seat.AssemblyLinearVelocity
kit:frames(30)
local r=kit:report()
assert(r.speedTargetMph and r.speedTargetMph/r.nativeWheelCapMph<=1.080001)
assert(kit.seat.AssemblyLinearVelocity==before,"Assistance must not assign vehicle velocity")
assert(r.assistAcceleration<=6.60001 and (not kit.impulses or #kit.impulses==0))
kit:control():Invoke("unload")
print("PASS drivetrain: relative top-speed targets, native brake/gear preservation, non-compounding restoration and bounded smooth assistance")


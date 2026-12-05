-- Curb impulses are retired entirely; existing saved configurations cannot re-enable them.
local kit = fixture()
kit:vehicle()
kit.files["VexedBVS/settings-v1.json"] = kit.services.HttpService:JSONEncode({
    schema = 1, profiles = {volt = {preset = "Custom", acceleration = true, curb = true, handlingRevision = 2}}
})
kit:load(BUNDLE); kit:frames(40)
assert(kit:report().profileSettings.curb == false)
for _=1,10 do
    kit:frames(60)
    assert(not kit.impulses or #kit.impulses==0)
end
assert(kit:report().recoveries == 0)
kit:control():Invoke("unload")
kit = fixture();kit:vehicle()
local passenger = kit.object("VehicleSeat", "PassengerSeat", kit.car, {Occupant = kit.humanoid})
kit.humanoid.SeatPart = passenger
kit:load(BUNDLE);kit:frames(60);kit:click("Pursuit");kit:frames(30)
assert(not passenger:FindFirstChild("VexedBVSForce") and not kit.seat:FindFirstChild("VexedBVSForce"))
assert(kit:report().driver == false)
kit:control():Invoke("unload")
print("PASS curb: impulse recovery removed, saved settings migrated, passenger-seat isolation")

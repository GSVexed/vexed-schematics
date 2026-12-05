local function session(wall)
    local kit = fixture()
    kit:vehicle(); kit:load(BUNDLE); kit:frames(20)
    kit:click("Road"); kit:click("Low curb recovery")
    kit.raycast = function(origin, direction)
        if direction.Y < 0 then return {Position = kit.vec(origin.X, -1, origin.Z), Normal = kit.vec(0, 1, 0)} end
        if direction.Y == 0 and (wall or origin.Y < 0.5) then
            return {Position = origin + direction / 2, Normal = kit.vec(0, 0, 1)}
        end
        return nil
    end
    return kit
end
local kit = session(false)
kit:frames(120)
assert(kit.impulses and #kit.impulses == 1)
local delta = kit.impulses[1] / kit.seat.AssemblyMass
assert(delta.Y == 2.8 and math.abs(delta.Z) == 2.5, "Recovery impulse must have bounded magnitude")
kit:frames(180); assert(#kit.impulses == 1, "Recovery must observe its cooldown")
kit:frames(180); assert(#kit.impulses == 2)
kit.values.PBrake.Value = true
kit:frames(400); assert(#kit.impulses == 2, "Parking brake must suppress recovery")
kit:control():Invoke("unload")
kit = session(true); kit:frames(500)
assert(not kit.impulses, "An upright wall must not be treated as a curb")
kit:control():Invoke("unload")
kit = fixture(); kit:vehicle()
local passenger = kit.object("VehicleSeat", "PassengerSeat", kit.car, {Occupant = kit.humanoid})
kit.humanoid.SeatPart = passenger
kit:load(BUNDLE); kit:frames(60); kit:click("Pursuit"); kit:frames(30)
assert(not passenger:FindFirstChild("VexedBVSForce") and not kit.seat:FindFirstChild("VexedBVSForce"))
assert(kit:report().driver == false)
kit:control():Invoke("unload")
print("PASS curb: obstacle height checks, bounded impulse, cooldown, parking brake and passenger-seat isolation")

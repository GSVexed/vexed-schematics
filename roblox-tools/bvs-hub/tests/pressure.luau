local kit = fixture()
kit:minimap()
kit:load(BUNDLE)
for i = 1, 100 do kit:target("Target" .. i, if i % 2 == 0 then "Police Officer" else "Civilian", kit.vec(i, 0, 0)) end
kit:frames(120)
local root = kit.gui:FindFirstChild("VexedBVSHub")
local function counts()
    local world = kit.services.Workspace:FindFirstChild("VexedBVSTargets")
    local high, tags, all = 0, 0, #kit.gui:GetDescendants() + #world:GetDescendants()
    local nodes = kit.gui:GetDescendants()
    for _, n in world:GetDescendants() do table.insert(nodes,n) end
    for _, node in nodes do
        if node:IsA("Highlight") then high += 1 end
        if node:IsA("BillboardGui") then tags += 1 end
    end
    return high, tags, all
end
local h, t, before = counts()
assert(h == 24 and t == 24 and kit:report().streamedTargets == 100)
local connections = kit:connectionCount()
kit:frames(600)
local h2, t2, after = counts()
assert(h2 == h and t2 == t and before == after and kit:connectionCount() == connections)
assert(#kit.writes == 0 and kit.worldScans == 0 and #kit.warnings == 0)
kit:control():Invoke("unload"); assert(kit:connectionCount() == 0)

-- Driver and passengers share one target. A wanted passenger must remain visible in the car's tag.
kit = fixture(); kit:load(BUNDLE)
local driver = kit:target("OtherDriver", "Civilian", kit.vec(10, 0, 0), 0)
local passenger = kit:target("Passenger", "Civilian", kit.vec(10, 0, 0), 3)
local car = kit.object("Model", "OtherCar", kit.services.Workspace)
kit.object("Folder", "VehicleData", car)
local seat = kit.object("VehicleSeat", "DriveSeat", car, {Position = kit.vec(10, 0, 0)})
local passengerSeat = kit.object("Seat", "PassengerSeat", car)
driver.Character:FindFirstChildOfClass("Humanoid").SeatPart = seat
passenger.Character:FindFirstChildOfClass("Humanoid").SeatPart = passengerSeat
-- Vehicle.find accepts the driver's seat; passenger-seat resolution must find that same vehicle.
kit.player.Team = kit.object("Team", "Police Officer")
kit:click("Target policy")
kit:frames(30)
assert(kit:report().streamedTargets == 1, "One car must not produce multiple targets")
local tags = {}
for _, node in kit.gui:GetDescendants() do
    if node:IsA("BillboardGui") and node.Enabled then table.insert(tags, node:FindFirstChildOfClass("TextLabel").Text) end
end
assert(#tags == 1 and string.find(tags[1], "+1", 1, true) and string.find(tags[1], "★★★", 1, true))
kit:control():Invoke("unload")
print("PASS pressure: bounded marker/outline pools, stable connection counts and occupied-car consolidation")

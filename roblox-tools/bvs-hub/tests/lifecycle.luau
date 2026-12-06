do
    local kit = fixture()
    kit:vehicle()
    local originalNative = kit.native.Steering
    kit:load(BUNDLE); kit:frames(20); kit:click("Road"); kit:frames(15)
    assert(kit.tune.MinSteer == 0 and kit.tune.SteerSpeed > 0.03)
    local voltSeat, voltTune, voltNative = kit.seat, kit.tune, kit.native
    kit:vehicle("AsurePoliceWMER")
    kit.tune.Horsepower, kit.tune.Ratios = 210, {3, 0, 2.4, 1.4, 1}
    kit:frames(30)
    assert(voltTune.MinSteer == 0 and voltNative.Steering == originalNative)
    assert(not voltSeat:FindFirstChild("VexedBVSForce"))
    assert(kit:report().profile == "estate" and not kit:report().profileSettings.acceleration)
    kit:click("Pursuit"); kit:frames(30)
    assert(kit:report().profileSettings.speedGain == 12 and kit.seat:FindFirstChild("VexedBVSForce").Force.Magnitude > 0)
    kit.seat.Anchored = true; kit:frames(2)
    assert(kit.seat:FindFirstChild("VexedBVSForce").Force.Magnitude == 0)
    kit.seat.Anchored = false
    kit.gui:FindFirstChild("VexedBVSHub"):Destroy()
    assert(kit.tune.MinSteer == 0 and not kit.seat:FindFirstChild("VexedBVSForce") and kit:connectionCount() == 0)
end
do
    local kit = fixture()
    kit:vehicle("Owner Vehicle")
    kit.car:FindFirstChild("A-Chassis Tune").props.module = kit.tune
    kit.env.getsenv, kit.env.getupvalues = nil, nil
    kit:load(BUNDLE); kit:frames(30); kit:click("Road"); kit:frames(20)
    assert(kit:report().profile == "volt" and kit:report().steering == "Native steering access unavailable")
    assert(kit.seat:FindFirstChild("VexedBVSForce").Force.Magnitude > 0)
    assert(kit.tune.MinSteer == 0, "A required copy must not be presented as an applied native change")
    assert(#kit.warnings == 0)
    kit:control():Invoke("unload"); assert(kit:connectionCount() == 0)
end
do
    local kit = fixture()
    local new = kit.env.Instance.new
    kit.env.Instance.new = function(class)
        if class == "TextLabel" then error("Simulated GUI initialization failure") end
        return new(class)
    end
    kit:load(BUNDLE)
    assert(not kit.gui:FindFirstChild("VexedBVSHub") and kit:connectionCount() == 0)
    assert(#kit.warnings == 1)
end
do
    local kit = fixture()
    kit:vehicle(); kit:load(BUNDLE); kit:frames(30); kit:click("Road"); kit:frames(20)
    kit.seat.props.CFrame = {} -- Three errors disable and clean up the driving subsystem.
    kit:frames(5)
    assert(kit:report().faults.driving == true and not kit.seat:FindFirstChild("VexedBVSForce"))
    assert(kit.tune.MinSteer == 0)
    kit:control():Invoke("unload"); assert(kit:connectionCount() == 0)
end
do
    local kit = fixture()
    kit:load(BUNDLE); kit:frames(20)
    kit:click("Road"); kit.failWrite = true; kit:frames(60)
    assert(kit:report().saving == "settings could not save" and #kit.writes == 0)
    kit.failWrite = false; kit:frames(60); assert(#kit.writes == 0, "Disk errors must not create an endless retry loop")
    kit:click("Stock"); kit:frames(60); assert(#kit.writes == 1)
    local persisted = kit.files["VexedBVS/settings-v1.json"]
    kit:control():Invoke("unload")
    kit:load(BUNDLE)
    assert(kit:report().profileSettings.preset == "Stock" and kit.files["VexedBVS/settings-v1.json"] == persisted)
    kit:control():Invoke("unload")
end
print("PASS lifecycle: independent car profiles, missing executor APIs, partial startup, fault cleanup and save recovery")


local function rig(F,name,anchored)
    local model=F.create("Model",name or "WaveActor",F.services.Workspace)
    local hum=F.create("Humanoid","Humanoid",model,{Health=100,WalkSpeed=16,MoveDirection=vec(0,0,0)})
    local root=F.create("Part","HumanoidRootPart",model,
        {CFrame=cf(0,0,-20),Size=vec(2,2,1),Anchored=anchored==true,AssemblyLinearVelocity=vec(0,0,0)})
    model.PrimaryPart=root
    return model,root,hum
end
test("anchored generic wave actor wakes from sustained replicated travel",function()
    local F,h,step=setup() local model,root=rig(F,"WaveActor",true)
    step() local e=h.visuals.entries[model]
    expect(e~=nil and not e.highlight,"Generic anchored candidate discovery failed or rendered too early")
    root.CFrame=cf(2,0,-20) step()
    expect(not e.highlight,"Single generic reposition woke too early")
    root.CFrame=cf(4,0,-20) step()
    expect(healthy(e,h,model),"Sustained anchored replicated zombie travel stayed hidden")
    h.scope:destroy()
end)
test("stationary generic humanoid remains filtered",function()
    local F,h,step=setup() local model=rig(F,"WaveActor",true)
    step() local e=h.visuals.entries[model]
    for _=1,12 do step() end
    expect(e~=nil and not e.highlight,"Stationary generic humanoid became zombie ESP")
    h.scope:destroy()
end)
test("anchored in-place bobbing remains filtered",function()
    local F,h,step=setup() local model,root=rig(F,"WaveActor",true)
    step() local e=h.visuals.entries[model]
    for i=1,12 do root.CFrame=cf(i%2==0 and -.8 or .8,0,-20) step() end
    expect(not e.highlight,"In-place generic bobbing was mistaken for travel")
    h.scope:destroy()
end)
test("replicated velocity wakes generic actor immediately",function()
    local F,h,step=setup() local model,root=rig(F,"WaveActor",true)
    root.AssemblyLinearVelocity=vec(4,0,0) step()
    expect(healthy(h.visuals.entries[model],h,model),"Live replicated velocity remained hidden")
    h.scope:destroy()
end)
test("explicit dormant state overrides motion evidence",function()
    local F,h,step=setup() local model,root=rig(F,"WaveActor",true)
    model:SetAttribute("Dormant",true)
    root.AssemblyLinearVelocity=vec(6,0,0) step()
    expect(not h.visuals.entries[model].highlight,"Dormant actor bypassed explicit sleeper state")
    h.scope:destroy()
end)
test("generic zombie mode off still stays off",function()
    local F,h,step=setup() local model,root=rig(F,"WaveActor",true)
    h.cfg.modes.zombies=0
    root.AssemblyLinearVelocity=vec(4,0,0) step()
    expect(not h.visuals.entries[model].highlight,"Explicit zombie OFF was ignored")
    h.scope:destroy()
end)
print(string.format("VD_RC50_ZOMBIES=%s cases_passed=%d cases_failed=%d assertions=%d",failed==0 and "PASS" or "FAIL",passed,failed,assertions))
if failed>0 then error("rc50 zombie regressions",0) end

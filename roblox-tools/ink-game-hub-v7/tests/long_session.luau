local k=fixture()
function k.game:HttpGet(url) return assert(SOURCES[url:match("/(%w+)%.lua$")]) end
local host=k:load(AUTOEXEC)
for _=1,70 do k:frame(0.20) end
host.setMenu(false)
k.services.Workspace.Values.GameStarted.Value=true
local rounds={"LightsOut","Dalgona","TugOfWar","JumpRope","GlassBridge","HideAndSeek","RedLightGreenLight","Lobby"}
local maximumWorkers=0
for visit=1,120 do
    local round=rounds[(visit-1)%#rounds+1]
    k.round.Value=round
    k.services.Workspace.Values.GameStarted.Value=round~="Lobby"
    for frame=1,180 do
        if frame==45 then k.services.UserInputService.WindowFocusReleased:Fire()
        elseif frame==48 then k.services.UserInputService.WindowFocused:Fire()
        elseif frame==90 then host.setMenu(true)
        elseif frame==94 then host.setMenu(false) end
        k:frame(1/30)
        local workers=0
        for _,connection in ipairs(k.services.RunService.Heartbeat.handlers) do if connection.Connected then workers+=1 end end
        maximumWorkers=math.max(maximumWorkers,workers)
        assert(workers<=1,"Long session accumulated gameplay workers")
    end
    if visit%20==0 then
        local old=k.character
        local fresh=k.object("Model","Character"..visit,k.services.Workspace)
        k.humanoid=k.object("Humanoid","Humanoid",fresh,{Health=100,MaxHealth=100,WalkSpeed=16,HipHeight=2,FloorMaterial=k.enum.Material.Plastic})
        k.root=k.object("Part","HumanoidRootPart",fresh)
        k.player.Character=fresh k.character=fresh k.player.CharacterAdded:Fire(fresh) old.Parent=nil
    end
end
host.shutdown()
for _=1,60 do k:frame(1/30) end
for _,signal in ipairs({k.services.RunService.Heartbeat,k.services.UserInputService.InputBegan,k.services.UserInputService.InputChanged,
    k.services.UserInputService.InputEnded,k.services.UserInputService.WindowFocusReleased,k.services.UserInputService.WindowFocused,k.player.Idled}) do
    for _,connection in ipairs(signal.handlers) do assert(not connection.Connected,"Unload retained a listener") end
end
assert(not k.services.Workspace:FindFirstChild("VexedInkCore7Visuals"))
print(("PASS: 120 round visits and 21600 frames retained at most %d worker and fully unloaded"):format(maximumWorkers))

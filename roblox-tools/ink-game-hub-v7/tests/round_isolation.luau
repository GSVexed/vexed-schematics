local k=fixture()
function k.game:HttpGet(url) return assert(SOURCES[url:match("/(%w+)%.lua$")]) end
local host=k:load(AUTOEXEC)
for _=1,70 do k:frame(0.20) end
assert(host.loadedParts==15 and not host.engine,"Lobby created a gameplay worker")
host.setMenu(false)
k.services.Workspace.Values.GameStarted.Value=true
local cases={
    {"LightsOut",{qte=true}},
    {"Dalgona",{qte=true,cookie=true}},
    {"TugOfWar",{tug=true}},
    {"JumpRope",{jump=true}},
    {"GlassBridge",{glass=true,visuals=true}},
    {"HideAndSeek",{hns=true,visuals=true}},
}
for _,case in ipairs(cases) do
    k.round.Value=case[1]
    for _=1,12 do k:frame(0.10) end
    local engine=assert(host.engine,"Selected round did not create runtime: "..case[1])
    local adapters=engine:diagnostics().adapters
    for name in pairs(adapters) do assert(case[2][name],"Unrelated adapter in "..case[1]..": "..name) end
    for name in pairs(case[2]) do assert(adapters[name],"Missing adapter in "..case[1]..": "..name) end
    local live=0
    for _,connection in ipairs(k.services.RunService.Heartbeat.handlers) do if connection.Connected then live+=1 end end
    assert(live==1,"Selected round accumulated gameplay workers")
end
k.round.Value="RedLightGreenLight"
for _=1,10 do k:frame(0.10) end
assert(not host.engine,"Unselected RLGL retained a gameplay runtime")
for _,connection in ipairs(k.services.RunService.Heartbeat.handlers) do assert(not connection.Connected) end
host.shutdown()
print("PASS: selected rounds own only intended modules, Dalgona composes QTE plus tracing, and unselected RLGL owns no worker")

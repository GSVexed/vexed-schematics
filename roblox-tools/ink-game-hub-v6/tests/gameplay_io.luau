local k=fixture()
function k.game:HttpGet(url) return assert(SOURCES[url:match("/(%w+)%.lua$")]) end
local state=k:load(AUTOEXEC)
for _=1,52 do k:frame(0.35) end
state.setMenu(false)
state.settings.redlight=true
local before=#k.writes
k.round.Value="RedLightGreenLight"
k.services.Workspace.Values.GameStarted.Value=true
for _=1,12 do k:frame(0.08) end
assert(state.engine)
local effect=k.services.ReplicatedStorage.Remotes.Effects
for i=1,25 do
 effect.OnClientEvent:Fire({EffectName="TrafficLight",RedLight=i%2==1,GreenLight=i%2==0})
 for _=1,10 do k:frame(0.04) end
end
assert(#k.writes==before,"Live round startup, brake transitions or diagnostics called writefile")
local boundaries=0
for _,row in ipairs(k.encodings or {}) do
 if row.schema=="VEXED_INK_FLIGHT_V1" and row.kind=="boundary" then
  assert(row.version==RELEASE_VERSION and row.session:match("^ink%-%d+%-%d+$"))
  boundaries+=1
 end
end
assert(boundaries==0,"Playable release emitted synchronous console boundaries during a live round")
assert(state.engine:diagnostics().runtime.cycles>0)
state.shutdown()
print("PASS: live startup and 25 brake transitions produce zero executor file writes or console boundary packets")

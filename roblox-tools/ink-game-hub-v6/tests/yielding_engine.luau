-- Suspend a real shipped adapter while subsequent Heartbeat events arrive.
local k=fixture()
function k.game:HttpGet(url) return assert(SOURCES[url:match("/(%w+)%.lua$")]) end
local state=k:load(AUTOEXEC)
for _=1,52 do k:frame(0.35) end
state.settings.redlight=true
state.setMenu(false)
k.round.Value="RedLightGreenLight"
k.services.Workspace.Values.GameStarted.Value=true
for _=1,12 do k:frame(0.08) end
local engine=assert(state.engine)
local nativeIndex=getmetatable(k.humanoid).__index
getmetatable(k.humanoid).__index=function(object,key)
 if key=="Move" then return function(_,value)
  coroutine.yield("suspended_brake_move")
  object.props.lastMove=value
 end end
 return nativeIndex(object,key)
end
k.services.ReplicatedStorage.Remotes.Effects.OnClientEvent:Fire({EffectName="TrafficLight",RedLight=true})
k:advance(0.06)
local heartbeat=k.services.RunService.Heartbeat
local worker=coroutine.create(function() heartbeat:Fire(0.06) end)
local ok,why=coroutine.resume(worker)
assert(ok and why=="suspended_brake_move","Real brake worker did not enter the simulated yielding native API")
k.clock+=0.5
for _=1,120 do heartbeat:Fire(0.034) end
local d=engine:diagnostics()
assert(d.runtime.busy and d.runtime.skipped>=120 and d.runtime.stalls==1,
 "Actual engine accumulated overlapping callbacks while an adapter was suspended")
state.shutdown()
assert(k.humanoid.WalkSpeed==16)
assert(coroutine.resume(worker))
assert(k.humanoid.WalkSpeed==16 and not engine.running and not k.env.VEXED_INK_V5,
 "A suspended engine callback resurrected state or stopped movement after End")
print("PASS: actual engine handles 120 overlapping Heartbeat events during a suspended brake call and cannot resume after End")

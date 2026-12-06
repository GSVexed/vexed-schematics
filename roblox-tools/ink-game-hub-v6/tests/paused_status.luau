local k=fixture()
function k.game:HttpGet(url) return assert(SOURCES[url:match("/(%w+)%.lua$")]) end
local h=k:load(AUTOEXEC)
for _=1,52 do k:frame(.35) end
h.setMenu(false) h.settings.redlight=true
k.round.Value="RedLightGreenLight" k.services.Workspace.Values.GameStarted.Value=true
for _=1,12 do k:frame(.08) end
local e=assert(h.engine)
local native=getmetatable(k.humanoid).__index
getmetatable(k.humanoid).__index=function(object,key)
 if key=="Move" then return function() coroutine.yield("waiting_for_native_move") end end
 return native(object,key)
end
k.services.ReplicatedStorage.Remotes.Effects.OnClientEvent:Fire({EffectName="TrafficLight",RedLight=true})
k:advance(1.1)
local worker=coroutine.create(function() k.services.RunService.Heartbeat:Fire(.05) end)
local ok,why=coroutine.resume(worker)
assert(ok and why=="waiting_for_native_move")
h.disable()
assert(h.mode=="PAUSED" and not e.running and not h.engine)
assert(coroutine.resume(worker))
assert(h.mode=="PAUSED","Late worker falsely announced active gameplay after pause")
assert(k.humanoid.WalkSpeed==16,"Late worker changed native movement after pause")
h.shutdown()
print("PASS: a yielding old worker cannot overwrite paused UI status or movement after return")

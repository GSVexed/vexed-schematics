-- Exercise real scheduler interleavings and native focus changes.
local function prepared()
 local k=fixture()
 function k.game:HttpGet(url) return assert(SOURCES[url:match("/(%w+)%.lua$")]) end
 local state=k:load(AUTOEXEC)
 for _=1,52 do k:frame(0.35) end
 assert(state.ready and not state.engine)
 state.setMenu(false)
 return k,state
end
local k,state=prepared()
state.settings.redlight=true
k.round.Value="RedLightGreenLight"
k.services.Workspace.Values.GameStarted.Value=true
for _=1,8 do k:frame(0.08) end
local effects=k.services.ReplicatedStorage.Remotes.Effects
effects.OnClientEvent:Fire({EffectName="TrafficLight",RedLight=true})
k:frame(0.05)
assert(k.humanoid.WalkSpeed==0,"Precondition: brake never engaged")
k.services.UserInputService.WindowFocusReleased:Fire()
assert(k.humanoid.WalkSpeed==16,"Focus loss did not release the brake")
for _=1,10 do k:frame(0.05) end
assert(k.humanoid.WalkSpeed==16,"Brake re-engaged while Roblox was unfocused")
k.services.UserInputService.WindowFocused:Fire()
k:frame(0.05)
assert(k.humanoid.WalkSpeed==0,"Focus restoration did not resume the selected brake")
state.shutdown()
assert(k.humanoid.WalkSpeed==16)

-- Pause while a constructor is yielding between frames, not after startup.
local paused,pausing=prepared()
-- V6.2 constructs gameplay adapters only if the round actually needs them.
-- Enable RLGL for this cancellation test so it yields inside two real adapters.
pausing.settings.redlight=true
local nativeWait=paused.env.task.wait
local yielded=0
paused.env.task.wait=function(seconds)
 yielded+=1
 if yielded==2 then pausing.disable() end
 return nativeWait(seconds)
end
paused.round.Value="RedLightGreenLight"
paused.services.Workspace.Values.GameStarted.Value=true
for _=1,8 do paused:frame(0.08) end
assert(not pausing.settings.autoRun and not pausing.engine,
 "A constructor attached a live engine after the player paused all helpers")
for _,con in ipairs(paused.services.RunService.Heartbeat.handlers) do
 assert(not con.Connected,"Cancelled startup left a gameplay connection")
end
assert(pausing.freezeLastError=="None","An intentional pause was reported as a gameplay error")
assert(paused.files["VEXED_INK_V5_LAST_START.flag"]~="pending",
 "Cancelled startup retained a false crash marker")
pausing.shutdown()

-- An HTTP request may return after End has unloaded the supervisor.
local late=fixture()
local unloaded
function late.game:HttpGet(url)
 unloaded.shutdown()
 return assert(SOURCES[url:match("/(%w+)%.lua$")])
end
unloaded=late:load(AUTOEXEC)
late:frame(2.3)
assert(not unloaded.alive and unloaded.loadedParts==0,
 "A late HTTP result compiled or initialized a module after unload")
assert(not late.env.VEXED_INK_V5)
print("PASS: focus loss stays released, staged startup obeys pause, and late HTTP cannot resume an unloaded hub")

-- Recorder failures must never lock native input or disable the engine.
local k=fixture()
local U=k:load(SOURCES.U)({})
local Sender=k:load(SOURCES.Sender)({U=U})
local telemetry={beginBoundary=function() error("Recorder begin failed") end,
 endBoundary=function() error("Recorder completion failed") end,record=function() end}
local sender=Sender.new(k.env,k.services.UserInputService,k.game,telemetry)
assert(sender:pulse("qte","E"),"Diagnostic error prevented normal native input")
k:advance(0.1)
assert(not next(sender.held) and not sender.dispatchBusy,
 "Diagnostic error kept input held or dispatch permanently busy")
sender:Destroy()
function k.game:HttpGet(url) return assert(SOURCES[url:match("/(%w+)%.lua$")]) end
local state=k:load(AUTOEXEC)
for _=1,52 do k:frame(0.35) end
state.setMenu(false)
state.settings.redlight=true
k.round.Value="RedLightGreenLight"
k.services.Workspace.Values.GameStarted.Value=true
for _=1,10 do k:frame(0.08) end
state.faultRecorder.enter=function() error("Recorder enter failed") end
state.faultRecorder.leave=function() error("Recorder leave failed") end
k.services.ReplicatedStorage.Remotes.Effects.OnClientEvent:Fire({EffectName="TrafficLight",RedLight=true})
for _=1,4 do k:frame(0.05) end
assert(state.engine and state.engine.running and k.humanoid.WalkSpeed==0,
 "Recorder error permanently disabled an otherwise valid round adapter")
state.shutdown()
assert(k.humanoid.WalkSpeed==16)
print("PASS: recorder begin/end failures cannot lock input dispatch or disable a healthy engine")

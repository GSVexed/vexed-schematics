local k=fixture()
function k.game:HttpGet(url)
 return assert(SOURCES[url:match("/(%w+)%.lua$")],"Only the 13 pinned module sources may be downloaded")
end
local state=k:load(AUTOEXEC)
assert(state.alive and state.settings.autoRun)
state.settings.redlight=true
state.settings.overlays=false
state.settings.players=0
for _=1,52 do k:frame(0.35) end
assert(state.ready and state.loadedParts==13 and state.engine==nil)
state.setMenu(false)
k.round.Value="RedLightGreenLight"
k.services.Workspace.Values.GameStarted.Value=true
for _=1,8 do k:frame(0.08) end
assert(state.engine and state.engine.running,"Automatic Red Light engine did not start")
local effects=k.services.ReplicatedStorage:FindFirstChild("Remotes"):FindFirstChild("Effects")
effects.OnClientEvent:Fire({EffectName="TrafficLight",RedLight=true})
for _=1,10 do k:frame(0.05) end
assert(state.engine.lightweightRound==true,"Red Light did not use dedicated lightweight scheduler")
assert(k.humanoid.WalkSpeed==0,"Brake ON did not engage")
assert(next(k.bound)==nil,"Brake hijacked a native game control")
local writesBefore=#(k.writes or {})
for _=1,1300 do
 effects.OnClientEvent:Fire({EffectName="UnrelatedServerEffect",Payload="ignored"})
end
assert(#(k.writes or {})==writesBefore,
 "Unrelated server effect storm created a filesystem write")
local profiles=state.engine:diagnostics().adapterProfile
assert(profiles and profiles.context and profiles.assists,
 "Per-adapter CPU profiling is absent")
assert(not profiles.qte and not profiles.checks and not profiles.index
 and not profiles.world and not profiles.prepare,
 "Unrelated minigame or world adapters ran during Red Light")
local diag=state.engine:diagnostics()
assert(diag.errors.context==nil and diag.errors.assists==nil,
 "Active Red Light emitted guarded context/assist errors")
local reads=k.treeReads or 0
for _=1,180 do k:frame(0.034) end
assert((k.treeReads or 0)-reads<=10,"Red Light unexpectedly scanned the full world")
assert(#(k.writes or {})-writesBefore<=10,
 "Freeze recorder wrote continuously in Red Light active loop")
assert(state.engine and state.engine.running,"Red Light heavy-loop stall stopped engine")
effects.OnClientEvent:Fire({EffectName="TrafficLight",GreenLight=true})
for _=1,8 do k:frame(0.05) end
assert(k.humanoid.WalkSpeed==16,"Green transition did not restore original movement")
state.setMenu(true)
assert(k.humanoid.WalkSpeed==16 and next(k.bound)==nil,
 "Opening menu did not leave controls safe")
state.shutdown()
assert(not k.env.VEXED_INK_V5 and next(k.bound)==nil,
 "Red Light session did not unload all controlled inputs")
print("PASS: live Red Light round light-mode scheduler avoids world scans, honors red/green, preserves controls, and cleans up")

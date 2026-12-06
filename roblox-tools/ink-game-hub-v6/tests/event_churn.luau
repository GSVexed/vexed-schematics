local k=fixture()
function k.game:HttpGet(url) return assert(SOURCES[url:match("/(%w+)%.lua$")]) end
local h=k:load(AUTOEXEC)
for _=1,52 do k:frame(.35) end
h.setMenu(false) h.settings.redlight=true
k.round.Value="RedLightGreenLight" k.services.Workspace.Values.GameStarted.Value=true
for _=1,15 do k:frame(.1) end
local remote=k.services.ReplicatedStorage.Remotes.Effects
local e=h.engine
local before=e:diagnostics().adapterProfile.feedback
local calls=before and before.calls or 0
for i=1,25000 do remote.OnClientEvent:Fire({EffectName="TrafficLight",RedLight=i%2==0,GreenLight=i%2~=0}) end
assert((e:diagnostics().adapterProfile.feedback and e:diagnostics().adapterProfile.feedback.calls or 0)==calls,
 "Signal burst called adapters synchronously")
k:frame(.05)
assert(e:diagnostics().adapterProfile.feedback.calls==calls+1,"Signal burst did not coalesce")
assert(k.humanoid.WalkSpeed==0,"Latest traffic signal was lost")
for _=1,100 do
 local old=k.services.ReplicatedStorage.Remotes
 old.Parent=nil
 local fresh=k.object("Folder","Remotes",k.services.ReplicatedStorage)
 for _,name in ipairs({"Effects","EffectsUnreliable","LunchboxRecovery","JumpRopeRating"}) do k.object("RemoteEvent",name,fresh) end
 for _=1,7 do k:frame(.1) end
 for _,name in ipairs({"Effects","EffectsUnreliable","LunchboxRecovery","JumpRopeRating"}) do
  for _,c in ipairs(old[name].OnClientEvent.handlers) do assert(not c.Connected,"Replaced remote retained a listener") end
 end
 fresh.Effects.OnClientEvent:Fire({EffectName="TrafficLight",GreenLight=true})
 k:frame(.05)
 assert(k.humanoid.WalkSpeed==16,"Replacement remote feedback was not observed")
end
-- PlayerGui replacement must retain one usable compact menu.
local oldGui=k.pg
oldGui.Parent=nil
k.pg=k.object("PlayerGui","PlayerGui",k.player)
for _=1,10 do k:frame(.1) end
assert(k.pg:FindFirstChild("VexedInkV4Safe"),"Menu lost after PlayerGui replacement")
local ui=k.pg:FindFirstChild("VexedInkV4Safe").Window
ui.ViewSwitch.MouseButton1Click:Fire()
assert(ui.Settings:FindFirstChild("GroupAssist"),"Rebuilt UI controls are not connected")
h.shutdown()
assert(k.humanoid.WalkSpeed==16 and not k.env.VEXED_INK_V5)
for _,c in ipairs(k.services.UserInputService.InputChanged.handlers) do assert(not c.Connected,"Retained old UI input handler") end
print("PASS: 25000 effect signals coalesce, 100 remote replacements release listeners, and replacement PlayerGui rebuilds controls")

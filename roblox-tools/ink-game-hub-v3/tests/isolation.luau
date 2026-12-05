-- Regression against the freeze-control experiment.
-- No automation is allowed in the opt-in pilot even after a round starts.
local passive=fixture()
passive.env.VEXED_INK_ISOLATE=true
passive.round.Value="RedLightGreenLight"
passive.services.Workspace.Values.GameStarted.Value=true
local hub=passive:load(BUNDLE)
assert(hub and hub.running and hub.isolation==true and hub.version=="3.2.1")
assert(#passive.queued==0,"Isolation mode installed teleport auto-restart")
hub.settings.redlight=true
passive.services.ReplicatedStorage.Remotes.Effects.OnClientEvent:Fire({EffectName="TrafficLight",RedLight=true})
for _=1,240 do passive:frame(1/60) end
assert(not passive.bound.VexedInkBrakeV2,"Passive diagnostic mode armed an input action")
assert(not next(hub.sender.held),"Passive diagnostic mode sent gameplay input")
assert(passive.player.CameraMaxZoomDistance==40 and passive.camera.FieldOfView==70,
    "Passive mode modified the camera")
local visuals=passive.services.Workspace:FindFirstChild("VexedInkVisualsV3")
assert(visuals and #visuals:GetChildren()==0,"Passive diagnostic mode created overlays")
assert(hub.ui and hub.ui.gui,"Passive mode must retain a toggleable menu")
local originallyOpen=hub.ui.open
passive.services.UserInputService.InputBegan:Fire({KeyCode=passive.enum.KeyCode.RightShift})
assert(hub.ui.open~=originallyOpen,"Right Shift must still toggle the diagnostic menu")
hub.unload()
assert(not hub.running and not next(hub.sender.held))
print("PASS: isolation mode has no input, world overlays, active helper loops, teleport restart, or camera changes.")

-- Previously, a literal "Lobby" label was not recognized as idle.
local lobby=fixture()
lobby.round.Value="Lobby"
local h=lobby:load(BUNDLE)
assert(h and h.running and not h.isolation)
local polls=0
local old=h.context.poll
h.context.poll=function(self,...)
    polls+=1
    return old(self,...)
end
for _=1,600 do lobby:frame(1/60) end
assert(h.lobbyPaused,"Named Lobby was treated as an active match")
assert(polls<=27,"Named Lobby left high-frequency context polling enabled: "..polls)
local v=lobby.services.Workspace:FindFirstChild("VexedInkVisualsV3")
assert(v and #v:GetChildren()==0,"Named Lobby produced world outlines")
lobby.round.Value="HideAndSeek"
lobby.services.Workspace.Values.GameStarted.Value=true
for _=1,60 do lobby:frame(1/60) end
assert(not h.lobbyPaused and polls>=40,"Game round did not wake from named Lobby")
h.unload()
print("PASS: literal Lobby label suspends assist loops and resumes them when the round starts.")

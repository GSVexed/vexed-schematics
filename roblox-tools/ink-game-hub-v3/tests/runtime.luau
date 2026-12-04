local k=fixture()
local state=k:load(BUNDLE)
assert(state and state.running,"Complete hub failed startup: "..table.concat(k.warnings," | "))
assert(state.ui.open and #k.queued==1 and k.files['VEXED_INK_HUB_STATE_v3.0.1.txt']=='running')
assert(k:load(BUNDLE)==state and #k.queued==1,"Duplicate load created another UI or queue")
k.services.UserInputService.InputBegan:Fire({KeyCode=k.enum.KeyCode.RightShift})
assert(not state.ui.open and k.services.UserInputService.MouseIconEnabled==false,"Menu did not restore the cursor")
k.round.Value="RedLightGreenLight" k.services.Workspace.Values.GameStarted.Value=true
state.settings.redlight=true state.settings.fovEnabled=true
k.services.ReplicatedStorage.Remotes.Effects.OnClientEvent:Fire({EffectName="TrafficLight",RedLight=true})
k:frame(0.6)
assert(k.bound.VexedInkBrakeV2,"Traffic brake was not armed")
assert(k.player.CameraMaxZoomDistance==512 and k.camera.FieldOfView==85,"Camera settings were not applied")
k.round.Value="Dalgona" k:frame(0.4)
assert(not k.bound.VexedInkBrakeV2,"Transition left movement blocked")
k.services.UserInputService.WindowFocusReleased:Fire()
assert(not state.sender:pulse("test","E"),"Input continued after focus loss")
k.services.UserInputService.WindowFocused:Fire()
assert(state.sender:pulse("test","E"))
k:advance(0.05)
assert(not state.sender.held.E,"Normal key release was lost")
state.unload()
assert(not state.running and k.player.CameraMaxZoomDistance==40 and k.camera.FieldOfView==70,"Unload did not restore owned camera changes")
assert(k.files['VEXED_INK_HUB_STATE_v3.0.1.txt']=='stopped')
assert(not next(state.sender.held))
for _,c in ipairs(k.services.RunService.RenderStepped.handlers) do assert(not c.Connected,"Render listener leaked") end
k:load(k.queued[1])
assert(not state.running,"Queued bootstrap restarted an unloaded hub")
assert(#k.warnings==0,table.concat(k.warnings," | "))
local fresh=k:load(BUNDLE)
assert(fresh and fresh~=state and fresh.running,"Manual reload failed after unload")
fresh.unload()
local other=fixture() other.game.GameId=1
assert(other:load(BUNDLE)==nil and not next(other.files) and #other.events==0,"Other-game guard performed work")
local missing=fixture() missing.services.Workspace.CurrentCamera=nil
local s=missing:load(BUNDLE)
assert(s and s.running,"Temporarily missing camera broke startup")
s.unload()
print("PASS: complete v3 startup, UI toggle, duplicate load, focus, round brake, camera restoration, continuation, unload/reload and wrong-game guard.")
local legacy=fixture()
local stops=0
legacy.env.VEXED_INK_CAPTURE={running=true,stop=function() stops+=1 end}
local otherRecorder={running=true}
legacy.env.OtherRecorder=otherRecorder
local upgraded=legacy:load(BUNDLE)
assert(upgraded and upgraded.running and upgraded.version=="3.0.1" and stops==1 and upgraded.legacyCollectorStopped)
assert(otherRecorder.running,"Startup stopped an unrelated recorder")
upgraded.unload()
print("PASS: v3 stops only its own older collector through the existing stop method.")

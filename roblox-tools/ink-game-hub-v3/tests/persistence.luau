-- Durable storage belongs only to the independent saver.
local k=fixture()
local reads,writes=0,0
k.env.readfile=function() reads+=1 error("Executor reader deliberately unavailable") end
k.env.writefile=function() writes+=1 error("Executor writer deliberately unavailable") end
local h=k:load(BUNDLE)
assert(h and h.running and reads==0 and writes==0,"Startup entered executor filesystem APIs")
assert(not h.preferencesReady and not h.preferencesSaved,"Defaults were falsely presented as persisted")
assert(not h.restorePreferences("wrong-session",{fov=100}))
assert(h.restorePreferences(h.sessionId,{fov=95,fovEnabled=true,uiScale=0.8,uiX=300,qte=false}))
assert(h.settings.fov==95 and h.settings.qte==false and h.preferencesReady)
assert(not h.restorePreferences(h.sessionId,{fov=60}),"Late restore overwrote active settings")
local calls=0
local poll=h.context.poll
h.context.poll=function(self,...) calls+=1 return poll(self,...) end
for _=1,600 do k:frame(1/60) end
assert(calls<=25,"Lobby continued gameplay-rate engine polling")
local checkpoints={}
for _,packet in ipairs(k.encodings or {}) do if packet.kind=="checkpoint" then checkpoints[#checkpoints+1]=packet end end
assert(#checkpoints>=2 and #checkpoints<=4,"Automatic checkpoints absent or unbounded")
assert(checkpoints[#checkpoints].settings.fov==95)
assert(not h.confirmSaved("wrong",0,0,true))
assert(h.confirmSaved(h.sessionId,0,h.telemetry.sequence,true) and h.preferencesSaved)
assert(h.preferencesStatus=="Preferences autosaved on PC")
calls=0;k.round.Value="Dalgona";k.services.Workspace.Values.GameStarted.Value=true
for _=1,120 do k:frame(1/60) end
assert(calls>=30 and not h.lobbyPaused,"Round transition did not wake gameplay helpers")
k.player.OnTeleport:Fire(k.enum.TeleportState.Started)
assert(k.encodings[#k.encodings].kind=="checkpoint" and k.encodings[#k.encodings].reason=="teleport")
h.unload()
assert(reads==0 and writes==0,"Gameplay, teleport or unload entered the filesystem")
assert(k.encodings[#k.encodings].reason=="unload" and not k.encodings[#k.encodings].running)
print("PASS: automatic external checkpoints, verified receipts, preference restoration, zero executor filesystem calls, lobby idle cadence and gameplay wakeup.")
local edited=fixture();local state=edited:load(BUNDLE)
local settings=state.ui.gui.Window.Settings
local button
for _,row in ipairs(settings:GetChildren()) do if row.Name=="zoom" then button=row:FindFirstChildOfClass("TextButton") end end
assert(button);button.MouseButton1Click:Fire()
assert(state.preferencesRevision==1 and state.preferencesReady)
assert(not state.restorePreferences(state.sessionId,{zoom=true}),"Late restore overwrote a newer user choice")
state.unload()
print("PASS: delayed restoration cannot replace settings changed by the user.")

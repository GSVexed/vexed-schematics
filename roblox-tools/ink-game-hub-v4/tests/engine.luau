local k=fixture()
local plugin=k:load(FEATURES)
assert(type(plugin)=="table" and type(plugin.start)=="function","v4 feature bundle did not return a factory")
assert(#k.services.RunService.Heartbeat.handlers==0,"Simply compiling features enabled gameplay")
local settings={
 qte=true,cookie=true,breathing=true,tug=true,recovery=true,balance=true,pentathlon=true,
 jump=false,redlight=false,players=0,glass=0,mingle=true,hns=true,roleColours=true,
 hnsNames=true,hnsFocus=0,guards=false,objectNames=true,threats=true,distance=700,
 zoom=false,fovEnabled=false,fov=85,antiidle=false,overlays=false,glassGuide=true,
 visualLimit=8,fearTarget=5
}
local states={}
local host={settings=settings,alive=true,menuOpen=false,publish=function(m,msg) states[#states+1]={m,msg} end}
local engine=plugin.start(host)
assert(engine and engine.running and engine.mode=="idle","Plugin start failed")
host.engine=engine
assert(#k.services.RunService.Heartbeat.handlers==1,"Gameplay engine created multiple render loops")
assert(#k.services.RunService.RenderStepped.handlers==0,"Active engine introduced render callbacks")
for _=1,600 do k:frame(1/60) end
assert(engine.mode=="idle" and #k.events==0,"Lobby auto-triggered assistance")
assert(not k.services.Workspace:FindFirstChild("VexedInkVisualsV3"),"Lobby instantiated ESP despite world visuals OFF")
local reads=k.treeReads or 0
for _=1,240 do k:frame(1/60) end
assert((k.treeReads or 0)-reads<300,"Idle lobby still caused excessive hierarchy reads")
k.round.Value="RedLightGreenLight"
k.services.Workspace.Values.GameStarted.Value=true
settings.redlight=true
k.services.ReplicatedStorage.Remotes.Effects.OnClientEvent:Fire({EffectName="TrafficLight",RedLight=true})
for _=1,70 do k:frame(1/60) end
assert(engine.mode=="active" and engine.round=="RedLightGreenLight","Engine missed start of match")
assert(k.bound.VexedInkBrakeV2,"Opt-in Red Light brake did not engage")
host.menuOpen=true
engine:pauseInput()
assert(not k.bound.VexedInkBrakeV2,"Opening menu failed to release movement brake")
for _=1,30 do k:frame(1/60) end
assert(not k.bound.VexedInkBrakeV2,"Gameplay continued while menu was open")
host.menuOpen=false
for _=1,12 do k:frame(1/60) end
assert(k.bound.VexedInkBrakeV2,"Gameplay did not resume after leaving menu")
settings.zoom=true settings.fovEnabled=true
for _=1,90 do k:frame(1/60) end
assert(k.player.CameraMaxZoomDistance==512 and k.camera.FieldOfView==85,
    "Optional camera controls failed when enabled")
settings.zoom=false settings.fovEnabled=false
for _=1,90 do k:frame(1/60) end
assert(k.player.CameraMaxZoomDistance==40 and k.camera.FieldOfView==70,
    "Camera settings did not restore immediately when disabled")
assert(type(engine:diagnostics().maxCycleMs)=="number",
    "Scheduler diagnostics omitted measured cycle cost")
host.alive=false engine:stop()
assert(not engine.running and not k.bound.VexedInkBrakeV2,"Unload left brake active")
assert(not next(engine.input.held),"Input leases remained after unload")
for _,h in ipairs(k.services.RunService.Heartbeat.handlers) do assert(not h.Connected,"Engine heartbeat leak") end
for _,h in ipairs(k.services.RunService.RenderStepped.handlers) do assert(not h.Connected,"Engine render listener leak") end
assert(#k.queued==0,"Opt-in engine queued teleport auto-reexecution")
assert(#(k.encodings or {})==0,"Opt-in engine used synchronous JSON logging")
local foreign=fixture() foreign.game.GameId=32
assert(foreign:load(FEATURES)==nil,"Feature bundle executed in another experience")

local pressure=fixture()
local pressurePlugin=pressure:load(FEATURES)
local pressureSettings=table.clone(settings)
pressureSettings.redlight=false
local pushed={}
local pressureHost={settings=pressureSettings,alive=true,menuOpen=false,
    publish=function(mode,message) pushed[#pushed+1]={mode,message} end}
local pressureEngine=pressurePlugin.start(pressureHost)
assert(pressureEngine and pressureEngine.running)
pressureHost.engine=pressureEngine
for _=1,3 do pressure:frame(0.5) end
assert(not pressureEngine.running and pressureHost.engine==nil,
    "Repeated severe frame stalls did not trigger independent gameplay safety unload")
assert(pressure.env.VEXED_INK_V4==nil and not next(pressureEngine.input.held),
    "Emergency stop failed to release input or created a second hub")
for _,handler in ipairs(pressure.services.RunService.Heartbeat.handlers) do
    assert(not handler.Connected,"Severe-stall emergency unload leaked the scheduler")
end
print("PASS: repeated severe frame stalls automatically unload optional gameplay modules without killing Roblox or leaving held inputs.")
print("PASS: v4 feature package is inert until activation; single throttled scheduler, idle suppression, live round wake, old input semantics, deterministic unload and no logging/render hooks.")

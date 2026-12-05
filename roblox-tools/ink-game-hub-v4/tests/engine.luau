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
host.alive=false engine:stop()
assert(not engine.running and not k.bound.VexedInkBrakeV2,"Unload left brake active")
assert(not next(engine.input.held),"Input leases remained after unload")
for _,h in ipairs(k.services.RunService.Heartbeat.handlers) do assert(not h.Connected,"Engine heartbeat leak") end
for _,h in ipairs(k.services.RunService.RenderStepped.handlers) do assert(not h.Connected,"Engine render listener leak") end
assert(#k.queued==0,"Opt-in engine queued teleport auto-reexecution")
assert(#(k.encodings or {})==0,"Opt-in engine used synchronous JSON logging")
local foreign=fixture() foreign.game.GameId=32
assert(foreign:load(FEATURES)==nil,"Feature bundle executed in another experience")
print("PASS: v4 feature package is inert until activation; single throttled scheduler, idle suppression, live round wake, old input semantics, deterministic unload and no logging/render hooks.")

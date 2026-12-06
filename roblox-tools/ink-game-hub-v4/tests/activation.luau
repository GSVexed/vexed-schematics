-- End-to-end SAFE to optional gameplay integration. No implicit auto-run on joining.
local k=fixture()
local downloads=0
function k.game:HttpGet(url)
 downloads+=1
 assert(type(url)=="string" and string.find(url,"2e5e7525e87d462315258ef784b185c6c844940b",1,true),"Feature package must be pinned to validated commit")
 return FEATURES
end
local safe=k:load(CORE)
assert(safe and safe.alive and safe.version=="4.1.0" and safe.mode=="SAFE")
assert(downloads==0 and safe.engine==nil,"SAFE started gameplay or downloaded without consent")
local menu=k.pg:FindFirstChild("VexedInkV4Safe")
local window=menu and menu:FindFirstChild("Window")
local control=window and window:FindFirstChild("MasterGameplay")
assert(control,"Flagship menu missing gameplay activation control")
control.MouseButton1Click:Fire()
assert(downloads==1,"Explicit activation did not fetch exactly one feature package")
assert(safe.engine and safe.engine.running and safe.mode=="ACTIVE","Validated feature package failed to start")
assert(safe.engine:diagnostics().world and safe.engine:diagnostics().checks and safe.engine:diagnostics().qte,"Round telemetry status unavailable")
for _=1,80 do k:frame(1/60) end
assert(safe.engine and safe.engine.running,"Active system failed lobby test")
assert(#k.events==0,"SAFE opt-in in lobby sent in-game input without a round")
safe.setMenu(false)
k.round.Value="RedLightGreenLight"
k.services.Workspace.Values.GameStarted.Value=true
for _=1,40 do k:frame(1/60) end
assert(safe.engine and safe.engine.round=="RedLightGreenLight","Active package missed native round transition")
safe.disable()
assert(safe.mode=="SAFE" and safe.engine==nil,"Stopping helpers did not return to SAFE")
assert(#k.services.RunService.Heartbeat.handlers==1 and not k.services.RunService.Heartbeat.handlers[1].Connected,
 "Gameplay Heartbeat did not disconnect after unload")
assert(not next(k.env.VEXED_INK_V4.engine or {}),"Gameplay engine leaked")
safe.shutdown()
assert(k.pg:FindFirstChild("VexedInkV4Safe")==nil and k.env.VEXED_INK_V4==nil,"Full session unload left UI behind")
print("PASS: flagship opt-in downloads pinned package only on click, runs current rounds and unloads every helper cleanly")

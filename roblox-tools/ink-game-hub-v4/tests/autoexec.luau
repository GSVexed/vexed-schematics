-- The new bootstrap must be completely self-contained and create only SAFE UI.
local k=fixture()
local network=0
function k.game:HttpGet()
 network+=1
 error("Ink SAFE autoexec must not fetch anything at join")
end
local safe=k:load(AUTOEXEC)
assert(type(safe)=="table" and safe.version=="4.1.0" and safe.alive and safe.mode=="SAFE","SAFE bootstrap did not start")
assert(safe.engine==nil and not safe.busy,"Autoexecute started gameplay helpers")
assert(safe.menuOpen==true and k.pg:FindFirstChild("VexedInkV4Safe"),"Autoexecute did not show the join menu")
assert(network==0 and #(k.queued or {})==0,"SAFE bootstrap used network or queued teleport execution")
assert(#k.services.RunService.Heartbeat.handlers==0 and #k.services.RunService.RenderStepped.handlers==0,"SAFE bootstrap scheduled frame work")
local other=fixture()
other.game.GameId=1234
assert(other:load(AUTOEXEC)==nil and #other.services.UserInputService.InputBegan.handlers==0,"Wrong universe must be untouched")
safe.shutdown()
assert(k.pg:FindFirstChild("VexedInkV4Safe")==nil and #k.services.UserInputService.InputBegan.handlers==1,"SAFE unload did not remove menu")
print("PASS: self-contained SAFE autoexec opens menu without downloading, polling, or gameplay activation")

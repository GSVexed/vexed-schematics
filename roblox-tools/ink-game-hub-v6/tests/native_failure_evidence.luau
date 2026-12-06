local k=fixture()
function k.game:HttpGet(url) return assert(SOURCES[url:match("/(%w+)%.lua$")]) end
local captured={}
local encode=k.services.HttpService.JSONEncode
function k.services.HttpService:JSONEncode(packet)
 if packet.kind=="pulse" then captured[#captured+1]=packet end
 return encode(self,packet)
end
local h=k:load(AUTOEXEC)
for _=1,52 do k:frame(.35) end
h.setMenu(false)
k.round.Value="TugOfWar" k.services.Workspace.Values.GameStarted.Value=true
for _=1,20 do k:frame(.05) end
local e=assert(h.engine)
local sender=e.input
local ordinary=k.services.VirtualInputManager.SendKeyEvent
function k.services.VirtualInputManager:SendKeyEvent(down,key,...)
 if down then error("fixture_exact_backend_rejection") end
 return ordinary(self,down,key,...)
end
assert(not sender:pulse("tug","E"),"A failed backend was called successful")
local failure=e:diagnostics().lastNativeFailure
assert(failure and failure.call=="virtual:E:down" and failure.error:find("fixture_exact_backend_rejection",1,true),
 "Native API failure lost its operation or actual error")
assert(not sender.dispatchBusy,"Failure locked input ownership")
k.services.VirtualInputManager.SendKeyEvent=ordinary
k:advance(.2)
assert(sender:pulse("tug","E"),"Failure prevented later healthy input")
for _=1,40 do k:frame(.05) end
local packet=captured[#captured]
assert(packet.error and packet.error:find("fixture_exact_backend_rejection",1,true),"Incident transport lost backend evidence after recovery")
assert(packet.active=="idle","Idle sampler falsely identified the last completed adapter as running")
assert(not next(sender.held),"Recovered native input was not released")
h.shutdown()
print("PASS: exact native backend failure survives recovery into incident transport; idle reports do not blame a completed adapter")

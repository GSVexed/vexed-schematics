local k=fixture()
function k.game:HttpGet(url) return assert(SOURCES[url:match("/(%w+)%.lua$")]) end
local captures={}
local encode=k.services.HttpService.JSONEncode
function k.services.HttpService:JSONEncode(packet)
 if packet.kind=="pulse" then
  assert(k.phase~="render" and k.phase~="heartbeat","Incident transport ran inside a frame callback")
  captures[#captures+1]={at=k.clock,packet=packet}
 end
 return encode(self,packet)
end
local h=k:load(AUTOEXEC)
for _=1,52 do k:frame(.35) end
h.setMenu(false) h.settings.redlight=true
k.round.Value="RedLightGreenLight" k.services.Workspace.Values.GameStarted.Value=true
for _=1,50 do k:frame(.04) end
assert(#captures>0)
for i=2,#captures do assert(captures[i].at-captures[i-1].at>=.99,"Telemetry exceeded 1 Hz") end
local packet=captures[#captures].packet
assert(packet.version==RELEASE_VERSION and packet.moduleCommit==COMPONENTS_PIN)
assert(packet.active=="idle","Last completed adapter was incorrectly reported as currently executing")
assert(packet.coverage=="sampled_1Hz_not_instruction_trace" and packet.worker,
 "Report misrepresented evidence coverage or omitted the worker")
local count=#captures
h.shutdown()
for _=1,60 do k:frame(.04) end
assert(#captures==count,"Telemetry continued after unload")
-- A slow telemetry transport turns itself off and never queues overlapping retries.
local slow=fixture()
local calls=0
local nativePrint=slow.env.print
slow.env.print=function(message)
 if tostring(message):find('[VEXED INK FLIGHT]',1,true) then calls+=1 slow.clock+=.1 end
 return nativePrint(message)
end
local s=slow:load(AUTOEXEC)
for _=1,8 do slow:frame(1.1) end
assert(calls==1 and s.incidentTelemetry:find("Transport stopped",1,true),"Slow logging did not stop")
s.shutdown()
print("PASS: independent 1 Hz incident pulses carry release/worker identity, stop on slow transport and cannot survive unload")

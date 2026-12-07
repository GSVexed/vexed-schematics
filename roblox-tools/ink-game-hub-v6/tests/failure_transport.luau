local k=fixture() local packets={}
function k.game:HttpGet(url) return assert(SOURCES[url:match("/(%w+)%.lua$")]) end
local encode=k.services.HttpService.JSONEncode
function k.services.HttpService:JSONEncode(packet)
 if packet.kind=="pulse" then packets[#packets+1]=packet end
 return encode(self,packet)
end
local h=k:load(AUTOEXEC)
for _=1,52 do k:frame(.35) end
h.setMenu(false) h.settings.redlight=true
k.round.Value="RedLightGreenLight" k.services.Workspace.Values.GameStarted.Value=true
for _=1,20 do k:frame(.08) end
local e=assert(h.engine)
local mt=getmetatable(k.humanoid) local index=mt.__index
mt.__index=function(o,key)
 if key=="Move" then return function() error("exact_brake_backend_failure") end end
 return index(o,key)
end
k.services.ReplicatedStorage.Remotes.Effects.OnClientEvent:Fire({EffectName="TrafficLight",RedLight=true})
for _=1,8 do k:frame(.05) end
assert(k.humanoid.WalkSpeed==16,"Move failure left speed latched")
assert(e:diagnostics().lastNativeFailure.call=="RedLightBrake:Humanoid_Move_zero")
mt.__index=index
-- Both records must survive adapter disposal, rather than one masking the other.
e.lastAdapterFailure="synthetic_adapter"
e.lastAdapterError="earlier_adapter_error"
e.lastAdapterFailureAt=k.clock
h.settings.redlight=false
for _=1,35 do k:frame(.05) end
local p=packets[#packets]
assert(p.error:find("exact_brake_backend_failure",1,true) and p.error:find("earlier_adapter_error",1,true),
 "Native and adapter error evidence masked one another or disappeared on disposal")
assert(p.error:find("RedLightBrake:Humanoid_Move_zero",1,true) and p.active=="idle")
assert(p.producer and p.producer.supervisorAt and p.producer.priorTransportMs~=nil)
h.disable()
for _=1,30 do k:frame(.05) end
assert(not h.engine and packets[#packets].error:find("exact_brake_backend_failure",1,true),
 "Stopping the engine erased native evidence before the sampler could export it")
h.shutdown()
print("PASS: real brake error reaches the existing private packet after feature disposal alongside earlier adapter errors")

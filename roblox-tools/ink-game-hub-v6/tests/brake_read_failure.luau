local k=fixture()
local U=k:load(SOURCES.U)({})
local A=k:load(SOURCES.Assists)({U=U})
local errors={}
local a=A.new(k.services.Workspace,k.services.ReplicatedStorage,{releaseOwner=function() end},
 {record=function() end,nativeFailure=function(_,f) errors[#errors+1]=f end},k.services.ContextActionService)
assert(a:brake(true,k.humanoid))
local mt=getmetatable(k.humanoid) local index=mt.__index local broken=true
mt.__index=function(o,key)
 if key=="WalkSpeed" and broken then error("exact_speed_read_failure") end
 return index(o,key)
end
a:Destroy()
assert(a.releasePending and a.originalSpeed==16 and a.brakeHumanoid==k.humanoid,
 "An unreadable property was mistaken for a newer native speed and discarded the lease")
assert(errors[1].call=="RedLightBrake:WalkSpeed_release_read" and errors[1].error:find("exact_speed_read_failure",1,true))
broken=false k:advance(.2)
assert(k.humanoid.WalkSpeed==16 and not a.braking)
print("PASS: transient native speed read failure retains restoration ownership and recovers after unload")

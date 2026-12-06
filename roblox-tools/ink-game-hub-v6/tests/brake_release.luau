-- A transient native property error must not discard our restoration value.
local k=fixture()
local U=k:load(SOURCES.U)({})
local Assists=k:load(SOURCES.Assists)({U=U})
local marks={}
local recorder={checkpoint=function(section,step,phase)
 marks[#marks+1]=section..":"..step..":"..phase
end}
local assists=Assists.new(k.services.Workspace,k.services.ReplicatedStorage,
 {releaseOwner=function() end},{record=function() end},k.services.ContextActionService,recorder)
local meta=getmetatable(k.humanoid)
local nativeSet=meta.__newindex
local failures=0
local attemptedRestores=0
meta.__newindex=function(object,key,value)
 if key=="WalkSpeed" and value==16 then
  attemptedRestores+=1
  if failures>0 then failures-=1 error("Transient native speed restore failure") end
 end
 return nativeSet(object,key,value)
end
assert(assists:brake(true,k.humanoid) and k.humanoid.WalkSpeed==0)
failures=2
assists:brake(false)
assert(assists.brakeHumanoid==k.humanoid and assists.originalSpeed==16,
 "A failed release discarded the speed and humanoid needed for recovery")
local count=#marks
for _=1,100 do assists:brake(false) end
assert(attemptedRestores==1 and #marks==count,
 "A pending restoration retried or wrote diagnostics in a tight loop")
k:advance(0.2)
k:advance(0.2)
assert(k.humanoid.WalkSpeed==16 and not assists.braking,
 "Delayed retry never restored walking speed")

-- Cleanup retries must survive End removing the engine's Heartbeat callback.
assert(assists:brake(true,k.humanoid))
failures=1
assists:Destroy()
assert(k.humanoid.WalkSpeed==0)
k:advance(0.2)
assert(k.humanoid.WalkSpeed==16 and not assists.braking,
 "Unload lost a pending native speed restoration")

-- A new native speed takes ownership even while an old restore is queued.
assists=Assists.new(k.services.Workspace,k.services.ReplicatedStorage,
 {releaseOwner=function() end},{record=function() end},k.services.ContextActionService,recorder)
assert(assists:brake(true,k.humanoid))
failures=1
assists:brake(false)
k.humanoid.WalkSpeed=9
k:advance(0.2)
assert(k.humanoid.WalkSpeed==9 and not assists.braking,
 "A queued release overwrote a newer native movement value")
print("PASS: failed brake release retains ownership, retries with backoff after unload, and respects newer native speed")

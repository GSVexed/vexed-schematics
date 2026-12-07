-- Exercise the shipped brake at native yield/failure boundaries, not a duplicate model.
local function setup()
 local k=fixture()
 local U=k:load(SOURCES.U)({})
 local A=k:load(SOURCES.Assists)({U=U})
 local failures={}
 local sender={running=true,releaseOwner=function() end,permitted=function() return true end}
 local a=A.new(k.services.Workspace,k.services.ReplicatedStorage,sender,
  {record=function() end,nativeFailure=function(_,f) failures[#failures+1]=f end},k.services.ContextActionService)
 return k,a,sender,failures
end
-- Property hooks model cancellation during assignment; Luau metamethods cannot yield.
do
 local k,a=setup()
 local mt=getmetatable(k.humanoid) local set=mt.__newindex
 mt.__newindex=function(o,key,v)
  if key=="WalkSpeed" and v==0 then a:Destroy() end
  return set(o,key,v)
 end
 local result=a:brake(true,k.humanoid)
 assert(result==false and k.humanoid.WalkSpeed==16 and not a.braking,
  "Late speed assignment escaped unload restoration")
 assert(not k.humanoid.props.lastMove,"Cancelled brake still executed Humanoid Move")
end
-- Reentrant cleanup during restoration must not enter the backend twice.
do
 local k,a=setup() assert(a:brake(true,k.humanoid))
 local mt=getmetatable(k.humanoid) local set=mt.__newindex local calls=0
 mt.__newindex=function(o,key,v)
  if key=="WalkSpeed" and v==16 then calls+=1 if calls==1 then a:Destroy() end end
  return set(o,key,v)
 end
 a:brake(false)
 assert(calls==1,"Cleanup dispatched overlapping native speed restorations")
 assert(k.humanoid.WalkSpeed==16 and not a.braking)
end
-- Backend errors survive recovery, with exact operation and bounded original text.
for _,operation in ipairs({"WalkSpeed_zero","Humanoid_Move_zero","WalkSpeed_restore"}) do
 local k,a,sender,failures=setup()
 local mt=getmetatable(k.humanoid) local set,index=mt.__newindex,mt.__index
 local fail=true
 if operation=="WalkSpeed_restore" then assert(a:brake(true,k.humanoid)) end
 mt.__newindex=function(o,key,v)
  if fail and key=="WalkSpeed" and ((operation=="WalkSpeed_zero" and v==0) or
    (operation=="WalkSpeed_restore" and v==16)) then error("exact_"..operation) end
  return set(o,key,v)
 end
 mt.__index=function(o,key)
  if key=="Move" and operation=="Humanoid_Move_zero" then
   return function(self,v) if fail then error("exact_"..operation) end self.props.lastMove=v end
  end
  return index(o,key)
 end
 if operation=="WalkSpeed_restore" then a:brake(false) else assert(not a:brake(true,k.humanoid)) end
 assert(#failures>=1 and failures[1].call=="RedLightBrake:"..operation and
  failures[1].error:find("exact_"..operation,1,true) and type(failures[1].at)=="number",
  "Brake discarded the original native failure")
 fail=false k:advance(.2) a:Destroy() k:advance(.2)
 assert(k.humanoid.WalkSpeed==16 and not a.braking)
end
-- A permission change inside the property hook cannot perform a late Move.
do
 local k,a,sender=setup() local allowed=true
 sender.permitted=function(owner) assert(owner=="redlight") return allowed end
 local mt=getmetatable(k.humanoid) local set=mt.__newindex
 mt.__newindex=function(o,key,v)
  if key=="WalkSpeed" and v==0 then allowed=false end
  return set(o,key,v)
 end
 a:brake(true,k.humanoid)
 assert(k.humanoid.WalkSpeed==16 and not k.humanoid.props.lastMove)
end
print("PASS: brake native transactions serialize, cancel late engagement and retain exact backend failures")

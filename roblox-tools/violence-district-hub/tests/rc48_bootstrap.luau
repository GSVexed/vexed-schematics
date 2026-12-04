local passed=0
local function check(x,why)assert(x,why)end
for _,mode in ipairs({"cold","old-active","duplicate","newer","unloaded","loading-old","stuck-loading","bad-new","bad-old","new-fail","save-fail","job-change","identity-mismatch","busy"}) do
 local clock,fetches,created,rollback,saved,destroyed=0,0,0,0,0,0
 local player={}
 local oldHub={active=true,version="2.0.0-rc.44",cfg={menuVisible=false},inputs={slots={}},assist={}}
 function oldHub:roundActive()return mode=="busy"end
 function oldHub:isFocused()return mode~="busy"end
 function oldHub:save()saved+=1 return mode~="save-fail"end
 function oldHub:Destroy()destroyed+=1 self.active=false end
 local meta={version=oldHub.version,ref="1748f8cb3fc931e7e05ee5c192d5041a965ce93d",sha256="51c14f1be49be1149a04ee88ebfb66eee93eb6a91f541a539de463f28943b3b1"}
 local boot={job="fixture",hub=oldHub,unloaded=false,loading=false}
 local env={VEXED_VD_BOOT=boot,VEXED_VD_HUB=oldHub,VEXED_VD_RELEASE=meta}
 if mode=="cold"then env.VEXED_VD_BOOT=nil env.VEXED_VD_HUB=nil
 elseif mode=="duplicate"then oldHub.version="2.0.0-rc.48"
 elseif mode=="newer"then oldHub.version="2.0.0-rc.48"
 elseif mode=="unloaded"then boot.unloaded=true oldHub.active=false
 elseif mode=="loading-old"or mode=="stuck-loading"then boot.loading=true
 elseif mode=="identity-mismatch"then meta.sha256=string.rep("0",64)end
 local game={GameId=6739698191,JobId="fixture"}
 function game:IsLoaded()return true end
 function game:GetService(name)check(name=="Players","Unexpected service")return {LocalPlayer=player}end
 function game:HttpGet(url)
  fetches+=1
  if url:find("rc.48.lua",1,true)then
   if mode=="job-change"then self.JobId="other"end
   return mode=="bad-new"and NEW:sub(1,#NEW-1).."x"or NEW
  end
  check(url:find(meta.ref,1,true)~=nil,"Rollback was not pinned")
  return mode=="bad-old"and OLD:sub(1,#OLD-1).."x"or OLD
 end
 local globals=setmetatable({game=game,getgenv=function()return env end,
  os={clock=function()return clock end},warn=function()end,
  task={wait=function(dt)
   clock+=dt or .001
   if mode=="loading-old"then boot.loading=false end
  end},
  loadstring=function(body)
   if body==NEW then return function()
    created+=1 oldHub:Destroy()
    if mode=="new-fail"then error("fixture startup failure")end
    local h={active=true,version="2.0.0-rc.48"}env.VEXED_VD_HUB=h return h
   end end
   check(body==OLD,"Unverified bytes reached compiler")
   return function()rollback+=1 oldHub.active=true env.VEXED_VD_HUB=oldHub return oldHub end
  end},{__index=getfenv()})
 local fn=assert(loadstring(BOOT))setfenv(fn,globals)fn()
 if mode=="cold"or mode=="old-active"or mode=="loading-old"then
  check(created==1 and env.VEXED_VD_HUB.version=="2.0.0-rc.48","New owned bootstrap did not replace a queued old release")
  check(not env.VEXED_VD_BOOT.loading and rollback==0,"Successful startup kept stale loading state")
  check(fetches==(mode=="cold"and 1 or 2),"Upgrade did not stage exactly both payloads")
 elseif mode=="new-fail"then
  check(created==1 and rollback==1 and oldHub.active and env.VEXED_VD_HUB==oldHub and env.VEXED_VD_RELEASE==meta,"Failed upgrade lost prior running release")
 elseif mode=="duplicate"or mode=="newer"or mode=="unloaded"or mode=="stuck-loading"or mode=="identity-mismatch"then
  check(fetches==0 and created==0 and destroyed==0,"Protected/duplicate bootstrap changed a running session")
 else
  check(created==0 and destroyed==0 and oldHub.active,"Unsafe or unverifiable promotion mutated running hub")
  check(env.VEXED_VD_HUB==oldHub and env.VEXED_VD_RELEASE==meta,"Abandoned promotion changed current hub identity")
 end
 if mode=="stuck-loading"then check(clock>=10,"Existing loading guard was not bounded")end
 if mode=="busy"then check(clock>=90,"Busy native match was interrupted")end
 passed+=1 print("PASS bootstrap-"..mode)
end
print("VD_RC48_BOOTSTRAP=PASS cases="..passed)

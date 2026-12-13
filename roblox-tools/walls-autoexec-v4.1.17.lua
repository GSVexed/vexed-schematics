-- Vexed Walls Hub v4.1.17 autoexec (verified primary + v4.1.16 fallback).
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 10771328092 then return end
local env=type(getgenv)=="function" and getgenv() or _G
local state=env.VEXED_WALLS_BOOT
if type(state)=="table" and state.job==game.JobId and (state.loading or (state.hub and state.hub.active)) then return end
state={job=game.JobId,loading=true}; env.VEXED_WALLS_BOOT=state

local PRIMARY={
 version="4.1.17",
 commit="cc2f7658bb9f3f5db154f5e038387a86afaa53bc",
 path="roblox-tools/walls-hub-v4.1.17.lua",
 bytes=90602,
 markers={'local VERSION = "4.1.17"',"Vexed Walls Hub 4.1.17","creatureDisplayName","WORLD CATEGORIES","ResponsiveScale","function hub:healthCheck()"}
}
local FALLBACK={
 version="4.1.16",
 commit="9023aec9bb675d90a343493ece7460b9fd2ecf58",
 path="roblox-tools/walls-hub-v4.1.16.lua",
 bytes=84325,
 markers={'local VERSION = "4.1.16"',"Vexed Walls Hub 4.1.16","creatureDisplayName","WORLD CATEGORIES","ResponsiveScale"}
}

local function fetchVerified(spec)
 local url="https://raw.githubusercontent.com/GSVexed/vexed-schematics/"..spec.commit.."/"..spec.path
 local ok,body
 for attempt=1,3 do
  ok,body=pcall(function() return game:HttpGet(url) end)
  local valid=ok and type(body)=="string" and #body==spec.bytes
  if valid then
   for _,marker in ipairs(spec.markers) do
    if not body:find(marker,1,true) then valid=false break end
   end
  end
  if valid then return body end
  if attempt<3 then task.wait(0.3*attempt) end
 end
 return nil,"fetch/identity failed"
end

local function runSpec(spec,requireHealth)
 local body,fetchErr=fetchVerified(spec)
 if not body then return nil,fetchErr end
 local chunk,compileErr=loadstring(body)
 if not chunk then return nil,"compile: "..tostring(compileErr) end
 local ran,result=pcall(chunk)
 if not ran then return nil,"runtime: "..tostring(result) end
 if type(result)~="table" or result.active~=true then return nil,"inactive result" end
 if requireHealth and (type(result.healthCheck)~="function" or not result:healthCheck()) then
  pcall(function() if type(result.unload)=="function" then result:unload("health-failed") end end)
  return nil,"health check failed"
 end
 return result
end

local hub,err=runSpec(PRIMARY,true)
if not hub then
 warn("[Walls Hub] v4.1.17 startup rejected; restoring v4.1.16: "..tostring(err))
 hub,err=runSpec(FALLBACK,false)
end
if hub then
 state.hub=hub
else
 warn("[Walls Hub] Primary and fallback startup failed: "..tostring(err))
end
state.loading=false

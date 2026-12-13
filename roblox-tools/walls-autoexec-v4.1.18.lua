-- Vexed Walls Hub v4.1.18 autoexec (verified primary + rollback chain).
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 10771328092 then return end
local env=type(getgenv)=="function" and getgenv() or _G
local state=env.VEXED_WALLS_BOOT
if type(state)=="table" and state.job==game.JobId and (state.loading or (state.hub and state.hub.active)) then return end
state={job=game.JobId,loading=true}; env.VEXED_WALLS_BOOT=state

local SPECS={
 {
  version="4.1.18",commit="1a0cfc9d92d7db2c94df8e6f9fe18e6bf3092350",
  path="roblox-tools/walls-hub-v4.1.18.lua",bytes=93927,health=true,
  markers={'local VERSION = "4.1.18"',"Vexed Walls Hub 4.1.18","creatureDisplayName","WORLD CATEGORIES","function hub:healthCheck()","local aimRuntime="}
 },
 {
  version="4.1.17",commit="cc2f7658bb9f3f5db154f5e038387a86afaa53bc",
  path="roblox-tools/walls-hub-v4.1.17.lua",bytes=90602,health=true,
  markers={'local VERSION = "4.1.17"',"Vexed Walls Hub 4.1.17","creatureDisplayName","WORLD CATEGORIES","function hub:healthCheck()"}
 },
 {
  version="4.1.16",commit="9023aec9bb675d90a343493ece7460b9fd2ecf58",
  path="roblox-tools/walls-hub-v4.1.16.lua",bytes=84325,health=false,
  markers={'local VERSION = "4.1.16"',"Vexed Walls Hub 4.1.16","creatureDisplayName","WORLD CATEGORIES"}
 }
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

local function runSpec(spec)
 local body,fetchErr=fetchVerified(spec)
 if not body then return nil,fetchErr end
 local chunk,compileErr=loadstring(body)
 if not chunk then return nil,"compile: "..tostring(compileErr) end
 local ran,result=pcall(chunk)
 if not ran then return nil,"runtime: "..tostring(result) end
 if type(result)~="table" or result.active~=true then return nil,"inactive result" end
 if spec.health and (type(result.healthCheck)~="function" or not result:healthCheck()) then
  pcall(function() if type(result.unload)=="function" then result:unload("health-failed") end end)
  return nil,"health check failed"
 end
 return result
end

local hub,lastErr
for i,spec in ipairs(SPECS) do
 hub,lastErr=runSpec(spec)
 if hub then
  state.version=spec.version
  break
 end
 warn("[Walls Hub] "..spec.version.." startup rejected: "..tostring(lastErr))
end
if hub then state.hub=hub else warn("[Walls Hub] All verified releases failed: "..tostring(lastErr)) end
state.loading=false

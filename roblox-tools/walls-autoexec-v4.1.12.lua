-- Vexed Walls Hub v4.1.12 autoexec (owned Walls-only bootstrap).
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 10771328092 then return end
local env=type(getgenv)=="function" and getgenv() or _G
local state=env.VEXED_WALLS_BOOT
if type(state)=="table" and state.job==game.JobId and (state.loading or (state.hub and state.hub.active)) then return end
state={job=game.JobId,loading=true}; env.VEXED_WALLS_BOOT=state
local SOURCE_COMMIT="b640cfbf56826e090e419b28622879055c22023b"
local URL="https://raw.githubusercontent.com/GSVexed/vexed-schematics/"..SOURCE_COMMIT.."/roblox-tools/walls-hub-v4.1.12.lua"
local ok,body
for attempt=1,3 do
 ok,body=pcall(function() return game:HttpGet(URL) end)
 if ok and type(body)=="string" and #body==77356 and body:find('local VERSION = "4.1.12"',1,true) then break end
 if attempt<3 then task.wait(0.35*attempt) end
end
if ok and type(body)=="string" and #body==77356
 and body:find('local VERSION = "4.1.12"',1,true)
 and body:find("Vexed Walls Hub 4.1.12",1,true)
 and body:find("creatureDisplayName",1,true)
 and body:find("WORLD ESP CATEGORIES",1,true)
 and body:find("Enum.UserInputType.MouseButton2",1,true)
 and body:find("AirdropOpened",1,true)
then
 local chunk,err=loadstring(body)
 if chunk then
  local ran,result=pcall(chunk)
  if ran and type(result)=="table" and result.active then state.hub=result elseif not ran then warn("[Walls Hub] Startup failed: "..tostring(result)) end
 else warn("[Walls Hub] Source compile failed: "..tostring(err)) end
else warn("[Walls Hub] Could not retrieve verified v4.1.12 source") end
state.loading=false

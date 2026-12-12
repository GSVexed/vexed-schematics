-- Vexed Walls Hub stable loader (v4.1.6).
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 10771328092 then return end
local SOURCE_COMMIT="8c4e929ba4441e3f483d36e1816be28f9cf0fdd1"
local URL="https://raw.githubusercontent.com/GSVexed/vexed-schematics/"..SOURCE_COMMIT.."/roblox-tools/walls-hub-v4.1.6.lua"
local ok,body
for attempt=1,3 do
 ok,body=pcall(function() return game:HttpGet(URL) end)
 if ok and type(body)=="string" and #body==64220 and body:find('local VERSION = "4.1.6"',1,true) then break end
 if attempt<3 then task.wait(0.35*attempt) end
end
if not ok or type(body)~="string" or #body~=64220
 or not body:find('local VERSION = "4.1.6"',1,true)
 or not body:find("Vexed Walls Hub 4.1.6",1,true)
 or not body:find("Enum.KeyCode.Z",1,true)
 or not body:find("AnimalEventRemote",1,true)
then error("[Walls Hub] v4.1.6 source identity check failed") end
local chunk,err=loadstring(body)
if not chunk then error("[Walls Hub] v4.1.6 compile failed: "..tostring(err)) end
return chunk()

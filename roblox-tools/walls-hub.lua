-- Vexed Walls Hub stable loader (v4.1.11).
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 10771328092 then return end
local SOURCE_COMMIT="04f4deab1da519c8e691a2387e6304840f2dc516"
local URL="https://raw.githubusercontent.com/GSVexed/vexed-schematics/"..SOURCE_COMMIT.."/roblox-tools/walls-hub-v4.1.11.lua"
local ok,body
for attempt=1,3 do
 ok,body=pcall(function() return game:HttpGet(URL) end)
 if ok and type(body)=="string" and #body==76858 and body:find('local VERSION = "4.1.11"',1,true) then break end
 if attempt<3 then task.wait(0.35*attempt) end
end
if not ok or type(body)~="string" or #body~=76858
 or not body:find('local VERSION = "4.1.11"',1,true)
 or not body:find("Vexed Walls Hub 4.1.11",1,true)
 or not body:find("creatureDisplayName",1,true)
 or not body:find("WORLD ESP CATEGORIES",1,true)
 or not body:find("Enum.UserInputType.MouseButton2",1,true)
 or not body:find("AirdropOpened",1,true)
then error("[Walls Hub] v4.1.11 source identity check failed") end
local chunk,err=loadstring(body)
if not chunk then error("[Walls Hub] v4.1.11 compile failed: "..tostring(err)) end
return chunk()

-- Vexed Walls Hub stable loader (v4.1.7).
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 10771328092 then return end
local SOURCE_COMMIT="09bf4b4a7a832cb871aebb136095a0712791c5ca"
local URL="https://raw.githubusercontent.com/GSVexed/vexed-schematics/"..SOURCE_COMMIT.."/roblox-tools/walls-hub-v4.1.7.lua"
local ok,body
for attempt=1,3 do
 ok,body=pcall(function() return game:HttpGet(URL) end)
 if ok and type(body)=="string" and #body==71199 and body:find('local VERSION = "4.1.7"',1,true) then break end
 if attempt<3 then task.wait(0.35*attempt) end
end
if not ok or type(body)~="string" or #body~=71199
 or not body:find('local VERSION = "4.1.7"',1,true)
 or not body:find("Vexed Walls Hub 4.1.7",1,true)
 or not body:find("WORLD ESP CATEGORIES",1,true)
 or not body:find("AirdropOpened",1,true)
 or not body:find("Enum.KeyCode.LeftShift",1,true)
then error("[Walls Hub] v4.1.7 source identity check failed") end
local chunk,err=loadstring(body)
if not chunk then error("[Walls Hub] v4.1.7 compile failed: "..tostring(err)) end
return chunk()

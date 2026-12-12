-- Vexed Walls Hub 4.1.5 versioned loader.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 10771328092 then return end
local SOURCE_COMMIT="4064c41ab904d1e59dcf22093c9d9e44129f3dc4"
local EXPECTED_BYTES=56030
local PARTS=8
local BASE="https://raw.githubusercontent.com/GSVexed/vexed-schematics/"..SOURCE_COMMIT.."/roblox-tools/walls-hub-v4.1.5/"
local chunks={}
for i=0,PARTS-1 do
 local ok,body
 local url=BASE..string.format("src-%02d.lua.part",i)
 for attempt=1,3 do
  ok,body=pcall(function() return game:HttpGet(url) end)
  if ok and type(body)=="string" and #body>0 then break end
  if attempt<3 then task.wait(0.35*attempt) end
 end
 if not ok or type(body)~="string" or #body==0 then error("[Walls Hub] Could not download source part "..tostring(i)) end
 chunks[#chunks+1]=body
end
local body=table.concat(chunks)
if #body~=EXPECTED_BYTES or not body:find("Vexed Walls Hub 4.1.5",1,true) or not body:find('local VERSION = "4.1.5"',1,true) then error("[Walls Hub] Source identity check failed") end
local chunk,err=loadstring(body)
if not chunk then error("[Walls Hub] Compile failed: "..tostring(err)) end
return chunk()

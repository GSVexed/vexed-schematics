-- Vexed Walls Hub stable loader (v4.1.18 primary + recovery chain).
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 10771328092 then return end
local releases={
 {version="4.1.18",commit="1a0cfc9d92d7db2c94df8e6f9fe18e6bf3092350",path="roblox-tools/walls-hub-v4.1.18.lua",bytes=93927,health=true,markers={'local VERSION = "4.1.18"',"Vexed Walls Hub 4.1.18","function hub:healthCheck()"}},
 {version="4.1.17",commit="cc2f7658bb9f3f5db154f5e038387a86afaa53bc",path="roblox-tools/walls-hub-v4.1.17.lua",bytes=90602,health=true,markers={'local VERSION = "4.1.17"',"Vexed Walls Hub 4.1.17","function hub:healthCheck()"}},
 {version="4.1.16",commit="9023aec9bb675d90a343493ece7460b9fd2ecf58",path="roblox-tools/walls-hub-v4.1.16.lua",bytes=84325,health=false,markers={'local VERSION = "4.1.16"',"Vexed Walls Hub 4.1.16"}}
}
local function run(spec)
 local url="https://raw.githubusercontent.com/GSVexed/vexed-schematics/"..spec.commit.."/"..spec.path
 local ok,body=pcall(function() return game:HttpGet(url) end)
 if not ok or type(body)~="string" or #body~=spec.bytes then return nil,"fetch/size" end
 for _,m in ipairs(spec.markers) do if not body:find(m,1,true) then return nil,"identity" end end
 local chunk,err=loadstring(body); if not chunk then return nil,"compile: "..tostring(err) end
 local ran,result=pcall(chunk); if not ran or type(result)~="table" or result.active~=true then return nil,"runtime: "..tostring(result) end
 if tostring(result.version)~=spec.version then return nil,"version" end
 if spec.health and (type(result.healthCheck)~="function" or not result:healthCheck()) then return nil,"health" end
 return result
end
local lastErr
for _,spec in ipairs(releases) do
 local result,err=run(spec)
 if result then return result end
 lastErr=err
end
warn("[Walls Hub] Stable recovery chain failed: "..tostring(lastErr))

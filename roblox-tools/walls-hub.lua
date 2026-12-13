-- Vexed Walls Hub stable loader (v4.1.25 release-safe projectile lock primary + recovery chain).
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 10771328092 then return end
local releases={
 {version="4.1.25",commit="76feacb42cccbde5efb87b8a1cffc2b431792995",path="roblox-tools/walls-hub-v4.1.25.lua",bytes=124315,health=true,markers={'local VERSION = "4.1.25"',"Vexed Walls Hub 4.1.25","function hub:healthCheck()","beginAimReleaseCommit","SHOT COMMIT","aimReleaseHoldUntil"}},
 {version="4.1.24",commit="36279dd11a39ef5d2a2acf80bde12ba6e9ff7f3d",path="roblox-tools/walls-hub-v4.1.24.lua",bytes=122585,health=true,markers={'local VERSION = "4.1.24"',"Vexed Walls Hub 4.1.24","function hub:healthCheck()","AimStatusHUD","GetPropertyChangedSignal(\"CFrame\")","CAMERA HELD"}},
 {version="4.1.23",commit="dc2e9ecd1d44f9da9749a53bd7f6c0852df2d374",path="roblox-tools/walls-hub-v4.1.23.lua",bytes=113612,health=true,markers={'local VERSION = "4.1.23"',"Vexed Walls Hub 4.1.23","function hub:healthCheck()","PredictedAimPoint","Enum.RenderPriority.Last.Value+100","CFRAME+INPUT"}},
 {version="4.1.22",commit="20ea554004c3c654b61611b1c3e9cbc20408c3d3",path="roblox-tools/walls-hub-v4.1.22.lua",bytes=111806,health=true,markers={'local VERSION = "4.1.22"',"Vexed Walls Hub 4.1.22","function hub:healthCheck()","PredictedAimPoint","local function compensatedDelta(t)","Enum.RenderPriority.Last.Value-1"}},
 {version="4.1.21",commit="857ffcc049166428219c4823d126b090daaa45dc",path="roblox-tools/walls-hub-v4.1.21.lua",bytes=103888,health=true,markers={'local VERSION = "4.1.21"',"Vexed Walls Hub 4.1.21","function hub:healthCheck()","PredictedAimPoint"}},
 {version="4.1.20",commit="43b22274eb0ee6f332041788c5921d55d0bb55d5",path="roblox-tools/walls-hub-v4.1.20.lua",bytes=100002,health=true,markers={'local VERSION = "4.1.20"',"Vexed Walls Hub 4.1.20","function hub:healthCheck()"}},
 {version="4.1.19",commit="af89f105666680e4d5793c9daab9af502267b0c1",path="roblox-tools/walls-hub-v4.1.19.lua",bytes=95273,health=true,markers={'local VERSION = "4.1.19"',"Vexed Walls Hub 4.1.19","function hub:healthCheck()"}},
 {version="4.1.18",commit="1a0cfc9d92d7db2c94df8e6f9fe18e6bf3092350",path="roblox-tools/walls-hub-v4.1.18.lua",bytes=93927,health=true,markers={'local VERSION = "4.1.18"',"Vexed Walls Hub 4.1.18","function hub:healthCheck()"}},
 {version="4.1.17",commit="cc2f7658bb9f3f5db154f5e038387a86afaa53bc",path="roblox-tools/walls-hub-v4.1.17.lua",bytes=90602,health=true,markers={'local VERSION = "4.1.17"',"Vexed Walls Hub 4.1.17","function hub:healthCheck()"}},
 {version="4.1.16",commit="9023aec9bb675d90a343493ece7460b9fd2ecf58",path="roblox-tools/walls-hub-v4.1.16.lua",bytes=84325,health=false,markers={'local VERSION = "4.1.16"',"Vexed Walls Hub 4.1.16"}}
}
local function healthy(h)
 if type(h)~="table" or h.active~=true then return false end
 if type(h.healthCheck)=="function" then local ok,v=pcall(h.healthCheck,h); return ok and v==true end
 return true
end
local function run(spec)
 local url="https://raw.githubusercontent.com/GSVexed/vexed-schematics/"..spec.commit.."/"..spec.path
 local body
 for attempt=1,3 do
  local ok,candidate=pcall(function() return game:HttpGet(url) end)
  if ok and type(candidate)=="string" and #candidate==spec.bytes then body=candidate; break end
  if attempt<3 then task.wait(0.25*attempt) end
 end
 if not body then return nil,"fetch/size" end
 for _,m in ipairs(spec.markers) do if not body:find(m,1,true) then return nil,"identity" end end
 local chunk,err=loadstring(body); if not chunk then return nil,"compile: "..tostring(err) end
 local ran,result=pcall(chunk); if not ran or type(result)~="table" or result.active~=true then return nil,"runtime: "..tostring(result) end
 if tostring(result.version)~=spec.version then return nil,"version" end
 if spec.health and not healthy(result) then return nil,"health" end
 return result
end
local lastErr
for _,spec in ipairs(releases) do
 local result,err=run(spec)
 if result then return result end
 lastErr=err
end
warn("[Walls Hub] Stable recovery chain failed: "..tostring(lastErr))


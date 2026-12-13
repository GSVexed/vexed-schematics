-- Vexed Walls Hub v4.1.40 autoexec (player-safe rig polish + verified v4.1.38 recovery chain).
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 10771328092 then return end
local env=type(getgenv)=="function" and getgenv() or _G
local PRIMARY_VERSION="4.1.40"
local oldState=env.VEXED_WALLS_BOOT

local function hubHealthy(hub)
 if type(hub)~="table" or hub.active~=true then return false end
 if type(hub.healthCheck)=="function" then
  local ok,result=pcall(hub.healthCheck,hub)
  return ok and result==true
 end
 return true
end

if type(oldState)=="table" and oldState.job==game.JobId then
 local existingVersion=tostring(oldState.release or (type(oldState.hub)=="table" and oldState.hub.version) or "")
 if hubHealthy(oldState.hub) and existingVersion==PRIMARY_VERSION then return end
 if hubHealthy(oldState.hub) then
  pcall(function()
   if type(oldState.hub.unload)=="function" then oldState.hub:unload("upgrade") end
  end)
 elseif oldState.loading and type(oldState.startedAt)=="number" and os.clock()-oldState.startedAt<8 then
  return
 end
end

local state={job=game.JobId,loading=true,startedAt=os.clock(),hub=nil,release=nil}
env.VEXED_WALLS_BOOT=state

local RELEASES={
 {version="4.1.40",commit="fe2da71825ff63028900dce243f674f8bf7d580e",path="roblox-tools/walls-hub-v4.1.40.lua",bytes=163016,health=true,markers={'local VERSION = "4.1.40"',"Vexed Walls Hub 4.1.40","function hub:healthCheck()","strongCreatureRig","creatureRigModels","allowPlayerCharacter","NO RESPONSE  •  RETRY","hub.health.aimInput=hub.capability.aimInput",'local tabNames={"Visuals","Combat","Camera","Utility"}',"cfg.settingsRevision=19"}},
 {version="4.1.38",commit="ac9c0c456958c9429dae1268b1ba3cd125fdccda",path="roblox-tools/walls-hub-v4.1.38.lua",bytes=159229,health=true,markers={'local VERSION = "4.1.38"',"Vexed Walls Hub 4.1.38","function hub:healthCheck()","sameCreatureAssembly","creatureModelDistance","Close body pull","matching server entity IDs on nested wrappers",'local tabNames={"Visuals","Combat","Camera","Utility"}',"cfg.settingsRevision=19"}},
 {version="4.1.37",commit="38c8b97e6157c30c6b082090a5fa702b05d5f32c",path="roblox-tools/walls-hub-v4.1.37.lua",bytes=157270,health=true,markers={'local VERSION = "4.1.37"',"Vexed Walls Hub 4.1.37","function hub:healthCheck()","sendAimMouseDelta","responseBoost","Camera.ViewportSize.Magnitude*0.54","loadedSettingsRevision < 19",'local tabNames={"Visuals","Combat","Camera","Utility"}',"cfg.settingsRevision=19"}},
 {version="4.1.36",commit="8071a8defb1c7f34e034cfb9ba4dfa72c1168cd2",path="roblox-tools/walls-hub-v4.1.36.lua",bytes=153937,health=true,markers={'local VERSION = "4.1.36"',"Vexed Walls Hub 4.1.36","function hub:healthCheck()","wildlifeNameTokens","pendingWildlifeIds","Re-check candidates live","AIM INPUT UNAVAILABLE",'local tabNames={"Visuals","Combat","Camera","Utility"}',"cfg.settingsRevision=18"}},
 {version="4.1.35",commit="5e1d6805cdc35201775096b50abc8d8f3c218766",path="roblox-tools/walls-hub-v4.1.35.lua",bytes=148907,health=true,markers={'local VERSION = "4.1.35"',"Vexed Walls Hub 4.1.35","function hub:healthCheck()","FLINTLOCK PISTOL","specificFirearmTokens","DIRECT HEAD","hub.capability.aimInput",'local tabNames={"Visuals","Combat","Camera","Utility"}',"cfg.settingsRevision=18"}},
 {version="4.1.34",commit="e783dce470f15c5efe1fc915cbcd49c9ea323c98",path="roblox-tools/walls-hub-v4.1.34.lua",bytes=146312,health=true,markers={'local VERSION = "4.1.34"',"Vexed Walls Hub 4.1.34","function hub:healthCheck()","Point-blank mode","sanitizeProjectilePrediction","pointBlank=distance<=18","projectileNamed=containsAny",'local tabNames={"Visuals","Combat","Camera","Utility"}',"cfg.settingsRevision=18"}},
 {version="4.1.33",commit="b3207684ce557df85c1e8a3b1141ba3ceba53bcb",path="roblox-tools/walls-hub-v4.1.33.lua",bytes=142324,health=true,markers={'local VERSION = "4.1.33"',"Vexed Walls Hub 4.1.33","function hub:healthCheck()","wildlifeDeadById","return nil,\"dead\"","Enum.KeyCode.F6",'local tabNames={"Visuals","Combat","Camera","Utility"}',"cfg.settingsRevision=18"}},
 {version="4.1.32",commit="1fde1eb23843d691d9b816e3fa12a75cf5c027bb",path="roblox-tools/walls-hub-v4.1.32.lua",bytes=139026,health=true,markers={'local VERSION = "4.1.32"',"Vexed Walls Hub 4.1.32","function hub:healthCheck()","local function requestVipWolfMount()","VipMountRemote:InvokeServer()","Enum.KeyCode.F6",'local tabNames={"Visuals","Combat","Camera","Utility"}',"cfg.settingsRevision=18"}},
 {version="4.1.31",commit="151cf91af31257576d1f3734428dd28d42c94e2b",path="roblox-tools/walls-hub-v4.1.31.lua",bytes=133935,health=true,markers={'local VERSION = "4.1.31"',"Vexed Walls Hub 4.1.31","function hub:healthCheck()","hub.aimState=\"HOLD\"","tagRange=math.min(cfg.visuals.maxDistance,175)","aimHudFrame.Size=UDim2.fromOffset(370,26)","cfg.settingsRevision=17"}},
 {version="4.1.30",commit="4cf601d22ea49c83fe9c649ae477b48867d6ea32",path="roblox-tools/walls-hub-v4.1.30.lua",bytes=130758,health=true,markers={'local VERSION = "4.1.30"',"Vexed Walls Hub 4.1.30","function hub:healthCheck()","local function beginAimReleaseCommit()","learned.releaseDelay","AUTO INPUT LOCK","cfg.settingsRevision=16"}},
 {version="4.1.29",commit="e4debdbde5279b09ab28ea03b54752293753ea8c",path="roblox-tools/walls-hub-v4.1.29.lua",bytes=127962,health=true,markers={'local VERSION = "4.1.29"',"Vexed Walls Hub 4.1.29","function hub:healthCheck()","AUTO INPUT LOCK","local predictionPart=profile.projectile and root or aimPart","releaseDelay=releaseDelay"}},
 {version="4.1.27",commit="a9bb2dcf4ceb4e0e313b18f035ce724ef0353757",path="roblox-tools/walls-hub-v4.1.27.lua",bytes=123756,health=true,markers={'local VERSION = "4.1.27"',"Vexed Walls Hub 4.1.27","function hub:healthCheck()","NATIVE INPUT LOCK","aimGuide.Visible=showGuide","if profile.firearm then"}},
 {version="4.1.26",commit="5cb81d4538e18dbcee4e4d350730ea407cfddf5b",path="roblox-tools/walls-hub-v4.1.26.lua",bytes=128732,health=true,markers={'local VERSION = "4.1.26"',"Vexed Walls Hub 4.1.26","function hub:healthCheck()","learnedBallistics","rememberBallistics","CALIBRATED INTERCEPT"}},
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

local function fetchVerified(spec)
 local url="https://raw.githubusercontent.com/GSVexed/vexed-schematics/"..spec.commit.."/"..spec.path
 for attempt=1,3 do
  local ok,body=pcall(function() return game:HttpGet(url) end)
  local valid=ok and type(body)=="string" and #body==spec.bytes
  if valid then
   for _,marker in ipairs(spec.markers) do
    if not body:find(marker,1,true) then valid=false break end
   end
  end
  if valid then return body end
  if attempt<3 then task.wait(0.25*attempt) end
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
 if type(result)~="table" or result.active~=true or tostring(result.version)~=spec.version then
  return nil,"inactive/version mismatch"
 end
 if spec.health and not hubHealthy(result) then
  pcall(function() if type(result.unload)=="function" then result:unload("health-failed") end end)
  return nil,"health check failed"
 end
 return result
end

local bootOk,bootErr=pcall(function()
 local lastErr
 for index,spec in ipairs(RELEASES) do
  local result,err=runSpec(spec)
  if result then
   state.hub=result
   state.release=spec.version
   if index>1 then warn("[Walls Hub] Recovered with fallback "..spec.version) end
   return
  end
  lastErr=err
  warn("[Walls Hub] "..spec.version.." startup rejected: "..tostring(err))
 end
 error("All verified releases failed: "..tostring(lastErr))
end)
state.loading=false
if not bootOk then warn("[Walls Hub] Bootstrap failed: "..tostring(bootErr)) end


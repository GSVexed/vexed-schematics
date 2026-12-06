-- VEXED / INK 5 automatic supervisor. Imported at the end of SAFE UI source.
-- One slow Heartbeat monitor and bounded staggered module loading. No all-at-once
-- compilation or gameplay input in the lobby. No user ACTIVATE action.
local VERSION_COMPONENT="5.0.0"
local SETTINGS_PATH="VEXED_INK_SETTINGS_V5.json"
local SAFETY_PATH="VEXED_INK_V5_LAST_START.flag"
-- No RunService hook is created by the always-on supervisor.
local Http=game:GetService("HttpService")
local World=game:GetService("Workspace")
local moduleCommit="__PIN_COMPONENT_COMMIT__"
local moduleRoot="https://raw.githubusercontent.com/GSVexed/vexed-schematics/"..moduleCommit.."/roblox-tools/ink-game-v5-components/"
local loadNames={"U","Logic","Index","Sender","Context","QTE","Cookie","Checks","Assists","Navigation","Glass","Visuals","Engine"}
local modules={}
local moduleIndex=0
local revision=0
local restoreStatus="Not checked"
local latestStatus="Settings in memory"
local generation=0
local autoAttempts=0
local lastPoll=-20
local matched=false
local roundName=""
local runCon=nil -- unused; timers self-cancel at shutdown
local stageFails=0
state.loadedParts=0
state.ready=false
state.saveStatus="Not checked"
state.recoveryBlock=false
state.moduleError=nil
state.autoStarted=false
local function storageFunction(name)
 local fn=env[name]
 if type(fn)~="function" then fn=_G[name] end
 return type(fn)=="function" and fn or nil
end
local function writeSmall(path,value)
 local write=storageFunction("writefile")
 if not write or type(value)~="string" or #value>4096 then return false end
 local ok=pcall(write,path,value)
 return ok
end
local function readSmall(path)
 local read=storageFunction("readfile")
 if not read then return nil,"Executor has no readfile" end
 local ok,value=pcall(read,path)
 if not ok or type(value)~="string" then return nil,"No stored file yet" end
 if #value>4096 then return nil,"Stored file oversized" end
 return value,nil
end
local function validateSaved(saved)
 if type(saved)~="table" or saved.schema~="VEXED_INK_PREFS_V5" or type(saved.settings)~="table" then return false end
 local edited=false
 for key,value in pairs(config) do
  local proposed=saved.settings[key]
  if type(proposed)==type(value) and (type(value)~="number" or (proposed==proposed and proposed>-math.huge and proposed<math.huge)) then
   config[key]=proposed edited=true
  end
 end
 -- Never trust unbounded numbers or NaN from an executor settings file.
 limit("players",0,2,true) limit("glass",0,2,true) limit("hnsFocus",0,1,true)
 limit("fov",60,110,false) limit("distance",100,2000,false)
 limit("visualLimit",4,24,true) limit("fearTarget",2,20,false)
 return edited
end
local function restoreSaved()
 local raw,issue=readSmall(SETTINGS_PATH)
 if not raw then
  state.saveStatus=issue or "Using defaults"
  return
 end
 local ok,value=pcall(function() return Http:JSONDecode(raw) end)
 if ok and validateSaved(value) then
  env.VEXED_INK_V5_PREFS=table.clone(config)
  state.saveStatus="Restored from local file"
  if content then drawTab(activeTab) end
 else state.saveStatus="Invalid saved file · defaults retained" end
end
function state.savePreferences()
 if not state.alive then return end
 revision+=1
 env.VEXED_INK_V5_PREFS=table.clone(config)
 local current=revision
 state.saveStatus="Saving preferences"
 task.delay(0.6,function()
  if not state.alive or current~=revision then return end
  local settings={}
  for k,v in pairs(config) do if type(v)=="boolean" or type(v)=="number" then settings[k]=v end end
  local ok,encoded=pcall(function() return Http:JSONEncode({schema="VEXED_INK_PREFS_V5",settings=settings}) end)
  if ok and type(encoded)=="string" and #encoded<=4096 and writeSmall(SETTINGS_PATH,encoded) then
   state.saveStatus="Saved for the next join"
  else state.saveStatus="Save API unavailable · session memory only" end
 end)
end
local oldSnapshot=state.diagnostics
function state.diagnostics()
 local data=oldSnapshot()
 data.auto={enabled=config.autoRun==true,ready=state.ready,loaded=state.loadedParts,
  total=#loadNames,staging=state.moduleError or (state.ready and "Ready" or "Preparing"),
  lastRound=roundName,save=state.saveStatus,blocked=state.recoveryBlock}
 return data
end
local function clearEngine()
 if not state.engine then return end
 local running=state.engine
 state.engine=nil
 pcall(function() running:stop() end)
 -- Intentional unload was not a crash: allow automatic startup next join.
 writeSmall(SAFETY_PATH,"ok")
 state.autoStarted=false
end
function state.stopAuto()
 generation+=1
 clearEngine()
 if runCon then pcall(function() runCon:Disconnect() end) runCon=nil end
end
local function nativeRound()
 local values=World:FindFirstChild("Values")
 local active=values and values:FindFirstChild("GameStarted")
 local stage=values and values:FindFirstChild("CurrentGame")
 local raw=stage and stage.Value
 local aliases={SkySquidGames="SkySquidGame",HideNSeek="HideAndSeek",HideAndSeekHalloween="HideAndSeek",
  RedLightGreenLightHalloween="RedLightGreenLight",RedLightGreenLightChristmas="RedLightGreenLight",
  GlassSteppingStones="GlassBridge"}
 local normalized=type(raw)=="string" and (aliases[raw] or raw) or ""
 return active and active.Value==true and normalized~="" and normalized~="Lobby", normalized
end
local function beginEngine()
 if not state.alive or not config.autoRun or state.recoveryBlock or not state.ready or state.engine or not matched then return end
 if autoAttempts>=3 then state.moduleError="Retry limit reached · stay in SAFE";return end
 autoAttempts+=1
 local token=generation
 -- A pending crash marker lets the *next* launch fall back to safe mode if Roblox
 -- dies or freezes immediately after starting the optional engine.
 writeSmall(SAFETY_PATH,"pending")
 state.publish("starting","Starting lightweight round assists · monitored")
 task.defer(function()
  if not state.alive or token~=generation or state.engine or not config.autoRun or not matched then return end
  local ok,instance=pcall(modules.Engine.start,state)
  if not ok or type(instance)~="table" or not instance.running then
   state.moduleError="Native gameplay startup failed"
   state.publish("armed","Engine failed to start · protection retained")
   writeSmall(SAFETY_PATH,"ok")
   return
  end
  if not state.alive or token~=generation or not matched then
   if type(instance.stop)=="function" then pcall(function() instance:stop() end) end
   return
  end
  state.engine=instance
  state.autoStarted=true
  state.publish("active","Automatic helpers running · controls follow saved switches")
  task.delay(12,function()
   if state.alive and state.engine==instance and instance.running then
    writeSmall(SAFETY_PATH,"ok")
   end
  end)
 end)
end
local function monitor(dt)
 if not state.alive then return end
 local now=os.clock()
 if now-lastPoll<0.55 then return end
 lastPoll=now
 local ok,playing,round=pcall(nativeRound)
 if not ok then return end
 matched=playing==true
 if round~=roundName then
  roundName=round
  autoAttempts=0
 end
 if state.engine and not state.engine.running then
  if state.engine.emergency then
   state.recoveryBlock=true
   state.moduleError="Gameplay watchdog stopped the engine · safe hold"
   state.publish("recovering",state.moduleError)
  end
  state.engine=nil
 end
 if not matched then
  if state.engine then clearEngine() end
  if not state.ready then
   state.publish("preparing","Auto enabled · preparing modules quietly in lobby")
  elseif config.autoRun then
   state.publish("armed","Auto enabled · waiting for the next round")
  end
  return
 end
 if not config.autoRun then
  if state.engine then clearEngine() end
  return
 end
 if state.ready and not state.engine then beginEngine() end
end
local function loadPart()
 if not state.alive then return end
 -- If the user has paused everything, or a previous startup froze, do not
 -- download or compile any components in the lobby.
 if not config.autoRun or state.recoveryBlock then
  task.delay(2,loadPart)
  return
 end
 local nextIndex=moduleIndex+1
 local symbol=loadNames[nextIndex]
 if not symbol then
  state.ready=true
  state.moduleError=nil
  state.publish("armed","Automatic assists ready · selected helpers run during rounds")
  if content then drawTab(activeTab) end
  return
 end
 local url=moduleRoot..symbol..".lua"
 -- Every source is compiled independently, rather than executing 100 KB in one
 -- scheduler slice. A bad/missing component never starts the gameplay engine.
 local fetched,body=pcall(function() return game:HttpGet(url) end)
 if not fetched or type(body)~="string" or #body<100 or #body>32000
   or not body:find("-- Vexed Ink V5 module",1,true) then
  stageFails+=1
  if stageFails<=2 then
   state.moduleError="Retrying "..symbol.." component"
   task.delay(3*stageFails,loadPart)
  else
   state.moduleError="Unable to load "..symbol.." · safe recovery"
   state.publish("armed",state.moduleError)
  end
  return
 end
 local ok,chunk=pcall(loadstring,body)
 if not ok or type(chunk)~="function" then
  state.moduleError="Component compilation failed · "..symbol
  state.publish("armed",state.moduleError) return
 end
 local valid,factory=pcall(chunk)
 if not valid or type(factory)~="function" then
  state.moduleError="Component export rejected · "..symbol
  state.publish("armed",state.moduleError) return
 end
 local loaded,module=pcall(factory,modules)
 if not loaded or type(module)~="table" then
  state.moduleError="Component validation failed · "..symbol
  state.publish("armed",state.moduleError) return
 end
 modules[symbol]=module
 moduleIndex=nextIndex
 state.loadedParts=moduleIndex
 stageFails=0
 if symbol~="Engine" then state.publish("preparing","Preparing "..moduleIndex.."/"..#loadNames.." optional components")
 else state.publish("armed","All optional components ready automatically") end
 task.delay(0.28,loadPart)
end
local function checkCrashMarker()
 local marker=readSmall(SAFETY_PATH)
 if marker=="pending" then
  -- Preserve enabled toggles; inhibit the automatic engine restart just once.
  -- The player may use Resume in the menu after inspecting the diagnostics.
  state.recoveryBlock=true
  state.publish("recovering","Last gameplay start did not complete · automatic safety hold")
 end
end
local previousEnable=state.enable
state.enable=function()
 if not state.alive then return false end
 state.recoveryBlock=false
 writeSmall(SAFETY_PATH,"ok")
 return previousEnable()
end
local previousDisable=state.disable
state.disable=function()
 if not state.alive then return end
 -- Release first while the owned engine object is still available, so a
 -- deliberate pause clears the crash sentinel rather than mimicking a hang.
 clearEngine()
 previousDisable()
end
-- No update loop from SAFE UI alone; one low-cadence supervisor owns staging and
-- native-round detection, and it stops as part of End/unload.
restoreSaved()
checkCrashMarker()
-- No RunService/render connection exists until a real match starts.
-- A slow self-scheduling timer checks only the native round values.
local function pollAgain()
 if not state.alive then return end
 monitor(0.55)
 task.delay(0.6,pollAgain)
end
task.delay(0.6,pollAgain)
task.delay(2.2,loadPart)
state.publish(state.recoveryBlock and "recovering" or "preparing",
 state.recoveryBlock and "Recovered from possible prior freeze · helpers paused" or "Auto ON · preparing optional components")
return state

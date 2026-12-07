-- VEXED / INK 5 automatic supervisor. Imported at the end of SAFE UI source.
-- One slow Heartbeat monitor and bounded staggered module loading. No all-at-once
-- compilation or gameplay input in the lobby. No user ACTIVATE action.
local VERSION_COMPONENT="6.3.2"
local SETTINGS_PATH="VEXED_INK_SETTINGS_V5.json"
local SAFETY_PATH="VEXED_INK_V5_LAST_START.flag"
local TRACE_PATH="VEXED_INK_V5_TRACE.txt"
local FAULT_PATH="VEXED_INK_V5_LAST_FAULT.txt"
-- No RunService hook is created by the always-on supervisor.
local Http=game:GetService("HttpService")
local World=game:GetService("Workspace")
local moduleCommit="__PIN_COMPONENT_COMMIT__"
local moduleRoot="https://raw.githubusercontent.com/GSVexed/vexed-schematics/"..moduleCommit.."/roblox-tools/ink-game-v6-components/"
local loadNames={"U","Logic","Runtime","Index","Sender","Context","QTE","Cookie","Checks","Assists","Navigation","Glass","Visuals","Engine"}
local modules={}
local moduleIndex=0
local revision=0
local savedRevision=0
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
state.freezeReport="No recorded incident"
state.freezeLastError="None"
state.freezeTrace=nil
state.freezePrevious=nil
state.freezeSuspect=nil
state.traceStorage="Not checked"
state.liveAdapter="None"
local function storageFunction(name)
 local fn=env[name]
 if type(fn)~="function" then fn=_G[name] end
 return type(fn)=="function" and fn or nil
end
local storageBusy=false
local storageAfter=0
local function writeSmall(path,value)
 if storageBusy or os.clock()<storageAfter then return false end
 local write=storageFunction("writefile")
 if not write or type(value)~="string" or #value>4096 then return false end
 storageBusy=true
 local ok=pcall(write,path,value)
 storageBusy=false
 if not ok then storageAfter=os.clock()+2 end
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
-- Crash-surviving local breadcrumbs. The ring only records section
-- transitions, not every frame. "Entered but not completed" is a clue,
-- never proof that a specific function froze the game.
local traceRows={}
local traceDirty=false
local pendingFault=nil
local adapterLast={}
local adapterWritten={}
local session="ink-"..tostring(os.time()).."-"..tostring(math.floor(os.clock()*1000))
local boundarySerial=0
local boundaries={}
local function emitFlightBoot(phase)
 local packet={schema="VEXED_INK_FLIGHT_V1",universe=7008097940,version=VERSION_COMPONENT,
  kind="boot",phase=phase or "startup"}
 local ok,encoded=pcall(function() return Http:JSONEncode(packet) end)
 if ok and type(encoded)=="string" and #encoded<=1024 then
  pcall(print,"[VEXED INK FLIGHT] "..encoded)
 end
end
local ENABLE_CONSOLE_TELEMETRY=false
if ENABLE_CONSOLE_TELEMETRY then emitFlightBoot("startup") end
local function playingNow()
 local values=World:FindFirstChild("Values")
 local started=values and values:FindFirstChild("GameStarted")
 local current=values and values:FindFirstChild("CurrentGame")
 return started and started.Value==true and current and current.Value~="" and current.Value~="Lobby"
end
local function externalBoundary(item)
 if not ENABLE_CONSOLE_TELEMETRY then return end
 local key=item.section.."/"..item.step
 local serial=boundaries[key]
 if item.phase=="enter" or not serial then boundarySerial+=1 serial=boundarySerial end
 boundaries[key]=item.phase=="enter" and serial or nil
 local packet={schema="VEXED_INK_FLIGHT_V1",universe=7008097940,version=VERSION_COMPONENT,
  kind="boundary",session=session,clock=os.clock(),at=os.time(),serial=serial,
  call=key,phase=item.phase=="enter" and "begin" or "end",ok=item.phase=="ok"}
 local ok,encoded=pcall(function() return Http:JSONEncode(packet) end)
 if ok and type(encoded)=="string" and #encoded<=2048 then
  pcall(print,"[VEXED INK FLIGHT] "..encoded)
 end
end
local function safePart(value,maxLength)
 return tostring(value or "unknown"):gsub("[^%w_%-]","_"):sub(1,maxLength or 38)
end
local function parseRow(line)
 if type(line)~="string" then return nil end
 local phase,section,step,round,time=line:match("^INK5|([%w_%-]+)|([%w_%-]+)|([%w_%-]+)|([%w_%-]+)|(%d+)$")
 if not phase or (phase~="enter" and phase~="ok" and phase~="error") or
   #section>40 or #step>40 or #round>40 or #time>11 then return nil end
 return {phase=phase,section=section,step=step,round=round,time=tonumber(time)}
end
local function restoreTrace()
 local raw=readSmall(TRACE_PATH)
 if not raw then
  state.traceStorage="No earlier trace"
  return
 end
 local lines={}
 for line in raw:gmatch("[^\r\n]+") do
  local row=parseRow(line)
  if row then lines[#lines+1]=row end
 end
 local prev=lines[#lines]
 state.freezePrevious=prev
 if prev then
  if prev.phase=="enter" or prev.phase=="error" then
   local kind=prev.phase=="error" and "Recorded error" or "Unfinished operation"
   state.freezeSuspect=prev.section
   state.freezeReport=kind..": "..prev.section.." / "..prev.step.." ("..prev.round..")"
   writeSmall(FAULT_PATH,raw)
  else
   state.freezeReport="Last operation completed: "..prev.section.." / "..prev.step
  end
 end
end
local traceFlushQueued=false
local function flushTrace(force)
 if not force and playingNow() then
  state.traceStorage="External recorder · session trace retained"
  return true
 end
 local saved=writeSmall(TRACE_PATH,table.concat(traceRows,"\n"))
 if pendingFault and writeSmall(FAULT_PATH,pendingFault) then pendingFault=nil end
 if saved then traceDirty=false end
 state.traceStorage=saved and "Local trace saved" or "File API unavailable · session only"
 return saved
end
local function checkpoint(section,step,phase,round)
 local item={phase=phase,section=safePart(section,40),step=safePart(step,40),
  round=safePart(round or roundName,40),time=os.time()}
 local row=("INK5|%s|%s|%s|%s|%d"):format(item.phase,item.section,item.step,item.round,item.time)
 traceRows[#traceRows+1]=row
 while #traceRows>18 do table.remove(traceRows,1) end
 traceDirty=true
 state.freezeTrace=item
 -- Persist "enter" before potentially risky work, or an actual error
 -- immediately. Batch normal completions into one delayed journal write:
 -- constructor startup used to perform >15 synchronous disk writes in one
 -- scheduler pass, which is unacceptable when investigating hard freezes.
 local saved=true
 if playingNow() then
  externalBoundary(item)
  state.traceStorage="External recorder · session trace retained"
 elseif phase=="ok" then
  if not traceFlushQueued then
   traceFlushQueued=true
   task.delay(0.3,function()
    traceFlushQueued=false
    if state.alive then flushTrace() end
   end)
  end
 else
  saved=flushTrace()
 end
 if phase=="error" then
  state.freezeLastError="Recorded "..item.section.." / "..item.step
  state.freezeReport="Raised error: "..item.section.." / "..item.step
  state.freezeSuspect=item.section
  pendingFault=table.concat(traceRows,"\n")
  if not playingNow() and writeSmall(FAULT_PATH,pendingFault) then pendingFault=nil end
 end
 return saved
end
local function adapterInterval(name)
 -- Deep recorder is intentionally bounded: context at 4 Hz and the active
 -- round helper at ~8 Hz. Native input calls are separately instrumented.
 if name=="context" then return 0.25 end
 if name=="feedback" then return 0.08 end
 if roundName=="RedLightGreenLight" then return name=="assists" and 0.12 or nil end
 if roundName=="Dalgona" then return name=="cookie" and 0.12 or nil end
 if roundName=="TugOfWar" or roundName=="Pentathlon" or roundName=="JumpRope" then
  return name=="checks" and 0.12 or name=="assists" and 0.18 or nil
 end
 if roundName=="GlassBridge" or roundName=="Mingle" or roundName=="HideAndSeek" then
  return (name=="world" or name=="visuals") and 0.18 or nil
 end
 return (name=="qte" or name=="assists") and 0.18 or nil
end
local function adapterEnter(name)
 local normalized=safePart(name,30)
 state.liveAdapter=normalized
 local interval=adapterInterval(normalized)
 if not interval then return end
 local now=os.clock()
 local prior=adapterLast[normalized] or -100
 if now-prior>=interval then
  adapterLast[normalized]=now
  adapterWritten[normalized]=true
  checkpoint("Adapter_"..normalized,"call","enter",roundName)
 end
end
local function adapterExit(name,ok,elapsed)
 local normalized=safePart(name,30)
 if not ok then
  state.freezeLastError="Adapter "..normalized.." raised an error"
  adapterWritten[normalized]=nil
  checkpoint("Adapter_"..normalized,"call","error",roundName)
 elseif adapterWritten[normalized] then
  adapterWritten[normalized]=nil
  checkpoint("Adapter_"..normalized,"call","ok",roundName)
 end
end
local nativeLast={}
state.faultRecorder={enter=adapterEnter,leave=adapterExit,
 nativeEnter=function(tag)
  local step=safePart(tag,40)
  local now=os.clock()
  if step:find("pointer",1,true) then
   local prior=nativeLast[step] or -100
   if now-prior<0.10 then return nil end
   nativeLast[step]=now
  end
  checkpoint("NativeInput",step,"enter",roundName)
  return step
 end,
 nativeLeave=function(step,ok)
  if step then checkpoint("NativeInput",step,ok and "ok" or "error",roundName) end
 end,
 checkpoint=function(section,step,phase,round)
  return checkpoint(section,step,phase,round or roundName)
 end}
restoreTrace()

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
 limit("uiScale",0.62,1.08,false)
 return edited
end
local function restoreSaved()
 if type(env.VEXED_INK_V5_PREFS)=="table" then
  state.saveStatus="Restored from session memory"
  return
 end
 local raw,issue=readSmall(SETTINGS_PATH)
 if not raw then
  state.saveStatus=issue or "Using defaults"
  return
 end
 local ok,value=pcall(function() return Http:JSONDecode(raw) end)
 if ok and validateSaved(value) then
  env.VEXED_INK_V5_PREFS=table.clone(config)
  state.saveStatus="Restored from local file"
  if type(state.applyUIScale)=="function" then state.applyUIScale(config.uiScale,false) end
  if content then drawTab(activeTab) end
 else state.saveStatus="Invalid saved file · defaults retained" end
end
local function persistPreferences()
 local current=revision
 local settings={}
 for k,v in pairs(config) do if type(v)=="boolean" or type(v)=="number" then settings[k]=v end end
 local ok,encoded=pcall(function() return Http:JSONEncode({schema="VEXED_INK_PREFS_V5",settings=settings}) end)
 if ok and type(encoded)=="string" and #encoded<=4096 and writeSmall(SETTINGS_PATH,encoded) then
  if readSmall(SETTINGS_PATH)==encoded then
   savedRevision=current
   state.saveStatus="Saved for the next join"
   return true
  end
  state.saveStatus="Save not verified · session memory retained"
 else state.saveStatus="Save API unavailable · session memory only" end
 return false
end
function state.savePreferences()
 if not state.alive then return end
 revision+=1
 env.VEXED_INK_V5_PREFS=table.clone(config)
 local current=revision
 state.saveStatus="Saving preferences"
 task.delay(0.6,function()
  if not state.alive or current~=revision or current<=savedRevision then return end
  persistPreferences()
 end)
end
local oldSnapshot=state.diagnostics
function state.diagnostics()
 local data=oldSnapshot()
 data.auto={enabled=config.autoRun==true,ready=state.ready,loaded=state.loadedParts,
  total=#loadNames,staging=state.moduleError or (state.ready and "Ready" or "Preparing"),
  lastRound=roundName,save=state.saveStatus,blocked=state.recoveryBlock,
  trace=state.freezeTrace,previous=state.freezePrevious,
  suspect=state.freezeSuspect,report=state.freezeReport,
  lastError=state.freezeLastError,storage=state.traceStorage,
  liveAdapter=state.liveAdapter,producer=state.incidentProducer and table.clone(state.incidentProducer) or nil}
 return data
end
local function clearEngine()
 if not state.engine then return end
 local running=state.engine
 state.engine=nil
 pcall(function() running:stop() end)
 -- Intentional unload was not a crash: allow automatic startup next join.
 if not playingNow() then writeSmall(SAFETY_PATH,"ok") end
 checkpoint("Engine","stop","ok",roundName)
 state.autoStarted=false
end
function state.stopAuto()
 generation+=1
 clearEngine()
 if revision>savedRevision then persistPreferences() end
 checkpoint("Supervisor","unload","ok",roundName)
 -- One last persisted summary on clean unload; no background timer needed.
 if #traceRows>0 then flushTrace(true) end
 writeSmall(SAFETY_PATH,"ok")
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
local startingEngine=false
local function beginEngine()
 if startingEngine then return end
 if not state.alive or not config.autoRun or state.recoveryBlock or not state.ready or state.engine or not matched then return end
 if autoAttempts>=3 then state.moduleError="Retry limit reached · stay in SAFE";return end
 autoAttempts+=1
 startingEngine=true
 local token=generation
 local startingRound=roundName
 local startingCharacter=player.Character
 local function current()
  local playing,currentRound=nativeRound()
  return state.alive and token==generation and config.autoRun and playing and currentRound==startingRound
   and player.Character==startingCharacter and not state.engine
 end
 -- A pending crash marker lets the *next* launch fall back to safe mode if Roblox
 -- dies or freezes immediately after starting the optional engine.
 checkpoint("Engine","start","enter",roundName)
 state.publish("starting","Starting lightweight round assists · monitored")
 task.defer(function()
  if not current() then
   startingEngine=false return
  end
  local ok,instance=pcall(modules.Engine.start,state,current)
  startingEngine=false
  if not current() then
   if ok and type(instance)=="table" and type(instance.stop)=="function" then
    pcall(function() instance:stop() end)
   end
   if not playingNow() then writeSmall(SAFETY_PATH,"ok") end
   checkpoint("Engine","cancelled","ok",roundName)
   return
  end
  if not ok or type(instance)~="table" or not instance.running then
   state.moduleError="Native gameplay startup failed"
   state.freezeLastError="Engine initialization raised an error"
   checkpoint("Engine","start","error",roundName)
   state.publish("armed","Engine failed to start · protection retained")
   if not playingNow() then writeSmall(SAFETY_PATH,"ok") end
   return
  end
  state.engine=instance
  checkpoint("Engine","start","ok",roundName)
  state.autoStarted=true
  state.publish("active","Automatic helpers running · controls follow saved switches")
 end)
end
local function monitor(dt)
 if not state.alive then return end
 if state.incidentProducer then state.incidentProducer.supervisorAt=os.clock() end
 if type(state.ensureUI)=="function" then pcall(state.ensureUI) end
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
   -- Do not silently alter saved switches. Stop retrying in this session
   -- after a watchdog to avoid repeated hangs; the next join starts normally.
   autoAttempts=3
   state.moduleError="Gameplay watchdog stopped the engine · see Diagnostics"
   state.freezeLastError="Engine watchdog detected repeated stalls"
   checkpoint("Engine","watchdog","error",roundName)
   state.publish("recovering",state.moduleError)
  end
  state.engine=nil
 end
 if not matched then
  if state.engine then clearEngine() end
  if traceDirty then flushTrace() end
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
local loadPart
local function retryPart(symbol,phase)
 checkpoint("Module_"..symbol,phase,"error","Lobby")
 stageFails+=1
 state.moduleError="Unable to "..phase.." "..symbol.." · retry "..stageFails
 state.publish("preparing",state.moduleError)
 if state.alive then task.delay(math.min(30,2^math.min(stageFails,5)),loadPart) end
end
loadPart=function()
 if not state.alive then return end
 -- If the user has paused everything, or a previous startup froze, do not
 -- download or compile any components in the lobby.
 if not config.autoRun then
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
 checkpoint("Module_"..symbol,"download","enter","Lobby")
 local fetched,body=pcall(function() return game:HttpGet(url) end)
 -- HTTP and executor compilation can yield. End/pause must take effect
 -- before an in-flight result can compile or initialize more code.
 if not state.alive then return end
 if not config.autoRun then task.delay(0.6,loadPart) return end
 if not fetched or type(body)~="string" or #body<100 or #body>32000
   or not body:find("-- Vexed Ink V6 module",1,true) then
  retryPart(symbol,"download")
  return
 end
 checkpoint("Module_"..symbol,"download","ok","Lobby")
 checkpoint("Module_"..symbol,"compile","enter","Lobby")
 local ok,chunk=pcall(loadstring,body)
 if not state.alive then return end
 if not config.autoRun then task.delay(0.6,loadPart) return end
 if not ok or type(chunk)~="function" then
  retryPart(symbol,"compile") return
 end
 checkpoint("Module_"..symbol,"compile","ok","Lobby")
 checkpoint("Module_"..symbol,"initialize","enter","Lobby")
 local valid,factory=pcall(chunk)
 if not state.alive then return end
 if not config.autoRun then task.delay(0.6,loadPart) return end
 if not valid or type(factory)~="function" then
  retryPart(symbol,"initialize") return
 end
 local loaded,module=pcall(factory,modules)
 if not state.alive then return end
 if not config.autoRun then task.delay(0.6,loadPart) return end
 if not loaded or type(module)~="table" then
  retryPart(symbol,"initialize") return
 end
 checkpoint("Module_"..symbol,"initialize","ok","Lobby")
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
  -- Keep the evidence; a previous interrupted startup is NOT an instruction
  -- to permanently disable saved features. Start again in monitored stages.
  state.priorInterrupted=true
  state.publish("preparing","Previous interrupted startup recorded · auto mode preserved")
 end
end
local previousEnable=state.enable
state.enable=function()
 if not state.alive then return false end
 state.recoveryBlock=false
 if not playingNow() then writeSmall(SAFETY_PATH,"ok") end
 return previousEnable()
end
local previousDisable=state.disable
state.disable=function()
 if not state.alive then return end
 generation+=1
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
state.publish("preparing",
 state.priorInterrupted and "Last interrupted section recorded · auto mode preserved"
 or "Auto ON · preparing optional components")
-- One small independent telemetry task. Never run console/disk transport from
-- Heartbeat, event handlers, native input dispatch, or adapter constructors.
-- A stalled producer is explicit missing coverage, not a claimed culprit.
local pulseSequence=0
local pulseEnabled=true
local producer={status="starting",sequence=0,session=session,supervisorAt=os.clock(),journal="Not needed"}
state.incidentProducer=producer
local function stopProducer(reason)
 if not pulseEnabled then return end
 pulseEnabled=false
 producer.status="stopped"
 producer.reason=reason
 producer.stoppedAt=os.clock()
 state.incidentTelemetry="Transport stopped · "..reason
 -- Fault-only journal: one deferred write/readback for this producer, no retry,
 -- no frame/event/worker I/O, and no recurring filesystem heartbeat.
 local record={schema="VEXED_INK_PRODUCER_V1",version=VERSION_COMPONENT,moduleCommit=moduleCommit,
  session=session,at=os.time(),clock=os.clock(),sequence=pulseSequence,reason=reason,
  transportMs=producer.transportMs or 0,supervisorAt=producer.supervisorAt,
  coverage="producer_stop_only_not_freeze_cause"}
 producer.journal="Queued"
 task.defer(function()
  if env.VEXED_INK_V5 and env.VEXED_INK_V5~=state then producer.journal="Superseded" return end
  local ok,encoded=pcall(Http.JSONEncode,Http,record)
  local write=storageFunction("writefile")
  local read=storageFunction("readfile")
  if not ok or type(encoded)~="string" or #encoded>2048 or not write then
   producer.journal="Unavailable" return
  end
  local saved=pcall(write,"VEXED_INK_V6_PRODUCER.json",encoded)
  local checked,value=false,nil
  if saved and read then checked,value=pcall(read,"VEXED_INK_V6_PRODUCER.json") end
  producer.journal=saved and checked and value==encoded and "Bytes verified" or "Not verified"
 end)
end
local function incidentPulse()
 if not state.alive or not pulseEnabled then return end
 pulseSequence+=1
 producer.sequence=pulseSequence
 producer.status="sampling"
 producer.attemptAt=os.clock()
 local gameplay
 if state.engine and state.engine.running then
  local ok,value=pcall(state.engine.diagnostics,state.engine)
  if ok then gameplay=value else producer.diagnosticsErrors=(producer.diagnosticsErrors or 0)+1 end
 end
 -- Preserve both categories: a previous adapter error must not hide a later
 -- native failure (the private collector retains at most 1400 error characters).
 local faults={}
 local nativeFailure=gameplay and gameplay.lastNativeFailure or state.lastNativeFailure
 if nativeFailure then
  local f=nativeFailure
  faults[#faults+1]="Native "..f.call.." at "..string.format("%.3f",f.at).."s: "..f.error:sub(1,600)
 end
 local adapterFailure=gameplay and gameplay.lastAdapterError and
  {call=gameplay.lastAdapterFailure,error=gameplay.lastAdapterError,at=gameplay.lastAdapterFailureAt}
  or state.lastGameplayFailure
 if adapterFailure then
  faults[#faults+1]="Adapter "..tostring(adapterFailure.call).." at "..
   string.format("%.3f",adapterFailure.at or 0).."s: "..adapterFailure.error:sub(1,600)
 end
 local packet={schema="VEXED_INK_FLIGHT_V1",universe=7008097940,version=VERSION_COMPONENT,
  kind="pulse",session=session,clock=os.clock(),at=os.time(),sequence=pulseSequence,
  round=roundName,mode=state.mode,active=gameplay and gameplay.activeAdapter or "idle",trace=state.freezeTrace,
  worker=gameplay and gameplay.runtime or nil,adapters=gameplay and gameplay.adapters or {},
  error=#faults>0 and table.concat(faults," | "):sub(1,1400) or nil,
  producer={status="sampling",priorSentAt=producer.sentAt,priorTransportMs=producer.transportMs,
   supervisorAt=producer.supervisorAt,diagnosticsErrors=producer.diagnosticsErrors or 0},
  moduleCommit=moduleCommit,coverage="sampled_1Hz_not_instruction_trace"}
 local ok,encoded=pcall(Http.JSONEncode,Http,packet)
 if not ok then stopProducer("encode_failed") return end
 if type(encoded)~="string" or #encoded>4096 then stopProducer("packet_bound") return end
 producer.status="sending"
 local before=os.clock()
 local sent=pcall(print,"[VEXED INK FLIGHT] "..encoded)
 producer.transportMs=(os.clock()-before)*1000
 if not sent then stopProducer("console_failed") return end
 producer.sentAt=os.clock()
 if producer.transportMs>50 then stopProducer("console_slow") return end
 producer.status="waiting"
 if state.alive then task.delay(1,incidentPulse) end
end
state.incidentTelemetry="Independent sampled activity · 1 Hz"
task.delay(1,incidentPulse)
return state

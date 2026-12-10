local VERSION_COMPONENT="7.0.1"
local moduleCommit="__PIN_COMPONENT_COMMIT__"
local Http=game:GetService("HttpService")
local env=type(getgenv)=="function" and getgenv() or _G
local modules={}
local loadNames={"U","Logic","Scope","Runtime","Index","Sender","Context","QTE","Cookie","Tug","Jump","Glass","HNS","Visuals","Engine"}
local ROUND_ALIAS={HideNSeek="HideAndSeek",HideAndSeekHalloween="HideAndSeek",HideAndSeekChristmas="HideAndSeek",
    GlassSteppingStones="GlassBridge",SkySquidGames="SkySquidGame"}
local QTE_ROUND={Brawl=true,Fight=true,LightsOut=true,Dinner=true,Rebel=true,SquidGame=true,SkySquidGame=true,Dalgona=true}
local generation=0 local loadIndex=0 local loadFailures=0 local monitorBusy=false
local SETTINGS_PATH="VEXED_INK_CORE7_SETTINGS.json"
local function storageFunction(name)
    local value=env[name] or _G[name]
    return type(value)=="function" and value or nil
end
local function readSmall(path)
    local read=storageFunction("readfile")
    local exists=storageFunction("isfile")
    if not read or exists and not exists(path) then return nil end
    local ok,value=pcall(read,path)
    return ok and type(value)=="string" and #value<=4096 and value or nil
end
local function restorePreferences()
    local raw=readSmall(SETTINGS_PATH)
    if not raw then return end
    local ok,saved=pcall(Http.JSONDecode,Http,raw)
    if not ok or type(saved)~="table" or saved.schema~="INK_CORE7_SETTINGS_V1" or type(saved.settings)~="table" then return end
    for key,current in pairs(state.settings) do
        local value=saved.settings[key]
        if type(value)==type(current) then state.settings[key]=value end
    end
    state.settings.distance=math.clamp(state.settings.distance,200,1200)
    state.settings.uiScale=math.clamp(state.settings.uiScale,0.68,1.05)
    env.VEXED_INK_CORE7_PREFS=table.clone(state.settings)
    state.settingsRevision+=1
end
function state.savePreferences()
    if not state.alive then return false end
    env.VEXED_INK_CORE7_PREFS=table.clone(state.settings)
    local write=storageFunction("writefile")
    local read=storageFunction("readfile")
    if not write then state.saveStatus="Session only" return false end
    local packet={schema="INK_CORE7_SETTINGS_V1",version=VERSION_COMPONENT,settings=state.settings}
    local ok,encoded=pcall(Http.JSONEncode,Http,packet)
    if not ok or type(encoded)~="string" or #encoded>4096 then state.saveStatus="Encoding failed" return false end
    local saved=pcall(write,SETTINGS_PATH,encoded)
    if not saved then state.saveStatus="Write failed" return false end
    local verified=true
    if read then
        local checked,value=pcall(read,SETTINGS_PATH)
        verified=checked and value==encoded
    end
    state.saveStatus=verified and "Saved and verified" or "Saved; readback unavailable"
    return verified
end
restorePreferences()
state.ensureUI(true)
local function componentUrl(symbol)
    return "https://raw.githubusercontent.com/GSVexed/vexed-schematics/"..moduleCommit.."/roblox-tools/ink-game-v7-components/"..symbol..".lua"
end
local function loadNext()
    if not state.alive then return end
    local nextIndex=loadIndex+1
    local symbol=loadNames[nextIndex]
    if not symbol then
        state.publish("armed","Clean runtime ready · waiting for selected rounds")
        return
    end
    local ownGeneration=generation
    state.publish("preparing",("Loading selected runtime %d/%d · %s"):format(nextIndex,#loadNames,symbol))
    task.defer(function()
        if not state.alive or ownGeneration~=generation then return end
        local okSource,source=pcall(game.HttpGet,game,componentUrl(symbol),true)
        local chunk
        if okSource and type(source)=="string" and #source<=40000 and type(loadstring)=="function" then
            local okCompile,value=pcall(loadstring,source,"INK_CORE7_"..symbol)
            if okCompile and type(value)=="function" then chunk=value end
        end
        local factory
        if chunk then
            local okFactory,value=pcall(chunk)
            if okFactory and type(value)=="function" then factory=value end
        end
        local module
        if factory then
            local okModule,value=pcall(factory,modules)
            if okModule and type(value)=="table" then module=value end
        end
        if not module then
            loadFailures+=1
            if loadFailures<=3 then
                state.publish("recovering","Component unavailable · bounded retry "..tostring(loadFailures).."/3")
                task.delay(loadFailures,loadNext)
            else
                state.publish("error","Component loading stopped · gameplay remains unloaded")
            end
            return
        end
        modules[symbol]=module loadIndex=nextIndex state.loadedParts=loadIndex loadFailures=0
        task.delay(0.22,loadNext)
    end)
end
local function monitor()
    if not state.alive or monitorBusy then return end
    monitorBusy=true
    pcall(state.ensureUI)
    if state.loadedParts==#loadNames then
        local values=game:GetService("Workspace"):FindFirstChild("Values")
        local started=values and values:FindFirstChild("GameStarted")
        local current=values and values:FindFirstChild("CurrentGame")
        local raw=current and tostring(current.Value) or ""
        local round=ROUND_ALIAS[raw] or raw
        local playing=started and started.Value==true and round~="" and round~="Lobby"
        local selected=playing and (state.settings.qte and QTE_ROUND[round] or round=="Dalgona" and state.settings.cookie
            or round=="TugOfWar" and state.settings.tug or round=="JumpRope" and (state.settings.balance or state.settings.jump)
            or round=="GlassBridge" and state.settings.glass or round=="HideAndSeek" and state.settings.hns)
        if state.settings.zoom then
            if not state.zoomBefore then state.zoomBefore=game:GetService("Players").LocalPlayer.CameraMaxZoomDistance end
            local localPlayer=game:GetService("Players").LocalPlayer
            if localPlayer.CameraMaxZoomDistance<512 then localPlayer.CameraMaxZoomDistance=512 state.zoomApplied=512 end
        elseif state.zoomApplied then
            local localPlayer=game:GetService("Players").LocalPlayer
            if localPlayer.CameraMaxZoomDistance==state.zoomApplied then localPlayer.CameraMaxZoomDistance=state.zoomBefore end
            state.zoomApplied=nil state.zoomBefore=nil
        end
        if state.settings.autoRun and selected then
            if not state.engine or not state.engine.running then
                local ok,value=xpcall(modules.Engine.start,function(err) return debug.traceback(tostring(err),2):sub(1,1400) end,state)
                if ok and type(value)=="table" then
                    state.engine=value
                else
                    state.lastGameplayFailure={call="Engine.start",error=tostring(value):sub(1,1400),at=os.clock()}
                    state.publish("error","Runtime start failed · helpers remain unloaded")
                end
            end
        elseif state.engine then
            pcall(state.engine.stop,state.engine) state.engine=nil
        end
    end
    monitorBusy=false
end
local function monitorAgain()
    if not state.alive then return end
    monitor()
    task.delay(0.65,monitorAgain)
end
local coreShutdown=state.shutdown
local pulseEnabled=true
state.shutdown=function()
    if not state.alive then return end
    generation+=1 pulseEnabled=false
    if state.zoomApplied then
        local localPlayer=game:GetService("Players").LocalPlayer
        if localPlayer.CameraMaxZoomDistance==state.zoomApplied then localPlayer.CameraMaxZoomDistance=state.zoomBefore end
    end
    coreShutdown()
end
task.delay(0.6,monitorAgain)
task.delay(1.0,loadNext)
state.publish("preparing","Clean selected runtime · staged loading")
local session=("ink7-%d-%d"):format(os.time(),math.random(1000,999999))
local pulseSequence=0
local producer={status="starting",sequence=0,session=session,supervisorAt=os.clock(),journal="Not needed"}
state.incidentProducer=producer
local function stopProducer(reason)
    if not pulseEnabled then return end
    pulseEnabled=false producer.status="stopped" producer.reason=reason producer.stoppedAt=os.clock()
    local record={schema="VEXED_INK_PRODUCER_V1",version=VERSION_COMPONENT,moduleCommit=moduleCommit,session=session,
        at=os.time(),clock=os.clock(),sequence=pulseSequence,reason=reason,coverage="producer_stop_only_not_freeze_cause"}
    task.defer(function()
        local write=storageFunction("writefile") local read=storageFunction("readfile")
        local ok,encoded=pcall(Http.JSONEncode,Http,record)
        if not ok or type(encoded)~="string" or #encoded>2048 or not write then producer.journal="Unavailable" return end
        local saved=pcall(write,"VEXED_INK_V7_PRODUCER.json",encoded)
        local checked,value=false,nil
        if saved and read then checked,value=pcall(read,"VEXED_INK_V7_PRODUCER.json") end
        producer.journal=saved and checked and value==encoded and "Bytes verified" or "Not verified"
    end)
end
local function incidentPulse()
    if not state.alive or not pulseEnabled then return end
    pulseSequence+=1 producer.sequence=pulseSequence producer.status="sampling" producer.attemptAt=os.clock()
    local gameplay
    if state.engine and state.engine.running then
        local ok,value=pcall(state.engine.diagnostics,state.engine)
        if ok then gameplay=value else producer.diagnosticsErrors=(producer.diagnosticsErrors or 0)+1 end
    end
    local faults={}
    local nativeFailure=gameplay and gameplay.lastNativeFailure
    if nativeFailure then faults[#faults+1]="Native "..tostring(nativeFailure.call)..": "..tostring(nativeFailure.error):sub(1,600) end
    local adapterError=gameplay and gameplay.lastAdapterError or state.lastGameplayFailure and state.lastGameplayFailure.error
    if adapterError then faults[#faults+1]="Adapter: "..tostring(adapterError):sub(1,700) end
    local packet={schema="VEXED_INK_FLIGHT_V1",universe=7008097940,version=VERSION_COMPONENT,kind="pulse",session=session,
        clock=os.clock(),at=os.time(),sequence=pulseSequence,round=gameplay and gameplay.round or "Lobby",mode=state.mode,
        active=gameplay and gameplay.activeAdapter or "idle",worker=gameplay and gameplay.runtime or nil,
        adapters=gameplay and gameplay.adapters or {},error=#faults>0 and table.concat(faults," | "):sub(1,1400) or nil,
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
task.delay(1,incidentPulse)
return state

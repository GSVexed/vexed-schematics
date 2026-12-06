local k=fixture()
local urls={}
function k.game:HttpGet(url)
 urls[#urls+1]=url
 local name=url:match("/(%w+)%.lua$")
 assert(name and SOURCES[name],"Unexpected dynamic module URL: "..tostring(url))
 return SOURCES[name]
end
function k.services.HttpService:JSONEncode(row)
 if type(row)=="table" and row.schema=="VEXED_INK_PREFS_V5" then
  return "INK_PREFS_V5:"..tostring(row.settings.autoRun)..":"..tostring(row.settings.qte)
 end
 return "{}"
end
function k.services.HttpService:JSONDecode(raw)
 if raw:sub(1,13)=="INK_PREFS_V5:" then
  local running,qte=raw:match("INK_PREFS_V5:([a-z]+):([a-z]+)")
  return {schema="VEXED_INK_PREFS_V5",settings={autoRun=running=="true",qte=qte=="true"}}
 end
 error("Unexpected JSON fixture")
end
local state=k:load(AUTOEXEC)
assert(state and state.version==RELEASE_VERSION and state.alive and state.settings.autoRun==true)
assert(state.menuOpen and k.pg:FindFirstChild("VexedInkV4Safe"),"Auto menu missing: "..table.concat(k.warnings," | "))
assert(#urls==0,"Lobby startup downloaded a gameplay component synchronously")
assert(#k.services.RunService.Heartbeat.handlers==0,"Lobby startup attached gameplay Heartbeat")
assert(state.engine==nil,"Lobby triggered gameplay before a round")
k:frame(1/60)
assert(#urls==0,"Lobby bootstrap fetched components before its stage timer")
local previous=0
for _=1,48 do
 k:frame(0.35)
 assert(#urls<=previous+1,"Multiple heavy scripts compiled on the same game frame")
 previous=#urls
end
assert(#urls==14 and state.ready and state.loadedParts==14,"All 13 small modules must load in bounded stages")
assert(#k.services.RunService.Heartbeat.handlers==0,"Lobby created a gameplay loop after staging")
assert(#k.events==0,"Lobby assistance sent inputs")
local menu=k.pg:FindFirstChild("VexedInkV4Safe")
local window=menu:FindFirstChild("Window")
assert(window:FindFirstChild("MasterGameplay").Text:find("AUTO ON",1,true),"Unexpected manual activation requirement")
-- Toggle a real per-feature option; it must save without user pressing SAVE.
-- Quick view shows the main QTE toggle without navigating through multiple tabs.
local settings=window:FindFirstChild("Settings")
local qte=settings:FindFirstChild("Quickqte"):FindFirstChild("Toggle")
qte.MouseButton1Click:Fire()
assert(state.settings.qte==false,"Per-feature switch did not change")
k:frame(0.75)
assert(k.files["VEXED_INK_SETTINGS_V5.json"]=="INK_PREFS_V5:true:false","Changed feature preference was not persisted")
-- Start the real gameplay engine automatically only when the game starts a round.
k.round.Value="RedLightGreenLight"
k.services.Workspace.Values.GameStarted.Value=true
for _=1,6 do k:frame(0.35) end
assert(state.engine and state.engine.running and (state.mode=="ACTIVE" or state.mode=="RECOVERING"),
 "Engine did not start automatically at round entry: "..tostring(state.moduleError))
assert(#k.services.RunService.Heartbeat.handlers==1,"Expected only one active gameplay callback")
assert(k.files["VEXED_INK_V5_LAST_START.flag"]~="pending",
 "Gameplay startup must not call the executor filesystem")
-- The per-feature off setting must be used by the real engine.
assert(state.engine.config.qte==false,"Engine ignored saved per-feature switch")
-- Pause is an optional safety control, NOT a required activation.
window:FindFirstChild("MasterGameplay").MouseButton1Click:Fire()
assert(state.settings.autoRun==false and state.engine==nil,"Pause all failed to stop optional engine")
k:frame(0.75)
assert(k.files["VEXED_INK_SETTINGS_V5.json"]=="INK_PREFS_V5:false:false","Auto pause state did not persist")
assert(k.files["VEXED_INK_V5_LAST_START.flag"]~="pending","Clean pause left a false crash marker")
state.shutdown()
assert(k.env.VEXED_INK_V5==nil,"Full unload left v5 singleton")

-- Persistence across a brand-new simulated client and game join.
local nextKit=fixture()
nextKit.files=k.files
function nextKit.services.HttpService:JSONDecode(raw)
 if raw:sub(1,13)=="INK_PREFS_V5:" then
  local running,qte=raw:match("INK_PREFS_V5:([a-z]+):([a-z]+)")
  return {schema="VEXED_INK_PREFS_V5",settings={autoRun=running=="true",qte=qte=="true"}}
 end
 error("Bad persisted JSON")
end
function nextKit.game:HttpGet(url) return assert(SOURCES[url:match("/(%w+)%.lua$")]) end
local renewed=nextKit:load(AUTOEXEC)
assert(renewed.settings.autoRun==false and renewed.settings.qte==false,"File-backed feature preferences not restored")
assert(renewed.saveStatus=="Restored from local file","Saved settings receipt not displayed")
renewed.shutdown()
print("PASS: auto startup stages 14 modules individually, lobby stays gameplay-inert, switches auto-save, and settings restore across a fresh client")

-- Ink 5.1 compact menu regression: no missing features, single secondary view,
-- search, intuitive resize and durable size preference.
local k=fixture()
function k.services.HttpService:JSONEncode(row)
 if type(row)=="table" and row.schema=="VEXED_INK_PREFS_V5" then
  return "INK_UI51:"..string.format("%.2f",row.settings.uiScale)..":"..tostring(row.settings.qte)
 end
 return "{}"
end
function k.services.HttpService:JSONDecode(raw)
 local size,qte=raw:match("^INK_UI51:([%d%.]+):([a-z]+)$")
 if not size then error("Invalid mock saved UI settings") end
 return {schema="VEXED_INK_PREFS_V5",settings={
  uiScale=tonumber(size),qte=qte=="true",autoRun=true}}
end
local state=k:load(AUTOEXEC)
assert(state and state.version==RELEASE_VERSION and state.alive and state.settings.autoRun,
 "Compact UI must preserve automatic gameplay mode")
assert(state.menuOpen,"Menu should open automatically")
local window=k.pg:FindFirstChild("VexedInkV4Safe"):FindFirstChild("Window")
local list=window:FindFirstChild("Settings")
assert(window:FindFirstChild("ViewSwitch") and window:FindFirstChild("SearchFeatures"),
 "Compact quick / searchable features views missing")
assert(not window:FindFirstChild("TabAssist") and not window:FindFirstChild("TabDiagnostics"),
 "Old six-tab navigation still occupying the screen")
assert(list:FindFirstChild("Quickqte") and list:FindFirstChild("Quickplayers")
 and list:FindFirstChild("Quickglass"),"Main quick toggles not accessible")
assert(window:FindFirstChild("SizeDown") and window:FindFirstChild("SizeUp")
 and window:FindFirstChild("ResizeGrip"),"Menu resizing controls absent")
local uiScale=window:FindFirstChildOfClass("UIScale")
assert(uiScale and uiScale.Scale<0.85,"Default menu did not shrink")
local before=uiScale.Scale
window:FindFirstChild("SizeDown").MouseButton1Click:Fire()
assert(state.settings.uiScale<before and uiScale.Scale<before,"Smaller button failed")
window:FindFirstChild("SizeUp").MouseButton1Click:Fire()
assert(math.abs(uiScale.Scale-before)<0.01,"Grow button did not restore prior size")
local beforeDrag=state.settings.uiScale
local grip=window:FindFirstChild("ResizeGrip")
grip.InputBegan:Fire({UserInputType=k.enum.UserInputType.MouseButton1,Position=k.vector(500,500,0)})
k.services.UserInputService.InputChanged:Fire({UserInputType=k.enum.UserInputType.MouseMovement,Position=k.vector(610,565,0)})
k.services.UserInputService.InputEnded:Fire({UserInputType=k.enum.UserInputType.MouseButton1})
assert(state.settings.uiScale>beforeDrag,"Resize grip did not adjust UI")
assert(state.settings.uiScale<=1.08,"Resize grip escaped allowed size range")
k:frame(0.8)
assert((k.files["VEXED_INK_SETTINGS_V5.json"] or ""):find("INK_UI51:",1,true),
 "User-set menu size was not automatically saved")
local savedSize=state.settings.uiScale
-- Full feature inventory remains present, grouped into three sections.
window:FindFirstChild("ViewSwitch").MouseButton1Click:Fire()
local function featureCount()
 local n=0
 for _,child in ipairs(list:GetChildren()) do
  if child.Name:sub(1,7)=="Feature" then n+=1 end
 end
 return n
end
assert(list:FindFirstChild("Featureqte") and featureCount()==10,
 "All 10 assists must be accessible in expanded Minigames group")
list:FindFirstChild("GroupWorld").MouseButton1Click:Fire()
assert(featureCount()==9 and list:FindFirstChild("Featureglass"),
 "All 9 world options must be accessible")
list:FindFirstChild("GroupSystem").MouseButton1Click:Fire()
assert(featureCount()==7 and list:FindFirstChild("Featureantiidle"),
 "All 7 additional options must be accessible")
list:FindFirstChild("GroupTuning").MouseButton1Click:Fire()
assert(list:FindFirstChild("TuneuiScale") and list:FindFirstChild("Tunefov")
 and list:FindFirstChild("Tunedistance"),"All numeric tuning controls missing")
list:FindFirstChild("GroupDiagnostics").MouseButton1Click:Fire()
assert(list:FindFirstChild("CopyDiagnostics"),"Freeze diagnostics must remain accessible")
local search=window:FindFirstChild("SearchFeatures")
search.Text="Ddakji"
search:GetPropertyChangedSignal("Text"):Fire()
k:frame(0.2)
assert(featureCount()==1 and list:FindFirstChild("FeatureddakjiGuide"),
 "Search must find a feature even when its section is collapsed")
assert(not state.engine and #k.services.RunService.Heartbeat.handlers==0,
 "Menu editing unexpectedly started gameplay in the lobby")
local oldInput=state.settings.qte
search.Text=""
search:GetPropertyChangedSignal("Text"):Fire()
k:frame(0.2)
window:FindFirstChild("ViewSwitch").MouseButton1Click:Fire()
list:FindFirstChild("Quickqte"):FindFirstChild("Toggle").MouseButton1Click:Fire()
assert(state.settings.qte==not oldInput and state.settings.autoRun,
 "Quick feature switch must not modify automatic startup")
k:frame(0.8)
state.shutdown()
local nextKit=fixture()
nextKit.files=k.files
function nextKit.services.HttpService:JSONDecode(raw)
 local size,qte=raw:match("^INK_UI51:([%d%.]+):([a-z]+)$")
 if not size then error("Bad saved UI settings") end
 return {schema="VEXED_INK_PREFS_V5",settings={uiScale=tonumber(size),
  autoRun=true,qte=qte=="true"}}
end
local reopened=nextKit:load(AUTOEXEC)
assert(math.abs(reopened.settings.uiScale-savedSize)<0.011,
 "Menu size was not restored from disk")
local newWindow=nextKit.pg:FindFirstChild("VexedInkV4Safe"):FindFirstChild("Window")
assert(math.abs(newWindow:FindFirstChildOfClass("UIScale").Scale-savedSize)<0.011,
 "Restored menu did not use saved size")
reopened.shutdown()
print("PASS: compact quick controls, all 26 features, search, diagnostics, draggable/preset resize, saved UI scale, and zero lobby gameplay")

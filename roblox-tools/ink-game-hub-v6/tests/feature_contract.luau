local defaults={qte=true,cookie=true,breathing=true,tug=true,recovery=true,balance=true,pentathlon=true,ddakjiGuide=true,
 jump=false,redlight=false,overlays=false,players=0,glass=0,glassGuide=true,mingle=true,hns=true,hnsFocus=0,
 guards=false,threats=true,hud=true,zoom=false,fovEnabled=false,antiidle=false,roleColours=true,hnsNames=true,objectNames=true}
local k=fixture()
function k.game:HttpGet(url) return assert(SOURCES[url:match("/(%w+)%.lua$")]) end
local h=k:load(AUTOEXEC)
local count=0
for key,value in pairs(defaults) do
 count+=1 assert(h.settings[key]==value,"Feature default changed: "..key)
 if type(value)=="boolean" then h.settings[key]=not value else h.settings[key]=key=="hnsFocus" and 1 or 2 end
end
assert(count==26)
h.settings.uiScale=.91 h.settings.fov=95 h.settings.distance=900 h.settings.visualLimit=14 h.settings.fearTarget=7
h.settings.autoRun=false
local document
function k.services.HttpService:JSONEncode(value)
 if value.schema=="VEXED_INK_PREFS_V5" then document=table.clone(value.settings) return "complete_preferences_fixture" end
 return "{}"
end
h.savePreferences()
k:frame(.8)
assert(document)
h.shutdown()
local fresh=fixture()
fresh.files=k.files
function fresh.services.HttpService:JSONDecode(raw)
 if raw=="complete_preferences_fixture" then return {schema="VEXED_INK_PREFS_V5",settings=document} end
 error("no matching fixture")
end
local nextHost=fresh:load(AUTOEXEC)
for key,value in pairs(document) do assert(nextHost.settings[key]==value,"Saved feature/tuning did not round-trip: "..key) end
assert(not nextHost.settings.autoRun,"Paused preference was forcibly replaced at join")
nextHost.shutdown()
-- Unknown fear must remain unknown and never become a false 0% success cue.
local U=k:load(SOURCES.U)({})
local Index=k:load(SOURCES.Index)({U=U})
local Cookie=k:load(SOURCES.Cookie)({U=U,Index=Index})
local cookie=Cookie.new(k.services.Workspace,k.services.ReplicatedStorage,k.services.GuiService,
 {releaseOwner=function() end},{record=function() end})
assert(cookie:fear({pg=k.pg})==nil,"Missing fear UI was reported as zero")
cookie:Destroy()
print("PASS: all 26 defaults plus every tuning and auto-run preference round-trip; unavailable fear stays unknown")

local k=fixture()
local receipts={}
function k.services.HttpService:JSONEncode(row)
 if row.schema=="VEXED_INK_PREFS_V5" then
  local encoded="SAVED:"..tostring(row.settings.qte)
  receipts[encoded]={schema=row.schema,settings=table.clone(row.settings)}
  return encoded
 end
 return "{}"
end
function k.services.HttpService:JSONDecode(raw)
 return assert(receipts[raw],"No saved preferences")
end
local state=k:load(AUTOEXEC)
state.settings.qte=false
state.savePreferences()
state.shutdown() -- before the 0.6-second debounce expires
assert(k.files["VEXED_INK_SETTINGS_V5.json"]=="SAVED:false",
 "Unload discarded the most recent feature change")
local writes=#k.writes
for _=1,8 do k:frame(0.2) end
assert(#k.writes==writes,"An unloaded save timer wrote stale settings")

-- A write API returning normally is not proof that the bytes were stored.
local broken=fixture()
function broken.services.HttpService:JSONEncode() return "expected settings bytes" end
broken.env.writefile=function() end
local unverified=broken:load(AUTOEXEC)
unverified.settings.qte=false
unverified.savePreferences()
broken:frame(0.7)
assert(unverified.saveStatus~="Saved for the next join",
 "The UI claimed a successful save without matching readback")
unverified.shutdown()
local session=fixture()
session.files["VEXED_INK_SETTINGS_V5.json"]="old saved settings"
function session.services.HttpService:JSONDecode()
 return {schema="VEXED_INK_PREFS_V5",settings={qte=true}}
end
session.env.writefile=function() error("Save backend temporarily unavailable") end
local first=session:load(AUTOEXEC)
first.settings.qte=false
first.savePreferences()
first.shutdown()
local second=session:load(AUTOEXEC)
assert(second.settings.qte==false,"Reload replaced newer session choices with an older disk save")
second.shutdown()
print("PASS: dirty preferences flush on immediate unload and successful saving requires byte readback")

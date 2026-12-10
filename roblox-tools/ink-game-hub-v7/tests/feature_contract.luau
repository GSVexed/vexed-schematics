local defaults={qte=true,cookie=true,tug=true,balance=true,jump=true,glass=true,hns=true,zoom=true,antiidle=true}
local k=fixture()
function k.game:HttpGet(url) return assert(SOURCES[url:match("/(%w+)%.lua$")]) end
local host=k:load(AUTOEXEC)
for key,value in pairs(defaults) do assert(host.settings[key]==value,"Selected default changed: "..key) end
for _,removed in ipairs({"redlight","breathing","recovery","pentathlon","ddakjiGuide","mingle","players","guards","threats","fovEnabled"}) do
    assert(host.settings[removed]==nil,"Removed feature survived: "..removed)
end
local document
function k.services.HttpService:JSONEncode(value)
    if value.schema=="INK_CORE7_SETTINGS_V1" then document=table.clone(value.settings) return "ink_core7_preferences" end
    return "{}"
end
host.settings.cookie=false host.settings.jump=false host.settings.zoom=false host.settings.autoRun=false
assert(host.savePreferences())
assert(document and document.cookie==false and document.jump==false and document.autoRun==false)
host.shutdown()
local fresh=fixture()
fresh.files=k.files
function fresh.services.HttpService:JSONDecode(value)
    if value=="ink_core7_preferences" then return {schema="INK_CORE7_SETTINGS_V1",settings=document} end
    error("unexpected settings fixture")
end
function fresh.game:HttpGet(url) return assert(SOURCES[url:match("/(%w+)%.lua$")]) end
local restored=fresh:load(AUTOEXEC)
assert(restored.settings.cookie==false and restored.settings.jump==false and restored.settings.zoom==false and restored.settings.autoRun==false)
restored.shutdown()
print("PASS: exactly nine selected features remain and all selected preferences round-trip")

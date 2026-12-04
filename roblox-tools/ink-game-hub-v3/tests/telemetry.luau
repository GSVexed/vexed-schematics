local k=fixture()
k.env.U=k:load(SOURCES.util) k.env.Index=k:load(SOURCES.index)
local Telemetry=k:load(SOURCES.telemetry)
local serial,docs=0,{}
local function copy(v)
    if type(v)~="table" then return v end
    local o={} for key,value in pairs(v) do o[key]=copy(value) end return o
end
function k.services.HttpService:JSONEncode(doc) serial+=1 local key="doc"..serial docs[key]=copy(doc) return key end
function k.services.HttpService:JSONDecode(raw) return assert(docs[raw],"Invalid fixture document") end
local t=Telemetry.new(k.env,k.services.HttpService,"2.0.0")
for i=1,1500 do t:record("qte","input_sent",{ratio=0.5}) end
assert(#t.rows==1400 and t.sequence==1500,"Diagnostics did not stay bounded")
for i=1,12 do t:snapshot("TugOfWar",{{name="CircleBase",rotation=i}}) end
assert(#t.snapshots==8)
t:flush(true)
local firstFile=k.files['VEXED_INK_DIAGNOSTICS_v2.json']
local after=Telemetry.new(k.env,k.services.HttpService,"2.0.0")
assert(after.segment==2 and after.sequence==1512 and #after.rows==1400 and #after.snapshots==8,"Teleport lost the prior diagnostic segment")
after:record("hub","started",{}) after:flush(true)
assert(k.files['VEXED_INK_DIAGNOSTICS_v2.backup.json']==firstFile,"Previous valid checkpoint was not retained")
local latest=k.files['VEXED_INK_DIAGNOSTICS_v2.json']
after.enabled=false after:record("qte","input_sent",{}) after:flush(true)
assert(k.files['VEXED_INK_DIAGNOSTICS_v2.json']==latest and after.sequence==1513,"Diagnostics OFF kept recording or writing")
k.files['VEXED_INK_DIAGNOSTICS_v2.json']='broken checkpoint'
local recovered=Telemetry.new(k.env,k.services.HttpService,"2.0.0")
assert(recovered.sequence==1512 and recovered.segment==2,"Invalid primary checkpoint did not recover from backup")
print("PASS: bounded decisions/layout snapshots, cross-teleport history, backup recovery and diagnostics OFF behavior.")

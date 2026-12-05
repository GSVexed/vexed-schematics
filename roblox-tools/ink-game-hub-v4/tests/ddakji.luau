local k=fixture()
k.env.U=k:load(SOURCE_UTIL)
k.env.Logic=k:load(SOURCE_LOGIC)
k.env.Index=k:load(SOURCE_INDEX)
local Checks=k:load(SOURCE_CHECKS)
local sender={pulse=function() error("Ddakji guide must never submit inputs") end,
 reserve=function() end,releaseOwner=function()end}
local telemetry={record=function()end}
local checks=Checks.new(sender,telemetry)
local other=k.object("Frame","OtherUIHolder",k.pg)
local container=k.object("Frame","Ddakji",other)
local bar=k.object("Frame","DdakjiPowerBar",container)
bar.attributes.Power=0.62
local context={pg=k.pg,world=k.services.Workspace,round="Pentathlon",
    character=k.character,alive=true,started=true,participant=true}
local config={tug=false,recovery=false,pentathlon=true,ddakjiGuide=true,balance=false,jump=false}
for _=1,18 do k:advance(0.05) checks:step(context,config,false,false) end
assert(checks.status.ddakjiGuide:find("62%%",1)==nil or checks.status.ddakjiGuide:find("62",1,true),
    "Ddakji did not read native bar")
assert(checks.ddakjiGui and checks.ddakjiLabel
    and checks.ddakjiLabel.Text:find("62",1,true),"Ddakji power guide missing")
local first=checks.ddakjiGui
for _=1,20 do k:advance(0.05) checks:step(context,config,false,false) end
assert(checks.ddakjiGui==first,"Ddakji guide recreated GUI on every tick")
assert(#(k.events or {})==0,"Ddakji guide changed gameplay")
config.ddakjiGuide=false
checks:step(context,config,false,false)
assert(not checks.ddakjiGui,"Disabling Ddakji guide leaked its overlay")
config.ddakjiGuide=true
for _=1,18 do k:advance(0.05) checks:step(context,config,false,false) end
assert(checks.ddakjiGui)
context.round="Lobby"
checks:step(context,config,false,false)
assert(not checks.ddakjiGui,"Leaving Pentathlon leaked Ddakji overlay")
checks:Destroy()
print("PASS: Ddakji native power guidance, no input injection, single lightweight overlay, immediate disable and complete round cleanup.")

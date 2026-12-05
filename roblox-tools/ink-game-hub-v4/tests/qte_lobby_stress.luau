-- Stress regression: a huge lobby UI must not be walked by QTE initialization.
local k=fixture()
k.env.U=k:load(SOURCE_UTIL)
k.env.Logic=k:load(SOURCE_LOGIC)
local QTE=k:load(SOURCE_QTE)
local sender={reserve=function()end,pulse=function() return false end,releaseOwner=function()end}
local telemetry={record=function()end}
for i=1,6000 do k.object("Frame","UnrelatedVisualTemplate",k.pg.ImpactFrames) end
local qte=QTE.new(sender,telemetry)
local before=k.treeReads or 0
qte:poll({pg=k.pg,character=k.character,alive=true},true)
assert((k.treeReads or 0)-before<5,"QTE performed an unbounded GUI GetChildren walk on startup")
local live=k.object("Frame","QTEHolder",k.pg.ImpactFrames)
qte:poll({pg=k.pg,character=k.character,alive=true},true)
assert(qte.holders[live]==true,"Fresh QTE holder was not noticed by ChildAdded")
qte:Destroy()
print("PASS: Ink v4 QTE avoids a 6,000-object lobby UI scan and detects fresh prompts via events.")

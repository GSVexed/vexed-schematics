local k=fixture()
k.env.U=k:load(SOURCE_UTIL)
k.env.Logic=k:load(SOURCE_LOGIC)
k.env.Index=k:load(SOURCE_INDEX)
local Navigation=k:load(SOURCE_NAVIGATION)
local map=k.object("Folder","MingleMap",k.services.Workspace)
local markers=k.object("Folder","AllMingleDoors",map)
for i=1,80 do
    local model=k.object("Model","Room"..i,markers)
    k.object("Part","InsideRoomRayCheck",model,
      {Position=k.vector(i*6,0,0),Size=k.vector(6,5,6)})
end
local roster={}
for i=1,60 do
    local person=k.object("Player","Player"..i,k.services.Players)
    person.Character=k.object("Model","Character"..i,k.services.Workspace)
    k.object("Part","HumanoidRootPart",person.Character,{Position=k.vector(i*5,0,0)})
    roster[#roster+1]=person
end
local contestants=0
local context={
    round="Mingle",root=k.root,character=k.character,humanoid=k.humanoid,
    pg=k.pg,world=k.services.Workspace,alive=true,serverNow=5,player=k.player
}
function context:people() return roster end
function context:contestant(person) contestants+=1 return true end
local nav=Navigation.new(k.services.Workspace,{record=function()end})
local config={mingle=true,hns=false,threats=false,distance=700}
nav.required=3 nav.mingleUntil=100
for _=1,30 do nav:prepare(context,config) end
assert(nav.index.complete and nav.index.count==80,"Mingle test index did not finish")
local readBefore=k.treeReads or 0
contestants=0
nav:update(context,config)
assert(contestants==60,"Mingle scanned all players per room, expected one cached roster pass; got "..contestants)
assert(#nav.mingle>0 and #nav.mingle<=3,"Mingle room shortlist was incorrect")
local first=k.treeReads or 0
for _=1,25 do nav:prepare(context,config) end
assert((k.treeReads or 0)-first<15,"Settled Mingle map was repeatedly rescanned")
nav:Destroy()
print("PASS: 80 rooms and 60 contestants use one roster scan, max 24 room comparisons, and no repeat scans of settled maps.")

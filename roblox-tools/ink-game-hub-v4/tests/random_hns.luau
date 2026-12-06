-- December 2026 randomized HNS geometry must be discovered without a Workspace-wide scan.
local k=fixture()
k.env.U=k:load(SOURCE_UTIL)
k.env.Logic=k:load(SOURCE_LOGIC)
k.env.Index=k:load(SOURCE_INDEX)
local Navigation=k:load(SOURCE_NAVIGATION)
local map=k.object("Folder","HNS_Random2026",k.services.Workspace)
local holder=k.object("Folder","Doors",map)
local exit=k.object("Model","GeneratedExitDoor",holder)
exit:SetAttribute("CANESCAPE",true)
k.object("Part","ExitPanel",exit,{Position=k.vector(16,0,0)})
local door=k.object("Model","BlueDoor07",holder)
door:SetAttribute("KeyNeeded","Blue")
k.object("Part","DoorPanel",door,{Position=k.vector(21,0,0)})
local decoy=k.object("Model","WallDecoration",holder)
k.object("Part","DecorativePart",decoy,{Position=k.vector(22,0,0)})
local context={round="HideAndSeek",root=k.root,character=k.character,humanoid=k.humanoid,
 pg=k.pg,world=k.services.Workspace,alive=true,hider=true,hunter=false,player=k.player}
function context:people() return {} end
local config={mingle=false,hns=true,threats=false,distance=150,overlays=false}
local nav=Navigation.new(k.services.Workspace,{record=function() end})
for _=1,40 do nav:prepare(context,config) end
assert(nav.index.complete and nav.index.count==2,"Randomized HNS only indexes evidenced door models")
local scans=k.treeReads or 0
nav:update(context,config)
assert(nav.mapName=="HNS_Random2026" and #nav.hns==2,"Dynamic map doors not discovered")
assert(nav.hns[1].exit and nav.hns[1].text=="EXIT","Explicit replicated exit was not prioritized")
for _=1,15 do nav:prepare(context,config) end
assert((k.treeReads or 0)-scans<30,"Dynamic HNS repeated an unbounded hierarchy scan")
map:Destroy()
k:advance(1)
nav:prepare(context,config)
nav:update(context,config)
assert(nav.mapName==nil and #nav.hns==0,"Old random map targets were not cleared")
nav:Destroy()
print("PASS: randomized HNS dynamic door/exit detection, no full-world scans, map regeneration cleanup")

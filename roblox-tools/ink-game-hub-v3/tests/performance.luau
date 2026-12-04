local function setup()
    local k=fixture()
    k.env.U=k:load(SOURCES.util) k.env.Index=k:load(SOURCES.index) k.env.Logic=k:load(SOURCES.logic)
    return k
end
local k=setup()
local root=k.object("Folder","BigTree",k.services.Workspace)
for i=1,10000 do k.object("Frame",i==10000 and "CircleBase" or "Decoration",root) end
local index=k.env.Index.new(function(o) return o.Name=="CircleBase" end)
index:setRoots({root})
local frames=0
repeat frames+=1 index:step(64,0.001) assert(index.work<=64,"Index exceeded its frame work limit") until index.complete
assert(index.count==1 and frames>100,"Large tree was not amortized")
local reads=k.treeReads
for _=1,300 do index:step(64,0.001) end
assert(k.treeReads==reads,"A settled index rescanned the tree")
local prompt=k.object("Frame","CircleBase",root)
assert(index.items[prompt],"Fresh prompt was not recognized immediately")
prompt.Parent=nil
assert(not index.items[prompt],"Removed prompt remained indexed")
index:Destroy()
local function lobbyReads(source)
    local f=setup()
    for i=1,6000 do f.object("Frame","UnusedTemplate",f.pg.ImpactFrames) end
    local Checks=f:load(source)
    local c=Checks.new({releaseOwner=function() end},{record=function() end})
    local ctx={pg=f.pg,character=f.character,alive=true,round="",world=f.services.Workspace}
    local config={tug=true,recovery=true,pentathlon=true}
    local visited=0
    local descendants=f.env.U.descendants
    f.env.U.descendants=function(...) local nodes=descendants(...) visited+=#nodes return nodes end
    for _=1,120 do f:advance(1/60) c:step(ctx,config,false,false) end
    return visited
end
local legacyReads,newReads=lobbyReads(LEGACY_CHECKS),lobbyReads(SOURCES.checks)
assert(legacyReads>10000 and newReads==0,"Inactive-round scans were not eliminated")
local f=setup()
for i=1,12000 do f.object("Part","UnrelatedMapDetail",f.services.Workspace) end
local Navigation=f:load(SOURCES.navigation)
local before=f.treeReads or 0
local nav=Navigation.new(f.services.Workspace,{record=function() end})
assert((f.treeReads or 0)==before,"Navigation scanned the whole world during startup")
nav:Destroy()
local Performance=f:load(SOURCES.performance)
local rows={}
local perf=Performance.new({record=function(_,feature,event,detail) rows[#rows+1]={feature,event,detail} end})
for _=1,300 do f:advance(1/60) perf:frame(1/60,true) perf:cost("checks",0.0001) end
perf:report(true)
assert(math.abs(perf.current.fps-60)<0.01 and perf.current.hubMeanMs<0.11)
for _=1,5 do f:advance(0.06) perf:frame(0.06,true) end
assert(perf.throttled,"Frame pressure did not reduce optional work")
for _=1,370 do f:advance(1/60) perf:frame(1/60,true) end
assert(not perf.throttled,"Performance did not recover after frame pressure")
perf:frame(0.1,false)
assert(not perf.throttled,"Automatic load reduction OFF was ignored")
print(("PASS: 10,000-node bounded live index (%d batches), zero settled rescans, fresh/removal events; lobby scanned UI entries %d -> %d; no world startup scan; frame/adapter timing and adaptive recovery."):format(frames,legacyReads,newReads))

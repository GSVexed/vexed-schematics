-- V5 event bursts must never run hierarchy predicates inside descendant events.
local k=fixture()
local U=k:load(SOURCES.U)({})
local Index=k:load(SOURCES.Index)({U=U})
local predicateCount=0
local root=k.object("Folder","MassiveStreamedRound",k.services.Workspace)
local ix=Index.new(function(o)
 predicateCount+=1
 return o.Name=="Relevant" and o:IsA("BasePart")
end,64)
ix:setRoots({root})
for i=1,720 do
 k.object("Part",i%11==0 and "Relevant" or "NotRelevant",root)
end
assert(predicateCount==0,"DescendantAdded performed expensive predicates synchronously")
assert(ix.count==0,"Results were indexed before the bounded scheduler stepped")
local passes=0
while not ix.complete and passes<500 do
 ix:step(20,0.00025)
 assert(ix.work<=20,"Index ignored per-step bounded work")
 passes+=1
end
assert(ix.complete,"Deferred world indexing did not finish")
assert(ix.count==64,"Expected capped relevant objects from live stream")
assert(ix.capped==true,"Index did not honor its capacity bound")
assert(predicateCount<=750,"Streaming created repeated full-tree rescans")
ix:Destroy()
assert(#ix.connections==0 and #ix.roots==0,"Index cleanup left listeners alive")
print("PASS: high-volume streaming events perform zero synchronous predicate calls, bounded progressive discovery, capacity limit and cleanup")

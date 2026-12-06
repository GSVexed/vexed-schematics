local k=fixture()
local U=k:load(SOURCES.U)({})
local Index=k:load(SOURCES.Index)({U=U})
local root=k.object("Folder","ChurningWorld",k.services.Workspace)
local ix=Index.new(function(o) return o:IsA("BasePart") end,8)
ix:setRoots({root})
for _=1,2000 do
 local point=k.object("Part","StreamedPoint",root)
 ix:step(20,1)
 assert(ix.items[point],"A streamed object was not indexed")
 point.Parent=nil
 assert(ix.count==0 and #ix.order==0 and next(ix.slots)==nil,
  "Removed streamed objects accumulated in the retained index")
end
ix:Destroy()
print("PASS: 2000 streamed create/remove cycles retain zero stale indexed objects")

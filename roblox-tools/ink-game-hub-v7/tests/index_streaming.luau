local k=fixture()
local U=k:load(SOURCES.U)({})
local Index=k:load(SOURCES.Index)({U=U})
local predicates=0
local root=k.object("Folder","StreamedRound",k.services.Workspace)
local index=Index.new(function(object)
    predicates+=1
    return object.Name=="Relevant" and object:IsA("BasePart")
end,48)
index:setRoots({root})
for number=1,720 do k.object("Part",number%9==0 and "Relevant" or "Other",root) end
assert(predicates==0 and index.count==0,"Streaming event executed a predicate synchronously")
local passes=0
while not index.complete and passes<600 do
    index:step(18,0.00020)
    assert(index.work<=18,"Index exceeded its hard work cap")
    passes+=1
end
assert(index.complete and index.count==48 and index.capped==true)
assert(predicates<=750,"Index repeated a full tree walk")
index:Destroy()
assert(#index.connections==0 and #index.roots==0)
print("PASS: streaming churn is deferred, progressively bounded, capped and fully disconnected")

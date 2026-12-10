-- Vexed Ink Core 7 module Index / 7.0.0.
if game.GameId~=7008097940 then return end
return function(deps)
local U=deps.U
local Logic=deps.Logic
local Scope=deps.Scope
local Runtime=deps.Runtime
local Sender=deps.Sender
local Context=deps.Context
local QTE=deps.QTE
local Cookie=deps.Cookie
local Tug=deps.Tug
local Jump=deps.Jump
local Glass=deps.Glass
local HNS=deps.HNS
local Visuals=deps.Visuals
local Engine=deps.Engine
local Index={}
Index.__index=Index
function Index.new(predicate,capacity)
    return setmetatable({predicate=predicate,capacity=capacity or 256,roots={},rootSet={},connections={},items={},order={},slots={},count=0,
        visited=U.weak(),queued=U.weak(),pending={},first=1,last=0,stack={},complete=true,generation=0,totalWork=0,maxWork=0},Index)
end
function Index:contains(object)
    local node=object
    while node do if self.rootSet[node] then return true end node=node.Parent end
    return false
end
function Index:remove(object)
    if self.items[object] then
        local slot=self.slots[object]
        local last=self.order[#self.order]
        self.order[slot]=last self.slots[last]=slot
        self.order[#self.order]=nil self.slots[object]=nil self.items[object]=nil self.count-=1
        self.revision=(self.revision or 0)+1
        self.orderRevision=(self.orderRevision or 0)+1
    end
    self.visited[object]=nil
end
function Index:inspect(object)
    local ok,matched=pcall(self.predicate,object)
    if ok and matched and not self.items[object] then
        if self.count>=self.capacity then self.capped=true return end
        self.items[object]=true self.count+=1 self.order[#self.order+1]=object self.slots[object]=#self.order
        self.revision=(self.revision or 0)+1
        self.orderRevision=(self.orderRevision or 0)+1
    end
end
function Index:enqueue(object)
    if self.destroyed or self.queued[object] or self.visited[object] then return end
    if self.last-self.first+1>=2048 then self.capped=true return end
    self.last+=1 self.pending[self.last]=object self.queued[object]=true self.complete=false
end
function Index:setRoots(roots)
    if self.destroyed then return false end
    local same=#roots==#self.roots
    if same then for index,root in ipairs(roots) do if root~=self.roots[index] then same=false break end end end
    if same then return false end
    for _,connection in ipairs(self.connections) do connection:Disconnect() end
    self.connections={} self.roots=table.clone(roots) self.rootSet={} self.items={} self.order={} self.slots={} self.count=0
    self.visited=U.weak() self.queued=U.weak() self.pending={} self.first=1 self.last=0 self.stack={} self.complete=#roots==0 self.capped=false
    self.generation+=1 self.revision=(self.revision or 0)+1 self.orderRevision=(self.orderRevision or 0)+1
    local generation=self.generation
    for _,root in ipairs(roots) do
        self.rootSet[root]=true
        self.connections[#self.connections+1]=root.DescendantAdded:Connect(function(object)
            if generation==self.generation then self:enqueue(object) end
        end)
        self.connections[#self.connections+1]=root.DescendantRemoving:Connect(function(object)
            if generation==self.generation then self:remove(object) end
        end)
        self:enqueue(root)
    end
    return true
end
function Index:step(maxWork,budget)
    if self.destroyed or self.complete then return 0 end
    local started=os.clock() self.work=0
    while self.work<(maxWork or 32) and (self.work==0 or os.clock()-started<(budget or 0.00025)) do
        local frame=self.stack[#self.stack]
        if not frame then
            local object=self.pending[self.first]
            if not object then break end
            self.pending[self.first]=nil self.first+=1 self.queued[object]=nil
            frame={object=object} self.stack[1]=frame
        end
        self.work+=1
        local object=frame.object
        if not frame.children then
            if self.visited[object] or not self:contains(object) then table.remove(self.stack) continue end
            self.visited[object]=true self:inspect(object)
            frame.children=object:GetChildren() frame.cursor=1
        else
            local child=frame.children[frame.cursor]
            if not child then table.remove(self.stack) continue end
            frame.cursor+=1 self.stack[#self.stack+1]={object=child}
        end
    end
    if self.first>self.last and #self.stack==0 then self.pending={} self.first=1 self.last=0 self.complete=true end
    self.totalWork+=self.work self.maxWork=math.max(self.maxWork,self.work)
    return self.work
end
function Index:Destroy()
    if self.destroyed then return end
    self:setRoots({}) self.destroyed=true
end
return Index
end

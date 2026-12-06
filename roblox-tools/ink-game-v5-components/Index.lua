-- Vexed Ink V5 module Index / 5.2.0.
if game.GameId~=7008097940 then return end
return function(deps)
local U=deps.U
local Logic=deps.Logic
local Sender=deps.Sender
local Context=deps.Context
local QTE=deps.QTE
local Cookie=deps.Cookie
local Checks=deps.Checks
local Assists=deps.Assists
local Navigation=deps.Navigation
local Glass=deps.Glass
local Visuals=deps.Visuals
local Engine=deps.Engine
-- A live, bounded index. Tree walks resume across frames; settled trees are never re-walked.
local Index={}
Index.__index=Index
function Index.new(predicate,capacity)
    return setmetatable({predicate=predicate,capacity=capacity or 512,roots={},rootSet={},connections={},items={},order={},count=0,
        visited=U.weak(),pending={},queued=U.weak(),first=1,last=0,stack={},work=0,totalWork=0,maxWork=0,generation=0,complete=true},Index)
end
function Index:contains(object)
    local node=object
    while node do if self.rootSet[node] then return true end node=node.Parent end
    return false
end
function Index:remove(object)
    if self.items[object] then self.items[object]=nil self.count-=1 self.complete=false self.revision=(self.revision or 0)+1 end
    self.visited[object]=nil
end
function Index:inspect(object)
    local ok,matched=pcall(self.predicate,object)
    if ok and matched and not self.items[object] then
        if self.count>=self.capacity then self.capped=true return end
        self.items[object]=true self.count+=1 self.order[#self.order+1]=object self.revision=(self.revision or 0)+1
    end
end
function Index:enqueue(object)
    if self.queued[object] or self.visited[object] then return end
    if self.last-self.first>=4096 then self.rescan=true return end
    self.last+=1 self.pending[self.last]=object self.queued[object]=true self.complete=false
end
function Index:setRoots(roots)
    local same=#roots==#self.roots
    if same then for i,root in ipairs(roots) do if root~=self.roots[i] then same=false break end end end
    if same then return false end
    for _,connection in ipairs(self.connections) do connection:Disconnect() end
    self.connections={} self.roots=table.clone(roots) self.rootSet={}
    self.items={} self.order={} self.count=0 self.visited=U.weak() self.queued=U.weak()
    self.pending={} self.first=1 self.last=0 self.stack={} self.capped=false self.rescan=false self.generation+=1 self.revision=(self.revision or 0)+1 self.compact=nil
    for _,root in ipairs(roots) do
        self.rootSet[root]=true
        self.connections[#self.connections+1]=root.DescendantAdded:Connect(function(object)
            -- Event handlers must never call user-defined predicates or walk
            -- child hierarchies. Roblox may stream thousands of instances in
            -- one burst; all matching is done by the next budgeted step.
            if self.rootSet[root] then self:enqueue(object) end
        end)
        self.connections[#self.connections+1]=root.DescendantRemoving:Connect(function(object) self:remove(object) end)
        self:enqueue(root)
    end
    self.complete=#roots==0
    return true
end
function Index:step(maxWork,budget)
    local started=os.clock()
    self.work=0
    while self.work<(maxWork or 64) and (self.work==0 or os.clock()-started<(budget or 0.0005)) do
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
    if self.first>self.last and #self.stack==0 then
        self.pending={} self.first=1 self.last=0
        if self.rescan then
            self.rescan=false self.visited=U.weak()
            for _,root in ipairs(self.roots) do self:enqueue(root) end
        else self.complete=true end
        -- Compaction participates in the same work/time budget as discovery.
        if #self.order>self.count*2+128 and not self.compact then self.compact={source=self.order,cursor=1,out={}} end
        local compact=self.compact
        if compact then
            while compact.source[compact.cursor] and self.work<(maxWork or 64) and os.clock()-started<(budget or 0.0005) do
                local object=compact.source[compact.cursor] compact.cursor+=1 self.work+=1
                if self.items[object] then compact.out[#compact.out+1]=object end
            end
            if not compact.source[compact.cursor] then
                self.order=compact.out self.orderRevision=(self.orderRevision or 0)+1 self.compact=nil
            end
        end
        self.complete=self.first>self.last and #self.stack==0 and not self.compact and not self.rescan
    end
    self.totalWork+=self.work self.maxWork=math.max(self.maxWork,self.work)
    return self.work
end
function Index:Destroy() self:setRoots({}) end
return Index
end

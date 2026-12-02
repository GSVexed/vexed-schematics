local Scope = {}
Scope.__index = Scope
function Scope.new() return setmetatable({alive = true, tasks = {}, children = {}}, Scope) end
function Scope:add(dispose)
    if not self.alive then pcall(dispose) return dispose end
    self.tasks[#self.tasks + 1] = dispose
    return dispose
end
function Scope:connect(signal, callback)
    local connection = signal:Connect(function(...)
        if self.alive then callback(...) end
    end)
    self:add(function() connection:Disconnect() end)
    return connection
end
function Scope:child()
    local child = Scope.new()
    if not self.alive then child:destroy() return child end
    self.children[child] = true
    child.parent = self
    return child
end
function Scope:patch(target, key, wrapper)
    if not self.alive then return nil end
    local original = target[key]
    target[key] = wrapper
    self:add(function() if target[key] == wrapper then target[key] = original end end)
    return original
end
function Scope:destroy()
    if not self.alive then return end
    self.alive = false
    local children = {}
    for child in pairs(self.children) do children[#children + 1] = child end
    for _, child in ipairs(children) do child:destroy() end
    if self.parent then self.parent.children[self] = nil self.parent = nil end
    for i = #self.tasks, 1, -1 do pcall(self.tasks[i]) end
    table.clear(self.tasks)
    table.clear(self.children)
end
return Scope

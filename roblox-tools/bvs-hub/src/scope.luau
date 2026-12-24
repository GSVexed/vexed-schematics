local Scope = {}
Scope.__index = Scope

function Scope.new()
    return setmetatable({closed = false, cleanups = {}, errors = 0}, Scope)
end

function Scope:add(cleanup)
    if self.closed then pcall(cleanup) else table.insert(self.cleanups, cleanup) end
    return cleanup
end

function Scope:own(object)
    self:add(function() object:Destroy() end)
    return object
end

function Scope:connect(signal, callback)
    local connection = signal:Connect(function(...)
        if not self.closed then callback(...) end
    end)
    self:add(function() connection:Disconnect() end)
    return connection
end

function Scope:close()
    if self.closed then return end
    self.closed = true
    for i = #self.cleanups, 1, -1 do
        local ok = pcall(self.cleanups[i])
        if not ok then self.errors += 1 end
    end
    table.clear(self.cleanups)
end

-- Compare before restoring: a later writer retains ownership of its value.
function Scope.patch(object, keys)
    local originals, writes = {}, {}
    for _, k in keys do originals[k] = object[k] end
    local patch = {}
    function patch:set(k, value)
        if originals[k] == nil then return false end
        local expected = if writes[k] ~= nil then writes[k] else originals[k]
        if object[k] ~= expected then return false end
        object[k], writes[k] = value, value
        return true
    end
    function patch:restore()
        for k, value in pairs(writes) do
            if object[k] == value then object[k] = originals[k] end
        end
        table.clear(writes)
    end
    patch.originals = originals
    return patch
end

return Scope

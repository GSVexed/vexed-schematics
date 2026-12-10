-- Vexed Ink Core 7 module Scope / 7.0.0.
if game.GameId~=7008097940 then return end
return function(deps)
local U=deps.U
local Logic=deps.Logic
local Runtime=deps.Runtime
local Index=deps.Index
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
local Scope={}
Scope.__index=Scope
function Scope.new(name,generation)
    return setmetatable({name=name,generation=generation,alive=true,resources={}},Scope)
end
function Scope:add(resource,destroy)
    if not resource then return resource end
    if not self.alive then
        pcall(function()
            if destroy then destroy(resource) elseif resource.Disconnect then resource:Disconnect() elseif resource.Destroy then resource:Destroy() end
        end)
        return resource
    end
    self.resources[#self.resources+1]={value=resource,destroy=destroy}
    return resource
end
function Scope:connect(signal,callback)
    if not self.alive or not signal then return nil end
    local generation=self.generation
    local connection=signal:Connect(function(...)
        if self.alive and self.generation==generation then callback(...) end
    end)
    return self:add(connection,function(value) value:Disconnect() end)
end
function Scope:guard(callback)
    local generation=self.generation
    return function(...)
        if self.alive and self.generation==generation then return callback(...) end
    end
end
function Scope:Destroy()
    if not self.alive then return end
    self.alive=false
    for index=#self.resources,1,-1 do
        local row=self.resources[index]
        pcall(function()
            if row.destroy then row.destroy(row.value)
            elseif row.value.Disconnect then row.value:Disconnect()
            elseif row.value.Destroy then row.value:Destroy() end
        end)
    end
    table.clear(self.resources)
end
return Scope
end

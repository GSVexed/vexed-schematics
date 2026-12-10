-- Vexed Ink Core 7 module HNS / 7.0.0.
if game.GameId~=7008097940 then return end
return function(deps)
local U=deps.U
local Logic=deps.Logic
local Scope=deps.Scope
local Runtime=deps.Runtime
local Index=deps.Index
local Sender=deps.Sender
local Context=deps.Context
local QTE=deps.QTE
local Cookie=deps.Cookie
local Tug=deps.Tug
local Jump=deps.Jump
local Glass=deps.Glass
local Visuals=deps.Visuals
local Engine=deps.Engine
local HNS={}
HNS.__index=HNS
function HNS.new(world)
    local self=setmetatable({world=world,doors={},status="Waiting for Hide & Seek"},HNS)
    self.index=Index.new(function(object)
        if not object:IsA("Model") then return false end
        local name=string.lower(object.Name)
        return string.find(name,"door",1,true)~=nil and (object:GetAttribute("KeyNeeded")~=nil or object:GetAttribute("CANESCAPE")~=nil
            or object:GetAttribute("UNLOCKED")~=nil or object:GetAttribute("ActuallyWorks")~=nil)
    end,384)
    return self
end
function HNS:prepare(context)
    local map=U.find(self.world,"HideAndSeekMap")
    if not map then
        for _,candidate in ipairs(U.children(self.world)) do
            local name=string.lower(candidate.Name)
            if (string.find(name,"hide",1,true) and string.find(name,"seek",1,true) or string.find(name,"hns",1,true))
                and (candidate:IsA("Model") or candidate:IsA("Folder")) then map=candidate break end
        end
    end
    self.mapName=map and map.Name or nil
    local root=map and (U.find(map,"NEWFIXEDDOORS") or U.find(map,"Doors") or map) or nil
    self.index:setRoots(root and {root} or {})
end
function HNS:update(context,config)
    self.doors={}
    if not context.root then self.status="Waiting for character" return end
    local keys=U.find(context.player,"CurrentKeys")
    for door in pairs(self.index.items) do
        if not door.Parent then self.index:remove(door) continue end
        local part=U.part(door)
        if not part then continue end
        local needed=door:GetAttribute("KeyNeeded")
        local unlocked=door:GetAttribute("UNLOCKED")==true
        local canEscape=door:GetAttribute("CANESCAPE")==true
        local working=door:GetAttribute("ActuallyWorks")==true
        local hasKey=needed and U.find(keys,tostring(needed))~=nil
        local usable=unlocked or hasKey or canEscape
        local distance=(part.Position-context.root.Position).Magnitude
        if distance<=config.distance then
            self.doors[#self.doors+1]={object=door,part=part,distance=distance,good=usable,exit=canEscape or working,
                text=canEscape and "EXIT" or working and "EXIT · CHECK KEYS" or unlocked and "OPENABLE" or hasKey and "KEY MATCH" or needed and ("NEEDS "..tostring(needed)) or "DOOR"}
        end
    end
    table.sort(self.doors,function(a,b)
        if a.exit~=b.exit then return a.exit end
        if a.good~=b.good then return a.good end
        return a.distance<b.distance
    end)
    while #self.doors>12 do table.remove(self.doors) end
    self.status=not self.mapName and "Current HNS map not yet streamed" or context.hider and ("Hider · %d nearby doors"):format(#self.doors)
        or context.hunter and ("Hunter · %d nearby doors"):format(#self.doors) or "Reading current role"
end
function HNS:Destroy() if self.destroyed then return end self.destroyed=true self.index:Destroy() self.doors={} end
return HNS
end

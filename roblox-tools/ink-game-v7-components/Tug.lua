-- Vexed Ink Core 7 module Tug / 7.0.1.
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
local Jump=deps.Jump
local Glass=deps.Glass
local HNS=deps.HNS
local Visuals=deps.Visuals
local Engine=deps.Engine
local Tug={}
Tug.__index=Tug
local CONTROL={CircleBase=true,MainBar=true}
local function ancestorContains(node,root,needle)
    while node and node~=root do
        if string.find(string.lower(node.Name),needle,1,true) then return true end
        node=node.Parent
    end
    return false
end
function Tug.new(sender,telemetry)
    local self=setmetatable({sender=sender,telemetry=telemetry,states=U.weak(),status="Waiting for Tug of War"},Tug)
    self.index=Index.new(function(object) return CONTROL[object.Name]==true end,128)
    return self
end
function Tug:prepare(context)
    local roots={}
    for _,object in ipairs(U.children(context.pg)) do
        if object.Name=="ImpactFrames" or object.Name=="OtherUIHolder" or string.find(string.lower(object.Name),"tug",1,true) then
            roots[#roots+1]=object
        end
    end
    self.index:setRoots(roots)
end
function Tug:circle(node,context)
    local arrow=U.find(node,"Arrow")
    local goal
    for _,name in ipairs({"Small","Medium","Large"}) do
        local candidate=U.find(node,name)
        if candidate and U.visible(candidate,context.pg) then goal=candidate break end
    end
    local button=U.find(node,"TextButton")
    local label=button and button:FindFirstChildWhichIsA("TextLabel",true)
    local key=U.key(U.get(label,"Text"))
    if key=="X" then key="ButtonX" end
    if not arrow or not goal or not key or not U.visible(arrow,context.pg) then return false end
    local angle,target=U.get(arrow,"Rotation"),U.get(goal,"Rotation")
    if not U.finite(angle) or not U.finite(target) then return false end
    local state=self.states[node]
    if not state then state={last=-10,armed=true} self.states[node]=state end
    local errorAngle=math.abs(Logic.angleError(angle,target))
    if state.target~=target then state.target=target state.armed=true end
    if errorAngle>45 then state.armed=true end
    if state.armed and errorAngle<=4 and os.clock()-state.last>=0.25 and self.sender:pulse("tug",key) then
        state.last=os.clock() state.armed=false
        self.telemetry:record("tug","input_sent",{layout="circle",angle_error=errorAngle})
    end
    return true
end
function Tug:linear(node,context)
    if not ancestorContains(node,context.pg,"tug") then return false end
    local mover=U.find(node,"PlayerMover") or U.find(node,"Needle") or U.find(node,"Indicator") or U.find(node,"Pointer")
    if not mover or not U.visible(mover,context.pg) then return false end
    local label=node.Parent and (node.Parent:FindFirstChild("Keybind",true) or node.Parent:FindFirstChild("InputKey",true))
    local key=U.key(U.get(label,"Text"))
    local zone=U.find(node,"SuccessZone") or U.find(node,"Perfect") or U.find(node,"HitArea") or U.find(node,"Target")
    local x=U.guiX(mover)
    if not key or not zone or not x or not U.visible(zone,context.pg) then return false end
    local left,width=zone.AbsolutePosition.X,zone.AbsoluteSize.X
    if width<=0 then return false end
    local ratio=(x-left)/width
    local inside=ratio>=0.25 and ratio<=0.75
    local state=self.states[mover]
    if not state then state={last=-10,armed=true} self.states[mover]=state end
    if not inside then state.armed=true end
    if inside and state.armed and os.clock()-state.last>=0.14 and self.sender:pulse("tug",key) then
        state.last=os.clock() state.armed=false
        self.telemetry:record("tug","input_sent",{layout="bar",ratio=ratio})
    end
    return true
end
function Tug:step(context)
    if self.destroyed or context.round~="TugOfWar" then return end
    if self.pg~=context.pg or not self.preparedAt or os.clock()-self.preparedAt>=0.75 then
        self.pg=context.pg self.preparedAt=os.clock() self:prepare(context)
    end
    self.index:step(28,0.00020)
    if self.revision~=self.index.revision then
        self.revision=self.index.revision self.controls={}
        for node in pairs(self.index.items) do
            if #self.controls>=16 then break end
            if U.visible(node,context.pg) then self.controls[#self.controls+1]=node end
        end
    end
    if not context.alive or context.guard or context.participant==false then self.status="Waiting for participation" return end
    local compatible=false
    for _,node in ipairs(self.controls or {}) do
        if U.visible(node,context.pg) then
            if node.Name=="CircleBase" then compatible=self:circle(node,context) or compatible
            elseif node.Name=="MainBar" then compatible=self:linear(node,context) or compatible end
        end
    end
    self.status=compatible and "Timing native Tug check" or "Waiting for compatible Tug UI"
end
function Tug:Destroy()
    if self.destroyed then return end
    self.destroyed=true self.sender:releaseOwner("tug") self.index:Destroy() self.controls={}
end
return Tug
end

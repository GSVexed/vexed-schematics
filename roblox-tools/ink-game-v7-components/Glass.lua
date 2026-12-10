-- Vexed Ink Core 7 module Glass / 7.0.1.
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
local HNS=deps.HNS
local Visuals=deps.Visuals
local Engine=deps.Engine
local Glass={}
Glass.__index=Glass
function Glass.new(world)
    local self=setmetatable({world=world,rows={},status="Waiting for Glass Bridge",shattered=U.weak()},Glass)
    self.index=Index.new(function(object)
        return object:IsA("Model") and object.Parent and string.match(object.Parent.Name,"^ClonedPanel%d+$")~=nil
    end,256)
    return self
end
function Glass:effect(packet)
    if type(packet)=="table" and packet.EffectName=="GlassShatter" and typeof(packet.GlassPart)=="Instance" then
        self.shattered[packet.GlassPart]=true
    end
end
function Glass:prepare(context)
    local holder=context.round=="GlassBridge" and U.path(self.world,"GlassBridge","GlassHolder") or nil
    self.holder=holder self.index:setRoots(holder and {holder} or {})
end
function Glass:update(context)
    self.rows={} self.nextPart=nil
    if not self.holder then self.status="Waiting for Glass Bridge" return end
    local grouped,ids={},{}
    for model in pairs(self.index.items) do
        if not model.Parent or model.Parent.Parent~=self.holder then continue end
        local row=model.Parent
        local number=tonumber(string.match(row.Name,"^ClonedPanel(%d+)$"))
        local group=grouped[row]
        if not group then group={id=number,tiles={}} grouped[row]=group end
        local part=model.PrimaryPart
        if part then
            group.tiles[#group.tiles+1]={object=model,part=part,flag=part:GetAttribute("exploitingisevil")==true,
                delayed=part:GetAttribute("DelayedBreaking")==true,killing=part:GetAttribute("ActuallyKilling")==true,
                intact=part.Parent~=nil and part.CanCollide==true and not self.shattered[part]}
        end
        if number then if ids[number]==nil then ids[number]=group elseif ids[number]~=group then ids[number]=false end end
    end
    local pity=self.world:GetAttribute("GlassBridgePityEnabled")==true
    local clear,unknown=0,0
    for _,group in pairs(grouped) do
        local modified=pity
        for _,tile in ipairs(group.tiles) do if tile.delayed then modified=true end end
        local pair=not modified and #group.tiles==2 and group.tiles[1].intact and group.tiles[2].intact and group.tiles[1].flag~=group.tiles[2].flag
        for _,tile in ipairs(group.tiles) do
            if not tile.intact then tile.kind="broken" tile.text="BROKEN"
            elseif modified then tile.kind="modified" tile.text=tile.flag and "BREAK FLAG · MODIFIED" or "UNKNOWN · MODIFIED"
            elseif tile.flag then tile.kind="break" tile.text="BREAK FLAG"
            elseif pair then tile.kind="clear" tile.text="CLEAR FLAG" group.clear=tile clear+=1
            else tile.kind="unknown" tile.text="UNKNOWN" unknown+=1 end
            self.rows[#self.rows+1]=tile
        end
    end
    self.status=("%d clear flags · %d unknown"):format(clear,unknown)
    if not context.root or not context.humanoid or context.humanoid.FloorMaterial==Enum.Material.Air then return end
    if not self.rayParams then self.rayParams=RaycastParams.new() self.rayParams.FilterType=Enum.RaycastFilterType.Include end
    local modern=pcall(function() self.rayParams.IncludeInstances={self.holder} end)
    if not modern then self.rayParams.FilterDescendantsInstances={self.holder} end
    local result=self.world:Raycast(context.root.Position,Vector3.new(0,-7,0),self.rayParams)
    local part=result and result.Instance
    local model=part and part.Parent
    local standing=model and grouped[model.Parent]
    local nextRow=standing and standing.id and ids[standing.id+1]
    if nextRow and nextRow.clear then
        self.nextPart=nextRow.clear.part nextRow.clear.next=true nextRow.clear.text="NEXT · CLEAR FLAG"
        self.status=("Next row %d · replicated clear flag"):format(nextRow.id)
    elseif standing and standing.id then self.status=("Next row %d · unverified"):format(standing.id+1) end
end
function Glass:Destroy() if self.destroyed then return end self.destroyed=true self.index:Destroy() self.rows={} end
return Glass
end

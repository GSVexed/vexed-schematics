-- Vexed Ink Core 7 module Visuals / 7.0.1.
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
local HNS=deps.HNS
local Engine=deps.Engine
local green,red,yellow,blue=Color3.fromRGB(174,218,154),Color3.fromRGB(232,125,119),Color3.fromRGB(237,195,111),Color3.fromRGB(133,194,230)
local Visuals={}
Visuals.__index=Visuals
function Visuals.new(world)
    local folder=Instance.new("Folder") folder.Name="VexedInkCore7Visuals" folder.Parent=world
    return setmetatable({world=world,folder=folder,records={},playerLimit=8,objectLimit=12},Visuals)
end
function Visuals:mark(object,part,text,colour,label,seen)
    if not object or not object.Parent then return end
    seen[object]=true
    local row=self.records[object]
    if not row then
        local highlight=Instance.new("Highlight")
        highlight.Adornee=object highlight.FillTransparency=1 highlight.OutlineTransparency=0.08
        highlight.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop highlight.Parent=self.folder
        row={highlight=highlight} self.records[object]=row
    end
    U.set(row.highlight,"OutlineColor",colour) U.set(row.highlight,"Enabled",not self.suspended)
    row.showTag=label==true
    if label and part then
        if not row.tag then
            local tag=Instance.new("BillboardGui")
            tag.AlwaysOnTop=true tag.Size=UDim2.fromOffset(170,20) tag.StudsOffsetWorldSpace=Vector3.new(0,2.5,0)
            tag.LightInfluence=0 tag.MaxDistance=500 tag.Parent=self.folder
            local caption=Instance.new("TextLabel")
            caption.Size=UDim2.fromScale(1,1) caption.BackgroundTransparency=1 caption.Font=Enum.Font.GothamMedium caption.TextSize=12
            caption.TextStrokeTransparency=0.35 caption.TextStrokeColor3=Color3.new(0,0,0) caption.Parent=tag
            row.tag=tag row.caption=caption
        end
        U.set(row.tag,"Adornee",part) U.set(row.tag,"Enabled",not self.suspended)
        U.set(row.caption,"Text",text) U.set(row.caption,"TextColor3",colour)
    elseif row.tag then U.set(row.tag,"Enabled",false) end
end
function Visuals:updateGlass(context,glass)
    local seen={} local rows={}
    for _,tile in ipairs(glass.rows or {}) do
        if tile.kind~="broken" and tile.part and tile.part.Parent then
            tile.distance=context.root and (tile.part.Position-context.root.Position).Magnitude or 0
            rows[#rows+1]=tile
        end
    end
    table.sort(rows,function(a,b)
        if (a.next==true)~=(b.next==true) then return a.next==true end
        return a.distance<b.distance
    end)
    for index,tile in ipairs(rows) do
        if index>self.objectLimit then break end
        local colour=tile.kind=="clear" and green or tile.kind=="break" and red or yellow
        self:mark(tile.object,tile.part,tile.text,colour,true,seen)
    end
    self:prune(seen)
end
function Visuals:updateHNS(context,hns,config)
    local seen={} local players={}
    for _,person in ipairs(context:people()) do
        if person~=context.player and context:contestant(person) then
            local hunter=person:GetAttribute("IsHunter")==true
            local hider=person:GetAttribute("IsHider")==true
            local opponent=context.hider and hunter or context.hunter and hider or not context.hider and not context.hunter and (hunter or hider)
            local character=person.Character local root=U.find(character,"HumanoidRootPart")
            if opponent and root then
                local distance=context.root and (root.Position-context.root.Position).Magnitude or math.huge
                if distance<=config.distance then players[#players+1]={person=person,character=character,root=root,distance=distance,hunter=hunter,hider=hider} end
            end
        end
    end
    table.sort(players,function(a,b) return a.distance<b.distance end)
    for index,row in ipairs(players) do
        if index>self.playerLimit then break end
        local colour=row.hunter and red or row.hider and blue or yellow
        self:mark(row.character,U.find(row.character,"Head") or row.root,row.person.Name,colour,row.distance<=180 and index<=6,seen)
    end
    for index,row in ipairs(hns.doors or {}) do
        if index>8 then break end
        local colour=row.exit and yellow or row.good and green or red
        self:mark(row.object,row.part,row.text,colour,true,seen)
    end
    self:prune(seen)
end
function Visuals:prune(seen)
    for object,row in pairs(self.records) do
        if not seen[object] or not object.Parent then
            if row.highlight then row.highlight:Destroy() end
            if row.tag then row.tag:Destroy() end
            self.records[object]=nil
        end
    end
end
function Visuals:suspend(value)
    self.suspended=value==true
    for _,row in pairs(self.records) do
        if row.highlight then U.set(row.highlight,"Enabled",not self.suspended) end
        if row.tag then U.set(row.tag,"Enabled",not self.suspended and row.showTag==true) end
    end
end
function Visuals:Destroy()
    if self.destroyed then return end
    self.destroyed=true
    if self.folder then self.folder:Destroy() end
    self.records={}
end
return Visuals
end

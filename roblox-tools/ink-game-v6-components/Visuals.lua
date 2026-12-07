-- Vexed Ink V6 module Visuals / 6.3.2.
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
local Checks=deps.Checks
local Assists=deps.Assists
local Navigation=deps.Navigation
local Glass=deps.Glass
local Engine=deps.Engine
local green,red,yellow=Color3.fromRGB(174,218,154),Color3.fromRGB(232,125,119),Color3.fromRGB(237,195,111)
local blue=Color3.fromRGB(133,194,230)
local Visuals={}
Visuals.__index=Visuals
function Visuals.new(world)
    local folder=Instance.new("Folder") folder.Name="VexedInkVisualsV3" folder.Parent=world
    return setmetatable({world=world,folder=folder,records={}},Visuals)
end
function Visuals:mark(object,part,text,colour,labels,seen,labelsOnly)
    if not object or not object.Parent then return end
    seen[object]=true
    local row=self.records[object]
    if not row then
        local h=not labelsOnly and Instance.new("Highlight")
        if h then h.Adornee=object h.FillTransparency=1 h.OutlineTransparency=0.08
        h.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop h.Parent=self.folder
        end
        row={highlight=h} self.records[object]=row
    end
    if row.highlight then U.set(row.highlight,"OutlineColor",colour) U.set(row.highlight,"Enabled",true) end
    row.showTag=labels==true
    if labels and part then
        if not row.tag then
            local tag=Instance.new("BillboardGui") tag.AlwaysOnTop=true tag.Size=UDim2.fromOffset(180,20) tag.StudsOffsetWorldSpace=Vector3.new(0,2.5,0) tag.LightInfluence=0 tag.MaxDistance=500
            tag.Parent=self.folder
            local label=Instance.new("TextLabel") label.Size=UDim2.fromScale(1,1) label.BackgroundTransparency=1 label.Font=Enum.Font.GothamMedium label.TextSize=12
            label.TextStrokeTransparency=0.35 label.TextStrokeColor3=Color3.new(0,0,0) label.Parent=tag row.tag=tag row.label=label
        end
        U.set(row.tag,"Adornee",part) U.set(row.tag,"Enabled",true) U.set(row.label,"Text",text) U.set(row.label,"TextColor3",colour)
    elseif row.tag then U.set(row.tag,"Enabled",false) end
end
function Visuals:update(context,config,navigation,glass)
    if self.suspended then return end
    local seen={}
    local inGame=context.round~="" and context.round~="Lobby" and context.alive~=false
    if config.players>0 and inGame then
        local nearby={}
        for _,person in ipairs(context:people()) do
            local part=U.find(person.Character,"HumanoidRootPart")
            if part then nearby[#nearby+1]={person=person,distance=context.root and (part.Position-context.root.Position).Magnitude or 0} end
        end
        table.sort(nearby,function(a,b) return a.distance<b.distance end)
        local shown=0
        for _,candidate in ipairs(nearby) do
            if shown>=(self.limit or config.visualLimit or 12) then break end
            local person=candidate.person
            local c=person.Character local part=U.find(c,"HumanoidRootPart")
            local guard=person:GetAttribute("IsGuard")==true
            local relevant=context:contestant(person) or config.guards and guard and context:living(person)
            local hunter=person:GetAttribute("IsHunter")==true
            local hider=person:GetAttribute("IsHider")==true
            if context.round=="HideAndSeek" and config.hnsFocus==1 then relevant=relevant and (context.hider and hunter or context.hunter and hider) end
            if person~=context.player and relevant and part and (not context.root or (part.Position-context.root.Position).Magnitude<=config.distance) then
                local hum=c:FindFirstChildOfClass("Humanoid")
                local colour=hum and Logic.health(hum.Health,hum.MaxHealth) or yellow
                if config.roleColours and context.round=="HideAndSeek" then
                    if hunter then colour=red elseif hider then colour=blue elseif guard then colour=yellow end
                end
                local names=(config.players==2 or context.round=="HideAndSeek" and config.hnsNames) and candidate.distance<=180 and shown<6
                shown+=1
                self:mark(c,U.find(c,"Head") or part,person.Name,colour,names,seen)
            end
        end
    end
    if glass and config.glass>0 then
        local nearest={}
        for _,tile in ipairs(glass.rows) do
            if tile.kind~="broken" and tile.part.Parent then
                tile.visualDistance=context.root and (tile.part.Position-context.root.Position).Magnitude or 0
                nearest[#nearest+1]=tile
            end
        end
        table.sort(nearest,function(a,b)
            if (a.next==true)~=(b.next==true) then return a.next==true end
            return a.visualDistance<b.visualDistance
        end)
        for i,tile in ipairs(nearest) do
            if i>(self.objectLimit or 18) then break end
            local colour=tile.kind=="clear" and green or tile.kind=="break" and red or yellow
            self:mark(tile.object,tile.part,tile.text,colour,config.glass==2 or tile.next==true,seen)
            local row=self.records[tile.object]
            if row and row.highlight then U.set(row.highlight,"OutlineTransparency",tile.next and 0 or 0.08) end
        end
    end
    for _,row in ipairs(navigation.mingle) do self:mark(row.object,row.part,row.text,row.good and green or yellow,true,seen,true) end
    for i,row in ipairs(navigation.hns) do if i>8 then break end self:mark(row.object,row.part,row.text,row.good and green or row.exit and yellow or red,config.objectNames,seen) end
    for object,row in pairs(self.records) do
        if not seen[object] or not object.Parent then if row.highlight then row.highlight:Destroy() end if row.tag then row.tag:Destroy() end self.records[object]=nil end
    end
end
function Visuals:suspend(paused)
    if self.suspended==paused then return end self.suspended=paused
    if not paused then return end
    for _,row in pairs(self.records) do
        if row.highlight then U.set(row.highlight,"Enabled",not paused) end
        if row.tag then U.set(row.tag,"Enabled",not paused and row.showTag==true) end
    end
end
function Visuals:Destroy() if self.folder then self.folder:Destroy() end self.records={} end
return Visuals
end

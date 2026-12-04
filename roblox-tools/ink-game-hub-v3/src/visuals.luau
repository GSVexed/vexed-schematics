local green,red,yellow=Color3.fromRGB(174,218,154),Color3.fromRGB(232,125,119),Color3.fromRGB(237,195,111)
local blue=Color3.fromRGB(133,194,230)
local Visuals={}
Visuals.__index=Visuals
function Visuals.new(world)
    local folder=Instance.new("Folder") folder.Name="VexedInkVisualsV3" folder.Parent=world
    return setmetatable({world=world,folder=folder,records={}},Visuals)
end
function Visuals:mark(object,part,text,colour,labels,seen)
    if not object or not object.Parent then return end
    seen[object]=true
    local row=self.records[object]
    if not row then
        local h=Instance.new("Highlight") h.Adornee=object h.FillTransparency=1 h.OutlineTransparency=0.08
        h.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop h.Parent=self.folder
        row={highlight=h} self.records[object]=row
    end
    U.set(row.highlight,"OutlineColor",colour)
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
    local seen={}
    if config.players>0 then
        local nearby={}
        for _,person in ipairs(context:people()) do
            local part=U.find(person.Character,"HumanoidRootPart")
            if part then nearby[#nearby+1]={person=person,distance=context.root and (part.Position-context.root.Position).Magnitude or 0} end
        end
        table.sort(nearby,function(a,b) return a.distance<b.distance end)
        local shown=0
        for _,candidate in ipairs(nearby) do
            if shown>=(self.limit or 64) then break end
            local person=candidate.person
            local c=person.Character local part=U.find(c,"HumanoidRootPart")
            local guard=person:GetAttribute("IsGuard")==true
            local relevant=context:contestant(person) or config.guards and guard and context:living(person)
            local hunter=person:GetAttribute("IsHunter")==true
            local hider=person:GetAttribute("IsHider")==true
            if context.round=="HideAndSeek" and config.hnsFocus==1 then relevant=relevant and (context.hider and hunter or context.hunter and hider) end
            if person~=context.player and relevant and part and (not context.root or (part.Position-context.root.Position).Magnitude<=config.distance) then
                local hum=c:FindFirstChildOfClass("Humanoid")
                local colour=Logic.health(hum.Health,hum.MaxHealth)
                if config.roleColours and context.round=="HideAndSeek" then
                    if hunter then colour=red elseif hider then colour=blue elseif guard then colour=yellow end
                end
                local names=(config.players==2 or context.round=="HideAndSeek" and config.hnsNames) and candidate.distance<=250 and shown<24
                shown+=1
                self:mark(c,U.find(c,"Head") or part,person.Name,colour,names,seen)
            end
        end
    end
    if glass and config.glass>0 then
        for _,tile in ipairs(glass.rows) do
            if tile.kind=="broken" then continue end
            local colour=tile.kind=="clear" and green or tile.kind=="break" and red or yellow
            self:mark(tile.object,tile.part,tile.text,colour,config.glass==2 or tile.next==true,seen)
            local row=self.records[tile.object]
            if row then U.set(row.highlight,"OutlineTransparency",tile.next and 0 or 0.08) end
        end
    end
    for _,row in ipairs(navigation.mingle) do self:mark(row.object,row.part,row.text,row.good and green or yellow,true,seen) end
    for _,row in ipairs(navigation.hns) do self:mark(row.object,row.part,row.text,row.good and green or row.exit and yellow or red,config.objectNames,seen) end
    for object,row in pairs(self.records) do
        if not seen[object] or not object.Parent then row.highlight:Destroy() if row.tag then row.tag:Destroy() end self.records[object]=nil end
    end
end
function Visuals:Destroy() self.folder:Destroy() self.records={} end
return Visuals

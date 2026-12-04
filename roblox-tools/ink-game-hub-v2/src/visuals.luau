local Visuals={}
Visuals.__index=Visuals
function Visuals.new(world)
    local folder=Instance.new("Folder") folder.Name="VexedInkVisualsV2" folder.Parent=world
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
    row.highlight.OutlineColor=colour
    if labels and part then
        if not row.tag then
            local tag=Instance.new("BillboardGui") tag.AlwaysOnTop=true tag.Size=UDim2.fromOffset(180,20) tag.StudsOffsetWorldSpace=Vector3.new(0,2.5,0) tag.LightInfluence=0 tag.MaxDistance=500
            tag.Parent=self.folder
            local label=Instance.new("TextLabel") label.Size=UDim2.fromScale(1,1) label.BackgroundTransparency=1 label.Font=Enum.Font.GothamMedium label.TextSize=12
            label.TextStrokeTransparency=0.35 label.TextStrokeColor3=Color3.new(0,0,0) label.Parent=tag row.tag=tag row.label=label
        end
        row.tag.Adornee=part row.tag.Enabled=true row.label.Text=text row.label.TextColor3=colour
    elseif row.tag then row.tag.Enabled=false end
end
function Visuals:update(context,config,navigation)
    local seen={}
    local green,red,yellow=Color3.fromRGB(174,218,154),Color3.fromRGB(232,125,119),Color3.fromRGB(237,195,111)
    if config.players>0 then
        for _,person in ipairs(context.players:GetPlayers()) do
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
                    if hunter then colour=red elseif hider then colour=Color3.fromRGB(133,194,230) elseif guard then colour=yellow end
                end
                local names=config.players==2 or context.round=="HideAndSeek" and config.hnsNames
                self:mark(c,U.find(c,"Head") or part,person.Name,colour,names,seen)
            end
        end
    end
    local holder=context.round=="GlassBridge" and U.path(self.world,"GlassBridge","GlassHolder")
    if config.glass>0 and holder then
        for _,row in ipairs(holder:GetChildren()) do
            local tiles={}
            for _,tile in ipairs(row:GetChildren()) do if tile:IsA("Model") and tile.PrimaryPart and tile.PrimaryPart.CanCollide then tiles[#tiles+1]=tile end end
            if #tiles~=2 then continue end
            local a=tiles[1].PrimaryPart:GetAttribute("exploitingisevil")==true
            local b=tiles[2].PrimaryPart:GetAttribute("exploitingisevil")==true
            if a==b then continue end
            for i,tile in ipairs(tiles) do
                local hazardous=(i==1 and a) or (i==2 and b)
                local modifier=tile.PrimaryPart:GetAttribute("DelayedBreaking") or self.world:GetAttribute("GlassBridgePityEnabled")
                local text=hazardous and (modifier and "BREAK FLAG · MODIFIED" or "BREAK FLAG") or "CLEAR FLAG"
                self:mark(tile,tile.PrimaryPart,text,hazardous and red or green,config.glass==2,seen)
            end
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

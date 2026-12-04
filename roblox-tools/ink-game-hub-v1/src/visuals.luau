local Visuals={}
Visuals.__index=Visuals
function Visuals.new(workspace,players,localPlayer)
    local folder=Instance.new("Folder")
    folder.Name="VexedInkVisuals"
    folder.Parent=workspace
    return setmetatable({folder=folder,workspace=workspace,players=players,localPlayer=localPlayer,records={}},Visuals)
end
function Visuals:mark(object,adornee,text,colour,mode,seen)
    if not object or not object.Parent or mode==0 then return end
    seen[object]=true
    local row=self.records[object]
    if not row then
        local highlight=Instance.new("Highlight")
        highlight.Name="Outline"
        highlight.Adornee=object
        highlight.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop
        highlight.FillTransparency=1
        highlight.OutlineTransparency=0.08
        highlight.Parent=self.folder
        row={highlight=highlight}
        self.records[object]=row
    end
    row.highlight.OutlineColor=colour
    if mode==2 and adornee then
        if not row.tag then
            local tag=Instance.new("BillboardGui")
            tag.Name="Name"
            tag.AlwaysOnTop=true
            tag.MaxDistance=600
            tag.LightInfluence=0
            tag.Size=UDim2.fromOffset(170,22)
            tag.StudsOffsetWorldSpace=Vector3.new(0,2.5,0)
            tag.Parent=self.folder
            local label=Instance.new("TextLabel")
            label.Size=UDim2.fromScale(1,1)
            label.BackgroundTransparency=1
            label.Font=Enum.Font.GothamMedium
            label.TextSize=12
            label.TextStrokeColor3=Color3.new(0,0,0)
            label.TextStrokeTransparency=0.35
            label.Parent=tag
            row.tag,row.label=tag,label
        end
        row.tag.Adornee=adornee
        row.tag.Enabled=true
        row.label.Text=text
        row.label.TextColor3=colour
    elseif row.tag then row.tag.Enabled=false end
end
function Visuals:update(config,round)
    local seen={}
    if config.players>0 then
        for _,person in ipairs(self.players:GetPlayers()) do
            local character=person.Character
            local humanoid=character and character:FindFirstChildOfClass("Humanoid")
            if person~=self.localPlayer and character and character.Parent and humanoid and humanoid.Health>0 and not character:FindFirstChild("Dead") then
                local r,g,b=Engine.healthColour(humanoid.Health,humanoid.MaxHealth)
                self:mark(character,character:FindFirstChild("Head") or character.PrimaryPart,person.Name,Color3.new(r,g,b),config.players,seen)
            end
        end
    end
    local bridge=round=="GlassBridge" and self.workspace:FindFirstChild("GlassBridge")
    local holder=bridge and bridge:FindFirstChild("GlassHolder")
    if config.glass>0 and holder then
        for _,row in ipairs(holder:GetChildren()) do
            local tiles={}
            for _,tile in ipairs(row:GetChildren()) do
                if tile:IsA("Model") and tile.PrimaryPart and tile.PrimaryPart.CanCollide then tiles[#tiles+1]=tile end
            end
            if #tiles==2 then
                local a,b=Engine.glassPair(tiles[1].PrimaryPart:GetAttribute("exploitingisevil"),tiles[2].PrimaryPart:GetAttribute("exploitingisevil"))
                for index,safe in pairs({[1]=a,[2]=b}) do
                    local tile=tiles[index]
                    self:mark(tile,tile.PrimaryPart,safe and "CLEAR" or "AVOID",safe and Color3.fromRGB(174,218,154) or Color3.fromRGB(221,119,108),config.glass,seen)
                end
            end
        end
    end
    for object,row in pairs(self.records) do
        if not seen[object] or not object.Parent then
            row.highlight:Destroy()
            if row.tag then row.tag:Destroy() end
            self.records[object]=nil
        end
    end
end
function Visuals:Destroy()
    self.folder:Destroy()
    self.records={}
end
return Visuals

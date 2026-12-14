-- ---------- UI ----------
-- ---------- Context-safe E Ore Finder toggle ----------
-- Proximity prompts and native E interactions must always take precedence.
-- Keep private listeners in a block so the merged Luau bundle does not
-- regress into the 200-local-register limit repaired in v5.0.7.
do
    local prompts=game:GetService("ProximityPromptService")
    local shownE=setmetatable({}, {__mode="k"})
    local suppressUntil=0
    local function isE(prompt)
        return prompt and prompt:IsA("ProximityPrompt")
            and prompt.KeyboardKeyCode==Enum.KeyCode.E
    end
    local function seenActionText(value)
        local text=tostring(value or ""):lower():gsub("%s+"," ")
        if #text>120 then return false end
        local mentionsE=text:find("[e]",1,true) or text:find("(e)",1,true)
            or text:find("press e",1,true) or text:find("hold e",1,true)
            or text:find("e to ",1,true) or text:find("e - ",1,true)
        if not mentionsE then return false end
        return text:find("interact",1,true) or text:find("open",1,true)
            or text:find("use",1,true) or text:find("pick",1,true)
            or text:find("collect",1,true) or text:find("loot",1,true)
            or text:find("mine",1,true) or text:find("drill",1,true)
            or text:find("repair",1,true) or text:find("talk",1,true)
            or text:find("harvest",1,true) or text:find("trade",1,true)
            or text:find("build",1,true) or text:find("place",1,true)
            or text:find("claim",1,true) or text:find("enter",1,true)
            or text:find("exit",1,true) or text:find("mount",1,true)
            or text:find("ride",1,true)
    end
    local function visibleGui(obj)
        local ancestor=obj
        for _=1,10 do
            if not ancestor then return false end
            if ancestor:IsA("GuiObject") and ancestor.Visible==false then
                return false
            end
            if ancestor:IsA("LayerCollector") then
                return ancestor.Enabled==true
            end
            ancestor=ancestor.Parent
        end
        return false
    end
    -- Read a bounded number of visible custom prompts on E only; never scan
    -- the 3D world or perform per-frame GUI walks.
    local function visibleCustomEAction()
        local pg=LocalPlayer:FindFirstChildOfClass("PlayerGui")
        if not pg then return false end
        local seen=0
        for _,obj in ipairs(pg:GetDescendants()) do
            seen+=1
            if seen>500 then break end
            if (obj:IsA("TextLabel") or obj:IsA("TextButton"))
                and seenActionText(obj.Text) and visibleGui(obj) then
                return true
            end
        end
        return false
    end
    function U.oreInteractionActive()
        if cfg.menuVisible or mouseOwnedByGameUi() then return true end
        if now()<suppressUntil then return true end
        for prompt in pairs(shownE) do
            if not prompt.Parent or not prompt.Enabled then
                shownE[prompt]=nil
            else
                return true
            end
        end
        return visibleCustomEAction()==true
    end
    function U.oreTapShouldToggle(armed,duration,interacting,gameProcessed)
        return armed==true and type(duration)=="number"
            and duration>=0 and duration<=0.4
            and not interacting and not gameProcessed
    end
    connect(prompts.PromptShown,function(prompt)
        if isE(prompt) then shownE[prompt]=true end
    end)
    connect(prompts.PromptHidden,function(prompt)
        if isE(prompt) then
            shownE[prompt]=nil
            suppressUntil=math.max(suppressUntil,now()+0.35)
        end
    end)
    connect(prompts.PromptTriggered,function(prompt,player)
        if isE(prompt) and (player==nil or player==LocalPlayer) then
            suppressUntil=math.max(suppressUntil,now()+0.55)
        end
    end)
    connect(prompts.PromptTriggerEnded,function(prompt,player)
        if isE(prompt) and (player==nil or player==LocalPlayer) then
            suppressUntil=math.max(suppressUntil,now()+0.35)
        end
    end)
    connect(prompts.PromptButtonHoldBegan,function(prompt,player)
        if isE(prompt) and (player==nil or player==LocalPlayer) then
            suppressUntil=math.max(suppressUntil,now()+0.45)
        end
    end)
end


-- ---------- live sector compass (read-only replicated Chunk metadata) ----------
-- The server advertises only the four current neighbours. Never invent a
-- complete map or rely on a route across unknown/shuffled sectors.
do
    local cachedChunk,cachedRaw,cachedProfile,cachedCode,cachedEpoch,cachedReport
    function U.sectorBiomeName(profile)
        local raw=type(profile)=="string" and profile or ""
        local key=string.lower(raw):gsub("[^%w]","")
        if key=="" then return "UNKNOWN",false end
        if key:find("ash",1,true) or key:find("volcan",1,true)
            or key:find("cinder",1,true) or key:find("lava",1,true)
            or key:find("ember",1,true) then return "ASHLANDS",true end
        if key:find("wetland",1,true) or key:find("marsh",1,true)
            or key:find("swamp",1,true) or key:find("bog",1,true) then
            return "WETLANDS",true
        end
        if key:find("frost",1,true) or key:find("snow",1,true)
            or key:find("winter",1,true) then return "HIGHLANDS",true end
        if key:find("desert",1,true) or key:find("dryland",1,true)
            or key:find("arid",1,true) or key:find("dune",1,true) then
            return "DRYLANDS",true
        end
        if key:find("greatwood",1,true) then return "GREATWOOD",true end
        if key:find("starttemperate",1,true) or key=="homelands" then
            return "HOMELANDS",true
        end
        -- Show exact unknown profile IDs so a new biome cannot be mislabelled.
        return "?"..raw:sub(1,30),false
    end
    function hub:debugSectorCompass()
        local chunk=ReplicatedStorage:FindFirstChild("Chunk")
        if not chunk then return {available=false,reason="CHUNK NOT REPLICATED"} end
        local raw=chunk:GetAttribute("Neighbours")
        local profile=chunk:GetAttribute("Profile")
        local code=chunk:GetAttribute("DisplayCode")
        local epoch=chunk:GetAttribute("LayoutEpoch")
        if chunk==cachedChunk and raw==cachedRaw and profile==cachedProfile
            and code==cachedCode and epoch==cachedEpoch and cachedReport then
            return cachedReport
        end
        local decoded=nil
        if type(raw)=="string" then
            local ok,result=pcall(function() return HttpService:JSONDecode(raw) end)
            if ok and type(result)=="table" then decoded=result end
        end
        local currentName=U.sectorBiomeName(profile)
        local report={available=type(decoded)=="table",
            version=VERSION,code=type(code)=="string" and code or "?",
            profile=type(profile)=="string" and profile or "?",
            currentName=currentName,epoch=epoch,
            neighbours={},ashDirections={},unknown=0,
            source="ReplicatedStorage.Chunk.Neighbours",
            scope="DIRECT_NEIGHBOURS_ONLY"}
        if decoded then
            for _,dir in ipairs({"N","E","S","W"}) do
                local entry=type(decoded[dir])=="table" and decoded[dir] or {}
                local name,known=U.sectorBiomeName(entry.profile)
                local row={direction=dir,name=name,
                    profile=entry.profile,code=entry.code,
                    online=entry.online,sealed=entry.sealed,
                    settled=entry.settled,known=known}
                report.neighbours[dir]=row
                if name=="ASHLANDS" then
                    report.ashDirections[#report.ashDirections+1]=dir
                elseif not known then
                    report.unknown+=1
                end
            end
            if #report.ashDirections>0 then
                report.status="ASHLANDS: "..table.concat(report.ashDirections,", ")
            elseif report.unknown>0 then
                report.status="ASHLANDS NOT CONFIRMED ("..report.unknown.." UNKNOWN)"
            else
                report.status="ASHLANDS NOT ADJACENT"
            end
        else
            report.status="NEIGHBOUR DATA UNAVAILABLE"
        end
        cachedChunk,cachedRaw,cachedProfile,cachedCode,cachedEpoch,cachedReport=
            chunk,raw,profile,code,epoch,report
        return report
    end
end

local function buildUi()
local function parentForGui()
    if type(gethui)=="function" then local ok,v=pcall(gethui) if ok and typeof(v)=="Instance" then return v end end
    return CoreGui
end
local oldGui=parentForGui():FindFirstChild("VexedWallsHub")
if oldGui then oldGui:Destroy() end
local oldAimGui=parentForGui():FindFirstChild("VexedWallsAimGuide")
if oldAimGui then oldAimGui:Destroy() end
local gui=Instance.new("ScreenGui")
gui.Name="VexedWallsHub"
gui.ResetOnSpawn=false
gui.DisplayOrder=10000
gui.IgnoreGuiInset=false
gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
gui.Parent=parentForGui()
hub.gui=gui

-- Independent inset-free overlay for the predicted aim point. Keeping this separate
-- from the menu prevents HUD scaling/dragging from shifting the guide.
local aimGui=Instance.new("ScreenGui")
aimGui.Name="VexedWallsAimGuide"
aimGui.ResetOnSpawn=false
aimGui.DisplayOrder=9999
aimGui.IgnoreGuiInset=true
aimGui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
aimGui.Parent=parentForGui()
hub.aimGui=aimGui

aimGuide=Instance.new("Frame")
aimGuide.Name="PredictedAimPoint"
aimGuide.AnchorPoint=Vector2.new(0.5,0.5)
aimGuide.Size=UDim2.fromOffset(12,12)
aimGuide.BackgroundTransparency=1
aimGuide.BorderSizePixel=0
aimGuide.Visible=false
aimGuide.ZIndex=20
aimGuide.Parent=aimGui
local guideCorner=Instance.new("UICorner")
guideCorner.CornerRadius=UDim.new(1,0)
guideCorner.Parent=aimGuide
local guideStroke=Instance.new("UIStroke")
guideStroke.Thickness=1.5
guideStroke.Transparency=0.08
guideStroke.Color=Color3.fromRGB(255,220,120)
guideStroke.Parent=aimGuide
local guideDot=Instance.new("Frame")
guideDot.Name="Center"
guideDot.AnchorPoint=Vector2.new(0.5,0.5)
guideDot.Position=UDim2.fromScale(0.5,0.5)
guideDot.Size=UDim2.fromOffset(2,2)
guideDot.BorderSizePixel=0
guideDot.BackgroundColor3=Color3.fromRGB(255,240,190)
guideDot.ZIndex=21
guideDot.Parent=aimGuide
local guideDotCorner=Instance.new("UICorner")
guideDotCorner.CornerRadius=UDim.new(1,0)
guideDotCorner.Parent=guideDot

-- Persistent lower HUD: the old diagnostic only lived inside the menu, which
-- made it impossible to tell READY / NO TARGET / PULL / LOCK during real play.
aimHudFrame=Instance.new("Frame")
aimHudFrame.Name="AimStatusHUD"
aimHudFrame.AnchorPoint=Vector2.new(0.5,1)
aimHudFrame.Position=UDim2.new(0.5,0,1,-10)
aimHudFrame.Size=UDim2.fromOffset(370,26)
aimHudFrame.BackgroundColor3=Color3.fromRGB(13,16,21)
aimHudFrame.BackgroundTransparency=0.20
aimHudFrame.BorderSizePixel=0
aimHudFrame.Visible=false
aimHudFrame.ZIndex=30
aimHudFrame.Parent=aimGui
hub.aimHud=aimHudFrame
local aimHudCorner=Instance.new("UICorner")
aimHudCorner.CornerRadius=UDim.new(0,8)
aimHudCorner.Parent=aimHudFrame
local aimHudStroke=Instance.new("UIStroke")
aimHudStroke.Thickness=1
aimHudStroke.Transparency=0.25
aimHudStroke.Color=Color3.fromRGB(69,78,94)
aimHudStroke.Parent=aimHudFrame
aimHudDot=Instance.new("Frame")
aimHudDot.Name="StateDot"
aimHudDot.AnchorPoint=Vector2.new(0.5,0.5)
aimHudDot.Position=UDim2.fromOffset(14,13)
aimHudDot.Size=UDim2.fromOffset(7,7)
aimHudDot.BackgroundColor3=Color3.fromRGB(116,165,230)
aimHudDot.BorderSizePixel=0
aimHudDot.ZIndex=31
aimHudDot.Parent=aimHudFrame
local aimHudDotCorner=Instance.new("UICorner")
aimHudDotCorner.CornerRadius=UDim.new(1,0)
aimHudDotCorner.Parent=aimHudDot
aimHudText=Instance.new("TextLabel")
aimHudText.Name="Status"
aimHudText.BackgroundTransparency=1
aimHudText.Position=UDim2.fromOffset(26,0)
aimHudText.Size=UDim2.fromOffset(334,26)
aimHudText.Font=Enum.Font.GothamMedium
aimHudText.TextSize=10
aimHudText.TextColor3=Color3.fromRGB(228,233,241)
aimHudText.TextXAlignment=Enum.TextXAlignment.Left
aimHudText.TextTruncate=Enum.TextTruncate.AtEnd
aimHudText.Text="READY  •  RMB TO LOCK"
aimHudText.ZIndex=31
aimHudText.Parent=aimHudFrame

local C={
    bg=Color3.fromRGB(15,17,21),
    panel=Color3.fromRGB(22,25,31),
    row=Color3.fromRGB(28,32,39),
    rowHover=Color3.fromRGB(33,38,46),
    line=Color3.fromRGB(48,54,65),
    text=Color3.fromRGB(240,243,248),
    dim=Color3.fromRGB(148,155,169),
    accent=Color3.fromRGB(99,166,255),
    danger=Color3.fromRGB(255,110,110),
    on=Color3.fromRGB(49,112,78),
    off=Color3.fromRGB(52,57,67)
}
local function corner(obj,r)
    local c=Instance.new("UICorner")
    c.CornerRadius=UDim.new(0,r or 7)
    c.Parent=obj
    return obj
end
local function stroke(obj,col,t)
    local st=Instance.new("UIStroke")
    st.Color=col or C.line
    st.Transparency=t or 0
    st.Thickness=1
    st.Parent=obj
    return obj
end
local function label(parent,text,x,y,w,h,size,col)
    local l=Instance.new("TextLabel")
    l.BackgroundTransparency=1
    l.Text=tostring(text or "")
    l.TextColor3=col or C.text
    l.Font=Enum.Font.GothamMedium
    l.TextSize=size or 12
    l.TextXAlignment=Enum.TextXAlignment.Left
    l.TextYAlignment=Enum.TextYAlignment.Center
    l.TextWrapped=false
    l.TextTruncate=Enum.TextTruncate.AtEnd
    l.Position=UDim2.fromOffset(x,y)
    l.Size=UDim2.fromOffset(w,h)
    l.Parent=parent
    return l
end
local function button(parent,text,x,y,w,h)
    local b=Instance.new("TextButton")
    b.AutoButtonColor=false
    b.Text=tostring(text or "")
    b.TextColor3=C.text
    b.Font=Enum.Font.GothamMedium
    b.TextSize=11
    b.BackgroundColor3=C.off
    b.BorderSizePixel=0
    b.Position=UDim2.fromOffset(x,y)
    b.Size=UDim2.fromOffset(w,h)
    b.TextTruncate=Enum.TextTruncate.AtEnd
    b.Parent=parent
    corner(b,6)
    stroke(b,C.line,0.15)
    connect(b.MouseEnter,function() if b.BackgroundColor3==C.off then b.BackgroundColor3=C.rowHover end end)
    connect(b.MouseLeave,function() if b.BackgroundColor3==C.rowHover then b.BackgroundColor3=C.off end end)
    return b
end
local function panel(parent,x,y,w,h,r)
    local f=corner(Instance.new("Frame"),r or 8)
    f.BackgroundColor3=C.panel
    f.BorderSizePixel=0
    f.Position=UDim2.fromOffset(x,y)
    f.Size=UDim2.fromOffset(w,h)
    f.Parent=parent
    stroke(f,C.line,0.25)
    return f
end


-- Compact exploration panel. It is intentionally independent of the draggable
-- hub window, and automatically hides while aiming or the menu is open.
local sectorHud=panel(gui,0,0,278,161,8)
sectorHud.Name="SectorCompassHUD"
sectorHud.AnchorPoint=Vector2.new(1,0)
sectorHud.Position=UDim2.new(1,-14,0,112)
sectorHud.BackgroundTransparency=0.15
sectorHud.Active=false
hub.sectorHud=sectorHud
local sectorTitle=label(sectorHud,"SECTOR COMPASS  /  ASHLANDS",10,8,257,17,11,C.text)
local sectorCurrent=label(sectorHud,"HERE: LOADING",10,28,258,16,10,C.dim)
local sectorRows={}
for i,dir in ipairs({"N","E","S","W"}) do
    sectorRows[dir]=label(sectorHud,dir.."   CHECKING...",12,46+(i-1)*21,255,18,10,C.text)
end
local sectorStatus=label(sectorHud,"READING SECTOR LINKS...",10,135,257,18,9,C.dim)
sectorStatus.TextTruncate=Enum.TextTruncate.AtEnd
local sectorNextAt=-1e9
local sectorArrows={N="N ↑",E="E →",S="S ↓",W="W ←"}
local sectorHot=Color3.fromRGB(255,173,101)
connect(RunService.Heartbeat,function()
    if not hub.active then return end
    local visible=cfg.visuals.sectorCompass==true
        and not cfg.menuVisible and not freecamActive
        and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
    if sectorHud.Visible~=visible then sectorHud.Visible=visible end
    if not visible then return end
    local t=now()
    if t<sectorNextAt then return end
    sectorNextAt=t+0.8
    local info=hub:debugSectorCompass()
    if not info.available then
        sectorCurrent.Text="CURRENT: SECTOR DATA LOADING"
        for _,dir in ipairs({"N","E","S","W"}) do
            sectorRows[dir].Text=sectorArrows[dir].."  UNKNOWN"
            sectorRows[dir].TextColor3=C.dim
        end
        sectorStatus.Text="NEIGHBOUR INFORMATION UNAVAILABLE"
        sectorStatus.TextColor3=C.dim
        return
    end
    sectorCurrent.Text="HERE  "..tostring(info.currentName).."  "..tostring(info.code)
    for _,dir in ipairs({"N","E","S","W"}) do
        local row=info.neighbours[dir] or {}
        local name=tostring(row.name or "UNKNOWN"):sub(1,17)
        local code=tostring(row.code or "?"):sub(1,12)
        sectorRows[dir].Text=string.format("%s   %s   %s%s",
            sectorArrows[dir],name,code,row.sealed==true and "  SEALED" or "")
        sectorRows[dir].TextColor3=row.name=="ASHLANDS" and sectorHot
            or (row.known and C.text or C.dim)
    end
    sectorStatus.Text=tostring(info.status or "ASHLANDS STATUS UNKNOWN")
    sectorStatus.TextColor3=#info.ashDirections>0 and sectorHot or C.dim
end)

local window=corner(Instance.new("Frame"),11)
window.Name="Window"
window.Size=UDim2.fromOffset(500,462)
window.AnchorPoint=Vector2.new(.5,.5)
window.Position=UDim2.fromScale(.5,.5)
window.BackgroundColor3=C.bg
window.BorderSizePixel=0
window.Parent=gui
window.Active=true
stroke(window,C.line,0)
local uiScale=Instance.new("UIScale")
uiScale.Name="ResponsiveScale"
uiScale.Scale=1
uiScale.Parent=window
local scaleCamera=nil
local function refreshUiScale()
    Camera=Workspace.CurrentCamera or Camera
    if Camera~=scaleCamera then
        if hub._scaleCameraConnection then
            pcall(function() hub._scaleCameraConnection:Disconnect() end)
            hub._scaleCameraConnection=nil
        end
        scaleCamera=Camera
        if scaleCamera then
            hub._scaleCameraConnection=scaleCamera:GetPropertyChangedSignal("ViewportSize"):Connect(refreshUiScale)
        end
    end
    local viewport=Camera and Camera.ViewportSize or Vector2.new(1920,1080)
    uiScale.Scale=math.clamp(math.min(1,viewport.X/620,viewport.Y/600),0.76,1)
end
refreshUiScale()
connect(Workspace:GetPropertyChangedSignal("CurrentCamera"),refreshUiScale)

local title=label(window,"VEXED  /  WALLS",18,13,260,24,16,C.text)
local versionLabel=label(window,"v"..VERSION,18,37,90,16,10,C.dim)
local saveLabel=label(window,"AUTO-SAVE",108,37,76,16,9,C.dim)
local close=button(window,"X",452,14,30,28)

local tabs={}
local tabNames={"Visuals","Combat","Camera","Utility"}
for i,name in ipairs(tabNames) do
    local x=14+(i-1)*118
    local b=button(window,name,x,68,110,28)
    tabs[name]=b
end

local bodyPanel=panel(window,14,106,472,302,9)
bodyPanel.ClipsDescendants=true
local body=Instance.new("Frame")
body.Name="Body"
body.BackgroundTransparency=1
body.Position=UDim2.fromOffset(10,10)
body.Size=UDim2.fromOffset(452,282)
body.ClipsDescendants=true
body.Parent=bodyPanel

local statusPanel=panel(window,14,420,472,28,7)
local status=label(statusPanel,"",10,4,452,20,10,C.dim)
status.TextXAlignment=Enum.TextXAlignment.Center
status.TextTruncate=Enum.TextTruncate.AtEnd
local toastText=""
local toastUntil=0
local function announce(text)
    toastText=tostring(text or "")
    toastUntil=now()+1.5
end

local pageFrames={}
for _,name in ipairs(tabNames) do
    local f=Instance.new("Frame")
    f.Name=name
    f.BackgroundTransparency=1
    f.Size=UDim2.fromScale(1,1)
    f.Visible=false
    f.ClipsDescendants=true
    f.Parent=body
    pageFrames[name]=f
end

local rows={}
local function refreshRow(row)
    local value=row.get()
    if row.kind=="toggle" then
        row.button.Text=value and "ON" or "OFF"
        row.button.BackgroundColor3=value and C.on or C.off
    elseif row.kind=="choice" then
        row.button.Text=tostring(value)
        row.button.BackgroundColor3=C.off
    elseif row.kind=="number" then
        row.button.Text=tostring(math.floor(value+0.5))..(row.suffix or "")
        row.button.BackgroundColor3=C.off
    end
end
local function rowFrame(parent,y)
    local f=corner(Instance.new("Frame"),7)
    f.BackgroundColor3=C.row
    f.BorderSizePixel=0
    f.Position=UDim2.fromOffset(0,y)
    f.Size=UDim2.fromOffset(452,32)
    f.ClipsDescendants=true
    f.Parent=parent
    return f
end
local function addToggle(parent,y,name,get,set)
    local f=rowFrame(parent,y)
    label(f,name,12,6,320,20,11,C.text)
    local b=button(f,"OFF",362,4,78,24)
    local row={kind="toggle",button=b,get=get}
    rows[#rows+1]=row
    refreshRow(row)
    connect(b.Activated,function()
        set(not get())
        refreshRow(row)
        saveSettings()
    end)
    return y+37
end
local function addChoice(parent,y,name,get,set,values)
    local f=rowFrame(parent,y)
    label(f,name,12,6,286,20,11,C.text)
    local b=button(f,tostring(get()),320,4,120,24)
    local row={kind="choice",button=b,get=get}
    rows[#rows+1]=row
    refreshRow(row)
    connect(b.Activated,function()
        local cur=get()
        local idx=table.find(values,cur) or 1
        idx=idx%#values+1
        set(values[idx])
        for _,other in ipairs(rows) do refreshRow(other) end
        saveSettings()
    end)
    return y+37
end
local function addNumber(parent,y,name,get,set,lo,hi,step,suffix)
    local f=rowFrame(parent,y)
    label(f,name,12,6,285,20,11,C.text)
    local minus=button(f,"-",314,4,30,24)
    local value=button(f,"",348,4,66,24)
    local plus=button(f,"+",418,4,30,24)
    local row={kind="number",button=value,get=get,suffix=suffix}
    rows[#rows+1]=row
    refreshRow(row)
    local function change(delta)
        set(math.clamp(get()+delta,lo,hi))
        refreshRow(row)
        saveSettings()
    end
    connect(minus.Activated,function() change(-step) end)
    connect(plus.Activated,function() change(step) end)
    return y+37
end
local function addAction(parent,y,name,actionText,callback)
    local f=rowFrame(parent,y)
    label(f,name,12,6,286,20,11,C.text)
    local b=button(f,actionText,320,4,120,24)
    connect(b.Activated,function()
        callback(b)
    end)
    return y+37,b
end
local function pageHint(parent,text)
    local l=label(parent,text,2,0,448,20,9,C.dim)
    l.TextXAlignment=Enum.TextXAlignment.Left
    return 27
end

local worldUiRefreshGeneration=0
local function refreshWorldVisualsNow()
    -- Preset changes on large maps must not block the menu for a whole scan.
    worldUiRefreshGeneration+=1
    local generation=worldUiRefreshGeneration
    task.defer(function()
        local handled=0
        for obj,cat in pairs(hub.trackedWorld) do
            if not hub.active or generation~=worldUiRefreshGeneration then return end
            updateWorldVisual(obj,cat)
            handled+=1
            if handled%72==0 then task.wait() end
        end
    end)
end

local function applyVisualPreset(name)
    cfg.visuals.preset=name
    if name=="Clean" then
        cfg.visuals.players=true
        cfg.visuals.playerTags=true
        cfg.visuals.sleepingBags=true
        cfg.visuals.hostiles=true
        cfg.visuals.hostileTags=false
        cfg.visuals.airdrops=true
        cfg.visuals.worldTags=true
        cfg.visuals.maxDistance=0 -- ALL REPLICATED; presets alter visibility, never range
    elseif name=="Explore" then
        cfg.visuals.players=true
        cfg.visuals.playerTags=true
        cfg.visuals.sleepingBags=true
        cfg.visuals.hostiles=true
        cfg.visuals.hostileTags=true
        cfg.visuals.airdrops=true
        cfg.visuals.worldTags=true
        cfg.visuals.maxDistance=0 -- ALL REPLICATED; presets alter visibility, never range
    elseif name=="Raid" then
        cfg.visuals.players=true
        cfg.visuals.playerTags=true
        cfg.visuals.sleepingBags=true
        cfg.visuals.hostiles=true
        cfg.visuals.hostileTags=false
        cfg.visuals.airdrops=false
        cfg.visuals.worldTags=true
        cfg.visuals.maxDistance=0 -- ALL REPLICATED; presets alter visibility, never range
    end
end

local vf=pageFrames.Visuals
local y=pageHint(vf,"Z: World ESP  •  E: Ore Finder  •  ` / RCtrl / RShift: Menu.")
y=addChoice(vf,y,"Visual preset",function()return cfg.visuals.preset end,function(v)applyVisualPreset(v) refreshWorldVisualsNow() end,{"Clean","Explore","Raid"})

local worldRowY=y
local worldRow=rowFrame(vf,worldRowY)
label(worldRow,"World ESP",12,6,235,20,11,C.text)
local worldDropButton=button(worldRow,"CATEGORIES",258,4,94,24)
local worldMasterButton=button(worldRow,"OFF",362,4,78,24)
local worldMasterRow={kind="toggle",button=worldMasterButton,get=function()return cfg.visuals.worldESP~=false end}
rows[#rows+1]=worldMasterRow
refreshRow(worldMasterRow)
connect(worldMasterButton.Activated,function()
    local value=not (cfg.visuals.worldESP~=false)
    setWorldESP(value)
    refreshRow(worldMasterRow)
    refreshWorldVisualsNow()
    announce("World ESP "..(value and "ON" or "OFF"))
    saveSettings()
end)
y=worldRowY+37
y=addToggle(vf,y,"Player ESP",function()return cfg.visuals.players end,function(v)cfg.visuals.players=v end)
y=addToggle(vf,y,"Player names",function()return cfg.visuals.playerTags end,function(v)cfg.visuals.playerTags=v end)
-- All object classes share one unlimited policy: no misleading range sliders.
local worldRangeRow=rowFrame(vf,y)
label(worldRangeRow,"WORLD / HOSTILES  •  ALL REPLICATED  /  NO LIMIT",12,6,427,20,10,C.dim)
y+=37
local playerRangeRow=rowFrame(vf,y)
label(playerRangeRow,"PLAYERS  •  ALL REPLICATED  /  NO LIMIT",12,6,425,20,10,C.dim)
y+=37

-- Ore Finder is independent of the World ESP master switch. Its controls fit
-- on the existing Visuals page without adding scrolling or clipping.
local oreRow=rowFrame(vf,y)
label(oreRow,"Ore finder  •  E (when free)",12,6,245,20,11,C.text)
local oreDropButton=button(oreRow,"FILTERS",258,4,94,24)
local oreMasterButton=button(oreRow,"OFF",362,4,78,24)
local oreMasterRow={kind="toggle",button=oreMasterButton,get=function()return cfg.visuals.ores end}
rows[#rows+1]=oreMasterRow
refreshRow(oreMasterRow)
local function setOreEnabled(value)
    hub:setOreFinder(value)
    refreshRow(oreMasterRow)
    announce("Ore Finder "..(value and "ON" or "OFF"))
    saveSettings()
end
connect(oreMasterButton.Activated,function() setOreEnabled(not cfg.visuals.ores) end)

local worldDropdown=panel(vf,190,63,252,174,8)
worldDropdown.Name="WorldESPDropdown"
worldDropdown.Visible=false
worldDropdown.ZIndex=40
worldDropdown.ClipsDescendants=true
local ddTitle=label(worldDropdown,"WORLD CATEGORIES",10,7,170,18,10,C.dim)
ddTitle.ZIndex=41
local ddClose=button(worldDropdown,"X",216,6,26,22)
ddClose.ZIndex=41
local function addDropToggle(yPos,name,get,set)
    local l=label(worldDropdown,name,10,yPos,145,22,10,C.text)
    l.ZIndex=41
    local b=button(worldDropdown,"OFF",166,yPos,74,24)
    b.ZIndex=41
    local row={kind="toggle",button=b,get=get}
    rows[#rows+1]=row
    refreshRow(row)
    connect(b.Activated,function()
        set(not get())
        refreshRow(row)
        refreshWorldVisualsNow()
        saveSettings()
    end)
end
addDropToggle(31,"Sleeping bags",function()return cfg.visuals.sleepingBags end,function(v)cfg.visuals.sleepingBags=v end)
addDropToggle(58,"Hostile PvE",function()return cfg.visuals.hostiles end,function(v)cfg.visuals.hostiles=v end)
addDropToggle(85,"Airdrops",function()return cfg.visuals.airdrops end,function(v)cfg.visuals.airdrops=v end)
addDropToggle(112,"World labels",function()return cfg.visuals.worldTags end,function(v)cfg.visuals.worldTags=v end)
addDropToggle(139,"Hostile labels",function()return cfg.visuals.hostileTags end,function(v)cfg.visuals.hostileTags=v end)
local oreDropdown=nil
local function setWorldDropdown(value)
    if value and oreDropdown then oreDropdown.Visible=false end
    worldDropdown.Visible=value==true
    worldDropButton.BackgroundColor3=worldDropdown.Visible and C.accent or C.off
end
connect(worldDropButton.Activated,function() setWorldDropdown(not worldDropdown.Visible) end)
connect(ddClose.Activated,function() setWorldDropdown(false) end)

oreDropdown=panel(vf,170,66,274,184,8)
oreDropdown.Name="OreFinderDropdown"
oreDropdown.Visible=false
oreDropdown.ZIndex=44
oreDropdown.ClipsDescendants=true
local oreTitle=label(oreDropdown,"ORE FINDER FILTERS",10,7,185,20,10,C.dim)
oreTitle.ZIndex=45
local oreClose=button(oreDropdown,"X",235,6,27,23)
oreClose.ZIndex=45
local function addOreDropToggle(yPos,name,key)
    local t=label(oreDropdown,name,10,yPos,158,22,10,C.text)
    t.ZIndex=45
    local b=button(oreDropdown,"OFF",178,yPos,84,24)
    b.ZIndex=45
    local row={kind="toggle",button=b,get=function()return cfg.visuals[key] end}
    rows[#rows+1]=row
    refreshRow(row)
    connect(b.Activated,function()
        cfg.visuals[key]=not cfg.visuals[key]
        refreshRow(row)
        hub:refreshOreFinder(true)
        saveSettings()
    end)
end
addOreDropToggle(33,"Drillable deposits","oreDeposits")
addOreDropToggle(63,"Mineable ore nodes","oreNodes")
addOreDropToggle(93,"Ore labels","oreLabels")
local rangeLabel=label(oreDropdown,"Coverage",10,131,113,24,10,C.text)
rangeLabel.ZIndex=45
local oreCoverage=label(oreDropdown,"CHECKING",126,131,136,24,10,C.dim)
oreCoverage.ZIndex=45
local oreNote=label(oreDropdown,"Only streamed sites can be confirmed.",10,163,254,17,9,C.dim)
oreNote.ZIndex=45
-- Count confirmed sites, not every child mesh. No site visible does not
-- prove that Walls has streamed an entire section to this client.
task.spawn(function()
    while hub.active do
        if oreDropdown.Visible then
            if cfg.visuals.ores then
                local info=hub:debugOreFinder()
                oreCoverage.Text="FOUND "..tostring(info.deposits or 0)
                oreNote.Text=info.streamingEnabled==false
                    and (info.scanCompleted and "Client scan complete • replicated map." or "Scanning available world models...")
                    or "Streaming: unseen sites are unknown."
            else
                oreCoverage.Text="OFF"
                oreNote.Text="Enable Ore Finder to scan this section."
            end
        end
        task.wait(1.1)
    end
end)
local function setOreDropdown(value)
    if value then setWorldDropdown(false) end
    oreDropdown.Visible=value==true
    oreDropButton.BackgroundColor3=oreDropdown.Visible and C.accent or C.off
end
connect(oreDropButton.Activated,function() setOreDropdown(not oreDropdown.Visible) end)
connect(oreClose.Activated,function() setOreDropdown(false) end)

local cf=pageFrames.Combat
y=pageHint(cf,"Hold RMB: automatic response locks to head/intercept; no strength tuning needed.")
y=addToggle(cf,y,"Aim helper",function()return cfg.combat.aimAssist end,function(v)cfg.combat.aimAssist=v end)
cfg.combat.aimWhileFiring=false
y=addChoice(cf,y,"Target mode",function()return cfg.combat.targetMode end,function(v)cfg.combat.targetMode=v end,{"Smart","Players","PvE"})
y=addToggle(cf,y,"Head lock",function()return cfg.combat.headPriority end,function(v)cfg.combat.headPriority=v end)
y=addToggle(cf,y,"Sticky target",function()return cfg.combat.stickiness end,function(v)cfg.combat.stickiness=v end)
y=addToggle(cf,y,"Projectile prediction",function()return cfg.combat.prediction end,function(v)cfg.combat.prediction=v end)
y=addNumber(cf,y,"Selection radius",function()return cfg.combat.radius end,function(v)cfg.combat.radius=v end,120,1400,40," px")

local uf=pageFrames.Utility
local uy=pageHint(uf,"Summon through Walls' own WolfPaw. Hub makes no extra server requests.")
uy=addToggle(uf,uy,"AltGr noclip (hold)",function()return cfg.camera.noclipEnabled end,
    function(value) U.setNoclipEnabled(value) end)
uy=addToggle(uf,uy,"Sector compass / Ashlands",function()return cfg.visuals.sectorCompass end,
    function(value) cfg.visuals.sectorCompass=value end)
local mountStateLabel=label(uf,"",2,103,448,17,9,C.dim)
mountStateLabel.TextXAlignment=Enum.TextXAlignment.Left
local mountNote=label(uf,"Native cooldown and eligibility are controlled by Walls.",2,121,448,16,9,C.dim)
mountNote.TextXAlignment=Enum.TextXAlignment.Left
local noclipStateLabel=label(uf,"NOCLIP  •  HOLD ALTGR - RELEASE TO RESTORE",2,139,448,14,9,C.dim)
noclipStateLabel.TextXAlignment=Enum.TextXAlignment.Left
hub._menuBindButton=button(uf,"BIND MENU KEY",2,244,164,27)
hub._menuBindLabel=label(uf,"MENU: "..tostring(cfg.input.menuKeyCode).." / Right Ctrl / Shift",
    181,244,265,27,10,C.dim)
connect(hub._menuBindButton.Activated,function()
    hub.runtime.menuRebindActive=not (hub.runtime.menuRebindActive==true)
    hub._menuBindButton.Text=hub.runtime.menuRebindActive and "PRESS KEY ABOVE TAB" or "BIND MENU KEY"
    announce(hub.runtime.menuRebindActive and "PRESS YOUR MENU KEY" or "MENU BIND CANCELLED")
end)
local utilityStatus=label(uf,"PERFORMANCE  •  initializing",2,155,448,17,9,C.dim)
utilityStatus.TextXAlignment=Enum.TextXAlignment.Left
local utilityEsp=label(uf,"ESP  •  initializing",2,173,448,17,9,C.dim)
utilityEsp.TextXAlignment=Enum.TextXAlignment.Left
local terrainStatus=label(uf,"TERRAIN  •  observing streaming",2,191,448,16,9,C.dim)
terrainStatus.TextXAlignment=Enum.TextXAlignment.Left
local copyReportButton=button(uf,"COPY DIAGNOSTICS",2,210,172,27)
connect(copyReportButton.MouseButton1Click,function()
    local ok,result=pcall(function()
        return HttpService:JSONEncode({
            version=VERSION,
            runtime=hub:debugRuntimeHealth(),
            registry=hub:debugEntityRegistry(450),
            esp=hub:debugEspCoverage(450),
            interaction=hub:debugInteractionMode(),
            worldStreaming=hub:debugWorldStreaming(),
            playerRange=hub:debugPlayerRangeCoverage(),
            oreFinder=hub:debugOreFinder(),
            sectorCompass=hub:debugSectorCompass(),
            savedFilters={deposits=cfg.visuals.oreDeposits,
                nodes=cfg.visuals.oreNodes,labels=cfg.visuals.oreLabels,
                enabled=cfg.visuals.ores,source=hub.settingsLoadSource,
                save=hub.saveState,write=hub.capability.persistence,
                saveError=hub.lastSaveError},
            hotkeys={bound=cfg.input.menuKeyCode,dual={"Backquote","RightControl"},
                last=hub.runtime.lastKeyboardKey,
                glyph=hub.runtime.lastKeyboardGlyph,
                candidate=hub.runtime.lastMenuCandidate,
                candidateGlyph=hub.runtime.lastMenuCandidateGlyph,
                lastMenu=hub.runtime.lastMenuKey,
                lastGroup=hub.runtime.lastMenuGroup,
                fallback=hub.runtime.lastMenuFallback,
                toggles=hub.runtime.menuToggleCount,
                bindOk=hub.runtime.menuBindOk,
                held=hub.runtime.menuKeyHeld,rebind=hub.runtime.menuRebindActive},
        })
    end)
    if not ok then announce("DIAGNOSTICS UNAVAILABLE") return end
    local setter=resolveExecutorFunction({"setclipboard","toclipboard","set_clipboard"})
    if not setter then announce("CLIPBOARD NOT SUPPORTED") return end
    local wrote=pcall(setter,result)
    announce(wrote and "DIAGNOSTICS COPIED" or "CLIPBOARD FAILED")
end)

local camf=pageFrames.Camera
y=pageHint(camf,"Tap Left Alt: freecam. Alt+click still splits inventory items.")
y=addToggle(camf,y,"Zoom unlocker",function()return cfg.camera.zoom end,function(v)
    cfg.camera.zoom=v
    if not v then
        LocalPlayer.CameraMinZoomDistance=originalZoomMin
        LocalPlayer.CameraMaxZoomDistance=originalZoomMax
    end
end)
y=addNumber(camf,y,"Maximum zoom",function()return cfg.camera.zoomDistance end,function(v)cfg.camera.zoomDistance=v end,50,5000,50,"")
y=addToggle(camf,y,"Custom FOV",function()return cfg.camera.fov end,function(v)
    cfg.camera.fov=v
    if not v and Camera then Camera.FieldOfView=hub._cameraNativeFov or originalFov end
end)
y=addNumber(camf,y,"Field of view",function()return cfg.camera.fovValue end,function(v)cfg.camera.fovValue=v end,50,120,5,"°")
y=addToggle(camf,y,"Freecam",function()return cfg.camera.freeView end,function(v)setFreecam(v) end)
y=addNumber(camf,y,"Freecam speed",function()return cfg.camera.freecamSpeed end,function(v)cfg.camera.freecamSpeed=v end,20,300,10,"")
local cameraNote=label(camf,"Freecam movement: WASD • Space/Ctrl vertical • Shift boost",2,258,448,14,9,C.dim)

local function showPage(name)
    if not pageFrames[name] then name="Visuals" end
    cfg.page=name
    setWorldDropdown(false)
    setOreDropdown(false)
    for page,frame in pairs(pageFrames) do
        frame.Visible=page==name
        tabs[page].BackgroundColor3=page==name and C.accent or C.off
    end
    saveSettings()
end
for name,b in pairs(tabs) do
    connect(b.Activated,function() showPage(name) end)
end
showPage(cfg.page)

-- drag window
local dragging,dragAt,windowAt
connect(window.InputBegan,function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton1 and input.Position.Y-window.AbsolutePosition.Y<58 then
        dragging=true dragAt=Vector2.new(input.Position.X,input.Position.Y) windowAt=window.Position
    end
end)
connect(UserInputService.InputChanged,function(input)
    if dragging and input.UserInputType==Enum.UserInputType.MouseMovement then
        local delta=Vector2.new(input.Position.X,input.Position.Y)-dragAt
        Camera=Workspace.CurrentCamera or Camera
        local viewport=Camera and Camera.ViewportSize or Vector2.new(1920,1080)
        local centre=Vector2.new(windowAt.X.Scale*viewport.X+windowAt.X.Offset,windowAt.Y.Scale*viewport.Y+windowAt.Y.Offset)+delta
        local half=window.AbsoluteSize*0.5
        centre=Vector2.new(
            math.clamp(centre.X,half.X+8,math.max(half.X+8,viewport.X-half.X-8)),
            math.clamp(centre.Y,half.Y+8,math.max(half.Y+8,viewport.Y-half.Y-8))
        )
        window.Position=UDim2.fromOffset(centre.X,centre.Y)
    end
end)
connect(UserInputService.InputEnded,function(input) if input.UserInputType==Enum.UserInputType.MouseButton1 then dragging=false end end)

hub._priorMouseIcon=UserInputService.MouseIconEnabled
hub._priorMouseBehavior=UserInputService.MouseBehavior
local cameraHold=false
local lastMenuToggleAt=0
local menuRestore={captured=false,mouseIcon=false,mouseBehavior=Enum.MouseBehavior.Default}
local function applyCursor()
    if not hub.active then return end
    if cfg.menuVisible then
        -- Menu owns a free cursor except while its RMB-look override is held.
        if not cameraHold then
            if UserInputService.MouseBehavior~=Enum.MouseBehavior.Default then
                UserInputService.MouseBehavior=Enum.MouseBehavior.Default
            end
            if not UserInputService.MouseIconEnabled then UserInputService.MouseIconEnabled=true end
        end
    elseif freecamActive then
        UserInputService.MouseIconEnabled=false
        UserInputService.MouseBehavior=Enum.MouseBehavior.LockCenter
    else
        -- Never restore a captured LockCenter after RMB has been released.
        -- The captured value may have come from scoped ADS or a transient
        -- Roblox camera frame and is NOT a stable gameplay preference.
        if mouseOwnedByGameUi() then
            UserInputService.MouseBehavior=Enum.MouseBehavior.Default
            UserInputService.MouseIconEnabled=true
        else
            UserInputService.MouseIconEnabled=false
            if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
                and LocalPlayer.CameraMode~=Enum.CameraMode.LockFirstPerson then
                UserInputService.MouseBehavior=Enum.MouseBehavior.Default
            end
        end
    end
end
local function setMenu(value)
    value=value==true
    local wasVisible=cfg.menuVisible==true
    if value and not wasVisible then
        menuRestore.captured=true
        menuRestore.mouseIcon=UserInputService.MouseIconEnabled
        menuRestore.mouseBehavior=UserInputService.MouseBehavior
    end
    cfg.menuVisible=value
    window.Visible=value
    if not value and worldDropdown then setWorldDropdown(false) setOreDropdown(false) end
    if value then
        cameraHold=false
        applyCursor()
    else
        cameraHold=false
        -- Restore by current game state, not by the old menu-opening snapshot:
        -- that snapshot could be LockCenter from a just-finished sniper scope.
        applyCursor()
        menuRestore.captured=false
    end
end
connect(close.Activated,function() setMenu(false) saveSettings() end)

local function toggleMenu()
    local t=now()
    if t-lastMenuToggleAt<0.12 then return end
    lastMenuToggleAt=t
    hub.runtime.lastMenuToggleAt=t
    hub.runtime.menuToggleCount=(hub.runtime.menuToggleCount or 0)+1
    setMenu(not cfg.menuVisible)
    saveSettings()
end

-- Some UK layouts report the physical key above Tab as Tilde rather than
-- Backquote; both map to the same ` label in this client's Roblox layout.
function U.wallsIsMenuKey(keyCode)
    if keyCode and cfg.input and type(cfg.input.menuKeyCode)=="string"
        and ((typeof(keyCode)=="EnumItem" and keyCode.Name==cfg.input.menuKeyCode)
            or (type(keyCode)=="string" and keyCode==cfg.input.menuKeyCode)) then
        return true
    end
    if keyCode==Enum.KeyCode.Backquote or keyCode==Enum.KeyCode.Tilde
        or keyCode==Enum.KeyCode.RightShift
        or keyCode==Enum.KeyCode.RightControl
        or keyCode==Enum.KeyCode.World0 or keyCode==Enum.KeyCode.World1 then
        return true
    end
    -- Non-US keyboard layouts can emit a different KeyCode for the physical
    -- key above Tab; inspect Roblox's keyboard-layout translation too.
    -- The physical key left of 1 can be Unknown on non-US layouts.
    -- Unknown can be the UK key above Tab; event routes filter to keyboard.
    if keyCode==Enum.KeyCode.Unknown then
        -- Windows UK physical keys occasionally arrive as Unknown. Only
        -- keyboard events reach this function from the event handlers.
        -- Support the default backquote binding without a manual rebind.
        return cfg.input.menuKeyCode=="Unknown"
            or cfg.input.menuKeyCode=="Backquote"
    end
    local ok,glyph=pcall(function()
        return UserInputService:GetStringForKeyCode(keyCode)
    end)
    return ok and (glyph=="`" or glyph=="~" or glyph=="¬")
end
-- Both Right Ctrl and the UK key above Tab are permanent menu shortcuts.
-- Group physical aliases so CAS, InputBegan, and polling count one keypress once.
local menuHeldGroups={}
local menuPressedAt={}
local menuReleasedAt={}
function U.wallsMenuGroup(keyCode)
    if keyCode==Enum.KeyCode.RightControl then return "RIGHT_CTRL" end
    if keyCode==Enum.KeyCode.RightShift then return "RIGHT_SHIFT" end
    if keyCode==Enum.KeyCode.Backquote or keyCode==Enum.KeyCode.Tilde
        or keyCode==Enum.KeyCode.World0 or keyCode==Enum.KeyCode.World1
        or keyCode==Enum.KeyCode.Unknown then return "BACKQUOTE" end
    if U.wallsIsMenuKey(keyCode) then
        local ok,glyph=pcall(function()
            return UserInputService:GetStringForKeyCode(keyCode)
        end)
        if ok and (glyph=="`" or glyph=="~" or glyph=="¬") then
            return "BACKQUOTE"
        end
    end
    return tostring(keyCode)
end
function U.wallsResetMenuHolds()
    table.clear(menuHeldGroups)
    hub.runtime.menuKeyHeld=false
end
local function menuHeldSummary()
    local any=false
    for _,held in pairs(menuHeldGroups) do
        if held then any=true break end
    end
    hub.runtime.menuKeyHeld=any
end
function U.wallsMenuKeyDown(keyCode)
    if hub.runtime.menuRebindActive or not U.wallsIsMenuKey(keyCode) then return end
    local group=U.wallsMenuGroup(keyCode)
    local t=now()
    if menuHeldGroups[group] then
        -- In rare cases the game consumes InputEnded. A second genuine press
        -- may recover after 0.6 s; never toggle from duplicate same-frame calls.
        if t-(menuPressedAt[group] or t)<0.6 then return end
        local ok,physicallyDown=pcall(function()
            return UserInputService:IsKeyDown(keyCode)
        end)
        if ok and physicallyDown
            and t-(menuPressedAt[group] or t)<1.4 then return end
    end
    menuHeldGroups[group]=true
    menuPressedAt[group]=t
    menuHeldSummary()
    hub.runtime.menuHeldAt=t
    hub.runtime.lastMenuKey=tostring(keyCode)
    hub.runtime.lastMenuGroup=group
    hub.runtime.lastMenuFallback=nil
    toggleMenu()
end
function U.wallsMenuKeyUp(keyCode,allowFallback)
    if not U.wallsIsMenuKey(keyCode) then return end
    local t=now()
    local group=U.wallsMenuGroup(keyCode)
    local hadBegin=menuHeldGroups[group]==true
    if hadBegin then
        menuHeldGroups[group]=nil
        menuHeldSummary()
        menuReleasedAt[group]=t
        hub.runtime.lastMenuKeyUpCode=tostring(keyCode)
        hub.runtime.lastMenuKeyUpAt=t
        return
    end
    -- Prevent duplicate alias release events (CAS + InputEnded + polling)
    -- from immediately reopening a menu that was just closed.
    if t-(menuReleasedAt[group] or -math.huge)<0.24 then return end
    menuReleasedAt[group]=t
    hub.runtime.lastMenuKeyUpAt=t
    hub.runtime.lastMenuKeyUpCode=tostring(keyCode)
    if allowFallback~=false and not hub.runtime.menuRebindActive
        and not UserInputService:GetFocusedTextBox()
        and t-(hub.runtime.lastMenuToggleAt or -math.huge)>0.28 then
        hub.runtime.lastMenuFallback="RELEASE"
        toggleMenu()
    end
end
connect(UserInputService.WindowFocusReleased,U.wallsResetMenuHolds)
-- Menu and ore shortcuts are mutually exclusive. An E press only arms the
-- toggle; it can complete on release if no game interaction used that press.
function U.wallsHotkeyIntent(keyCode,gameProcessed,textFocused,interacting)
    if textFocused then return nil end
    if U.wallsIsMenuKey(keyCode) then
        return "MENU"
    end
    if keyCode==Enum.KeyCode.E and not gameProcessed and not interacting then
        return "ORE"
    end
    return nil
end
-- Bind both conventional keys and a separately saved physical code.
-- This makes the UK key above Tab reliable even if Roblox reports Caret,
-- Quote, Hash or a World code instead of Backquote on that keyboard.
hub._menuHotkeyAction="VexedWallsMenuTilde"
function U.bindMenuHotkeys()
    local keys={Enum.KeyCode.Backquote,Enum.KeyCode.Tilde,
        Enum.KeyCode.World0,Enum.KeyCode.World1,Enum.KeyCode.RightShift,
        Enum.KeyCode.RightControl}
    local okCode,code=pcall(function()
        return Enum.KeyCode[cfg.input.menuKeyCode]
    end)
    if okCode and code and code~=Enum.KeyCode.Unknown and not table.find(keys,code) then
        keys[#keys+1]=code
    end
    local ok=pcall(function()
        ContextActionService:UnbindAction(hub._menuHotkeyAction)
        ContextActionService:BindActionAtPriority(
            hub._menuHotkeyAction,
            function(_,state,input)
                if not input or input.UserInputType~=Enum.UserInputType.Keyboard
                    or hub.runtime.menuRebindActive
                    or not U.wallsIsMenuKey(input.KeyCode) then
                    return Enum.ContextActionResult.Pass
                end
                if state==Enum.UserInputState.End or state==Enum.UserInputState.Cancel then
                    U.wallsMenuKeyUp(input.KeyCode,state~=Enum.UserInputState.Cancel)
                    return Enum.ContextActionResult.Pass
                end
                if state==Enum.UserInputState.Begin
                    and not UserInputService:GetFocusedTextBox() then
                    U.wallsMenuKeyDown(input.KeyCode)
                    return Enum.ContextActionResult.Sink
                end
                return Enum.ContextActionResult.Pass
            end,false,5000,table.unpack(keys)
        )
    end)
    hub.runtime.menuBindOk=ok
    return ok
end
U.bindMenuHotkeys()
-- Poll real keyboard state as a safety net for both permanent shortcuts.
-- Uses per-key-family state so CAS/InputBegan/poll don't double-toggle.
do
    local pollAt=0
    local heldPhysical={}
    local keys={Enum.KeyCode.Backquote,Enum.KeyCode.Tilde,
        Enum.KeyCode.World0,Enum.KeyCode.World1,
        Enum.KeyCode.RightControl,Enum.KeyCode.RightShift}
    connect(RunService.Heartbeat,function()
        if not hub.active then return end
        local t=now()
        if t<pollAt then return end
        pollAt=t+0.04
        local current={}
        for _,code in ipairs(keys) do
            local ok,down=pcall(function()
                return UserInputService:IsKeyDown(code)
            end)
            if ok and down then
                local group=U.wallsMenuGroup(code)
                if not current[group] then current[group]=code end
            end
        end
        for group,code in pairs(current) do
            if not heldPhysical[group] then
                heldPhysical[group]=code
                if not hub.runtime.menuRebindActive
                    and not UserInputService:GetFocusedTextBox() then
                    hub.runtime.lastMenuFallback="PHYSICAL"
                    U.wallsMenuKeyDown(code)
                end
            end
        end
        for group,code in pairs(heldPhysical) do
            if not current[group] then
                heldPhysical[group]=nil
                U.wallsMenuKeyUp(code)
            end
        end
    end)
end
local lastOreHotkeyAt=-math.huge
local oreEPressAt=nil
local oreEArmed=false
connect(UserInputService.InputBegan,function(input,gp)
    if input.UserInputType==Enum.UserInputType.Keyboard then
        hub.runtime.lastKeyboardKey=input.KeyCode.Name
        hub.runtime.lastKeyboardProcessed=gp==true
        local okGlyph,glyph=pcall(function()
            return UserInputService:GetStringForKeyCode(input.KeyCode)
        end)
        hub.runtime.lastKeyboardGlyph=okGlyph and tostring(glyph) or ""
        if input.KeyCode==Enum.KeyCode.RightControl
            or input.KeyCode==Enum.KeyCode.Unknown
            or input.KeyCode==Enum.KeyCode.Backquote
            or input.KeyCode==Enum.KeyCode.Tilde
            or input.KeyCode==Enum.KeyCode.World0
            or input.KeyCode==Enum.KeyCode.World1
            or hub.runtime.lastKeyboardGlyph=="`"
            or hub.runtime.lastKeyboardGlyph=="¬"
            or hub.runtime.lastKeyboardGlyph=="~" then
            hub.runtime.lastMenuCandidate=tostring(input.KeyCode)
            hub.runtime.lastMenuCandidateGlyph=hub.runtime.lastKeyboardGlyph
            hub.runtime.lastMenuCandidateProcessed=gp==true
        end
    end
    if hub.runtime.menuRebindActive and
        input.UserInputType==Enum.UserInputType.Keyboard then
        local keyName=input.KeyCode.Name
        if keyName=="Escape" then
            hub.runtime.menuRebindActive=false
            hub._menuBindButton.Text="BIND MENU KEY"
            announce("BIND CANCELLED")
        elseif keyName=="E" or keyName=="Z"
            or keyName=="LeftAlt" or keyName=="RightControl"
            or keyName=="RightAlt" then
            hub.runtime.menuRebindActive=false
            hub._menuBindButton.Text="BIND MENU KEY"
            announce("KEY RESERVED - BIND CANCELLED")
        else
            cfg.input.menuKeyCode=keyName
            hub.runtime.menuRebindActive=false
            hub.runtime.menuKeyHeld=true
            hub.runtime.menuHeldAt=now()
            hub._menuBindButton.Text="BIND MENU KEY"
            hub._menuBindLabel.Text="MENU: "..keyName.." / Right Ctrl / Shift"
            U.bindMenuHotkeys()
            announce("MENU KEY SAVED: "..keyName)
            saveSettings()
        end
        return
    end
    local isOreKey=input.KeyCode==Enum.KeyCode.E
    -- Unknown is a valid explicit UK keyboard binding, but mouse inputs also
    -- have KeyCode.Unknown. Never let a mouse click open or close the menu.
    local intent=input.UserInputType==Enum.UserInputType.Keyboard
        and U.wallsHotkeyIntent(input.KeyCode,gp,
            UserInputService:GetFocusedTextBox()~=nil,
            isOreKey and U.oreInteractionActive() or false) or nil
    if intent=="MENU" then
        U.wallsMenuKeyDown(input.KeyCode)
        return
    end
    if isOreKey then
        oreEPressAt=now()
        oreEArmed=intent=="ORE"
        return
    end
    if gp then return end
    if input.KeyCode==Enum.KeyCode.Z then
        local value=not (cfg.visuals.worldESP~=false)
        setWorldESP(value)
        for _,row in ipairs(rows) do refreshRow(row) end
        announce("World ESP "..(value and "ON" or "OFF"))
        saveSettings()
    elseif input.UserInputType==Enum.UserInputType.MouseButton2 and cfg.menuVisible then
        cameraHold=true UserInputService.MouseIconEnabled=false UserInputService.MouseBehavior=Enum.MouseBehavior.LockCenter
    end
end)
connect(UserInputService.InputEnded,function(input,gp)
    if input.UserInputType==Enum.UserInputType.Keyboard
        and U.wallsIsMenuKey(input.KeyCode) then
        U.wallsMenuKeyUp(input.KeyCode)
        return
    end
    if input.KeyCode==Enum.KeyCode.E then
        local duration=oreEPressAt and (now()-oreEPressAt) or math.huge
        local armed=oreEArmed
        oreEPressAt=nil
        oreEArmed=false
        if U.oreTapShouldToggle(armed,duration,
            UserInputService:GetFocusedTextBox()~=nil
                or U.oreInteractionActive(),gp)
            and now()-lastOreHotkeyAt>=0.18 then
            lastOreHotkeyAt=now()
            setOreEnabled(not cfg.visuals.ores)
        end
        return
    end
    if input.UserInputType==Enum.UserInputType.MouseButton2 then
        -- Release the menu/free-look cursor ownership even if the menu was
        -- closed while RMB was held; never leave LockCenter stranded.
        cameraHold=false
        applyCursor()
        -- Native camera input can reclaim the state on the same frame.
        task.defer(function()
            if hub.active and not cfg.menuVisible and not freecamActive
                and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
                applyCursor()
            end
        end)
    end
end)
local nextStatusAt=0
local lastStatusText=""
connect(RunService.RenderStepped,function()
    if cfg.menuVisible and not cameraHold then
        applyCursor()
    elseif not cfg.menuVisible and not freecamActive
        and UserInputService.MouseIconEnabled
        and UserInputService.MouseBehavior==Enum.MouseBehavior.LockCenter
        and not UserInputService:GetFocusedTextBox() then
        -- Repair only the abnormal visible-and-centred pointer combination.
        -- Do not disturb hidden native first-person or scoped mouse lock.
        applyCursor()
    end
    local t=now()
    if t<nextStatusAt then return end
    nextStatusAt=t+0.18
    local value
    if hub.saveState=="ERROR" then
        saveLabel.Text="SAVE ERROR"
        saveLabel.TextColor3=C.danger or Color3.fromRGB(255,110,110)
    elseif hub.saveState=="UNAVAILABLE" then
        saveLabel.Text="NO SAVE"
        saveLabel.TextColor3=C.dim
    elseif hub.saveState=="SESSION" then
        saveLabel.Text="SECTION SAVE"
        saveLabel.TextColor3=C.dim
    elseif hub.saveState=="SAVED" and t-hub.lastSaveAt<1.8 then
        saveLabel.Text="SAVED"
        saveLabel.TextColor3=C.on
    else
        saveLabel.Text="AUTO-SAVE"
        saveLabel.TextColor3=C.dim
    end
    if t<toastUntil then
        value=toastText
    else
        local diag=hub.aimDiagnostics or {}
        local aimState=cfg.combat.aimAssist and tostring(hub.aimState or diag.reason or "IDLE") or "OFF"
        local world=cfg.visuals.worldESP~=false and "WORLD ON" or "WORLD OFF"
        if cfg.visuals.ores then world=world.."  •  ORES ON" end
        local tracking=hub.aimState=="LOCK" or hub.aimState=="PULL" or hub.aimState=="HOLD"
        local targetName=tracking and tostring(hub.aimTargetName or "target") or "-"
        local weapon=tostring(diag.weapon or "UNKNOWN")
        value=string.format("AIM %s  •  %s  •  %s  •  %s",aimState,weapon,world,targetName)
    end
    if mountStateLabel and cfg.menuVisible and cfg.page=="Utility" then
        mountStateLabel.Text="WOLF  •  "..passiveWolfMountStatus()
        local clipState=U.noclipStatus()
        noclipStateLabel.Text=not clipState.enabled and "NOCLIP  •  DISABLED"
            or (clipState.active and "NOCLIP  •  ACTIVE - RELEASE ALTGR TO RESTORE"
                or "NOCLIP  •  READY - HOLD ALTGR")
        local perf=hub.performance
        local fps=math.floor(1000/math.max(perf.avgFrameMs,1)+0.5)
        utilityStatus.Text=string.format("PERFORMANCE  •  %d FPS avg  •  %d frame spikes",
            fps,perf.spikes)
        utilityEsp.Text=string.format("ESP  •  %d missing  •  %d fixed  •  %d budget denials",
            hub.espReconcile.missing,hub.espReconcile.repaired,
            hub.highlightStats.denied)
        terrainStatus.Text="TERRAIN/STREAMING  •  "..hub.streamingGuard.mode
    end
    if aimHudFrame and aimHudText and aimHudDot then
        local diag=hub.aimDiagnostics or {}
        local held=aimRmbHeld or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
        local committing=hub.aimReleaseCommit==true
        local uiPaused=mouseOwnedByGameUi()
        local mode=tostring(cfg.combat.targetMode or "Smart")
        local target=tostring(hub.aimTargetName or "TARGET"):upper()
        local idleWeapon,idleProfile,idleUtility
        if not held and not committing and not uiPaused and not freecamActive and not cfg.menuVisible then
            idleUtility=heldNonRangedUseObject()
            if not idleUtility then
                idleWeapon=equippedAimObject()
                if idleWeapon then
                    idleProfile=weaponProfile(idleWeapon)
                    if idleProfile.firearm or idleProfile.projectile then
                        hub.runtime.lastVerifiedRangedWeapon={
                            object=idleWeapon,character=LocalPlayer.Character,seenAt=now()
                        }
                    end
                end
            end
        end
        local learned=diag.projectile and learnedProfileFor(lastAimWeapon,diag.weaponKind) or nil
        local pointMode
        if diag.firearm then
            pointMode="DIRECT HEAD"
        elseif diag.projectile then
            local samples=learned and tonumber(learned.samples) or 0
            local gravitySamples=learned and tonumber(learned.gravitySamples) or 0
            local measured=diag.gravityMeasured==true and samples>=2 and gravitySamples>=2
            if diag.weaponKind=="spear" then
                pointMode=diag.spearNativeGuide and "NATIVE SPEAR GUIDE"
                    or (measured and "SPEAR ARC LEARNED" or "SPEAR ARC LEARNING")
            else
                pointMode=measured and "CALIBRATED INTERCEPT" or "HEAD-ANCHORED INTERCEPT"
            end
        else
            pointMode=tostring(hub.aimPart or "HEAD"):upper()
        end
        local hudValue
        local hudColour
        if committing and (hub.aimState=="LOCK" or hub.aimState=="PULL") then
            hudValue="RELEASE  •  "..target.."  •  "..pointMode
            hudColour=Color3.fromRGB(189,126,255)
        elseif not held then
            if not hub.capability.aimInput then
                hudValue="AIM INPUT UNAVAILABLE"
                hudColour=Color3.fromRGB(255,113,126)
            elseif idleUtility then
                hudValue="AIM PAUSED  •  ITEM USE SAFE"
                hudColour=Color3.fromRGB(167,157,196)
            elseif idleWeapon then
                hudValue="READY  •  "..weaponDisplayName(idleWeapon,idleProfile).."  •  RMB TO LOCK"
                hudColour=Color3.fromRGB(105,169,255)
            else
                hudValue="READY  •  EQUIP RANGED WEAPON  •  "..mode:upper()
                hudColour=Color3.fromRGB(105,169,255)
            end
        elseif hub.aimState=="HOLD" then
            hudValue="HOLD  •  "..target.."  •  OCCLUDED"
            hudColour=Color3.fromRGB(167,157,196)
        elseif hub.aimState=="LOCK" then
            hudValue=(diag.mountedThirdPerson and "MOUNT LOCK" or "LOCK").."  •  "..target.."  •  "..pointMode
            hudColour=Color3.fromRGB(83,216,151)
        elseif hub.aimState=="PULL" then
            hudValue=(diag.mountedThirdPerson and "MOUNT TRACK" or "TRACK").."  •  "..target.."  •  "..pointMode
            hudColour=Color3.fromRGB(255,199,92)
        else
            hudValue="SEARCH  •  "..mode:upper().."  •  "..tostring(diag.reason or "NO TARGET"):upper()
            hudColour=Color3.fromRGB(255,113,126)
        end
        aimHudFrame.Visible=cfg.combat.aimAssist and not cfg.menuVisible and not freecamActive and not uiPaused
        aimHudText.Text=hudValue
        aimHudDot.BackgroundColor3=hudColour
    end
    if value~=lastStatusText then status.Text=value lastStatusText=value end
end)
setMenu(cfg.menuVisible)
hub.health.gui=gui.Parent~=nil
hub.health.input=true
end
buildUi()
hub.health.camera=true

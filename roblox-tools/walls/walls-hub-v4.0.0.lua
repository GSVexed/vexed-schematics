-- VEXED Walls Hub v4.0.0
-- Clean rebuild: reliable ESP, compact UI, passive awareness and Left-Alt free view.
-- No game remote firing, no in-game decompilation, no anti-cheat bypass.

if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 10771328092 then
    warn("[VEXED WALLS] Wrong experience")
    return
end

local ENV=(getgenv and getgenv()) or _G
if ENV.VEXED_WALLS_HUB and type(ENV.VEXED_WALLS_HUB.Unload)=="function" then
    pcall(ENV.VEXED_WALLS_HUB.Unload)
end

local Players=game:GetService("Players")
local RunService=game:GetService("RunService")
local UIS=game:GetService("UserInputService")
local CAS=game:GetService("ContextActionService")
local Workspace=game:GetService("Workspace")
local CollectionService=game:GetService("CollectionService")
local HttpService=game:GetService("HttpService")
local StarterGui=game:GetService("StarterGui")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local CoreGui=game:GetService("CoreGui")

local LP=Players.LocalPlayer
if not LP then return end
local PG=LP:WaitForChild("PlayerGui")

local VERSION="4.0.0"
local CURSOR_BIND="VEXED_WALLS_CURSOR_V4"
local FREE_BIND="VEXED_WALLS_FREEVIEW_V4"
local FREE_MOVE_BIND="VEXED_WALLS_FREEVIEW_MOVE_V4"
local SETTINGS_DIR="VexedWalls"
local SETTINGS_FILE=SETTINGS_DIR.."/hub-v4-settings.json"

local DEFAULTS={
    PlayerESP=true,
    PlayerTags=true,
    PlayerDistance=true,
    PlayerHealth=false,
    PlayerMaxDistance=5000,
    PlayerTagDistance=1400,

    WorldESP=true,
    WorldTags=true,
    WorldOutlines=true,
    WorldDistance=3000,
    SmartDeclutter=true,
    OtherSleepingBagsOnly=true,

    Categories={
        SleepingBags=true,
        Hostiles=true,
        AirDrops=true,
        Loot=false,
        Resources=false,
        Vehicles=false,
        Structures=false,
        Projectiles=false,
    },

    Alerts=true,
    ShuffleWarnings=true,
    RaidWarnings=true,
    SurvivalWarnings=true,

    FOVOverride=false,
    FOV=100,

    WindowX=28,
    WindowY=-205,
    LastTab="ESP",
}

local function clone(v)
    if type(v)~="table" then return v end
    local t={}
    for k,x in pairs(v) do t[k]=clone(x) end
    return t
end

local function merge(dst,src)
    if type(dst)~="table" or type(src)~="table" then return dst end
    for k,v in pairs(src) do
        if type(v)=="table" and type(dst[k])=="table" then
            merge(dst[k],v)
        elseif dst[k]~=nil and type(v)==type(dst[k]) then
            dst[k]=v
        end
    end
    return dst
end

local function envFn(name)
    local v=ENV[name]
    if type(v)=="function" then return v end
    local ok,g=pcall(function() return _G[name] end)
    if ok and type(g)=="function" then return g end
    return nil
end

local function loadSettings()
    local out=clone(DEFAULTS)
    local readfile,isfile=envFn("readfile"),envFn("isfile")
    if readfile and isfile then
        local ok,exists=pcall(isfile,SETTINGS_FILE)
        if ok and exists then
            local ok2,raw=pcall(readfile,SETTINGS_FILE)
            if ok2 and type(raw)=="string" then
                local ok3,data=pcall(HttpService.JSONDecode,HttpService,raw)
                if ok3 and type(data)=="table" then merge(out,data) end
            end
        end
    end
    return out
end

local Settings=loadSettings()

local function saveSettings()
    local writefile=envFn("writefile")
    if not writefile then return end
    local makefolder=envFn("makefolder")
    if makefolder then pcall(makefolder,SETTINGS_DIR) end
    local ok,raw=pcall(HttpService.JSONEncode,HttpService,Settings)
    if ok then pcall(writefile,SETTINGS_FILE,raw) end
end

local S={
    Version=VERSION,
    Running=true,
    MenuOpen=false,
    FreeView=false,
    Connections={},
    PlayerEntries={},
    PlayerPending={},
    FriendCache={},
    FactionCache={},
    WorldEntries={},
    WorldSeen=setmetatable({}, {__mode="k"}),
    ScanGeneration=0,
    Counts={},
    Rendered={players=0,world=0,tags=0},
    AlertCooldowns={},
    ShuffleMarks={},
    Settings=Settings,
}
ENV.VEXED_WALLS_HUB=S

local P={
    bg=Color3.fromRGB(16,19,23),
    panel=Color3.fromRGB(23,27,32),
    panel2=Color3.fromRGB(29,34,40),
    panel3=Color3.fromRGB(37,43,50),
    text=Color3.fromRGB(236,240,242),
    muted=Color3.fromRGB(148,160,168),
    line=Color3.fromRGB(65,75,84),
    accent=Color3.fromRGB(111,194,255),
    on=Color3.fromRGB(145,227,173),
    off=Color3.fromRGB(170,178,184),
    enemy=Color3.fromRGB(255,92,92),
    friend=Color3.fromRGB(92,211,164),
    faction=Color3.fromRGB(83,190,255),
}

local CAT={
    SleepingBags={label="Sleeping Bags",color=Color3.fromRGB(255,105,126),priority=120,tag=2600,outline=4000,cap=12},
    Hostiles={label="Hostiles",color=Color3.fromRGB(244,86,75),priority=105,tag=1200,outline=2200,cap=16},
    AirDrops={label="Air Drops",color=Color3.fromRGB(255,226,104),priority=115,tag=6000,outline=6000,cap=4},
    Loot={label="Loot / Safes",color=Color3.fromRGB(255,201,83),priority=70,tag=650,outline=950,cap=10},
    Resources={label="Resources",color=Color3.fromRGB(105,194,255),priority=72,tag=1000,outline=1500,cap=12},
    Vehicles={label="Vehicles",color=Color3.fromRGB(92,212,229),priority=75,tag=1200,outline=1800,cap=8},
    Structures={label="Structures",color=Color3.fromRGB(191,163,255),priority=40,tag=450,outline=750,cap=6},
    Projectiles={label="Projectiles",color=Color3.fromRGB(255,156,72),priority=80,tag=220,outline=350,cap=8},
}

local function connect(sig,fn)
    if not sig then return nil end
    local ok,c=pcall(function() return sig:Connect(fn) end)
    if ok and c then table.insert(S.Connections,c) return c end
end

local function lower(v) return string.lower(tostring(v or "")) end
local function clean(v,n)
    local z=tostring(v or ""):gsub("[%c\r\n\t]"," ")
    n=n or 42
    if #z>n then z=z:sub(1,n) end
    return z
end

local function notify(text,key,cooldown)
    if not Settings.Alerts then return end
    local now=os.clock()
    key=key or text
    cooldown=cooldown or 4
    if (S.AlertCooldowns[key] or 0)>now then return end
    S.AlertCooldowns[key]=now+cooldown
    pcall(function()
        StarterGui:SetCore("SendNotification",{Title="VEXED Walls",Text=text,Duration=3})
    end)
end

local function uiParent()
    local gethui=envFn("gethui")
    if gethui then
        local ok,p=pcall(gethui)
        if ok and p then return p end
    end
    local ok=pcall(function()
        local f=Instance.new("Folder")
        f.Parent=CoreGui
        f:Destroy()
    end)
    return ok and CoreGui or PG
end
local UI_PARENT=uiParent()

local function corner(o,r)
    local c=Instance.new("UICorner")
    c.CornerRadius=UDim.new(0,r or 8)
    c.Parent=o
end

local function stroke(o,tr)
    local x=Instance.new("UIStroke")
    x.Thickness=1
    x.Transparency=tr or .65
    x.Color=P.line
    x.Parent=o
end

local function rootPart(o)
    if not o then return nil end
    if o:IsA("BasePart") then return o end
    if o:IsA("Model") then
        return o.PrimaryPart or o:FindFirstChild("HumanoidRootPart")
            or o:FindFirstChild("UpperTorso") or o:FindFirstChild("Torso")
            or o:FindFirstChildWhichIsA("BasePart",true)
    end
    return o:FindFirstChildWhichIsA("BasePart",true)
end

local function localRoot()
    return LP.Character and rootPart(LP.Character)
end

local function distanceTo(o)
    local a,b=localRoot(),rootPart(o)
    if not a or not b then return math.huge end
    return (a.Position-b.Position).Magnitude
end

-- Player ESP -----------------------------------------------------------------

local function charParts(char)
    if not char or not char.Parent then return nil end
    local hum=char:FindFirstChildOfClass("Humanoid") or char:FindFirstChildWhichIsA("Humanoid",true)
    local root=rootPart(char)
    local head=char:FindFirstChild("Head") or root
    if not hum or not root or not head then return nil end
    return hum,root,head
end

local function factionToken(p)
    if not p then return nil end
    local now=os.clock()
    local cached=S.FactionCache[p]
    if cached and now-cached.t<1.5 then return cached.v end
    local function scan(o)
        if not o then return nil end
        local ok,attrs=pcall(o.GetAttributes,o)
        if not ok then return nil end
        for k,v in pairs(attrs) do
            local lk=lower(k)
            if lk:find("faction",1,true) or lk:find("townid",1,true) or lk=="town" then
                if type(v)=="string" or type(v)=="number" then
                    local q=tostring(v)
                    if q~="" and q~="0" then return q end
                end
            end
        end
    end
    local v=scan(p) or scan(p.Character)
    S.FactionCache[p]={t=now,v=v}
    return v
end

local function relationColour(p)
    local a,b=factionToken(LP),factionToken(p)
    if a and b and a==b then return P.faction end
    if S.FriendCache[p] then return P.friend end
    if p.Team and LP.Team and p.Team==LP.Team then return P.faction end
    return P.enemy
end

local function removePlayer(p)
    local e=S.PlayerEntries[p]
    if not e then return end
    S.PlayerEntries[p]=nil
    if e.H then pcall(e.H.Destroy,e.H) end
    if e.Tag then pcall(e.Tag.Destroy,e.Tag) end
end

local function friendCheck(p)
    if S.FriendCache[p]~=nil then return end
    S.FriendCache[p]=false
    task.spawn(function()
        local ok,v=pcall(function() return LP:IsFriendsWith(p.UserId) end)
        if ok then S.FriendCache[p]=v==true end
    end)
end

local function makePlayer(p)
    if not S.Running or p==LP or not p.Parent or not p.Character then return end
    local hum,root,head=charParts(p.Character)
    if not hum then return end
    friendCheck(p)

    local e=S.PlayerEntries[p]
    if e and e.Char==p.Character and e.H and e.H.Parent and e.Tag and e.Tag.Parent then
        e.Hum,e.Root,e.Head=hum,root,head
        return
    end
    removePlayer(p)

    local h=Instance.new("Highlight")
    h.Name="VexedPlayerESP"
    h.Adornee=p.Character
    h.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop
    h.FillTransparency=1
    h.OutlineTransparency=0
    h.Parent=p.Character

    local tag=Instance.new("BillboardGui")
    tag.Name="VexedPlayerTag"
    tag.Adornee=head
    tag.AlwaysOnTop=true
    tag.MaxDistance=10000
    tag.Size=UDim2.fromOffset(210,22)
    tag.StudsOffset=Vector3.new(0,2.7,0)
    tag.Parent=head

    local text=Instance.new("TextLabel")
    text.BackgroundTransparency=1
    text.Size=UDim2.fromScale(1,1)
    text.Font=Enum.Font.GothamSemibold
    text.TextSize=11
    text.TextStrokeTransparency=.45
    text.TextStrokeColor3=Color3.new()
    text.Parent=tag

    S.PlayerEntries[p]={Char=p.Character,Hum=hum,Root=root,Head=head,H=h,Tag=tag,Text=text}
end

local function schedulePlayer(p)
    if p==LP or S.PlayerPending[p] then return end
    S.PlayerPending[p]=true
    task.spawn(function()
        for _=1,35 do
            if not S.Running or not p.Parent then break end
            makePlayer(p)
            if S.PlayerEntries[p] then break end
            task.wait(.18)
        end
        S.PlayerPending[p]=nil
    end)
end

local function updatePlayers()
    local me=localRoot()
    local rendered=0
    for _,p in ipairs(Players:GetPlayers()) do
        if p~=LP then
            local e=S.PlayerEntries[p]
            if not e or e.Char~=p.Character or not e.H or not e.H.Parent then schedulePlayer(p) end
        end
    end

    for p,e in pairs(S.PlayerEntries) do
        if not p.Parent or not e.Char or not e.Char.Parent then
            removePlayer(p)
        else
            local hum,root,head=charParts(e.Char)
            if not hum then
                removePlayer(p)
                schedulePlayer(p)
            else
                e.Hum,e.Root,e.Head=hum,root,head
                e.H.Adornee=e.Char
                e.Tag.Adornee=head
                local d=me and (me.Position-root.Position).Magnitude or math.huge
                local visible=Settings.PlayerESP and d<=Settings.PlayerMaxDistance
                local tagOn=visible and Settings.PlayerTags and d<=Settings.PlayerTagDistance
                local c=relationColour(p)

                e.H.Enabled=visible
                e.H.OutlineColor=c
                e.H.FillTransparency=1
                e.H.OutlineTransparency=visible and math.clamp(.05+(d/Settings.PlayerMaxDistance)*.32,.05,.37) or 1
                e.Tag.Enabled=tagOn

                if visible then rendered=rendered+1 end
                if tagOn then
                    e.Text.TextColor3=c
                    local pieces={p.DisplayName~=p.Name and (p.DisplayName.." @"..p.Name) or p.Name}
                    if Settings.PlayerDistance then pieces[#pieces+1]=string.format("%.0f",d) end
                    if Settings.PlayerHealth then pieces[#pieces+1]=string.format("%.0fHP",hum.Health) end
                    e.Text.Text=table.concat(pieces," · ")
                end
            end
        end
    end
    S.Rendered.players=rendered
end

-- World ESP ------------------------------------------------------------------

local resourceTokens={
    {"tungsten","TUNGSTEN"},{"titanium","TITANIUM"},{"froststone","FROSTSTONE"},
    {"sunstone","SUNSTONE"},{"emberite","EMBERITE"},{"sulfur","SULFUR"},
    {"gold","GOLD"},{"bogiron","BOG IRON"},{"copper","COPPER"},{"coal","COAL"},{"metal","METAL"},
}
local hostileTokens={"zombie","raider","chief","foreman","colossus","lamplighter","bosun","lookout"}

local function objectSignature(o)
    local bits={}
    local cur=o
    for _=1,4 do
        if not cur or cur==Workspace then break end
        bits[#bits+1]=lower(cur.Name)
        local ok,attrs=pcall(cur.GetAttributes,cur)
        if ok then
            for k,v in pairs(attrs) do
                local lk=lower(k)
                if lk:find("type",1,true) or lk:find("item",1,true) or lk:find("kind",1,true)
                    or lk:find("species",1,true) or lk:find("prefab",1,true)
                    or lk:find("deploy",1,true) or lk:find("owner",1,true) then
                    bits[#bits+1]=lower(v)
                end
            end
        end
        local ok2,tags=pcall(CollectionService.GetTags,CollectionService,cur)
        if ok2 then for _,tag in ipairs(tags) do bits[#bits+1]=lower(tag) end end
        cur=cur.Parent
    end

    if o:IsA("Model") then
        local n=0
        for _,child in ipairs(o:GetChildren()) do
            if n>=12 then break end
            if child:IsA("StringValue") or child:IsA("IntValue") or child:IsA("NumberValue") then
                bits[#bits+1]=lower(child.Name)
                bits[#bits+1]=lower(child.Value)
                n=n+1
            end
        end
    end
    return table.concat(bits," ")
end

local function hasToken(sig,list)
    for _,t in ipairs(list) do
        if sig:find(t,1,true) then return true end
    end
    return false
end

local function categoryFor(o)
    if not o or not o.Parent or not o:IsDescendantOf(Workspace) then return nil end
    local sig=objectSignature(o)
    local name=lower(o.Name)
    local parent=o.Parent and lower(o.Parent.Name) or ""

    if sig:find("sleepingbag",1,true) or sig:find("sleeping bag",1,true)
        or sig:find("bedroll",1,true) then
        return "SleepingBags","SLEEPING BAG"
    end

    if hasToken(sig,hostileTokens) then
        return "Hostiles",clean(o.Name:upper(),24)
    end

    if sig:find("airdrop",1,true) or sig:find("air drop",1,true)
        or sig:find("supplydrop",1,true) or sig:find("parachute",1,true)
        or (name=="chute" and parent:find("air",1,true))
        or (name=="beacon" and parent:find("air",1,true)) then
        return "AirDrops","AIR DROP"
    end

    if sig:find("lootbag",1,true) or sig:find("loot bag",1,true)
        or sig:find("supplycrate",1,true) or sig:find("supply crate",1,true)
        or sig:find("groundloot",1,true) or sig:find("safemilitary",1,true)
        or (name:find("crate",1,true) and not name:find("decorate",1,true)) then
        return "Loot",sig:find("safe",1,true) and "SAFE" or "LOOT"
    end

    for _,pair in ipairs(resourceTokens) do
        if sig:find(pair[1],1,true)
            and (sig:find("node",1,true) or sig:find("ore",1,true) or sig:find("deposit",1,true)) then
            return "Resources",pair[2]
        end
    end

    if sig:find("vehicle",1,true) or sig:find("truck",1,true)
        or sig:find("boat",1,true) or sig:find("buggy",1,true) then
        return "Vehicles","VEHICLE"
    end

    if sig:find("projectile",1,true) or sig:find("crossbowbolt",1,true)
        or (name:find("arrow",1,true) and o:IsA("BasePart")) then
        return "Projectiles","PROJECTILE"
    end

    if name:find("wall",1,true) or name:find("fence",1,true) or name:find("buildpiece",1,true) then
        return "Structures","STRUCTURE"
    end

    return nil
end

local function renderTarget(o)
    if o:IsA("Model") and rootPart(o) then return o end
    if o:IsA("BasePart") then
        local m=o:FindFirstAncestorOfClass("Model")
        if m and m:IsDescendantOf(Workspace) and rootPart(m) then return m end
        return o
    end
    local m=o:FindFirstAncestorOfClass("Model")
    if m and m:IsDescendantOf(Workspace) and rootPart(m) then return m end
    return nil
end

local function ownerInfo(o)
    local cur=o
    for _=1,4 do
        if not cur or cur==Workspace then break end
        local ok,attrs=pcall(cur.GetAttributes,cur)
        if ok then
            for _,k in ipairs({"OwnerName","Owner","PlacedBy","PlayerName","Username"}) do
                local v=attrs[k]
                if v~=nil and tostring(v)~="" then return clean(v,22),nil end
            end
            for _,k in ipairs({"OwnerUserId","OwnerId","UserId","PlacedByUserId"}) do
                local id=tonumber(attrs[k])
                if id and id>0 then
                    local p=Players:GetPlayerByUserId(id)
                    return p and p.Name or ("uid "..math.floor(id)),id
                end
            end
        end
        cur=cur.Parent
    end
    return nil,nil
end

local function ownBag(e)
    if e.Category~="SleepingBags" or not Settings.OtherSleepingBagsOnly then return false end
    if e.OwnerId==LP.UserId then return true end
    local n=lower(e.OwnerName)
    return n~="" and (n==lower(LP.Name) or n==lower(LP.DisplayName))
end

local function removeWorld(target)
    local e=S.WorldEntries[target]
    if not e then return end
    S.WorldEntries[target]=nil
    if e.H then pcall(e.H.Destroy,e.H) end
    if e.Tag then pcall(e.Tag.Destroy,e.Tag) end
end

local function addWorld(source,category,label)
    if not Settings.Categories[category] then return end
    local target=renderTarget(source)
    if not target or not target.Parent then return end
    local part=rootPart(target)
    if not part then return end

    local old=S.WorldEntries[target]
    if old then
        if old.Category==category then return end
        removeWorld(target)
    end

    local cfg=CAT[category]
    local h=Instance.new("Highlight")
    h.Name="VexedWorldESP"
    h.Adornee=target
    h.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop
    h.FillTransparency=1
    h.OutlineTransparency=1
    h.OutlineColor=cfg.color
    h.Enabled=false
    h.Parent=target

    local tag=Instance.new("BillboardGui")
    tag.Name="VexedWorldTag"
    tag.Adornee=part
    tag.AlwaysOnTop=true
    tag.MaxDistance=10000
    tag.Size=UDim2.fromOffset(185,20)
    tag.StudsOffset=Vector3.new(0,2.35,0)
    tag.Enabled=false
    tag.Parent=part

    local text=Instance.new("TextLabel")
    text.BackgroundTransparency=1
    text.Size=UDim2.fromScale(1,1)
    text.Font=Enum.Font.GothamSemibold
    text.TextSize=10
    text.TextStrokeTransparency=.48
    text.TextStrokeColor3=Color3.new()
    text.TextColor3=cfg.color
    text.Parent=tag

    S.WorldEntries[target]={
        Target=target,Part=part,Category=category,Label=label or cfg.label,
        H=h,Tag=tag,Text=text,OwnerName=nil,OwnerId=nil,LastOwner=0,
    }
end

local function inspectWorld(o)
    if not o or S.WorldSeen[o] then return end
    S.WorldSeen[o]=true
    local cat,label=categoryFor(o)
    if cat and Settings.Categories[cat] then addWorld(o,cat,label) end
end

local function scanWorld()
    S.ScanGeneration=S.ScanGeneration+1
    local gen=S.ScanGeneration
    S.WorldSeen=setmetatable({}, {__mode="k"})
    task.spawn(function()
        local list=Workspace:GetDescendants()
        for i,o in ipairs(list) do
            if not S.Running or gen~=S.ScanGeneration then return end
            inspectWorld(o)
            if i%250==0 then task.wait() end
        end
    end)
end

local function clearWorldCategory(category)
    local doomed={}
    for target,e in pairs(S.WorldEntries) do
        if e.Category==category then doomed[#doomed+1]=target end
    end
    for _,target in ipairs(doomed) do removeWorld(target) end
end

local function screenPoint(part)
    local cam=Workspace.CurrentCamera
    if not cam or not part then return nil end
    local v,on=cam:WorldToViewportPoint(part.Position)
    if not on or v.Z<=0 then return nil end
    return Vector2.new(v.X,v.Y)
end

local function updateWorld()
    local now=os.clock()
    local list={}
    local counts={}
    for target,e in pairs(S.WorldEntries) do
        if not target.Parent or not e.Part or not e.Part.Parent then
            removeWorld(target)
        else
            if e.Category=="SleepingBags" and now-e.LastOwner>2 then
                e.LastOwner=now
                e.OwnerName,e.OwnerId=ownerInfo(target)
            end
            local cfg=CAT[e.Category]
            local d=distanceTo(target)
            local enabled=Settings.WorldESP and Settings.Categories[e.Category]
                and d<=math.min(Settings.WorldDistance,cfg.outline)
                and not ownBag(e)
            e.Distance=d
            e.H.Enabled=false
            e.H.OutlineTransparency=1
            e.Tag.Enabled=false
            if enabled then
                counts[e.Category]=(counts[e.Category] or 0)+1
                list[#list+1]=e
            end
        end
    end
    S.Counts=counts

    table.sort(list,function(a,b)
        local pa,pb=CAT[a.Category].priority,CAT[b.Category].priority
        if pa~=pb then return pa>pb end
        return a.Distance<b.Distance
    end)

    local rendered,tags=0,0
    local perCat={}
    local occupied={}
    for _,e in ipairs(list) do
        local cfg=CAT[e.Category]
        local used=perCat[e.Category] or 0
        if Settings.WorldOutlines and rendered<28 then
            e.H.Enabled=true
            e.H.OutlineTransparency=math.clamp(.04+(e.Distance/math.max(cfg.outline,1))*.35,.04,.42)
            rendered=rendered+1
        end

        local point=screenPoint(e.Part)
        local free=true
        if Settings.SmartDeclutter and point then
            local radius=(e.Category=="SleepingBags" or e.Category=="AirDrops") and 42 or 64
            for _,p in ipairs(occupied) do
                if (point-p).Magnitude<radius then free=false break end
            end
        end

        if Settings.WorldTags and tags<32 and used<cfg.cap and e.Distance<=math.min(Settings.WorldDistance,cfg.tag) and free then
            e.Tag.Enabled=true
            tags=tags+1
            perCat[e.Category]=used+1
            if point then occupied[#occupied+1]=point end
            local label=e.Label
            if e.OwnerName then label=label.." · "..e.OwnerName end
            e.Text.Text=string.format("%s · %.0f",label,e.Distance)
            e.Text.TextTransparency=math.clamp((e.Distance/cfg.tag)*.35,0,.35)
        end
    end
    S.Rendered.world=rendered
    S.Rendered.tags=tags
end

-- Native status ---------------------------------------------------------------

local function findPath(root,names)
    local x=root
    for _,n in ipairs(names) do
        if not x then return nil end
        x=x:FindFirstChild(n)
    end
    return x
end

local nativeShuffle
local function shuffleText()
    if not nativeShuffle or not nativeShuffle.Parent then
        nativeShuffle=nil
        local hud=PG:FindFirstChild("Hud")
        if hud then
            for _,o in ipairs(hud:GetDescendants()) do
                if o:IsA("TextLabel") and type(o.Text)=="string" and o.Text:match("^SHUFFLE%s+%d+:%d+") then
                    nativeShuffle=o
                    break
                end
            end
        end
    end
    return nativeShuffle and nativeShuffle.Text or "SHUFFLE --:--"
end

local function vital(name)
    local hud=PG:FindFirstChild("Hud")
    if not hud then return "--" end
    local x=findPath(hud,{"Root","HudRoot","Safe","Vitals","Vitals",name,"Value"})
    return x and x:IsA("TextLabel") and x.Text or "--"
end

local function shuffleSeconds(text)
    local m,s=tostring(text):match("SHUFFLE%s+(%d+):(%d+)")
    return m and (tonumber(m)*60+tonumber(s)) or nil
end

-- UI --------------------------------------------------------------------------

local gui=Instance.new("ScreenGui")
gui.Name="VexedWallsHubV4"
gui.ResetOnSpawn=false
gui.DisplayOrder=1600
gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
gui.Parent=UI_PARENT

local blocker=Instance.new("TextButton")
blocker.BackgroundTransparency=1
blocker.Text=""
blocker.Size=UDim2.fromScale(1,1)
blocker.Active=true
blocker.Modal=true
blocker.Visible=false
blocker.ZIndex=1
blocker.Parent=gui

local main=Instance.new("Frame")
main.Size=UDim2.fromOffset(390,410)
main.Position=UDim2.new(0,Settings.WindowX,.5,Settings.WindowY)
main.BackgroundColor3=P.bg
main.BorderSizePixel=0
main.Visible=false
main.Active=true
main.ZIndex=10
main.Parent=gui
corner(main,11)
stroke(main,.52)

local header=Instance.new("Frame")
header.BackgroundTransparency=1
header.Position=UDim2.fromOffset(14,10)
header.Size=UDim2.new(1,-28,0,43)
header.ZIndex=11
header.Parent=main

local title=Instance.new("TextLabel")
title.BackgroundTransparency=1
title.Size=UDim2.new(1,-32,0,22)
title.Font=Enum.Font.GothamBold
title.TextSize=14
title.TextColor3=P.text
title.TextXAlignment=Enum.TextXAlignment.Left
title.Text="VEXED · WALLS  v"..VERSION
title.ZIndex=12
title.Parent=header

local hint=Instance.new("TextLabel")
hint.BackgroundTransparency=1
hint.Position=UDim2.fromOffset(0,22)
hint.Size=UDim2.new(1,-32,0,17)
hint.Font=Enum.Font.Gotham
hint.TextSize=9
hint.TextColor3=P.muted
hint.TextXAlignment=Enum.TextXAlignment.Left
hint.Text="Backquote / Right Shift · menu    Z · world ESP    Left Alt · free view"
hint.ZIndex=12
hint.Parent=header

local close=Instance.new("TextButton")
close.BackgroundTransparency=1
close.Size=UDim2.fromOffset(28,28)
close.Position=UDim2.new(1,-28,0,0)
close.Font=Enum.Font.GothamBold
close.TextSize=17
close.TextColor3=P.muted
close.Text="×"
close.ZIndex=13
close.Parent=header

local tabsBar=Instance.new("Frame")
tabsBar.BackgroundTransparency=1
tabsBar.Position=UDim2.fromOffset(12,60)
tabsBar.Size=UDim2.new(1,-24,0,34)
tabsBar.ZIndex=11
tabsBar.Parent=main

local tabsList=Instance.new("UIListLayout")
tabsList.FillDirection=Enum.FillDirection.Horizontal
tabsList.HorizontalAlignment=Enum.HorizontalAlignment.Left
tabsList.Padding=UDim.new(0,6)
tabsList.Parent=tabsBar

local body=Instance.new("Frame")
body.BackgroundColor3=P.panel
body.BorderSizePixel=0
body.Position=UDim2.fromOffset(12,100)
body.Size=UDim2.new(1,-24,1,-112)
body.ZIndex=11
body.Parent=main
corner(body,9)

local pages={}
local tabButtons={}
local activeTab=nil

local function page(name)
    local b=Instance.new("TextButton")
    b.Size=UDim2.fromOffset(88,32)
    b.BackgroundColor3=P.panel
    b.BorderSizePixel=0
    b.Font=Enum.Font.GothamMedium
    b.TextSize=10
    b.TextColor3=P.muted
    b.Text=name
    b.ZIndex=12
    b.Parent=tabsBar
    corner(b,7)

    local p=Instance.new("ScrollingFrame")
    p.Name=name
    p.BackgroundTransparency=1
    p.BorderSizePixel=0
    p.Size=UDim2.fromScale(1,1)
    p.ScrollBarThickness=3
    p.ScrollBarImageColor3=P.line
    p.AutomaticCanvasSize=Enum.AutomaticSize.Y
    p.CanvasSize=UDim2.new()
    p.Visible=false
    p.ZIndex=12
    p.Parent=body

    local pad=Instance.new("UIPadding")
    pad.PaddingLeft=UDim.new(0,10)
    pad.PaddingRight=UDim.new(0,10)
    pad.PaddingTop=UDim.new(0,10)
    pad.PaddingBottom=UDim.new(0,10)
    pad.Parent=p

    local list=Instance.new("UIListLayout")
    list.Padding=UDim.new(0,6)
    list.Parent=p

    pages[name]=p
    tabButtons[name]=b
    return p,b
end

local ESP=page("ESP")
local Camera=page("Camera")
local Status=page("Status")

local function selectTab(name)
    if not pages[name] then name="ESP" end
    activeTab=name
    Settings.LastTab=name
    for n,p in pairs(pages) do
        p.Visible=n==name
        local b=tabButtons[n]
        b.BackgroundColor3=n==name and P.panel3 or P.panel
        b.TextColor3=n==name and P.text or P.muted
    end
    saveSettings()
end

for n,b in pairs(tabButtons) do connect(b.MouseButton1Click,function() selectTab(n) end) end

local function section(parent,text)
    local x=Instance.new("TextLabel")
    x.BackgroundTransparency=1
    x.Size=UDim2.new(1,0,0,18)
    x.Font=Enum.Font.GothamBold
    x.TextSize=10
    x.TextColor3=P.muted
    x.TextXAlignment=Enum.TextXAlignment.Left
    x.Text=string.upper(text)
    x.ZIndex=13
    x.Parent=parent
    return x
end

local function row(parent,h)
    local x=Instance.new("Frame")
    x.Size=UDim2.new(1,0,0,h or 34)
    x.BackgroundColor3=P.panel2
    x.BorderSizePixel=0
    x.ZIndex=13
    x.Parent=parent
    corner(x,7)
    return x
end

local function toggle(parent,label,get,set,onChange)
    local r=row(parent,34)
    local l=Instance.new("TextLabel")
    l.BackgroundTransparency=1
    l.Position=UDim2.fromOffset(10,0)
    l.Size=UDim2.new(1,-70,1,0)
    l.Font=Enum.Font.GothamMedium
    l.TextSize=10
    l.TextColor3=P.text
    l.TextXAlignment=Enum.TextXAlignment.Left
    l.Text=label
    l.ZIndex=14
    l.Parent=r

    local b=Instance.new("TextButton")
    b.Size=UDim2.fromOffset(48,22)
    b.Position=UDim2.new(1,-56,.5,-11)
    b.BackgroundColor3=P.panel3
    b.BorderSizePixel=0
    b.Font=Enum.Font.GothamBold
    b.TextSize=9
    b.ZIndex=14
    b.Parent=r
    corner(b,5)

    local function paint()
        local on=get()
        b.Text=on and "ON" or "OFF"
        b.TextColor3=on and P.on or P.off
    end
    connect(b.MouseButton1Click,function()
        set(not get())
        paint()
        saveSettings()
        if onChange then onChange() end
    end)
    paint()
    return paint
end

local function step(parent,label,get,set,delta,minv,maxv)
    local r=row(parent,34)
    local l=Instance.new("TextLabel")
    l.BackgroundTransparency=1
    l.Position=UDim2.fromOffset(10,0)
    l.Size=UDim2.new(1,-118,1,0)
    l.Font=Enum.Font.GothamMedium
    l.TextSize=10
    l.TextColor3=P.text
    l.TextXAlignment=Enum.TextXAlignment.Left
    l.Text=label
    l.ZIndex=14
    l.Parent=r

    local minus=Instance.new("TextButton")
    minus.Size=UDim2.fromOffset(28,22)
    minus.Position=UDim2.new(1,-104,.5,-11)
    minus.BackgroundColor3=P.panel3
    minus.BorderSizePixel=0
    minus.Font=Enum.Font.GothamBold
    minus.TextSize=12
    minus.TextColor3=P.text
    minus.Text="−"
    minus.ZIndex=14
    minus.Parent=r
    corner(minus,5)

    local val=Instance.new("TextLabel")
    val.BackgroundTransparency=1
    val.Size=UDim2.fromOffset(40,22)
    val.Position=UDim2.new(1,-74,.5,-11)
    val.Font=Enum.Font.GothamBold
    val.TextSize=9
    val.TextColor3=P.accent
    val.ZIndex=14
    val.Parent=r

    local plus=minus:Clone()
    plus.Position=UDim2.new(1,-32,.5,-11)
    plus.Text="+"
    plus.Parent=r

    local function paint() val.Text=tostring(math.floor(get())) end
    connect(minus.MouseButton1Click,function() set(math.max(minv,get()-delta));paint();saveSettings() end)
    connect(plus.MouseButton1Click,function() set(math.min(maxv,get()+delta));paint();saveSettings() end)
    paint()
end

local function action(parent,label,fn)
    local b=Instance.new("TextButton")
    b.Size=UDim2.new(1,0,0,34)
    b.BackgroundColor3=P.panel2
    b.BorderSizePixel=0
    b.Font=Enum.Font.GothamMedium
    b.TextSize=10
    b.TextColor3=P.text
    b.Text=label
    b.ZIndex=13
    b.Parent=parent
    corner(b,7)
    connect(b.MouseButton1Click,fn)
    return b
end

section(ESP,"Players")
toggle(ESP,"Player ESP",function() return Settings.PlayerESP end,function(v) Settings.PlayerESP=v end)
toggle(ESP,"Name tags",function() return Settings.PlayerTags end,function(v) Settings.PlayerTags=v end)
toggle(ESP,"Show health",function() return Settings.PlayerHealth end,function(v) Settings.PlayerHealth=v end)
step(ESP,"Player tag distance",function() return Settings.PlayerTagDistance end,function(v) Settings.PlayerTagDistance=v end,250,250,5000)

section(ESP,"World")
local paintWorld=toggle(ESP,"World ESP  [Z]",function() return Settings.WorldESP end,function(v) Settings.WorldESP=v end)
toggle(ESP,"Smart declutter",function() return Settings.SmartDeclutter end,function(v) Settings.SmartDeclutter=v end)
step(ESP,"World distance",function() return Settings.WorldDistance end,function(v) Settings.WorldDistance=v end,250,500,6000)

local catHeader=row(ESP,34)
local catTitle=Instance.new("TextLabel")
catTitle.BackgroundTransparency=1
catTitle.Position=UDim2.fromOffset(10,0)
catTitle.Size=UDim2.new(1,-44,1,0)
catTitle.Font=Enum.Font.GothamMedium
catTitle.TextSize=10
catTitle.TextColor3=P.text
catTitle.TextXAlignment=Enum.TextXAlignment.Left
catTitle.Text="Categories"
catTitle.ZIndex=14
catTitle.Parent=catHeader

local catArrow=Instance.new("TextButton")
catArrow.BackgroundTransparency=1
catArrow.Size=UDim2.fromOffset(34,28)
catArrow.Position=UDim2.new(1,-38,.5,-14)
catArrow.Font=Enum.Font.GothamBold
catArrow.TextSize=12
catArrow.TextColor3=P.muted
catArrow.Text="▼"
catArrow.ZIndex=14
catArrow.Parent=catHeader

local catBox=Instance.new("Frame")
catBox.Size=UDim2.new(1,0,0,0)
catBox.BackgroundTransparency=1
catBox.ClipsDescendants=true
catBox.ZIndex=13
catBox.Parent=ESP
local catList=Instance.new("UIListLayout")
catList.Padding=UDim.new(0,4)
catList.Parent=catBox

local catPaint={}
local catOpen=false
local catOrder={"SleepingBags","Hostiles","AirDrops","Loot","Resources","Vehicles","Structures","Projectiles"}

local function setCats(open)
    catOpen=open==true
    catBox.Size=UDim2.new(1,0,0,catOpen and (#catOrder*30+(#catOrder-1)*4) or 0)
    catArrow.Text=catOpen and "▲" or "▼"
end
connect(catArrow.MouseButton1Click,function() setCats(not catOpen) end)
connect(catHeader.InputBegan,function(i)
    if i.UserInputType==Enum.UserInputType.MouseButton1 then setCats(not catOpen) end
end)

for _,cat in ipairs(catOrder) do
    local cfg=CAT[cat]
    local r=row(catBox,30)
    r.BackgroundColor3=P.panel3
    local l=Instance.new("TextLabel")
    l.BackgroundTransparency=1
    l.Position=UDim2.fromOffset(9,0)
    l.Size=UDim2.new(1,-64,1,0)
    l.Font=Enum.Font.Gotham
    l.TextSize=9
    l.TextColor3=cfg.color
    l.TextXAlignment=Enum.TextXAlignment.Left
    l.Text=cfg.label
    l.ZIndex=15
    l.Parent=r

    local b=Instance.new("TextButton")
    b.Size=UDim2.fromOffset(44,20)
    b.Position=UDim2.new(1,-51,.5,-10)
    b.BackgroundColor3=P.panel2
    b.BorderSizePixel=0
    b.Font=Enum.Font.GothamBold
    b.TextSize=8
    b.ZIndex=15
    b.Parent=r
    corner(b,5)

    local function paint()
        local on=Settings.Categories[cat]
        b.Text=on and "ON" or "OFF"
        b.TextColor3=on and cfg.color or P.off
    end
    connect(b.MouseButton1Click,function()
        Settings.Categories[cat]=not Settings.Categories[cat]
        paint()
        if not Settings.Categories[cat] then clearWorldCategory(cat) end
        saveSettings()
        scanWorld()
    end)
    catPaint[cat]=paint
    paint()
end

toggle(ESP,"Hide my Sleeping Bag",function() return Settings.OtherSleepingBagsOnly end,function(v) Settings.OtherSleepingBagsOnly=v end)

local function preset(name)
    local presets={
        Clean={SleepingBags=true,Hostiles=true,AirDrops=true,Loot=false,Resources=false,Vehicles=false,Structures=false,Projectiles=false},
        Explore={SleepingBags=true,Hostiles=true,AirDrops=true,Loot=true,Resources=true,Vehicles=true,Structures=false,Projectiles=false},
        Raid={SleepingBags=true,Hostiles=true,AirDrops=false,Loot=false,Resources=false,Vehicles=true,Structures=true,Projectiles=false},
    }
    local p=presets[name]
    if not p then return end
    for cat,on in pairs(p) do
        Settings.Categories[cat]=on
        if not on then clearWorldCategory(cat) end
    end
    for _,paint in pairs(catPaint) do paint() end
    saveSettings()
    scanWorld()
    notify(name.." preset applied","preset-"..name,1)
end

action(ESP,"Preset · Clean",function() preset("Clean") end)
action(ESP,"Preset · Explore",function() preset("Explore") end)
action(ESP,"Repair / rescan ESP",function()
    for _,p in ipairs(Players:GetPlayers()) do if p~=LP then schedulePlayer(p) end end
    scanWorld()
    notify("ESP rescanned","rescan",1)
end)

section(Camera,"Free View")
local freeState=row(Camera,46)
local freeText=Instance.new("TextLabel")
freeText.BackgroundTransparency=1
freeText.Position=UDim2.fromOffset(10,0)
freeText.Size=UDim2.new(1,-20,1,0)
freeText.Font=Enum.Font.GothamMedium
freeText.TextSize=10
freeText.TextColor3=P.text
freeText.TextXAlignment=Enum.TextXAlignment.Left
freeText.TextWrapped=true
freeText.Text="Left Alt tap · Free View OFF"
freeText.ZIndex=14
freeText.Parent=freeState

section(Camera,"Camera")
toggle(Camera,"FOV override",function() return Settings.FOVOverride end,function(v) Settings.FOVOverride=v end)
step(Camera,"FOV",function() return Settings.FOV end,function(v) Settings.FOV=v end,5,60,120)

section(Camera,"Controls")
local camHelp=row(Camera,70)
local camHelpText=Instance.new("TextLabel")
camHelpText.BackgroundTransparency=1
camHelpText.Position=UDim2.fromOffset(10,4)
camHelpText.Size=UDim2.new(1,-20,1,-8)
camHelpText.Font=Enum.Font.Gotham
camHelpText.TextSize=9
camHelpText.TextColor3=P.muted
camHelpText.TextXAlignment=Enum.TextXAlignment.Left
camHelpText.TextYAlignment=Enum.TextYAlignment.Top
camHelpText.Text="Free View: mouse look · WASD move · Q/E down/up · Shift faster\nAlt + click remains available for inventory splitting."
camHelpText.ZIndex=14
camHelpText.Parent=camHelp

section(Status,"Game")
local gameState=row(Status,70)
local gameText=Instance.new("TextLabel")
gameText.BackgroundTransparency=1
gameText.Position=UDim2.fromOffset(10,4)
gameText.Size=UDim2.new(1,-20,1,-8)
gameText.Font=Enum.Font.GothamMedium
gameText.TextSize=10
gameText.TextColor3=P.text
gameText.TextXAlignment=Enum.TextXAlignment.Left
gameText.TextYAlignment=Enum.TextYAlignment.Top
gameText.TextWrapped=true
gameText.Text="Loading..."
gameText.ZIndex=14
gameText.Parent=gameState

local espState=row(Status,70)
local espText=Instance.new("TextLabel")
espText.BackgroundTransparency=1
espText.Position=UDim2.fromOffset(10,4)
espText.Size=UDim2.new(1,-20,1,-8)
espText.Font=Enum.Font.Gotham
espText.TextSize=9
espText.TextColor3=P.muted
espText.TextXAlignment=Enum.TextXAlignment.Left
espText.TextYAlignment=Enum.TextYAlignment.Top
espText.TextWrapped=true
espText.Text="ESP loading..."
espText.ZIndex=14
espText.Parent=espState

section(Status,"Alerts")
toggle(Status,"Notifications",function() return Settings.Alerts end,function(v) Settings.Alerts=v end)
toggle(Status,"Raid / intruder",function() return Settings.RaidWarnings end,function(v) Settings.RaidWarnings=v end)
toggle(Status,"Shuffle warnings",function() return Settings.ShuffleWarnings end,function(v) Settings.ShuffleWarnings=v end)
toggle(Status,"Survival warnings",function() return Settings.SurvivalWarnings end,function(v) Settings.SurvivalWarnings=v end)

-- Drag ------------------------------------------------------------------------

do
    local dragging=false
    local startMouse,startPos
    connect(header.InputBegan,function(i)
        if i.UserInputType==Enum.UserInputType.MouseButton1 then
            dragging=true
            startMouse=i.Position
            startPos=main.Position
        end
    end)
    connect(UIS.InputChanged,function(i)
        if dragging and i.UserInputType==Enum.UserInputType.MouseMovement then
            local d=i.Position-startMouse
            main.Position=UDim2.new(startPos.X.Scale,startPos.X.Offset+d.X,startPos.Y.Scale,startPos.Y.Offset+d.Y)
        end
    end)
    connect(UIS.InputEnded,function(i)
        if i.UserInputType==Enum.UserInputType.MouseButton1 then
            if dragging then
                Settings.WindowX=main.Position.X.Offset
                Settings.WindowY=main.Position.Y.Offset
                saveSettings()
            end
            dragging=false
        end
    end)
end

-- Menu / cursor ----------------------------------------------------------------

local restoreMouseBehavior=UIS.MouseBehavior
local restoreMouseIcon=UIS.MouseIconEnabled

local function applyMenuCursor()
    if S.MenuOpen then
        UIS.MouseIconEnabled=true
        UIS.MouseBehavior=Enum.MouseBehavior.Default
    elseif S.FreeView then
        UIS.MouseIconEnabled=false
        UIS.MouseBehavior=Enum.MouseBehavior.LockCenter
    end
end

local function setMenu(open)
    open=open==true
    if open and not S.MenuOpen then
        restoreMouseBehavior=UIS.MouseBehavior
        restoreMouseIcon=UIS.MouseIconEnabled
    end
    S.MenuOpen=open
    main.Visible=open
    blocker.Visible=open
    if open then
        UIS.MouseIconEnabled=true
        UIS.MouseBehavior=Enum.MouseBehavior.Default
    elseif S.FreeView then
        UIS.MouseIconEnabled=false
        UIS.MouseBehavior=Enum.MouseBehavior.LockCenter
    else
        UIS.MouseIconEnabled=restoreMouseIcon
        UIS.MouseBehavior=restoreMouseBehavior
    end
end

pcall(function() RunService:UnbindFromRenderStep(CURSOR_BIND) end)
RunService:BindToRenderStep(CURSOR_BIND,Enum.RenderPriority.Input.Value+20,applyMenuCursor)
connect(close.MouseButton1Click,function() setMenu(false) end)

-- Free View -------------------------------------------------------------------

local free={
    camera=nil,
    oldType=nil,
    oldSubject=nil,
    oldCFrame=nil,
    pos=nil,
    yaw=0,
    pitch=0,
    keys={},
    shift=false,
}

local function freeMoveAction(_,state,input)
    local on=state==Enum.UserInputState.Begin
    local off=state==Enum.UserInputState.End or state==Enum.UserInputState.Cancel
    if input.KeyCode==Enum.KeyCode.LeftShift or input.KeyCode==Enum.KeyCode.RightShift then
        if on then free.shift=true elseif off then free.shift=false end
    else
        if on then free.keys[input.KeyCode]=true elseif off then free.keys[input.KeyCode]=nil end
    end
    return Enum.ContextActionResult.Sink
end

local function stopFreeView()
    if not S.FreeView then return end
    S.FreeView=false
    pcall(function() RunService:UnbindFromRenderStep(FREE_BIND) end)
    pcall(function() CAS:UnbindAction(FREE_MOVE_BIND) end)

    local cam=Workspace.CurrentCamera
    if cam then
        cam.CameraType=free.oldType or Enum.CameraType.Custom
        cam.CameraSubject=free.oldSubject
        if free.oldCFrame then cam.CFrame=free.oldCFrame end
    end
    free.keys={}
    free.shift=false
    freeText.Text="Left Alt tap · Free View OFF"

    if S.MenuOpen then
        UIS.MouseIconEnabled=true
        UIS.MouseBehavior=Enum.MouseBehavior.Default
    else
        UIS.MouseIconEnabled=restoreMouseIcon
        UIS.MouseBehavior=restoreMouseBehavior
    end
end

local function startFreeView()
    if S.FreeView then return end
    local cam=Workspace.CurrentCamera
    if not cam then return end

    S.FreeView=true
    free.camera=cam
    free.oldType=cam.CameraType
    free.oldSubject=cam.CameraSubject
    free.oldCFrame=cam.CFrame
    free.pos=cam.CFrame.Position

    local look=cam.CFrame.LookVector
    free.pitch=math.asin(math.clamp(look.Y,-1,1))
    free.yaw=math.atan2(-look.X,-look.Z)

    cam.CameraType=Enum.CameraType.Scriptable
    freeText.Text="Left Alt tap · Free View ON"

    CAS:BindActionAtPriority(
        FREE_MOVE_BIND,
        freeMoveAction,
        false,
        3000,
        Enum.KeyCode.W,Enum.KeyCode.A,Enum.KeyCode.S,Enum.KeyCode.D,
        Enum.KeyCode.Q,Enum.KeyCode.E,
        Enum.KeyCode.Space,Enum.KeyCode.LeftControl,
        Enum.KeyCode.LeftShift
    )

    pcall(function() RunService:UnbindFromRenderStep(FREE_BIND) end)
    RunService:BindToRenderStep(FREE_BIND,Enum.RenderPriority.Camera.Value+10,function(dt)
        if not S.Running or not S.FreeView then return end
        local camera=Workspace.CurrentCamera
        if not camera then return end

        if S.MenuOpen then
            camera.CFrame=CFrame.new(free.pos)*CFrame.Angles(0,free.yaw,0)*CFrame.Angles(free.pitch,0,0)
            return
        end

        UIS.MouseIconEnabled=false
        UIS.MouseBehavior=Enum.MouseBehavior.LockCenter

        local rot=CFrame.Angles(0,free.yaw,0)*CFrame.Angles(free.pitch,0,0)
        local forward=rot.LookVector
        local right=rot.RightVector
        local up=Vector3.new(0,1,0)
        local move=Vector3.zero
        if free.keys[Enum.KeyCode.W] then move=move+forward end
        if free.keys[Enum.KeyCode.S] then move=move-forward end
        if free.keys[Enum.KeyCode.D] then move=move+right end
        if free.keys[Enum.KeyCode.A] then move=move-right end
        if free.keys[Enum.KeyCode.E] or free.keys[Enum.KeyCode.Space] then move=move+up end
        if free.keys[Enum.KeyCode.Q] or free.keys[Enum.KeyCode.LeftControl] then move=move-up end

        if move.Magnitude>0 then
            local speed=free.shift and 90 or 35
            free.pos=free.pos+move.Unit*speed*dt
        end
        camera.CFrame=CFrame.new(free.pos)*rot
    end)
end

local function toggleFreeView()
    if S.FreeView then stopFreeView() else startFreeView() end
end

connect(UIS.InputChanged,function(i)
    if S.FreeView and not S.MenuOpen and i.UserInputType==Enum.UserInputType.MouseMovement then
        local d=i.Delta
        free.yaw=free.yaw-d.X*.0025
        free.pitch=math.clamp(free.pitch-d.Y*.0025,-1.45,1.45)
    end
end)

-- A clean Left-Alt tap toggles free view.
-- Alt+click / Alt+another key is treated as an inventory/app chord and never toggles.
local altDown=false
local altUsed=false
local altStarted=0

connect(UIS.InputBegan,function(i,processed)
    local key=i.KeyCode
    if key==Enum.KeyCode.LeftAlt then
        if UIS:GetFocusedTextBox() or S.MenuOpen then return end
        altDown=true
        altUsed=false
        altStarted=os.clock()
        return
    end

    if altDown then
        if i.UserInputType==Enum.UserInputType.MouseButton1
            or i.UserInputType==Enum.UserInputType.MouseButton2
            or i.UserInputType==Enum.UserInputType.MouseButton3
            or key~=Enum.KeyCode.Unknown then
            altUsed=true
        end
    end

    if UIS:GetFocusedTextBox() then return end
    if key==Enum.KeyCode.RightShift or key==Enum.KeyCode.Backquote then
        setMenu(not S.MenuOpen)
        return
    end
    if key==Enum.KeyCode.RightControl then
        setMenu(true)
        return
    end
    if not processed and key==Enum.KeyCode.Z then
        Settings.WorldESP=not Settings.WorldESP
        paintWorld()
        saveSettings()
        notify("World ESP "..(Settings.WorldESP and "ON" or "OFF"),"world-toggle",1)
    end
end)

connect(UIS.InputEnded,function(i)
    if i.KeyCode==Enum.KeyCode.LeftAlt and altDown then
        local cleanTap=not altUsed and (os.clock()-altStarted)<=0.45
        altDown=false
        altUsed=false
        if cleanTap and not S.MenuOpen and not UIS:GetFocusedTextBox() then
            toggleFreeView()
        end
    end
end)

-- Passive alerts ---------------------------------------------------------------

local function findRemote(name)
    for _,o in ipairs(ReplicatedStorage:GetDescendants()) do
        if o.Name==name and (o:IsA("RemoteEvent") or o:IsA("UnreliableRemoteEvent")) then return o end
    end
end

local function hook(name,fn)
    local r=findRemote(name)
    if r then connect(r.OnClientEvent,function(...) if S.Running then fn(...) end end) end
end

hook("RaidAlert",function() if Settings.RaidWarnings then notify("Raid alert","raid",6) end end)
hook("IntruderAlert",function() if Settings.RaidWarnings then notify("Intruder alert","intruder",5) end end)
hook("PieceCollapse",function() if Settings.RaidWarnings then notify("Structure collapse","collapse",4) end end)
hook("NeighbourBoom",function() if Settings.RaidWarnings then notify("Nearby raid / explosion","boom",5) end end)

-- Runtime ---------------------------------------------------------------------

connect(Workspace.DescendantAdded,function(o)
    task.defer(function()
        if S.Running then
            S.WorldSeen[o]=nil
            inspectWorld(o)
        end
    end)
end)

connect(Workspace.DescendantRemoving,function(o)
    if S.WorldEntries[o] then removeWorld(o) end
end)

local function bindPlayer(p)
    if p==LP then return end
    connect(p.CharacterAdded,function() schedulePlayer(p) end)
    connect(p.CharacterRemoving,function() removePlayer(p) end)
    schedulePlayer(p)
end

connect(Players.PlayerAdded,bindPlayer)
connect(Players.PlayerRemoving,function(p)
    removePlayer(p)
    S.PlayerPending[p]=nil
    S.FriendCache[p]=nil
    S.FactionCache[p]=nil
end)
for _,p in ipairs(Players:GetPlayers()) do bindPlayer(p) end

task.spawn(scanWorld)

local initialFov=Workspace.CurrentCamera and Workspace.CurrentCamera.FieldOfView or 100
local fovForced=false
local pAcc,wAcc,sAcc,rAcc=0,0,0,0
local fpsT,fpsN,fps=0,0,0

connect(RunService.Heartbeat,function(dt)
    if not S.Running then return end
    pAcc=pAcc+dt
    wAcc=wAcc+dt
    sAcc=sAcc+dt
    rAcc=rAcc+dt
    fpsT=fpsT+dt
    fpsN=fpsN+1
    if fpsT>=1 then
        fps=fpsN/math.max(fpsT,.001)
        fpsT,fpsN=0,0
    end

    local cam=Workspace.CurrentCamera
    if cam and Settings.FOVOverride then
        cam.FieldOfView=Settings.FOV
        fovForced=true
    elseif cam and fovForced then
        cam.FieldOfView=initialFov
        fovForced=false
    end

    if pAcc>=.18 then pAcc=0 updatePlayers() end
    if wAcc>=.28 then wAcc=0 updateWorld() end

    if rAcc>=12 then
        rAcc=0
        if Settings.WorldESP and next(S.WorldEntries)==nil then scanWorld() end
    end

    if sAcc>=.5 then
        sAcc=0
        local shuffle=shuffleText()
        local hp,food,air=vital("hp"),vital("hunger"),vital("oxygen")
        gameText.Text=shuffle.."\nHP "..hp.."   FOOD "..food.."   AIR "..air
        local tracked=0
        for _ in pairs(S.WorldEntries) do tracked=tracked+1 end
        espText.Text=string.format(
            "ESP: %d player outlines · %d world outlines · %d tags\nDetected world objects: %d · FPS %.0f",
            S.Rendered.players,S.Rendered.world,S.Rendered.tags,tracked,fps
        )

        if Settings.SurvivalWarnings then
            local f=tonumber(tostring(food):match("[-%d%.]+"))
            local a=tonumber(tostring(air):match("[-%d%.]+"))
            if f and f<=25 then notify("Low food: "..math.floor(f),"low-food",15) end
            if a and a<=25 then notify("Low air: "..math.floor(a),"low-air",10) end
        end

        if Settings.ShuffleWarnings then
            local left=shuffleSeconds(shuffle)
            for _,mark in ipairs({600,300,60,30}) do
                if left and left<=mark and left>mark-2 and not S.ShuffleMarks[mark] then
                    S.ShuffleMarks[mark]=true
                    local label=mark>=60 and (math.floor(mark/60).."m") or (mark.."s")
                    notify("Shuffle in "..label,"shuffle-"..mark,8)
                end
            end
            if left and left>610 then S.ShuffleMarks={} end
        end
    end
end)

selectTab(Settings.LastTab or "ESP")

function S.Unload()
    if not S.Running then return end
    S.Running=false
    saveSettings()
    stopFreeView()
    pcall(function() RunService:UnbindFromRenderStep(CURSOR_BIND) end)
    pcall(function() RunService:UnbindFromRenderStep(FREE_BIND) end)
    pcall(function() CAS:UnbindAction(FREE_MOVE_BIND) end)

    for _,c in ipairs(S.Connections) do pcall(c.Disconnect,c) end
    S.Connections={}

    local ps={}
    for p in pairs(S.PlayerEntries) do ps[#ps+1]=p end
    for _,p in ipairs(ps) do removePlayer(p) end

    local ws={}
    for t in pairs(S.WorldEntries) do ws[#ws+1]=t end
    for _,t in ipairs(ws) do removeWorld(t) end

    if gui then pcall(gui.Destroy,gui) end
    pcall(function()
        UIS.MouseIconEnabled=restoreMouseIcon
        UIS.MouseBehavior=restoreMouseBehavior
        local cam=Workspace.CurrentCamera
        if cam and fovForced then cam.FieldOfView=initialFov end
    end)

    if ENV.VEXED_WALLS_HUB==S then ENV.VEXED_WALLS_HUB=nil end
end

pcall(function()
    StarterGui:SetCore("SendNotification",{
        Title="VEXED Walls v"..VERSION,
        Text="Loaded · ` / Right Shift menu · Z world ESP · Left Alt free view",
        Duration=4
    })
end)

print("[VEXED WALLS] v"..VERSION.." loaded")
return S

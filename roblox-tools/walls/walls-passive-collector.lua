-- VEXED / Walls passive collector
-- Universe: 10771328092 (Walls by Hook Inc)
-- Purpose: bounded client-visible state collection only.
-- No decompile, getgc, debug APIs, remote interception, simulated input, or anti-cheat bypassing.

if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 10771328092 then
    warn("[VEXED WALLS] Wrong experience; collector not started.")
    return
end

local VERSION = "1.1.0"
local env = type(getgenv) == "function" and getgenv() or _G
local old = env.VEXED_WALLS_COLLECTOR
if type(old) == "table" and old.running and type(old.stop) == "function" then
    pcall(old.stop, false)
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local StarterPlayer = game:GetService("StarterPlayer")
local StarterGui = game:GetService("StarterGui")
local Teams = game:GetService("Teams")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
if not player then return end

local state = {
    version = VERSION,
    running = true,
    startedUnix = os.time(),
    startedClock = os.clock(),
    placeId = game.PlaceId,
    universeId = game.GameId,
    jobId = game.JobId,
    events = {},
    droppedEvents = 0,
    snapshots = {},
    inventory = {},
    tags = {},
    connections = {},
    lastUI = {},
    lastState = {},
    savePath = nil,
}

env.VEXED_WALLS_COLLECTOR = state

local MAX_EVENTS = 12000
local MAX_TEXT = 120
local function clip(v, n)
    local s = tostring(v or "")
    n = n or MAX_TEXT
    if #s > n then return s:sub(1, n) end
    return s
end

local function simple(v)
    local t = typeof(v)
    if t == "nil" or t == "boolean" or t == "number" then return v end
    if t == "string" then return clip(v, 240) end
    if t == "Vector3" then return {x=v.X,y=v.Y,z=v.Z} end
    if t == "Vector2" then return {x=v.X,y=v.Y} end
    if t == "Color3" then return {r=v.R,g=v.G,b=v.B} end
    if t == "CFrame" then
        local p = v.Position
        return {x=p.X,y=p.Y,z=p.Z}
    end
    if t == "EnumItem" then return tostring(v) end
    if t == "Instance" then return v:GetFullName() end
    return clip(tostring(v), 160)
end

local function attrs(obj)
    local ok, raw = pcall(obj.GetAttributes, obj)
    if not ok or type(raw) ~= "table" then return nil end
    local out, count = {}, 0
    for k,v in pairs(raw) do
        count += 1
        if count > 40 then break end
        out[clip(k,80)] = simple(v)
    end
    return next(out) and out or nil
end

local function tagsFor(obj)
    local ok, list = pcall(CollectionService.GetTags, CollectionService, obj)
    if not ok or type(list) ~= "table" or #list == 0 then return nil end
    local out = {}
    for i=1,math.min(#list,16) do out[i]=clip(list[i],80) end
    return out
end

local function relPath(obj, root)
    if not obj then return "nil" end
    local pieces, node, guard = {}, obj, 0
    while node and node ~= root and guard < 16 do
        table.insert(pieces, 1, clip(node.Name,80))
        node = node.Parent
        guard += 1
    end
    return table.concat(pieces, "/")
end

local function emit(kind, data)
    if not state.running then return end
    if #state.events >= MAX_EVENTS then
        state.droppedEvents += 1
        return
    end
    state.events[#state.events+1] = {
        t = math.floor((os.clock()-state.startedClock)*1000)/1000,
        kind = kind,
        data = data
    }
end

local function connect(signal, fn)
    local ok, c = pcall(function() return signal:Connect(fn) end)
    if ok and c then state.connections[#state.connections+1] = c end
    return c
end

local function valueOf(obj)
    if obj:IsA("ValueBase") then
        local ok, v = pcall(function() return obj.Value end)
        if ok then return simple(v) end
    end
    return nil
end

local function rowFor(obj, root, includeText)
    local row = {
        path = relPath(obj,root),
        class = obj.ClassName,
        name = clip(obj.Name,100),
    }
    local a = attrs(obj)
    if a then row.attributes = a end
    local tg = tagsFor(obj)
    if tg then row.tags = tg end
    local vv = valueOf(obj)
    if vv ~= nil then row.value = vv end

    if includeText and (obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox")) then
        local text = obj.Text
        if type(text) == "string" and text ~= "" then row.text = clip(text,MAX_TEXT) end
    end
    if obj:IsA("LuaSourceContainer") then
        row.scriptMeta = true
        if obj:IsA("LocalScript") or obj:IsA("Script") then
            local okDisabled, disabled = pcall(function() return obj.Disabled end)
            if okDisabled then row.disabled = disabled end
        end
    end
    if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
        row.remote = true
    end
    if obj:IsA("GuiObject") then
        row.visible = obj.Visible
    elseif obj:IsA("LayerCollector") then
        row.enabled = obj.Enabled
    end
    if obj:IsA("ProximityPrompt") then
        row.actionText = clip(obj.ActionText,80)
        row.objectText = clip(obj.ObjectText,80)
        row.hold = obj.HoldDuration
        row.distance = obj.MaxActivationDistance
    end
    return row
end

local function scan(root, opts)
    opts = opts or {}
    if not root then return {root="missing",rows={}} end
    local maxNodes = opts.maxNodes or 1200
    local maxDepth = opts.maxDepth or 5
    local rows, queue, cursor = {}, {{root,0}}, 1
    local visited = 0

    while queue[cursor] and visited < maxNodes do
        local item = queue[cursor]
        cursor += 1
        local obj, depth = item[1], item[2]
        local children = obj:GetChildren()
        for _,child in ipairs(children) do
            if visited >= maxNodes then break end
            visited += 1
            local keep = true
            if opts.filter then
                local ok, result = pcall(opts.filter, child, depth+1)
                keep = ok and result == true
            end
            if keep then
                rows[#rows+1] = rowFor(child,root,opts.includeText)
            end
            if depth+1 < maxDepth then
                queue[#queue+1] = {child,depth+1}
            end
            if visited % 120 == 0 then task.wait() end
        end
    end
    return {root=root.Name,visited=visited,rows=rows,truncated=queue[cursor]~=nil}
end

local function workspaceFilter(obj, depth)
    if depth <= 2 then return true end
    if obj:IsA("Model") or obj:IsA("Folder") or obj:IsA("ValueBase") or obj:IsA("Tool")
        or obj:IsA("ProximityPrompt") or obj:IsA("ClickDetector") or obj:IsA("Humanoid") then
        return true
    end
    local a = attrs(obj)
    if a then return true end
    local t = tagsFor(obj)
    return t ~= nil
end

local function guiFilter(obj)
    local n = string.lower(obj.Name)
    if n:find("chat",1,true) or n:find("bubble",1,true) then return false end
    return obj:IsA("GuiObject") or obj:IsA("LayerCollector") or obj:IsA("UIComponent")
        or obj:IsA("Folder") or obj:IsA("ValueBase")
end

local function takeInventory(label)
    if not state.running then return end
    local pg = player:FindFirstChildOfClass("PlayerGui")
    local backpack = player:FindFirstChildOfClass("Backpack")
    local playerScripts = player:FindFirstChild("PlayerScripts")
    local character = player.Character
    local snap = {
        label = label,
        t = math.floor((os.clock()-state.startedClock)*1000)/1000,
        replicated = scan(ReplicatedStorage,{maxNodes=3600,maxDepth=7}),
        workspace = scan(Workspace,{maxNodes=3200,maxDepth=6,filter=workspaceFilter}),
        gui = scan(pg,{maxNodes=1800,maxDepth=8,filter=guiFilter,includeText=true}),
        backpack = scan(backpack,{maxNodes=700,maxDepth=6}),
        playerScripts = scan(playerScripts,{maxNodes=1800,maxDepth=8}),
        character = scan(character,{maxNodes=1600,maxDepth=7}),
        replicatedFirst = scan(ReplicatedFirst,{maxNodes=1200,maxDepth=7}),
        starterPlayer = scan(StarterPlayer,{maxNodes=1800,maxDepth=8}),
        starterGui = scan(StarterGui,{maxNodes=1600,maxDepth=8,filter=guiFilter,includeText=true}),
        teams = scan(Teams,{maxNodes=500,maxDepth=5}),
        lighting = scan(Lighting,{maxNodes=700,maxDepth=5}),
        sound = scan(SoundService,{maxNodes=700,maxDepth=6}),
    }
    if #state.inventory >= 6 then table.remove(state.inventory,1) end
    state.inventory[#state.inventory+1] = snap
    emit("inventory_complete",{label=label,
        replicated=snap.replicated.visited,
        workspace=snap.workspace.visited,
        gui=snap.gui.visited,
        backpack=snap.backpack.visited,
        playerScripts=snap.playerScripts.visited,
        character=snap.character.visited,
        replicatedFirst=snap.replicatedFirst.visited,
        starterPlayer=snap.starterPlayer.visited,
        starterGui=snap.starterGui.visited})
end

local function collectTagSummary()
    local ok, allTags = pcall(CollectionService.GetAllTags, CollectionService)
    if not ok or type(allTags)~="table" then return end
    table.sort(allTags)
    for i=1,math.min(#allTags,220) do
        local tag = allTags[i]
        local ok2, instances = pcall(CollectionService.GetTagged, CollectionService, tag)
        if ok2 and type(instances)=="table" then
            local samples = {}
            for j=1,math.min(#instances,16) do
                samples[j] = clip(instances[j]:GetFullName(),180)
            end
            state.tags[#state.tags+1] = {tag=clip(tag,80),count=#instances,samples=samples}
        end
        if i % 30 == 0 then task.wait() end
    end
end

local function primitiveAttributes(obj)
    if not obj then return {} end
    return attrs(obj) or {}
end

local function stateFolderSnapshot()
    local out = {}
    local roots = {
        Workspace:FindFirstChild("Values"),
        Workspace:FindFirstChild("State"),
        Workspace:FindFirstChild("GameState"),
        ReplicatedStorage:FindFirstChild("Values"),
        ReplicatedStorage:FindFirstChild("State"),
        ReplicatedStorage:FindFirstChild("GameState"),
    }
    for _,root in ipairs(roots) do
        if root then
            for _,obj in ipairs(root:GetDescendants()) do
                if obj:IsA("ValueBase") then
                    out[clip(root:GetFullName().."."..relPath(obj,root),180)] = valueOf(obj)
                end
                if #out >= 220 then break end
            end
        end
    end
    return out
end

local function toolSnapshot()
    local out = {}
    local char = player.Character
    local backpack = player:FindFirstChildOfClass("Backpack")
    for _,root in ipairs({char,backpack}) do
        if root then
            for _,obj in ipairs(root:GetChildren()) do
                if obj:IsA("Tool") then
                    out[#out+1] = {name=clip(obj.Name,100),where=root==char and "character" or "backpack",attributes=attrs(obj)}
                end
            end
        end
    end
    table.sort(out,function(a,b) return a.name<b.name end)
    return out
end

local function visibleUISnapshot()
    local pg = player:FindFirstChildOfClass("PlayerGui")
    local out, count = {}, 0
    if not pg then return out end
    local queue, cursor = {pg}, 1
    while queue[cursor] and count < 700 do
        local obj = queue[cursor]
        cursor += 1
        for _,child in ipairs(obj:GetChildren()) do
            count += 1
            if count > 700 then break end
            local n = string.lower(child.Name)
            local excluded = n:find("chat",1,true) or n:find("bubble",1,true)
            if not excluded and child:IsA("GuiObject") and child.Visible then
                local text
                if child:IsA("TextLabel") or child:IsA("TextButton") or child:IsA("TextBox") then
                    text = child.Text
                end
                if type(text)=="string" and text~="" then
                    local p = relPath(child,pg)
                    out[p] = clip(text,MAX_TEXT)
                end
            end
            if #queue < 750 then queue[#queue+1]=child end
        end
    end
    return out
end

local function changedMap(kind, old, new)
    for k,v in pairs(new) do
        if old[k] ~= v then emit(kind,{key=k,value=v}) end
    end
    for k in pairs(old) do
        if new[k] == nil then emit(kind,{key=k,removed=true}) end
    end
end

local function poll()
    local ui = visibleUISnapshot()
    changedMap("ui_text",state.lastUI,ui)
    state.lastUI = ui

    local current = stateFolderSnapshot()
    current["LocalPlayer.Attributes"] = HttpService:JSONEncode(primitiveAttributes(player))
    local char = player.Character
    if char then
        current["Character.Attributes"] = HttpService:JSONEncode(primitiveAttributes(char))
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then
            current["Character.Health"] = math.floor(hum.Health*100)/100
            current["Character.WalkSpeed"] = hum.WalkSpeed
            current["Character.JumpPower"] = hum.JumpPower
        end
    end
    local tools = toolSnapshot()
    current["Tools"] = HttpService:JSONEncode(tools)
    local camera = Workspace.CurrentCamera
    if camera then
        current["Camera.Type"] = tostring(camera.CameraType)
        current["Camera.FOV"] = camera.FieldOfView
        current["Camera.Subject"] = camera.CameraSubject and camera.CameraSubject:GetFullName() or "nil"
    end
    current["Lighting.ClockTime"] = Lighting.ClockTime
    current["Lighting.Brightness"] = Lighting.Brightness
    current["Lighting.GlobalShadows"] = Lighting.GlobalShadows
    current["Sound.RespectFilteringEnabled"] = SoundService.RespectFilteringEnabled
    current["Players.Count"] = #Players:GetPlayers()
    changedMap("state",state.lastState,current)
    state.lastState = current
end

local function safeFileName()
    return ("VexedWalls/walls_%d_%s.json"):format(os.time(), tostring(game.PlaceId))
end

function state.save()
    local payload = {
        schema = "VEXED_WALLS_PASSIVE_V1",
        version = VERSION,
        meta = {
            universeId=state.universeId, placeId=state.placeId, jobId=state.jobId,
            startedUnix=state.startedUnix, savedUnix=os.time(),
            elapsed=os.clock()-state.startedClock,
            droppedEvents=state.droppedEvents,
        },
        tags = state.tags,
        inventory = state.inventory,
        events = state.events,
    }
    local ok, json = pcall(HttpService.JSONEncode,HttpService,payload)
    if not ok then
        warn("[VEXED WALLS] JSON encode failed: "..tostring(json))
        return nil
    end
    env.VEXED_WALLS_EXPORT_JSON = json

    local write = env.writefile or _G.writefile or writefile
    local make = env.makefolder or _G.makefolder or makefolder
    if type(write) == "function" then
        if type(make) == "function" then pcall(make,"VexedWalls") end
        local path = safeFileName()
        local wrote, err = pcall(write,path,json)
        if wrote then
            state.savePath = path
            print(("[VEXED WALLS] Saved %s (%d bytes)"):format(path,#json))
            return path
        else
            warn("[VEXED WALLS] writefile failed: "..tostring(err))
        end
    end
    print(("[VEXED WALLS] Export kept in getgenv().VEXED_WALLS_EXPORT_JSON (%d bytes)"):format(#json))
    return nil
end

function state.snapshot(label)
    task.defer(function()
        takeInventory(label or ("manual_"..tostring(#state.inventory+1)))
        state.save()
    end)
end

function state.stop(saveFirst)
    if not state.running then return end
    if saveFirst ~= false then pcall(state.save) end
    state.running = false
    for _,c in ipairs(state.connections) do pcall(c.Disconnect,c) end
    state.connections = {}
    if state.gui then pcall(state.gui.Destroy,state.gui) end
    print("[VEXED WALLS] Collector stopped.")
end

local function hookRootEvents()
    connect(ReplicatedStorage.DescendantAdded,function(obj)
        if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") or obj:IsA("ValueBase")
            or obj:IsA("ModuleScript") or obj:IsA("Tool") then
            emit("replicated_added",rowFor(obj,ReplicatedStorage,false))
        end
    end)

    connect(Workspace.ChildAdded,function(obj)
        emit("workspace_child_added",rowFor(obj,Workspace,false))
    end)
    connect(Workspace.ChildRemoved,function(obj)
        emit("workspace_child_removed",{name=clip(obj.Name,100),class=obj.ClassName})
    end)

    local pg = player:FindFirstChildOfClass("PlayerGui")
    if pg then
        connect(pg.DescendantAdded,function(obj)
            if guiFilter(obj) then emit("gui_added",rowFor(obj,pg,true)) end
        end)
    end

    local backpack = player:FindFirstChildOfClass("Backpack")
    if backpack then
        connect(backpack.ChildAdded,function(obj) if obj:IsA("Tool") then emit("tool_added",rowFor(obj,backpack,false)) end end)
        connect(backpack.ChildRemoved,function(obj) if obj:IsA("Tool") then emit("tool_removed",{name=clip(obj.Name,100)}) end end)
    end

    connect(player.CharacterAdded,function(char)
        emit("character_added",{name=clip(char.Name,100),attributes=attrs(char)})
        connect(char.ChildAdded,function(obj)
            if obj:IsA("Tool") or obj:IsA("ValueBase") then emit("character_child_added",rowFor(obj,char,false)) end
        end)
    end)

    connect(Players.PlayerAdded,function(p)
        emit("player_added",{name=clip(p.Name,100),displayName=clip(p.DisplayName,100),attributes=attrs(p)})
    end)
    connect(Players.PlayerRemoving,function(p)
        emit("player_removed",{name=clip(p.Name,100)})
    end)
end

local function createStatus()
    local pg = player:FindFirstChildOfClass("PlayerGui")
    if not pg then return end
    local gui = Instance.new("ScreenGui")
    gui.Name = "VexedWallsCollectorStatus"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = false
    local frame = Instance.new("Frame")
    frame.Size = UDim2.fromOffset(260,58)
    frame.Position = UDim2.new(1,-274,0,14)
    frame.BackgroundColor3 = Color3.fromRGB(18,22,26)
    frame.BackgroundTransparency = 0.12
    frame.BorderSizePixel = 0
    frame.Parent = gui
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0,8)
    corner.Parent = frame
    local title = Instance.new("TextLabel")
    title.BackgroundTransparency=1
    title.Position=UDim2.fromOffset(10,7)
    title.Size=UDim2.fromOffset(240,20)
    title.Font=Enum.Font.GothamBold
    title.TextSize=12
    title.TextXAlignment=Enum.TextXAlignment.Left
    title.TextColor3=Color3.fromRGB(225,236,232)
    title.Text="WALLS COLLECTOR · PASSIVE"
    title.Parent=frame
    local detail = Instance.new("TextLabel")
    detail.BackgroundTransparency=1
    detail.Position=UDim2.fromOffset(10,29)
    detail.Size=UDim2.fromOffset(240,18)
    detail.Font=Enum.Font.Gotham
    detail.TextSize=10
    detail.TextXAlignment=Enum.TextXAlignment.Left
    detail.TextColor3=Color3.fromRGB(155,174,171)
    detail.Text="F8 save · F9 snapshot · End stop"
    detail.Parent=frame
    gui.Parent=pg
    state.gui=gui
end

connect(UserInputService.InputBegan,function(input,processed)
    if processed or UserInputService:GetFocusedTextBox() then return end
    if input.KeyCode==Enum.KeyCode.F8 then
        task.defer(state.save)
    elseif input.KeyCode==Enum.KeyCode.F9 then
        state.snapshot("manual")
    elseif input.KeyCode==Enum.KeyCode.End then
        state.stop(true)
    end
end)

hookRootEvents()
createStatus()

task.defer(function()
    collectTagSummary()
    takeInventory("initial")
    state.save()
end)

task.delay(10,function()
    if state.running then takeInventory("streamed_10s") end
end)
task.delay(45,function()
    if state.running then takeInventory("streamed_45s") state.save() end
end)
task.delay(120,function()
    if state.running then takeInventory("streamed_120s") state.save() end
end)

task.spawn(function()
    while state.running do
        local ok,err = pcall(poll)
        if not ok then emit("collector_error",{where="poll",error=clip(err,240)}) end
        task.wait(1.25)
    end
end)

print("[VEXED WALLS] Passive collector v"..VERSION.." started.")
print("[VEXED WALLS] F8 = save, F9 = extra bounded snapshot, End = save + stop.")
return state

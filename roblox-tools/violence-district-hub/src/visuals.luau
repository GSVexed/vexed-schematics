local Visuals = {}
local awakeFlags={"IsAwake","Awake","Awakened","IsAwakened","ZombieAwake","ZombieActive","IsZombieActive","Activated","IsActive","Active"}
-- A Zombie-tagged or humanoid model can be an inert sleeper/statue.
-- Do not create an aura/tag until it has an explicit awake signal OR
-- replicated, sustained locomotion. Once it has awakened, idle pauses
-- should not make it disappear from ESP.
local sleepingFlags={"Dormant","IsDormant","ZombieDormant","Sleeping","IsSleeping","Asleep"}
local stateFlags={"ZombieState","AIState","NPCState","State","Status"}
local awakeStates={awake=true,awakened=true,active=true,activated=true,alerted=true,aggro=true,aggressive=true,
    chasing=true,pursuing=true,hunting=true,moving=true,walking=true,attacking=true}
local sleepingStates={dormant=true,asleep=true,sleeping=true,inactive=true,disabled=true,unawakened=true}
local function zombieSignal(model,humanoid,root)
    local awake=false
    for _,node in ipairs({model,humanoid,root}) do
        for _,name in ipairs(sleepingFlags) do
            if node:GetAttribute(name)==true then return false,"dormant-attribute" end
        end
        for _,name in ipairs(awakeFlags) do
            local value=node:GetAttribute(name)
            if value==false then return false,"not-awakened-attribute" end
            if value==true then awake=true end
        end
        for _,name in ipairs(stateFlags) do
            local value=node:GetAttribute(name)
            if type(value)=="string" then
                local normalized=value:lower():gsub("[%s_%-]","")
                if sleepingStates[normalized] then return false,"dormant-state" end
                if awakeStates[normalized] then awake=true end
            end
        end
    end
    return awake and true or nil,awake and "awake-attribute" or "unknown-state"
end
local function zombieAwake(entry,now)
    local model=entry.object
    local humanoid=model:FindFirstChildOfClass("Humanoid")
    local root=model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
    if not humanoid or humanoid.Health<=0 or not root or not root:IsA("BasePart") then
        entry.zombieMotion=nil
        return false,"no-live-mover"
    end
    local memory=entry.zombieMotion
    if not memory or memory.root~=root then
        memory={root=root,position=root.Position,at=now,continuous=0,awakened=false}
        entry.zombieMotion=memory
    end
    local signal,reason=zombieSignal(model,humanoid,root)
    if signal==false then
        memory.awakened=false
        memory.continuous=0
    elseif signal==true then
        memory.awakened=true
    elseif not memory.awakened then
        local dt=now-memory.at
        if dt>=.12 and dt<=.7 then
            local displacement=root.Position-memory.position
            local horizontal=Vector3.new(displacement.X,0,displacement.Z).Magnitude
            local speed=horizontal/dt
            local velocity=root.AssemblyLinearVelocity
            local physical=Vector3.new(velocity.X,0,velocity.Z).Magnitude
            -- Ignore stationary dormant rigs and isolated spawn/reposition
            -- jumps; require two consecutive plausible walking samples.
            local walking=not root.Anchored and humanoid.WalkSpeed>.1 and
                speed>=1.15 and speed<=34 and (physical>=.5 or humanoid.MoveDirection.Magnitude>.1)
            memory.continuous=walking and math.min(memory.continuous+1,2) or 0
            if memory.continuous>=2 then memory.awakened=true reason="locomotion-confirmed" end
        elseif dt>.7 then
            memory.continuous=0
        end
    end
    memory.position,memory.at=root.Position,now
    return memory.awakened,reason
end
local tags = {Generator = "generators", GeneratorPoint = "generators", pallet = "pallets", PalletPoint = "pallets",
    window = "windows", VaultPoint = "windows", Spike = "hooks", HookPoint = "hooks", UnhookPoint = "hooks",
    Exit = "exits", BearTrap = "traps", Zombie = "zombies"}
local priority = {killer = 1, survivors = 2, traps = 3, zombies = 4, generators = 5, exits = 6, pallets = 7, windows = 8, hooks = 9}
local function part(object)
    if object:IsA("BasePart") then return object end
    if object:IsA("Model") and object.PrimaryPart then return object.PrimaryPart end
    return object:FindFirstChild("Head") or object:FindFirstChild("HookPoint", true)
        or object:FindFirstChild("Main", true) or object:FindFirstChildWhichIsA("BasePart", true)
end
-- Player ownership must override inferred NPC type even while a character is
-- spawning or its Player.Character reference has not been assigned yet.
local function playerFor(services, object)
    local node = object
    while node and node ~= services.Workspace do
        if node:IsA("Model") then
            local mapped = services.Players:GetPlayerFromCharacter(node)
            if mapped then return mapped end
            for _, player in ipairs(services.Players:GetPlayers()) do
                if player.Character == node or player.Name == node.Name then return player end
            end
        end
        node = node.Parent
    end
    return nil
end
local function owner(services, object) return playerFor(services, object) ~= nil end
local function previewRig(services, object)
    local node = object
    while node and node ~= services.Workspace do
        local name = node.Name:lower()
        if name == "lobby" or name == "template" or name == "preview" then return true end
        node = node.Parent
    end
    return false
end
local function logical(services, object, category)
    if not object:IsDescendantOf(services.Workspace) then return nil end
    if category == "traps" and owner(services, object) then return nil end
    if category == "zombies" and (owner(services, object) or previewRig(services, object)) then return nil end
    local node, closest = object, nil
    while node and node ~= services.Workspace do
        if node:IsA("Model") then
            closest = closest or node
            local name = string.lower(node.Name)
            if category == "generators" and (node:HasTag("Generator") or node:GetAttribute("RepairProgress") ~= nil) then return node end
            if category == "pallets" and (node:HasTag("pallet") or name == "newpallet" or name == "pallet") then return node end
            if category == "windows" and name == "window" then return node end
            if category == "hooks" and (node:HasTag("Spike") or name == "hook") then return node end
            if category == "traps" and (node:HasTag("BearTrap") or name == "beartrap") then return node end
            if category == "zombies" then return node end
            if category == "exits" and (name == "gate" or name == "exitgate") then return node end
        end
        node = node.Parent
    end
    return closest and closest.Name ~= "Map" and closest.Name ~= "Workspace" and closest or object
end
function Visuals.mount(hub)
    local S, scope = hub.S, hub.scope:child()
    local self = {entries = {}, scope = scope, next = 0, highlightCount = 0}
    local folder = Instance.new("Folder")
    folder.Name, folder.Parent = "VexedVD_Visuals", S.Workspace
    self.folder = folder
    scope:add(function() folder:Destroy() end)
    local function destroyView(entry)
        if entry.highlight then entry.highlight:Destroy() entry.highlight = nil end
        if entry.aura then entry.aura:Destroy() entry.aura = nil end
        if entry.billboard then entry.billboard:Destroy() entry.billboard, entry.label = nil, nil end
    end
    local function remove(object)
        local entry = self.entries[object]
        if entry then
            self.entries[object] = nil
            entry.scope:destroy()
            destroyView(entry)
        end
    end
    local function add(object, category, player)
        if not object or not object:IsDescendantOf(S.Workspace) then return end
        if category == "zombies" then
            if previewRig(S, object) then return end
            local realPlayer = playerFor(S, object)
            if realPlayer then
                if realPlayer.Character ~= object or realPlayer == hub.player then return end
                player, category = realPlayer, Rules.role(realPlayer)
                if not category then return end
            end
        end
        if player == hub.player then return end
        local old = self.entries[object]
        if old then
            if old.player and not player then
                old.category = Rules.role(old.player)
            else
                old.category, old.player = category, player or old.player
            end
            return
        end
        local entry = {object = object, category = category, player = player, scope = scope:child()}
        hub:record("visual.discovered", {target = object, category = category}, false)
        self.entries[object] = entry
        entry.scope:connect(object.AncestryChanged, function()
            if not object:IsDescendantOf(S.Workspace) then remove(object) end
        end)
        entry.scope:connect(object.AttributeChanged, function() self.next = 0 end)
    end
    self.add, self.remove = add, remove
    local function tagged(object, category)
        local target = logical(S, object, category)
        if target then add(target, category) end
    end
    for tag, category in pairs(tags) do
        for _, object in ipairs(S.Tags:GetTagged(tag)) do tagged(object, category) end
        scope:connect(S.Tags:GetInstanceAddedSignal(tag), function(object) tagged(object, category) self.next = 0 end)
        scope:connect(S.Tags:GetInstanceRemovedSignal(tag), function() self.next = 0 end)
    end
    local players = {}
    local function watchPlayer(player)
        if players[player] then return end
        local own = scope:child()
        players[player] = own
        local function attach(character)
            local category = Rules.role(player)
            if category then add(character, category, player) else remove(character) end
        end
        if player.Character then attach(player.Character) end
        own:connect(player.CharacterAdded, attach)
        own:connect(player.CharacterRemoving, remove)
        own:connect(player:GetPropertyChangedSignal("Team"), function()
            if player.Character then attach(player.Character) end
            self.next = 0
        end)
        own:connect(player.AttributeChanged, function(name)
            if name == "RankedRole" and player.Character then attach(player.Character) end
            self.next = 0
        end)
    end
    for _, player in ipairs(S.Players:GetPlayers()) do watchPlayer(player) end
    scope:connect(S.Players.PlayerAdded, watchPlayer)
    scope:connect(S.Players.PlayerRemoving, function(player)
        if player.Character then remove(player.Character) end
        if players[player] then players[player]:destroy() players[player] = nil end
    end)
    local function npc(object)
        -- Zombie models can arrive before their Humanoid or HumanoidRootPart.
        if object:IsA("Humanoid") or (object:IsA("BasePart") and
            (object.Name == "HumanoidRootPart" or object.Name == "Head")) then object = object.Parent end
        if not object or not object:IsA("Model") or not object:IsDescendantOf(S.Workspace) then return end
        if owner(S, object) or S.Players:FindFirstChild(object.Name) then return end
        if Rules.zombie(object, false, hub:roundActive()) then add(object, "zombies") end
    end
    scope:connect(S.Workspace.DescendantAdded, npc)
    local scanning, roundScanned = false, false
    local function scanNpcRigs()
        if scanning then return end
        scanning = true
        task.spawn(function()
            local ok, descendants = pcall(S.Workspace.GetDescendants, S.Workspace)
            if ok then
                for i, object in ipairs(descendants) do
                    if not scope.alive then return end
                    if object:IsA("Humanoid") or (object:IsA("Model") and object:HasTag("Zombie")) then npc(object) end
                    if i % 300 == 0 then task.wait() end
                end
            end
            scanning = false
        end)
    end
    scanNpcRigs()
    local function colour(entry)
        local cfg, object = hub.cfg, entry.object
        local hex = cfg.colours[entry.category]
        local bottom = entry.category == "windows" and object:FindFirstChild("Bottom",true)
        if entry.category == "killer" and cfg.style.carryCue and object:GetAttribute("IsCarrying") then hex = cfg.colours.carrying end
        if cfg.style.states then
            if entry.category == "generators" then
                if object:GetAttribute("ProgressPaused") then return Color3.fromRGB(238, 165, 109) end
                if object:GetAttribute("Regressing") or object:GetAttribute("IsRegressing") then return Color3.fromRGB(255, 113, 133) end
            elseif entry.category == "hooks" then
                local hook = object:FindFirstChild("HookPoint", true)
                if object:GetAttribute("Occupied") or object:GetAttribute("IsHooked") or (hook and hook:HasTag("UnhookPoint")) then
                    return Color3.fromRGB(255, 113, 133)
                end
            elseif entry.category == "windows" and (object:HasTag("Blocked") or object:GetAttribute("Blocked") or object:GetAttribute("IsBlocked") or (bottom and bottom:HasTag("Blocked"))) then
                return Color3.fromRGB(255, 113, 133)
            elseif entry.category == "pallets" and (object:GetAttribute("PalletState") == "Dropped" or object:GetAttribute("PalletState") == "Recovering") then
                return Color3.fromRGB(238, 165, 109)
            end
        end
        return Color3.fromHex(hex)
    end
    local function placeTag(entry)
        local anchor, object = entry.anchor, entry.object
        local offset = anchor.Size.Y * .5 + 1
        if entry.category == "windows" then entry.billboard.StudsOffsetWorldSpace = Vector3.new(0,5,0) return end
        if object:IsA("Model") then
            local ok, cf, size = pcall(object.GetBoundingBox, object)
            if ok and size.Y == size.Y and size.Y < 500 and math.abs(cf.Position.Y) < math.huge then
                offset = cf.Position.Y + size.Y * .5 - anchor.Position.Y + 1
            end
        end
        if offset ~= offset or math.abs(offset) == math.huge then offset = 3 end
        entry.billboard.StudsOffsetWorldSpace = Vector3.new(0, math.clamp(offset, .8, 500), 0)
    end
    function self:step(now)
        local activeRound = hub:roundActive()
        if activeRound and not roundScanned then
            roundScanned = true
            scanNpcRigs()
        elseif not activeRound then roundScanned = false end
        if now < self.next then return end
        self.next = now + .2
        local camera = S.Workspace.CurrentCamera
        if not camera then return end
        local candidates = {}
        for object, entry in pairs(self.entries) do
            if entry.category == "zombies" then
                local realPlayer = playerFor(S, object)
                if realPlayer and realPlayer ~= hub.player and realPlayer.Character == object then
                    entry.player, entry.category = realPlayer, Rules.role(realPlayer)
                elseif realPlayer or previewRig(S, object) then
                    remove(object)
                end
            end
            if not self.entries[object] or not object:IsDescendantOf(S.Workspace) then remove(object)
            else
                if entry.player then entry.category = Rules.role(entry.player) end
                local anchor = entry.category == "windows" and object:FindFirstChild("Bottom", true) or part(object)
                local mode = hub.cfg.modes[entry.category] or 0
                local humanoid = object:FindFirstChildOfClass("Humanoid")
                local dead = entry.player and (entry.player:GetAttribute("IsDead") == true or entry.player:GetAttribute("HasEscaped") == true)
                if humanoid and humanoid.Health <= 0 then dead = true end
                if entry.category == "pallets" and object:GetAttribute("PalletState") == "Broken" then dead = true end
                if entry.category == "generators" then
                    local progress = object:GetAttribute("RepairProgress")
                    if object:GetAttribute("Completed") == true or (type(progress) == "number" and progress >= 100) then dead = true end
                end
                local held = entry.category == "traps" and owner(S, object)
                local sleeping=false
                if entry.category == "zombies" then
                    local awake,reason=zombieAwake(entry,now)
                    sleeping=not awake
                    if entry.zombieLastWake ~= awake then
                        if awake or entry.zombieLastWake==true then
                            hub:record("visual.zombie-awake",{target=object,awake=awake,reason=reason},false)
                        end
                        entry.zombieLastWake=awake
                    end
                end
                if mode > 0 and not dead and not held and not sleeping and anchor and anchor:IsA("BasePart") then
                    local distance = (anchor.Position - camera.CFrame.Position).Magnitude
                    entry.maxDistance = entry.player and hub.cfg.style.playerDistance or hub.cfg.style.distance
                    if distance <= entry.maxDistance then
                        entry.anchor, entry.distance, entry.mode = anchor, distance, mode
                        candidates[#candidates + 1] = entry
                    else destroyView(entry) end
                else destroyView(entry) end
            end
        end
        table.sort(candidates, function(a, b)
            local ap,bp = a.player ~= nil,b.player ~= nil
            if ap ~= bp then return ap end
            return a.distance + priority[a.category] * 2 < b.distance + priority[b.category] * 2
        end)
        local active = 0
        for _, entry in ipairs(candidates) do
            local col = colour(entry)
            -- Destroy disabled highlights: even disabled instances use engine slots.
            if active < 96 then
                if entry.category == "windows" then
                    -- Transparent vault markers cannot reliably render with Highlight.
                    -- The adornment follows the actual vault surface dimensions, not an invented opening.
                    if entry.highlight then entry.highlight:Destroy() entry.highlight = nil end
                    if not entry.aura then
                        local aura = Instance.new("BoxHandleAdornment")
                        aura.Name, aura.AlwaysOnTop, aura.ZIndex = "VD_WindowAura", true, 1
                        aura.Parent = folder entry.aura = aura
                        hub:record("visual.window", {target = entry.object, anchor = entry.anchor, transparency = entry.anchor.Transparency,
                            localTransparency = entry.anchor.LocalTransparencyModifier, size = entry.anchor.Size, renderer = "vault-surface"}, false)
                    end
                    local size = entry.anchor.Size
                    entry.aura.Adornee = entry.anchor
                    entry.aura.Size = size + Vector3.new(.025,.025,.025)
                    entry.aura.CFrame = CFrame.new()
                    entry.aura.Color3, entry.aura.Transparency = col, 1-hub.cfg.style.strength
                    active = active + 1
                else
                if not entry.highlight then
                    entry.highlight = Instance.new("Highlight")
                    entry.highlight.Name, entry.highlight.Adornee = "VD_" .. entry.category, entry.object
                    entry.highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                    entry.highlight.Parent = folder
                end
                active = active + 1
                local hollow = entry.category == "killer" or entry.category == "survivors" or entry.category == "zombies"
                entry.highlight.FillTransparency = hollow and 1 or (1 - hub.cfg.style.strength)
                entry.highlight.OutlineTransparency = hollow and (1 - hub.cfg.style.strength) * .35 or 1
                entry.highlight.FillColor, entry.highlight.OutlineColor = col, col
                end
            else
                if entry.highlight then entry.highlight:Destroy() entry.highlight = nil end
                if entry.aura then entry.aura:Destroy() entry.aura = nil end
                if not entry.budgetLogged then hub:record("visual.budget",{target = entry.object,category = entry.category},false) entry.budgetLogged = true end
            end
            if entry.mode == 2 then
                if not entry.billboard then
                    local gui = Instance.new("BillboardGui")
                    gui.Name, gui.AlwaysOnTop, gui.LightInfluence = "VD_Tag", true, 0
                    gui.Size = UDim2.fromOffset(240, 27)
                    gui.Parent = folder
                    local label = Instance.new("TextLabel")
                    label.Size, label.BackgroundTransparency, label.BorderSizePixel = UDim2.fromScale(1, 1), 1, 0
                    label.Font, label.TextStrokeTransparency = Enum.Font.GothamMedium, .45
                    label.TextTruncate = Enum.TextTruncate.AtEnd
                    label.Parent = gui
                    entry.billboard, entry.label = gui, label
                end
                entry.billboard.Adornee, entry.billboard.MaxDistance = entry.anchor, entry.maxDistance
                -- Width only grows for the killer identity; all other tags
                -- and both hollow-outline render modes remain unchanged.
                entry.billboard.Size = UDim2.fromOffset(entry.category == "killer" and 360 or 240, 27)
                entry.label.Text = Rules.text(entry.category, entry.object, entry.player)
                entry.label.TextSize, entry.label.TextColor3 = hub.cfg.style.tagSize, col
                placeTag(entry)
            elseif entry.billboard then
                entry.billboard:Destroy() entry.billboard, entry.label = nil, nil
            end
        end
        self.highlightCount = active
        local counts={}
        for _,entry in pairs(self.entries) do
            local c=entry.category counts[c]=counts[c] or {known=0,rendered=0,tags=0}
            counts[c].known+=1
            if entry.highlight or entry.aura then counts[c].rendered+=1 end
            if entry.label then counts[c].tags+=1 end
        end
        hub:cover("visuals","render-observed",{categories=counts,rendered=active})
    end
    scope:add(function()
        for object in pairs(self.entries) do remove(object) end
        table.clear(players)
    end)
    return self
end
return Visuals

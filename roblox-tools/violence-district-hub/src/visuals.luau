local Visuals = {}
-- Tested geometry used by the window renderer. Twelve thin edge boxes preserve
-- through-wall visibility without filling the vault surface or guessing a frame.
function Visuals.windowEdges(size)
    if not size or size.X ~= size.X or size.Y ~= size.Y or size.Z ~= size.Z
        or size.X <= 0 or size.Y <= 0 or size.Z <= 0
        or size.X > 40 or size.Y > 40 or size.Z > 40 then return nil end
    local edges, half = {}, size * .5
    local thickness = .035
    for _, a in ipairs({-1, 1}) do
        for _, b in ipairs({-1, 1}) do
            edges[#edges+1] = {size=Vector3.new(size.X+thickness,thickness,thickness),
                offset=Vector3.new(0,a*half.Y,b*half.Z)}
            edges[#edges+1] = {size=Vector3.new(thickness,size.Y+thickness,thickness),
                offset=Vector3.new(a*half.X,0,b*half.Z)}
            edges[#edges+1] = {size=Vector3.new(thickness,thickness,size.Z+thickness),
                offset=Vector3.new(a*half.X,b*half.Y,0)}
        end
    end
    return edges
end
local awakeFlags={"IsAwake","Awake","Awakened","IsAwakened","ZombieAwake","ZombieActive","IsZombieActive","Activated","IsActive","Active",
    "isAwake","awake","awakened","isAwakened","zombieAwake","zombieActive","isZombieActive"}
local genericActivity={IsActive=true,Active=true}
local ambiguousActivity={IsActive=true,Active=true}
-- A Zombie-tagged or humanoid model can be an inert sleeper/statue.
-- Do not create an aura/tag until it has an explicit awake signal OR
-- replicated, sustained locomotion. Once it has awakened, idle pauses
-- should not make it disappear from ESP.
local sleepingFlags={"Dormant","IsDormant","ZombieDormant","Sleeping","IsSleeping","Asleep",
    "dormant","isDormant","zombieDormant","sleeping","isSleeping","asleep"}
local stateFlags={"ZombieState","AIState","NPCState","State","Status"}
local awakeStates={awake=true,awakened=true,active=true,activated=true,alerted=true,aggro=true,aggressive=true,
    chasing=true,pursuing=true,hunting=true,moving=true,walking=true,attacking=true}
local sleepingStates={dormant=true,asleep=true,sleeping=true,inactive=true,disabled=true,unawakened=true,
    dead=true,dying=true,despawned=true}
local function zombieSignal(model,humanoid,root)
    local awake=false
    for _,node in ipairs(humanoid and {model,humanoid,root} or {model,root}) do
        if node:GetAttribute("IsDead")==true or node:GetAttribute("Dead")==true
            or node:GetAttribute("Alive")==false then return false,"dead-attribute" end
        for _,name in ipairs(sleepingFlags) do
            if node:GetAttribute(name)==true then return false,"dormant-attribute" end
        end
        for _,name in ipairs(awakeFlags) do
            local value=node:GetAttribute(name)
            -- Generic Active flags can describe unrelated components. A
            -- false generic flag cannot veto a real awake state or motion.
            if value==false and not genericActivity[name] then return false,"not-awakened-attribute" end
            if value==true and not ambiguousActivity[name] then awake=true end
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
        or model:FindFirstChild("RootPart") or model:FindFirstChild("Root")
    local explicit=Rules.zombie(model,false,false)
    if (humanoid and humanoid.Health<=0) or (not humanoid and not explicit)
        or not root or not root:IsA("BasePart") then
        entry.zombieMotion=nil
        return false,"no-live-mover"
    end
    local memory=entry.zombieMotion
    if not memory or memory.root~=root then
        memory={root=root,position=root.Position,at=now,firstSeen=now,continuous=0,replicated=0,awakened=false}
        entry.zombieMotion=memory
    end
    local signal,reason=zombieSignal(model,humanoid,root)
    if signal==false then
        memory.awakened=false
        memory.continuous,memory.replicated=0,0
        memory.firstSeen=now
    elseif signal==true then
        memory.awakened=true
    elseif not memory.awakened then
        local velocity=root.AssemblyLinearVelocity
        local physical=Vector3.new(velocity.X,0,velocity.Z).Magnitude
        local directed=humanoid and humanoid.MoveDirection and humanoid.MoveDirection.Magnitude or 0
        -- A real moving NPC should appear immediately; waiting for three
        -- transform samples was the rc49 false-negative path seen live.
        if physical>=.35 or directed>=.06 then
            memory.awakened=true reason="live-motion-signal"
        -- Explicit zombie identity is authoritative unless the game has
        -- replicated a dormant/dead state. Some live waves expose no separate
        -- awake flag at all, so keep only a short spawn grace.
        elseif explicit and now-(memory.firstSeen or now)>=.35 then
            memory.awakened=true reason="explicit-live-fallback"
        else
            local dt=now-memory.at
            if dt>=.12 and dt<=.7 then
                local displacement=root.Position-memory.position
                local horizontal=Vector3.new(displacement.X,0,displacement.Z).Magnitude
                local speed=horizontal/dt
                local plausible=speed>=.75 and speed<=42
                local movingHumanoid=humanoid and humanoid.WalkSpeed>.1
                local walking=not root.Anchored and movingHumanoid and plausible
                    and (physical>=.25 or directed>.04)
                if walking then
                    memory.walkOrigin=memory.continuous==0 and memory.position or memory.walkOrigin
                    memory.continuous=math.min(memory.continuous+1,2)
                else memory.continuous=0 memory.walkOrigin=nil end
                local walkDelta=memory.walkOrigin and root.Position-memory.walkOrigin
                if memory.continuous>=2 and walkDelta and Vector3.new(walkDelta.X,0,walkDelta.Z).Magnitude>=.45 then
                    memory.awakened=true reason="locomotion-confirmed"
                end
                -- Generic round NPCs still need sustained replicated motion;
                -- this keeps unrelated humanoid rigs and lobby scenery hidden.
                local replicated=plausible and (explicit or (not root.Anchored and movingHumanoid))
                if replicated then
                    if (memory.replicated or 0)==0 then memory.replicatedOrigin=memory.position memory.replicatedTravel=0 end
                    memory.replicated=math.min((memory.replicated or 0)+1,3)
                    memory.replicatedTravel=(memory.replicatedTravel or 0)+horizontal
                else memory.replicated=0 memory.replicatedOrigin=nil memory.replicatedTravel=0 end
                local net=memory.replicatedOrigin and root.Position-memory.replicatedOrigin
                local netTravel=net and Vector3.new(net.X,0,net.Z).Magnitude or 0
                if memory.replicated>=2 and netTravel>=.65 and netTravel>=memory.replicatedTravel*.5 then
                    memory.awakened=true reason="replicated-locomotion-confirmed"
                end
            elseif dt>.7 then
                memory.continuous,memory.replicated=0,0
            end
        end
    end
    memory.position,memory.at=root.Position,now
    return memory.awakened,reason
end
local tags = {Generator = "generators", GeneratorPoint = "generators", pallet = "pallets", PalletPoint = "pallets",
    window = "windows", VaultPoint = "windows", Spike = "hooks", HookPoint = "hooks", UnhookPoint = "hooks",
    Exit = "exits", BearTrap = "traps", Zombie = "zombies"}
local priority = {killer = 1, survivors = 2, traps = 3, zombies = 4, generators = 5, exits = 6, pallets = 7, windows = 8, hooks = 9}
local bodyPartNames={Head=true,Torso=true,UpperTorso=true,LowerTorso=true,
    ["Left Arm"]=true,["Right Arm"]=true,["Left Leg"]=true,["Right Leg"]=true,
    LeftUpperArm=true,LeftLowerArm=true,LeftHand=true,RightUpperArm=true,RightLowerArm=true,RightHand=true,
    LeftUpperLeg=true,LeftLowerLeg=true,LeftFoot=true,RightUpperLeg=true,RightLowerLeg=true,RightFoot=true}
local function part(object)
    if object:IsA("BasePart") then return object end
    if object:IsA("Model") and object.PrimaryPart and object.PrimaryPart:IsDescendantOf(object) then return object.PrimaryPart end
    return object:FindFirstChild("Head") or object:FindFirstChild("HookPoint", true)
        or object:FindFirstChild("Main", true) or object:FindFirstChildWhichIsA("BasePart", true)
end
-- Player ownership must override inferred NPC type even while a character is
-- spawning or its Player.Character reference has not been assigned yet.
local function playerFor(services, object, registry)
    local node = object
    while node and node ~= services.Workspace do
        if node:IsA("Model") then
            local mapped = services.Players:GetPlayerFromCharacter(node)
            if mapped then return mapped end
            local named = registry and registry[node.Name] or services.Players:FindFirstChild(node.Name)
            if named and named:IsA("Player") then return named end
        end
        node = node.Parent
    end
    return nil
end
local function owner(services, object, registry) return playerFor(services, object, registry) ~= nil end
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
    local self = {entries = {}, scope = scope, next = 0, highlightCount = 0,
        entryCount = 0, candidates = {}, colours = {}, colourCount = 0, nextCoverage = 0,
        foreignHighlights=setmetatable({},{__mode="k"}),foreignHighlightCount=0,bodyEdgeCount=0}
    local playerNames, playerInfo, nextPlayerSlot = {}, {}, 0
    local function identity(player, character)
        local info=playerInfo[player]
        if not info then
            nextPlayerSlot+=1
            info={slot=nextPlayerSlot,epoch=0}
            playerInfo[player]=info
        end
        if character and info.character~=character then
            info.character=character
            info.epoch+=1
        end
        return info
    end
    local folder = Instance.new("Folder")
    folder.Name, folder.Parent = "VexedVD_Visuals", S.Workspace
    self.folder = folder
    scope:add(function() folder:Destroy() end)
    local function clearBody(entry)
        if entry.bodyAura then entry.bodyAura:Destroy() entry.bodyAura=nil end
        entry.bodyEdges=nil entry.bodyEdgeCount=0
    end
    local function destroyView(entry)
        clearBody(entry)
        if entry.highlight then entry.highlight:Destroy() entry.highlight = nil end
        if entry.aura then entry.aura:Destroy() entry.aura = nil entry.edges = nil entry.windowSize = nil end
        if entry.billboard then entry.billboard:Destroy() entry.billboard, entry.label = nil, nil end
    end
    local function remove(object, reason)
        local entry = self.entries[object]
        if entry then
            if entry.player then
                hub:record("visual.player-lifecycle",{stage="registry-removed",
                    role=entry.category,team=entry.player.Team and entry.player.Team.Name,
                    currentCharacter=entry.player.Character==object,
                    wasRendered=entry.highlight~=nil,reason=reason or "registry-remove",
                    playerSlot=entry.playerSlot,characterEpoch=entry.characterEpoch},true)
            end
            self.entries[object] = nil
            self.entryCount -= 1
            entry.scope:destroy()
            destroyView(entry)
        end
    end
    local function add(object, category, player)
        if not object or not object:IsDescendantOf(S.Workspace) then return end
        if category == "zombies" then
            if previewRig(S, object) then return end
            local realPlayer = playerFor(S, object, playerNames)
            if realPlayer then
                if realPlayer.Character ~= object or realPlayer == hub.player then return end
                player, category = realPlayer, Rules.role(realPlayer)
                if not category then return end
            end
        end
        if player == hub.player then return end
        local info=player and identity(player,player.Character)
        local old = self.entries[object]
        if old then
            if old.player and not player then
                local role = Rules.role(old.player)
                if role then old.category,old.lastRoleAt = role,os.clock() end
            else
                old.category, old.player = category, player or old.player
                if old.player and category then old.lastRoleAt=os.clock() end
            end
            if info then old.playerSlot,old.characterEpoch=info.slot,info.epoch end
            return
        end
        if self.entryCount >= 768 and not player then
            hub:cover("visuals", "registry-budget", {limit=768})
            return
        end
        local entry = {object = object, category = category, player = player, scope = scope:child(), nextGeometry=0,
            lastRoleAt = player and os.clock() or nil,playerSlot=info and info.slot,
            characterEpoch=info and info.epoch}
        self.entryCount += 1
        hub:record("visual.discovered", {target = object, category = category}, false)
        self.entries[object] = entry
        entry.scope:connect(object.AncestryChanged, function()
            if not object:IsDescendantOf(S.Workspace) then remove(object,"ancestry-removed") end
        end)
        entry.scope:connect(object.AttributeChanged, function() self.next = 0 end)
        entry.scope:connect(object.ChildAdded, function() entry.anchor=nil entry.nextGeometry=0 self.next=0 end)
        entry.scope:connect(object.ChildRemoved, function() entry.anchor=nil entry.nextGeometry=0 self.next=0 end)
    end
    self.add, self.remove = add, remove
    local tagTargets={}
    local function tagged(object, category, tag)
        local target = logical(S, object, category)
        if target then
            add(target, category)
            local entry=self.entries[target]
            if entry then
                tagTargets[tag][object]=target
                entry.tagCount=(entry.tagCount or 0)+1
            end
        end
    end
    for tag, category in pairs(tags) do
        tagTargets[tag]=setmetatable({},{__mode="k"})
        for _, object in ipairs(S.Tags:GetTagged(tag)) do tagged(object, category, tag) end
        scope:connect(S.Tags:GetInstanceAddedSignal(tag), function(object)
            if not tagTargets[tag][object] then tagged(object, category, tag) end
            self.next = 0
        end)
        scope:connect(S.Tags:GetInstanceRemovedSignal(tag), function(object)
            local target=tagTargets[tag][object]
            tagTargets[tag][object]=nil
            local entry=target and self.entries[target]
            if entry then
                entry.tagCount=math.max(0,(entry.tagCount or 0)-1)
                if entry.tagCount==0 and not entry.player and entry.category~="zombies" then remove(target) end
            end
            self.next = 0
        end)
    end
    local players = {}
    local function watchPlayer(player)
        if players[player] then return end
        local own = scope:child()
        players[player] = own
        playerNames[player.Name] = player
        identity(player,player.Character)
        local function attach(character)
            local category = Rules.role(player)
            -- CharacterAdded can arrive before Workspace parenting and ranked
            -- role/team replication can briefly become unavailable. Do not
            -- destroy an existing living teammate solely on that transition;
            -- the periodic reconciliation below recovers the exact character.
            if category then add(character, category, player) end
        end
        if player.Character then attach(player.Character) end
        own:connect(player.CharacterAdded, attach)
        own:connect(player.CharacterRemoving,function(character) remove(character,"character-removing") end)
        own:connect(player:GetPropertyChangedSignal("Character"),function()
            if player.Character then attach(player.Character) end
            self.next=0
        end)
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
        if player.Character then remove(player.Character,"player-left") end
        playerNames[player.Name] = nil
        playerInfo[player] = nil
        if players[player] then players[player]:destroy() players[player] = nil end
    end)
    local function npc(object)
        -- Zombie models can arrive before their Humanoid or HumanoidRootPart.
        if object:IsA("Humanoid") or object:IsA("AnimationController") or (object:IsA("BasePart") and
            (object.Name == "HumanoidRootPart" or object.Name == "Head"
                or object.Name=="RootPart" or object.Name=="Root")) then object = object.Parent end
        if not object or not object:IsA("Model") or not object:IsDescendantOf(S.Workspace) then return end
        if owner(S, object, playerNames) or playerNames[object.Name] then return end
        if Rules.zombie(object, false, hub:roundActive()) then add(object, "zombies") end
    end
    local function trackHighlight(object)
        if object:IsA("Highlight") and not object:IsDescendantOf(folder) then
            self.foreignHighlights[object]=true
        end
    end
    scope:connect(S.Workspace.DescendantAdded,function(object) npc(object) trackHighlight(object) end)
    local scanning, roundScanned = false, hub:roundActive()
    local function scanNpcRigs()
        if scanning then return end
        scanning = true
        task.spawn(function()
            local ok, descendants = pcall(S.Workspace.GetDescendants, S.Workspace)
            if ok then
                for i, object in ipairs(descendants) do
                    if not scope.alive then return end
                    trackHighlight(object)
                    if object:IsA("Humanoid") or object:IsA("AnimationController")
                        or (object:IsA("Model") and object:HasTag("Zombie")) then npc(object) end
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
        local bottom = entry.category == "windows" and entry.anchor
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
        if cfg.style.health and entry.player and not (entry.category == "killer" and cfg.style.carryCue and object:GetAttribute("IsCarrying")) then
            local human=object:FindFirstChildOfClass("Humanoid")
            if human and human.MaxHealth>0 then
                local fraction=human.Health/human.MaxHealth
                if fraction<=.45 then hex="FF687D" elseif fraction<=.75 then hex="F4CD69" end
            end
        end
        local cached=self.colours[hex]
        if not cached then
            if self.colourCount>=32 then table.clear(self.colours) self.colourCount=0 end
            cached=Color3.fromHex(hex)
            self.colours[hex]=cached
            self.colourCount+=1
        end
        return cached
    end
    local function placeTag(entry, now)
        local anchor, object = entry.anchor, entry.object
        local offset = anchor.Size.Y * .5 + 1
        if entry.tagAnchor == anchor and entry.tagOffset and now < (entry.nextGeometry or 0) then
            entry.billboard.StudsOffsetWorldSpace=entry.tagOffset
            return
        end
        if object:IsA("Model") and entry.category ~= "windows" then
            local ok, cf, size = pcall(object.GetBoundingBox, object)
            if ok and size.Y == size.Y and size.Y < 500 and math.abs(cf.Position.Y) < math.huge then
                offset = cf.Position.Y + size.Y * .5 - anchor.Position.Y + 1
            end
        end
        if offset ~= offset or math.abs(offset) == math.huge then offset = 3 end
        entry.tagOffset=Vector3.new(0, math.clamp(offset, .8, 500), 0)
        entry.tagAnchor,entry.nextGeometry=anchor,now+1
        entry.billboard.StudsOffsetWorldSpace=entry.tagOffset
    end
    local function repair(entry, component, reason, now)
        if not entry.player then return end
        entry.repairs=(entry.repairs or 0)+1
        if now<(entry.nextRepairLog or 0) and entry.lastRepairReason==reason then return end
        entry.nextRepairLog,entry.lastRepairReason=now+.5,reason
        hub:record("visual.player-repair",{playerSlot=entry.playerSlot,characterEpoch=entry.characterEpoch,
            role=entry.category,component=component,reason=reason,count=entry.repairs,
            pixelVisibility="unobserved"},true)
    end
    -- A healthy Highlight instance does not prove a visible silhouette. Game
    -- highlights sharing a character and the global engine slot cap can defeat
    -- it. Use thin, always-on-top body edges only during those conflicts.
    -- These adorn the existing live parts: no cloned rig, fill, physics writes,
    -- native-highlight changes or per-frame transform synchronization.
    local function bodyFallback(entry,col,now,budget)
        if entry.bodyAura and entry.bodyAura.Parent~=folder then clearBody(entry) end
        if not entry.bodyAura then
            entry.bodyAura=Instance.new("Folder")
            entry.bodyAura.Name,entry.bodyAura.Parent="VD_PlayerOutlineFallback",folder
            entry.bodyEdges={}
        end
        local present,count={},0
        for index,node in ipairs(entry.object:GetChildren()) do
            if index>64 then break end
            if node:IsA("BasePart") and bodyPartNames[node.Name] and node.Transparency<1
                and node.LocalTransparencyModifier<1 and count<16 and budget>=12 then
                local geometry=Visuals.windowEdges(node.Size)
                if geometry then
                    present[node]=true count+=1 budget-=12
                    local view=entry.bodyEdges[node]
                    if view then
                        for _,edge in ipairs(view.edges) do
                            if edge.Parent~=entry.bodyAura then
                                for _,old in ipairs(view.edges) do old:Destroy() end
                                entry.bodyEdges[node]=nil view=nil break
                            end
                        end
                    end
                    if not view then
                        view={edges={}} entry.bodyEdges[node]=view
                        for i=1,12 do
                            local edge=Instance.new("BoxHandleAdornment")
                            edge.Name,edge.AlwaysOnTop,edge.ZIndex="BodyEdge"..i,true,1
                            edge.Adornee,edge.Parent=node,entry.bodyAura view.edges[i]=edge
                        end
                    end
                    for i,edge in ipairs(view.edges) do
                        edge.Adornee,edge.Color3,edge.Transparency=node,col,(1-hub.cfg.style.strength)*.35
                        if view.size~=node.Size then
                            edge.Size,edge.CFrame=geometry[i].size,CFrame.new(geometry[i].offset)
                        end
                    end
                    view.size=node.Size
                end
            end
        end
        for node,view in pairs(entry.bodyEdges) do
            if not present[node] then
                for _,edge in ipairs(view.edges) do edge:Destroy() end entry.bodyEdges[node]=nil
            end
        end
        entry.bodyEdgeCount=count*12
        if count==0 then clearBody(entry) end
        return count*12
    end
    function self:step(now)
        local activeRound = hub:roundActive()
        if activeRound and not roundScanned then
            roundScanned = true
            scanNpcRigs()
        elseif not activeRound and roundScanned then
            roundScanned = false
            for _, entry in pairs(self.entries) do
                if entry.category == "zombies" then
                    entry.zombieMotion=nil entry.zombieLastWake=nil
                    entry.zombieFilterSamples,entry.nextZombieFilterSample=nil,nil
                    destroyView(entry)
                end
            end
        end
        if now < self.next then return end
        self.next = now + .2
        local camera = S.Workspace.CurrentCamera
        if not camera then return end
        -- Camera-only intro/spectator/zoom transitions must not evict nearby
        -- teammates from the player's configured range (recorded 5k/9k jumps).
        local playerOrigin=camera.CFrame.Position
        local playerOriginKind="camera-fallback"
        local localCharacter=hub.player.Character
        local localRoot=localCharacter and part(localCharacter)
        if activeRound and localRoot and localRoot:IsA("BasePart") and localRoot:IsDescendantOf(S.Workspace) then
            playerOrigin,playerOriginKind=localRoot.Position,"local-character"
        end
        -- A destroyed Folder or Highlight reference is still non-nil. Never
        -- try to reparent a Destroy()-locked instance; rebuild our own views.
        if folder.Parent~=S.Workspace then
            for _,entry in pairs(self.entries) do destroyView(entry) end
            folder:Destroy()
            folder=Instance.new("Folder")
            folder.Name,folder.Parent="VexedVD_Visuals",S.Workspace
            self.folder=folder
            hub:record("visual.root-repair",{reason="owned-root-detached",pixelVisibility="unobserved"},true)
        end
        -- Reconcile the exact Player.Character every visual tick: a character
        -- can be spawned before Workspace parenting or briefly reparented,
        -- and neither event guarantees another CharacterAdded notification.
        -- No NPC may be promoted unless it is the player's current character.
        for player in pairs(players) do
            local character = player.Character
            identity(player,character)
            if player.Parent and player ~= hub.player and character
                and character:IsDescendantOf(S.Workspace) then
                local category = Rules.role(player)
                if category and not self.entries[character] then add(character,category,player) end
            end
        end
        local candidates = self.candidates
        table.clear(candidates)
        local foreignCount=0
        for highlight in pairs(self.foreignHighlights) do
            if not highlight:IsDescendantOf(S.Workspace) or highlight:IsDescendantOf(folder) then
                self.foreignHighlights[highlight]=nil
            else foreignCount+=1 end
        end
        self.foreignHighlightCount=foreignCount
        for object, entry in pairs(self.entries) do
            if entry.category == "zombies" then
                local realPlayer = playerFor(S, object, playerNames)
                if realPlayer and realPlayer ~= hub.player and realPlayer.Character == object then
                    entry.player, entry.category = realPlayer, Rules.role(realPlayer)
                elseif realPlayer or previewRig(S, object) then
                    remove(object)
                end
            end
            if entry.player and (not entry.player.Parent or entry.player.Character~=object) then
                remove(object,"character-replaced")
            end
            if not self.entries[object] or not object:IsDescendantOf(S.Workspace) then remove(object,"ancestry-removed")
            else
                if entry.player then
                    local info=identity(entry.player,object)
                    entry.playerSlot,entry.characterEpoch=info.slot,info.epoch
                    local role=Rules.role(entry.player)
                    if role then
                        entry.category,entry.lastRoleAt=role,now
                    elseif not (activeRound and entry.player.Character==object
                        and not entry.player.Team
                        and entry.category and entry.lastRoleAt
                        and now-entry.lastRoleAt <= 1.2) then
                        -- Prevent stale classification indefinitely: only a
                        -- short, current-character, in-round replication gap
                        -- may retain the previous player outline.
                        entry.category=nil
                    end
                end
                local anchor=entry.anchor
                if not anchor or not anchor:IsDescendantOf(object) and anchor ~= object then
                    anchor = entry.category == "windows" and object:FindFirstChild("Bottom", true) or part(object)
                    entry.anchor=anchor
                end
                local mode = hub.cfg.modes[entry.category] or 0
                local humanoid = object:FindFirstChildOfClass("Humanoid")
                local dead = entry.player and (entry.player:GetAttribute("IsDead") == true or entry.player:GetAttribute("HasEscaped") == true)
                if humanoid and humanoid.Health <= 0 then dead = true end
                if entry.category == "pallets" and object:GetAttribute("PalletState") == "Broken" then dead = true end
                if entry.category == "generators" then
                    if Rules.completedGenerator(object) then dead = true end
                end
                local held = entry.category == "traps" and owner(S, object, playerNames)
                local sleeping=false
                if entry.category == "zombies" then
                    local awake,reason=false,"round-inactive"
                    if activeRound then awake,reason=zombieAwake(entry,now) end
                    sleeping=not awake
                    if sleeping and (entry.zombieFilterSamples or 0)<3
                        and now>=(entry.nextZombieFilterSample or 0) then
                        entry.zombieFilterSamples=(entry.zombieFilterSamples or 0)+1
                        entry.nextZombieFilterSample=now+30
                        local root=object:FindFirstChild("HumanoidRootPart") or object.PrimaryPart
                            or object:FindFirstChild("RootPart") or object:FindFirstChild("Root")
                        local memory=entry.zombieMotion
                        hub:record("visual.zombie-filter",{reason=reason,hasHumanoid=humanoid~=nil,
                            health=humanoid and humanoid.Health,walkSpeed=humanoid and humanoid.WalkSpeed,
                            hasRoot=root~=nil,rootAnchored=root and root:IsA("BasePart") and root.Anchored,
                            velocityAvailable=root and root:IsA("BasePart") and root.AssemblyLinearVelocity.Magnitude>.5 or false,
                            walkingSamples=memory and memory.continuous,
                            replicatedSamples=memory and memory.replicated,
                            explicitIdentity=Rules.zombie(object,false,false),
                            observationOnly=true},false)
                    end
                    if entry.zombieLastWake ~= awake then
                        if awake or entry.zombieLastWake==true then
                            hub:record("visual.zombie-awake",{target=object,awake=awake,reason=reason},false)
                        end
                        entry.zombieLastWake=awake
                    end
                end
                if entry.category and mode > 0 and not dead and not held and not sleeping and anchor and anchor:IsA("BasePart") then
                    local nearPlayer=entry.player or entry.category=="zombies"
                    local origin=nearPlayer and playerOrigin or camera.CFrame.Position
                    local distance = (anchor.Position - origin).Magnitude
                    entry.distanceOrigin=nearPlayer and playerOriginKind or "camera"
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
            return a.distance + (priority[a.category] or 10) * 2 < b.distance + (priority[b.category] or 10) * 2
        end)
        local active, windowInstances, bodyEdges = 0, 0, 0
        for index, entry in ipairs(candidates) do
            local col = colour(entry)
            if entry.player then
                local conflict=foreignCount+(self.highlightCount or 0)>=240
                if not conflict then
                    for highlight in pairs(self.foreignHighlights) do
                        local target=highlight.Adornee or highlight.Parent
                        if highlight.Enabled~=false and target and (target==entry.object
                            or target:IsDescendantOf(entry.object)) then conflict=true break end
                    end
                end
                if conflict then entry.bodyFallbackUntil=now+.6 end
                local needed=conflict or now<(entry.bodyFallbackUntil or 0)
                if needed and bodyEdges<960 then bodyEdges+=bodyFallback(entry,col,now,960-bodyEdges)
                else clearBody(entry) end
                if needed~=entry.lastBodyFallback then
                    entry.lastBodyFallback=needed
                    hub:record("visual.player-fallback",{playerSlot=entry.playerSlot,characterEpoch=entry.characterEpoch,
                        active=needed,edges=entry.bodyEdgeCount,foreignHighlights=foreignCount,
                        reason=needed and "native-highlight-or-slot-conflict" or "conflict-cleared",
                        pixelVisibility="unobserved"},false)
                end
            end
            -- Destroy disabled highlights: even disabled instances use engine slots.
            if active < 96 then
                if entry.category == "windows" then
                    -- Budget actual adornment instances, not only target count.
                    if entry.highlight then entry.highlight:Destroy() entry.highlight = nil end
                    local size=entry.anchor.Size
                    local geometry=entry.windowSize == size and entry.windowGeometry or Visuals.windowEdges(size)
                    if geometry and windowInstances+12<=192 then
                        if not entry.aura then
                            entry.aura=Instance.new("Folder")
                            entry.aura.Name,entry.aura.Parent="VD_WindowOutline",folder
                            entry.edges={}
                            for i=1,12 do
                                local edge=Instance.new("BoxHandleAdornment")
                                edge.Name,edge.AlwaysOnTop,edge.ZIndex="Edge"..i,true,1
                                edge.Parent=entry.aura
                                entry.edges[i]=edge
                            end
                            hub:record("visual.window",{target=entry.object,anchor=entry.anchor,
                                size=size,renderer="vault-surface-hollow-edges"},false)
                        end
                        for i,edge in ipairs(entry.edges) do
                            edge.Adornee=entry.anchor
                            if entry.windowSize~=size or entry.windowAnchor~=entry.anchor then
                                edge.Size=geometry[i].size
                                edge.CFrame=CFrame.new(geometry[i].offset)
                            end
                            edge.Color3,edge.Transparency=col,(1-hub.cfg.style.strength)*.35
                        end
                        entry.windowSize,entry.windowGeometry,entry.windowAnchor=size,geometry,entry.anchor
                        windowInstances+=12
                        active+=1
                    elseif entry.aura then
                        entry.aura:Destroy() entry.aura=nil entry.edges=nil entry.windowSize=nil
                    end
                else
                if entry.highlight and entry.highlight.Parent~=folder then
                    entry.highlight:Destroy() entry.highlight=nil
                    repair(entry,"outline","detached-highlight",now)
                end
                local fresh=entry.highlight==nil
                if fresh then
                    entry.highlight = Instance.new("Highlight")
                    entry.highlight.Name, entry.highlight.Adornee = "VD_" .. entry.category, entry.object
                    entry.highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                    entry.highlight.Parent = folder
                end
                if not fresh and (entry.highlight.Enabled~=true or entry.highlight.Adornee~=entry.object
                    or entry.highlight.DepthMode~=Enum.HighlightDepthMode.AlwaysOnTop
                    or entry.highlight.FillTransparency~=1) then
                    repair(entry,"outline","changed-highlight-state",now)
                end
                entry.highlight.Name="VD_"..entry.category
                entry.highlight.Adornee=entry.object
                entry.highlight.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop
                entry.highlight.Enabled=true
                active = active + 1
                entry.highlight.FillTransparency = 1
                entry.highlight.OutlineTransparency = (1 - hub.cfg.style.strength) * .35
                entry.highlight.FillColor, entry.highlight.OutlineColor = col, col
                end
            else
                if entry.highlight then entry.highlight:Destroy() entry.highlight = nil end
                if entry.aura then entry.aura:Destroy() entry.aura = nil entry.edges = nil entry.windowSize = nil end
                if not entry.budgetLogged then hub:record("visual.budget",{target = entry.object,category = entry.category},false) entry.budgetLogged = true end
            end
            if entry.mode == 2 and index <= 128 then
                if entry.billboard and (entry.billboard.Parent~=folder or not entry.label or entry.label.Parent~=entry.billboard) then
                    entry.billboard:Destroy() entry.billboard,entry.label=nil,nil
                    repair(entry,"tag","detached-billboard-or-label",now)
                end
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
                entry.billboard.Enabled,entry.billboard.AlwaysOnTop=true,true
                entry.label.Visible,entry.label.TextTransparency=true,0
                entry.billboard.Adornee, entry.billboard.MaxDistance = entry.anchor, entry.maxDistance
                -- Width only grows for the killer identity; all other tags
                -- and both hollow-outline render modes remain unchanged.
                entry.billboard.Size = UDim2.fromOffset(entry.category == "killer" and 360 or 240, 27)
                entry.label.Text = Rules.text(entry.category, entry.object, entry.player)
                entry.label.TextSize, entry.label.TextColor3 = hub.cfg.style.tagSize, col
                placeTag(entry,now)
            elseif entry.billboard then
                entry.billboard:Destroy() entry.billboard, entry.label = nil, nil
            end
        end
        -- Only player-view transitions are recorded, not a 5-Hz per-player
        -- stream. This distinguishes real registry/role/distance dropouts from
        -- Highlight objects which exist but may not be visible to the engine.
        for object,entry in pairs(self.entries) do
            if entry.player and entry.player~=hub.player then
                local highlight=entry.highlight
                local shown=highlight~=nil and highlight.Parent==folder and highlight.Enabled
                    and highlight.Adornee==object and highlight.DepthMode==Enum.HighlightDepthMode.AlwaysOnTop
                if shown~=entry.lastShown then
                    local role=entry.category
                    local mode=role and hub.cfg.modes[role] or 0
                    local anchor=entry.anchor
                    local human=object:FindFirstChildOfClass("Humanoid")
                    local dist=anchor and anchor:IsA("BasePart")
                        and (anchor.Position-playerOrigin).Magnitude or nil
                    local limit=hub.cfg.style.playerDistance
                    local reason=shown and "highlight-created"
                        or entry.player.Character~=object and "character-replaced"
                        or not role and "role-unresolved"
                        or mode==0 and "mode-off"
                        or not anchor and "anchor-unavailable"
                        or human and human.Health<=0 and "humanoid-dead"
                        or entry.player:GetAttribute("IsDead")==true and "player-dead"
                        or entry.player:GetAttribute("HasEscaped")==true and "escaped"
                        or dist and dist>limit and "outside-distance"
                        or "not-rendered-other"
                    entry.lastShown=shown
                    hub:record("visual.player-visibility",{rendered=shown,reason=reason,
                        role=role,mode=mode,team=entry.player.Team and entry.player.Team.Name,
                        currentCharacter=entry.player.Character==object,
                        playerSlot=entry.playerSlot,characterEpoch=entry.characterEpoch,
                        distance=dist,maxDistance=limit,distanceOrigin=playerOriginKind,
                        cameraDistance=anchor and (anchor.Position-camera.CFrame.Position).Magnitude or nil,
                        note=shown and "highlight-instance-created-not-pixel-proof" or nil},true)
                end
                -- Direct character children only, at most 64 every two seconds;
                -- emit only changed state. A healthy instance is not pixel proof.
                if now>=(entry.nextHealth or 0) then
                    entry.nextHealth=now+2
                    local bodyParts,opaqueParts,nativeHighlights=0,0,0
                    for i,node in ipairs(object:GetChildren()) do
                        if i>64 then break end
                        if node:IsA("BasePart") then
                            bodyParts+=1
                            if node.Transparency<1 and node.LocalTransparencyModifier<1 then opaqueParts+=1 end
                        elseif node:IsA("Highlight") then nativeHighlights+=1 end
                    end
                    local signature=table.concat({tostring(shown),tostring(entry.category),tostring(hub.cfg.modes[entry.category]),
                        tostring(entry.player.Character==object),tostring(bodyParts),tostring(opaqueParts),tostring(nativeHighlights)},":")
                    if signature~=entry.lastHealth then
                        entry.lastHealth=signature
                        hub:record("visual.player-health",{playerSlot=entry.playerSlot,characterEpoch=entry.characterEpoch,
                            role=entry.category,currentCharacter=entry.player.Character==object,outlineHealthy=shown,
                            bodyParts=bodyParts,opaqueBodyParts=opaqueParts,nativeChildHighlights=nativeHighlights,
                            distanceOrigin=playerOriginKind,pixelVisibility="unobserved"},false)
                    end
                end
            end
        end
        self.highlightCount = active
        self.windowInstances=windowInstances
        self.bodyEdgeCount=bodyEdges
        if now>=self.nextCoverage then
            self.nextCoverage=now+2
            local counts={}
            for _,entry in pairs(self.entries) do
                local c=entry.category or "inactive"
                counts[c]=counts[c] or {known=0,rendered=0,tags=0}
                counts[c].known+=1
                if entry.highlight or entry.aura then counts[c].rendered+=1 end
                if entry.label then counts[c].tags+=1 end
            end
            hub:cover("visuals","render-observed",{categories=counts,rendered=active,windowEdges=windowInstances})
        end
    end
    scope:add(function()
        for object in pairs(self.entries) do remove(object) end
        table.clear(players)
        table.clear(playerNames)
        table.clear(playerInfo)
        table.clear(self.candidates)
        table.clear(self.colours)
        table.clear(tagTargets)
    end)
    return self
end
return Visuals

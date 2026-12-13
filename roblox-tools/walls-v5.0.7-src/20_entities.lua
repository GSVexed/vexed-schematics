-- ---------- entity classification ----------
function U.containsAny(text, list)
    text = tostring(text or ""):lower()
    for _,token in ipairs(list) do if text:find(token,1,true) then return true end end
    return false
end
function U.creatureRigEvidence(model)
    if not model or not model:IsA("Model") then return false,false,false end
    local hum=model:FindFirstChildOfClass("Humanoid")
    local controller=model:FindFirstChildOfClass("AnimationController")
    local root=model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Root")
        or model:FindFirstChild("RootPart") or model.PrimaryPart
    local head=model:FindFirstChild("Head",true) or model:FindFirstChild("Skull",true)
        or model:FindFirstChild("Face",true) or model:FindFirstChild("Muzzle",true)
        or model:FindFirstChild("Snout",true)
    local animated=hum~=nil or controller~=nil
    local shaped=root~=nil and head~=nil
    return animated or shaped,animated,shaped
end
function U.hasCreatureRig(model)
    local rig=U.creatureRigEvidence(model)
    return rig==true
end
function U.strongCreatureRig(model)
    local _,animated,shaped=U.creatureRigEvidence(model)
    if model and model:FindFirstChildOfClass("Humanoid") then return true end
    return animated and shaped
end
local occupiedSeatCache=setmetatable({}, {__mode="k"})
function U.ownedCreature(model)
    if not model or not model:IsA("Model") then return false end
    local uid=LocalPlayer.UserId
    local uname=LocalPlayer.Name:lower()
    for _,name in ipairs({"OwnerUserId","OwnerId","UserId","PlayerUserId"}) do
        local v=model:GetAttribute(name)
        if tonumber(v)==uid then return true end
        local child=model:FindFirstChild(name)
        if child and (child:IsA("StringValue") or child:IsA("NumberValue")
            or child:IsA("IntValue")) and tonumber(child.Value)==uid then return true end
    end
    for _,name in ipairs({"Owner","OwnerName","PlayerName"}) do
        local v=model:GetAttribute(name)
        if type(v)=="string" and v:lower()==uname then return true end
        local child=model:FindFirstChild(name)
        if child and (child:IsA("StringValue") or child:IsA("NumberValue")
            or child:IsA("IntValue")) and tostring(child.Value):lower()==uname then return true end
    end
    local localHum=LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    if not localHum then return false end
    local t=now()
    local cached=occupiedSeatCache[model]
    if cached and cached.humanoid==localHum and cached.expires>t then return cached.value end
    local seated=false
    for _,d in ipairs(model:GetDescendants()) do
        if (d:IsA("Seat") or d:IsA("VehicleSeat")) and d.Occupant==localHum then
            seated=true
            break
        end
    end
    occupiedSeatCache[model]={humanoid=localHum,value=seated,expires=t+(seated and 0.18 or 0.35)}
    return seated
end
-- Health lookup is hot for ESP and aim. Cache both hits and misses briefly,
-- while refreshing promptly when a model streams a new Humanoid or Value.
local healthObjectCache=setmetatable({}, {__mode="k"})
function U.getHealthObject(model)
    if not model then return nil end
    local t=now()
    local record=healthObjectCache[model]
    if record and record.expires>t
        and (not record.object or record.object:IsDescendantOf(model)) then
        return record.object
    end
    local h=model:FindFirstChildOfClass("Humanoid") or model:FindFirstChildWhichIsA("Humanoid",true)
    if not h then
        for _,name in ipairs({"Health","HP","HitPoints","health","hp"}) do
            local value=model:FindFirstChild(name,true)
            if value and (value:IsA("NumberValue") or value:IsA("IntValue")) then
                h=value
                break
            end
        end
    end
    healthObjectCache[model]={object=h,expires=t+(h and 0.6 or 0.4)}
    return h
end
function U.directEntityId(model)
    if not model then return nil end
    for _,name in ipairs(CONST.directIdAttrs) do
        local v=model:GetAttribute(name)
        if type(v)=="number" or type(v)=="string" then return tostring(v) end
        local child=model:FindFirstChild(name)
        if child and (child:IsA("StringValue") or child:IsA("IntValue") or child:IsA("NumberValue")) then
            return tostring(child.Value)
        end
    end
    if tostring(model.Name):match("^%d+$") then return tostring(model.Name) end
end
local creatureIdCache=setmetatable({}, {__mode="k"})
function U.creatureEntityId(model)
    if not model then return nil end
    -- Fast direct IDs may appear or change with streaming; read before cache.
    local direct=U.directEntityId(model)
    if direct then
        creatureIdCache[model]={id=direct,expires=now()+2.0}
        return direct
    end
    local t=now()
    local cached=creatureIdCache[model]
    if cached and cached.expires>t then return cached.id end
    local scanned=0
    for _,d in ipairs(model:GetDescendants()) do
        if d:IsA("Model") then
            local id=U.directEntityId(d)
            if id then
                creatureIdCache[model]={id=id,expires=t+2.0}
                return id
            end
        end
        scanned+=1
        if scanned>=180 then break end
    end
    -- Missing IDs are common on cosmetic rigs. Never allocate descendants on
    -- every RenderStep; a short expiry still permits late species metadata.
    creatureIdCache[model]={id=nil,expires=t+0.8}
    return nil
end
-- Death watchers have model-scoped ownership. Never add thousands of mob
-- connections to the hub's lifetime-wide UI/global signal list.
function U.releaseDeathWatch(model)
    local watchers=hub.runtime.deathWatchConnections[model]
    if watchers then
        for _,connection in ipairs(watchers) do
            pcall(function() connection:Disconnect() end)
        end
        hub.runtime.deathWatchConnections[model]=nil
        hub.runtime.deathWatchCount=math.max(0,hub.runtime.deathWatchCount-#watchers)
    end
    hub.runtime.deathWatched[model]=nil
end
-- Per-instance death state: corpses can retain rigged parts and stale
-- Health objects, but must never be reacquired until a new model spawns.
function U.markDead(model,reason)
    if not model or hub.runtime.deadModels[model] then return end
    -- Some streamed actors initially report Health=0 / Alive=false before
    -- their authoritative values arrive. Only those provisional reports may
    -- be cleared by later positive evidence; explicit death events stay final.
    local provisional=reason=="alive false" or reason=="alive BoolValue false"
        or reason=="humanoid health 0" or reason=="health value 0"
        or reason=="health attribute 0" or reason=="health already zero"
        or reason=="Humanoid.HealthChanged" or reason=="health Value changed"
    hub.runtime.deadModels[model]={reason=reason,provisional=provisional,at=now()}
    if U.registryDeath then U.registryDeath(model,reason) end
    U.releaseDeathWatch(model)
    hub.deathDiagnostics=hub.deathDiagnostics or {evicted=0,lastReason="none"}
    hub.deathDiagnostics.evicted+=1
    hub.deathDiagnostics.lastReason=reason or "observed dead"
    if type(hub.onTargetDeath)=="function" then hub.onTargetDeath(model,reason) end
end
function U.explicitDead(model)
    if not model or not model.Parent then return true end
    if hub.runtime.retiredPlayerCharacters[model] then return true end
    local tombstone=hub.runtime.deadModels[model]
    if tombstone then
        if type(tombstone)=="table" and tombstone.provisional
            and now()-(tombstone.at or 0)>0.22 then
            local health=U.getHealthObject(model)
            local positive=health and ((health:IsA("Humanoid") and health.Health>0
                and health:GetState()~=Enum.HumanoidStateType.Dead)
                or ((health:IsA("NumberValue") or health:IsA("IntValue")) and health.Value>0))
            local liveFlag=model:GetAttribute("Alive")==true
                or model:GetAttribute("IsAlive")==true
            local notAlive=model:GetAttribute("Alive")==false
                or model:GetAttribute("IsAlive")==false
            local explicitKill=model:GetAttribute("Dead")==true or model:GetAttribute("IsDead")==true
                or model:GetAttribute("Eliminated")==true or model:GetAttribute("Killed")==true
            for _,name in ipairs({"Dead","IsDead","Killed","Eliminated"}) do
                local flag=model:FindFirstChild(name)
                if flag and flag:IsA("BoolValue") and flag.Value then explicitKill=true break end
            end
            for _,name in ipairs({"Alive","IsAlive"}) do
                local flag=model:FindFirstChild(name)
                if flag and flag:IsA("BoolValue") and flag.Value==false then notAlive=true end
                if flag and flag:IsA("BoolValue") and flag.Value==true then liveFlag=true end
            end
            if (liveFlag or (positive and not notAlive)) and not explicitKill then
                hub.runtime.deadModels[model]=nil
                if U.registryRevive then U.registryRevive(model,"positive health evidence") end
                hub.deathDiagnostics.recovered=(hub.deathDiagnostics.recovered or 0)+1
            end
        end
        if hub.runtime.deadModels[model] then return true end
    end
    local currentPlayer=Players:GetPlayerFromCharacter(model)~=nil
    -- Do not interpret a player's armour/item IDs as wildlife death IDs.
    if not currentPlayer then
        local entityId=U.creatureEntityId(model)
        if entityId and hub.wildlifeDeadById[entityId] then
            U.markDead(model,"AnimalEvent death")
            return true
        end
        local n=model.Name:lower():gsub("[%s_%-]","")
        if n:find("corpse",1,true) or n:find("carcass",1,true)
            or n:find("remains",1,true) then
            U.markDead(model,"corpse model")
            return true
        end
    end
    for _,name in ipairs({"Dead","IsDead","Died","Defeated","Eliminated","Killed"}) do
        if model:GetAttribute(name)==true then U.markDead(model,"dead flag") return true end
        local child=model:FindFirstChild(name)
        if child and child:IsA("BoolValue") and child.Value==true then
            U.markDead(model,"dead BoolValue")
            return true
        end
    end
    for _,name in ipairs({"Alive","IsAlive"}) do
        if model:GetAttribute(name)==false then U.markDead(model,"alive false") return true end
        local child=model:FindFirstChild(name)
        if child and child:IsA("BoolValue") and child.Value==false then
            U.markDead(model,"alive BoolValue false")
            return true
        end
    end
    for _,name in ipairs({"State","Status","LifeState","EntityState"}) do
        local attribute=model:GetAttribute(name)
        if type(attribute)=="string" and CONST.deathStateTokens[attribute:lower()] then
            U.markDead(model,"dead state")
            return true
        end
        local child=model:FindFirstChild(name)
        if child and child:IsA("StringValue")
            and CONST.deathStateTokens[tostring(child.Value):lower()] then
            U.markDead(model,"dead StringValue state")
            return true
        end
    end
    local h=U.getHealthObject(model)
    if h and h:IsA("Humanoid") then
        if h.Health<=0 then U.markDead(model,"humanoid health 0") return true end
        local ok,state=pcall(function() return h:GetState() end)
        if ok and state==Enum.HumanoidStateType.Dead then
            U.markDead(model,"humanoid dead state")
            return true
        end
    elseif h and (h:IsA("NumberValue") or h:IsA("IntValue")) and h.Value<=0 then
        U.markDead(model,"health value 0")
        return true
    end
    -- Check each attribute independently; Health/HP can coexist on Walls rigs.
    for _,name in ipairs({"Health","HP","HitPoints","health","hp"}) do
        local n=model:GetAttribute(name)
        if type(n)=="number" and n<=0 then
            U.markDead(model,"health attribute 0")
            return true
        end
    end
    return false
end
function U.alive(model)
    return not U.explicitDead(model)
end
function U.playerFromCharacter(model)
    if not model then return nil end
    return Players:GetPlayerFromCharacter(model)
end
-- Gear, layered outfits and cosmetic rigs often live inside the player's Model.
-- Never treat any of their descendants as standalone wildlife or world props.
function U.playerCharacterAncestor(obj)
    local cursor=obj
    while cursor and cursor~=Workspace do
        if cursor:IsA("Model") then
            local owner=Players:GetPlayerFromCharacter(cursor)
            if owner then return owner,cursor end
            local retiredOwner=hub.runtime.retiredPlayerCharacters[cursor]
            if retiredOwner then return retiredOwner,cursor end
        end
        cursor=cursor.Parent
    end
    return nil
end

-- Unified, read-only identity ledger. ESP and aim still retain their proven
-- fast caches, but every confirmed living actor now shares a canonical record.
-- Records never contain a reference back to their model: weak keys can expire.
local function entityEvent(kind,model,source)
    local registry=hub.entityRegistry
    registry.eventCursor=(registry.eventCursor%128)+1
    registry.events[registry.eventCursor]={
        at=math.floor(now()*100+0.5)/100,
        kind=kind,
        actor=model and tostring(model.Name):sub(1,64) or "?",
        source=tostring(source or ""):sub(1,36)
    }
end
function U.registryUpsert(model,category,player,source)
    if not hub.active or not model or not model:IsA("Model") or not model.Parent then return nil end
    if category~="EnemyPlayer" and category~="FriendlyPlayer"
        and category~="Boss" and category~="Elite" and category~="Mob" then return nil end
    local isPlayer=category=="EnemyPlayer" or category=="FriendlyPlayer"
    if isPlayer then
        player=player or Players:GetPlayerFromCharacter(model)
        if not player or player==LocalPlayer or player.Character~=model then return nil end
    elseif U.playerCharacterAncestor(model) or U.ownedCreature(model) then
        return nil
    end
    local registry=hub.entityRegistry
    local record=registry.records[model]
    local t=now()
    if not record then
        record={category=category,state="observed",firstSeen=t,updated=t,
            source=tostring(source or "unknown"),userId=isPlayer and player.UserId or nil,
            confidence=isPlayer and 1 or 0.8}
        registry.records[model]=record
        registry.stats.created+=1
        entityEvent("SEEN",model,source)
    else
        if record.category~=category then
            if (record.category=="EnemyPlayer" or record.category=="FriendlyPlayer")~=isPlayer then
                registry.stats.conflicts+=1
                return nil
            end
            record.category=category
            entityEvent("RECLASSIFY",model,source)
        end
        record.updated=t
        record.source=tostring(source or record.source)
        record.userId=isPlayer and player.UserId or nil
        registry.stats.updates+=1
    end
    if record.state~="dead" then
        record.state="alive"
    elseif U.alive(model) then
        record.state="alive"
        registry.stats.revivals+=1
        entityEvent("REVIVED",model,"validated alive")
    else
        return record
    end
    if not isPlayer then
        -- The old tables are compatibility mirrors, not separate classifiers.
        hub.combatCandidates[model]=true
        hub.combatTargets[model]=category
        hub.trackedWorld[model]=category
    end
    return record
end
function U.registryDeath(model,reason)
    local registry=hub.entityRegistry
    local record=model and registry.records[model]
    if record and record.state~="dead" then
        record.state="dead"
        record.updated=now()
        record.lastReason=reason
        registry.stats.deaths+=1
        entityEvent("DEAD",model,reason)
    end
end
function U.registryRevive(model,reason)
    local registry=hub.entityRegistry
    local record=model and registry.records[model]
    if record and record.state=="dead" then
        record.state="observed"
        record.updated=now()
        registry.stats.revivals+=1
        entityEvent("RECOVERED",model,reason)
    end
end
function U.registryForget(model,reason)
    local registry=hub.entityRegistry
    if model and registry.records[model] then
        registry.records[model]=nil
        registry.stats.streamed+=1
        entityEvent("STREAMED",model,reason)
    end
end
function hub:debugEntityRegistry(maxDistance)
    local limit=math.clamp(tonumber(maxDistance) or 600,60,2500)
    local own=LocalPlayer.Character and U.getRoot and U.getRoot(LocalPlayer.Character)
    local cam=Workspace.CurrentCamera
    local origin=own and own.Position or (cam and cam.CFrame.Position)
    local report={version=VERSION,range=limit,alive=0,dead=0,observed=0,
        players=0,mobs=0,mirrored=0,missingESP=0,aimEligible=0,
        stats=deepCopy(self.entityRegistry.stats),examples={}}
    for model,record in pairs(self.entityRegistry.records) do
        if model and model.Parent and record then
            local root=U.getRoot and U.getRoot(model)
            local distance=origin and root and (root.Position-origin).Magnitude or math.huge
            if distance<=limit or (record.userId and not root) then
                if record.state=="dead" then report.dead+=1
                elseif record.state=="alive" then report.alive+=1
                else report.observed+=1 end
                if record.userId then report.players+=1 else report.mobs+=1 end
                if record.state=="alive" then
                    if record.userId or self.combatTargets[model]==record.category then
                        report.mirrored+=1
                    end
                    if self.highlights[model]==nil then
                        report.missingESP+=1
                        if #report.examples<12 then
                            report.examples[#report.examples+1]={
                                category=record.category,name=model.Name,
                                distance=distance<math.huge and math.floor(distance+0.5) or -1,
                                source=record.source
                            }
                        end
                    end
                    if record.category=="EnemyPlayer" or record.category=="Mob"
                        or record.category=="Elite" or record.category=="Boss" then
                        report.aimEligible+=1
                    end
                end
            end
        end
    end
    return report
end

-- Death events remove an outline/lock as soon as Humanoid or custom health
-- reports zero; polling remains a fallback for unknown Walls mob controllers.
function U.watchDeathModel(model)
    if not hub.active or not model or not model.Parent
        or hub.runtime.deadModels[model] then return end
    local h=U.getHealthObject(model)
    if not h then
        if hub.runtime.deathWatched[model] then U.releaseDeathWatch(model) end
        return
    end
    if hub.runtime.deathWatched[model]==h then return end
    U.releaseDeathWatch(model)
    local watchers={}
    local function watch(signal,fn)
        local ok,c=pcall(function() return signal:Connect(fn) end)
        if ok and c then watchers[#watchers+1]=c end
    end
    if h:IsA("Humanoid") then
        watch(h.Died,function()
            if hub.active then U.markDead(model,"Humanoid.Died") end
        end)
        watch(h.HealthChanged,function(health)
            if hub.active and health<=0 then U.markDead(model,"Humanoid.HealthChanged") end
        end)
    elseif h:IsA("NumberValue") or h:IsA("IntValue") then
        watch(h:GetPropertyChangedSignal("Value"),function()
            if hub.active and h.Value<=0 then U.markDead(model,"health Value changed") end
        end)
    end
    hub.runtime.deathWatched[model]=h
    hub.runtime.deathWatchConnections[model]=watchers
    hub.runtime.deathWatchCount+=#watchers
    -- Handle health reaching zero between registration and connecting.
    if (h:IsA("Humanoid") and h.Health<=0)
        or ((h:IsA("NumberValue") or h:IsA("IntValue")) and h.Value<=0) then
        U.markDead(model,"health already zero")
    end
end
local function retirePlayerCharacter(player,model)
    if not model then return end
    local childConnection=hub.runtime.characterChildConnections[model]
    if childConnection then
        pcall(function() childConnection:Disconnect() end)
        hub.runtime.characterChildConnections[model]=nil
    end
    hub.runtime.retiredPlayerCharacters[model]=player
    U.markDead(model,"old player character")
end
local function releasePlayerLifecycle(player)
    local connections=hub.runtime.playerLifecycleConnections[player]
    if connections then
        for _,c in ipairs(connections) do pcall(function() c:Disconnect() end) end
        hub.runtime.playerLifecycleConnections[player]=nil
    end
    hub.runtime.playerLifecycleWatched[player]=nil
end
local function watchPlayerLifecycle(player)
    if hub.runtime.playerLifecycleWatched[player] then return end
    hub.runtime.playerLifecycleWatched[player]=true
    local lastCharacter=nil
    local function registerCharacter(model)
        if not model then return end
        if lastCharacter and lastCharacter~=model then retirePlayerCharacter(player,lastCharacter) end
        lastCharacter=model
        if player~=LocalPlayer then
            U.registryUpsert(model,isFriendly(player) and "FriendlyPlayer" or "EnemyPlayer",player,"player-spawn")
        end
        U.watchDeathModel(model)
        local old=hub.runtime.characterChildConnections[model]
        if old then pcall(function() old:Disconnect() end) end
        hub.runtime.characterChildConnections[model]=model.ChildAdded:Connect(function(child)
            if hub.active and (child:IsA("Humanoid") or child:IsA("NumberValue")
                or child:IsA("IntValue")) then U.watchDeathModel(model) end
        end)
    end
    local connections={}
    connections[#connections+1]=player.CharacterAdded:Connect(registerCharacter)
    connections[#connections+1]=player.CharacterRemoving:Connect(function(model)
        retirePlayerCharacter(player,model or lastCharacter)
        if lastCharacter==model then lastCharacter=nil end
    end)
    hub.runtime.playerLifecycleConnections[player]=connections
    if player.Character then registerCharacter(player.Character) end
end
for _,player in ipairs(Players:GetPlayers()) do watchPlayerLifecycle(player) end
connect(Players.PlayerAdded,watchPlayerLifecycle)
connect(Players.PlayerRemoving,function(player)
    if player.Character then retirePlayerCharacter(player,player.Character) end
    releasePlayerLifecycle(player)
end)

function U.scalarChild(model,names)
    for _,name in ipairs(names) do
        local child=model:FindFirstChild(name)
        if child and (child:IsA("StringValue") or child:IsA("IntValue") or child:IsA("NumberValue")) then return child.Value end
    end
end
function U.modelEntityId(model)
    for _,name in ipairs(CONST.idAttrs) do
        local v=model:GetAttribute(name)
        if type(v)=="number" or type(v)=="string" then return tostring(v) end
    end
    local child=U.scalarChild(model,CONST.idAttrs)
    if child~=nil then return tostring(child) end
    if tostring(model.Name):match("^%d+$") then return tostring(model.Name) end
end
function U.modelSpecies(model)
    local node=model
    for _=1,4 do
        if not node or node==Workspace then break end
        for _,name in ipairs(CONST.speciesAttrs) do
            local v=node:GetAttribute(name)
            if type(v)=="string" and v~="" then return v:lower() end
        end
        local child=U.scalarChild(node,CONST.speciesAttrs)
        if type(child)=="string" and child~="" then return child:lower() end
        local id=U.modelEntityId(node)
        if id and hub.wildlifeSpeciesById[id] then return hub.wildlifeSpeciesById[id] end
        node=node.Parent
    end
end

-- Confirm only recognised Walls wildlife/NPC view containers, never arbitrary
-- scenery folders. Numeric IDs here may load before species metadata.
function U.creatureViewAncestor(model)
    local node=model and model.Parent
    for _=1,5 do
        if not node or node==Workspace then break end
        if node:IsA("Folder") or node:IsA("Model") then
            local n=node.Name:lower():gsub("[%s_%-]","")
            if n=="wildlifeviews" or n=="animalviews" or n=="creatureviews"
                or n=="zombieviews" or n=="npcviews" or n=="mobviews"
                or n=="enemyviews" or n=="zombies" or n=="npcs"
                or n=="mobs" or n=="enemies" or n=="creatures"
                or n=="animals" or (n:find("view",1,true) and
                (n:find("wild",1,true) or n:find("animal",1,true)
                 or n:find("zombie",1,true) or n:find("creature",1,true)
                 or n:find("npc",1,true) or n:find("mob",1,true)
                 or n:find("enemy",1,true))) then return node end
        end
        node=node.Parent
    end
    return nil
end
function U.classifyModel(model)
    if not model or not model:IsA("Model") or not model:IsDescendantOf(Workspace) then return nil end
    local liveCamera=Workspace.CurrentCamera
    if liveCamera and model:IsDescendantOf(liveCamera) then return nil end
    if not U.alive(model) then return nil end
    local player = U.playerFromCharacter(model)
    if player then
        if player == LocalPlayer then return nil end
        return isFriendly(player) and "FriendlyPlayer" or "EnemyPlayer"
    end
    if U.playerCharacterAncestor(model) then return nil end
    if U.ownedCreature(model) then return nil end
    local n = model.Name:lower()
    local species = U.modelSpecies(model) or ""
    local hostileAttr = model:GetAttribute("Hostile") or model:GetAttribute("Enemy") or model:GetAttribute("Aggressive")
    local bossAttr = model:GetAttribute("Boss") or model:GetAttribute("IsBoss")
    local npcAttr = model:GetAttribute("NPC") or model:GetAttribute("Mob") or model:GetAttribute("IsNPC")
    local tags = ""
    pcall(function() tags = table.concat(CollectionService:GetTags(model), " "):lower() end)
    local identity=n.." "..species.." "..tags
    if bossAttr or U.containsAny(identity, CONST.bossTokens) or tags:find("boss",1,true) then return "Boss" end
    if identity:find("zombie",1,true) or U.containsAny(identity, CONST.knownZombieTokens) then
        return U.containsAny(identity, CONST.eliteTokens) and "Elite" or "Mob"
    end
    if species~="" then return U.containsAny(identity,CONST.eliteTokens) and "Elite" or "Mob" end
    -- Some ordinary wildlife (notably horses) can stream before Walls attaches
    -- species metadata. A conservative name + creature-rig fallback keeps them
    -- targetable without classifying arbitrary scenery/models as mobs.
    if U.containsAny(identity,CONST.wildlifeNameTokens) and U.hasCreatureRig(model) then return "Mob" end
    if hostileAttr == true and (U.getHealthObject(model) or npcAttr) then return "Mob" end
    if (tags:find("hostile",1,true) or tags:find("enemy",1,true) or tags:find("animal",1,true)
        or tags:find("wildlife",1,true) or tags:find("npc",1,true) or tags:find("creature",1,true))
        and (U.getHealthObject(model) or npcAttr) then return "Mob" end
    if npcAttr == true then return U.containsAny(identity, CONST.eliteTokens) and "Elite" or "Mob" end
    -- Numeric/server wildlife can already be present when the hub starts, after the
    -- one-shot AnimalEvent that named it. A strongly shaped animated creature rig
    -- is therefore valid PvE evidence even when species metadata is no longer replayed.
    if U.strongCreatureRig(model) then return U.containsAny(identity,CONST.eliteTokens) and "Elite" or "Mob" end
    -- Late-streamed numeric creatures in a verified view container are living
    -- models even if their species event/metadata has not yet reached this client.
    if U.creatureViewAncestor(model)
        and (U.directEntityId(model) or U.hasCreatureRig(model))
        and model:FindFirstChildWhichIsA("BasePart",true) then
        return U.containsAny(identity,CONST.eliteTokens) and "Elite" or "Mob"
    end
    return nil
end
hub.classifyModel = U.classifyModel

function U.potentialNPC(model)
    if not model or not model:IsA("Model") or not model:IsDescendantOf(Workspace) then return false end
    local liveCamera=Workspace.CurrentCamera
    if liveCamera and model:IsDescendantOf(liveCamera) then return false end
    if U.playerCharacterAncestor(model) or U.ownedCreature(model)
        or not U.alive(model) then return false end
    local n=model.Name:lower()
    if U.containsAny(n,CONST.knownZombieTokens) or U.containsAny(n,CONST.bossTokens) then return true end
    if U.containsAny(n,CONST.wildlifeNameTokens) and U.hasCreatureRig(model) then return true end
    if model:FindFirstChildOfClass("Humanoid") or model:FindFirstChildOfClass("AnimationController") then return true end
    if U.creatureViewAncestor(model)
        and (U.directEntityId(model) or U.hasCreatureRig(model))
        and model:FindFirstChildWhichIsA("BasePart",true) then return true end
    local id=U.modelEntityId(model)
    if id and hub.wildlifeSpeciesById[id] then return true end
    if U.modelSpecies(model) then return true end
    for _,name in ipairs({"Hostile","Enemy","Aggressive","NPC","Mob","IsNPC","Boss","IsBoss"}) do
        if model:GetAttribute(name)~=nil then return true end
    end
    local tagged=false
    pcall(function()
        for _,tag in ipairs(CollectionService:GetTags(model)) do
            local low=tag:lower()
            if low:find("zombie",1,true) or low:find("npc",1,true) or low:find("mob",1,true)
                or low:find("enemy",1,true) or low:find("hostile",1,true) or low:find("animal",1,true)
                or low:find("wildlife",1,true) then tagged=true break end
        end
    end)
    return tagged
end
function U.refreshCombatModel(model)
    if not model or not model.Parent then
        hub.combatCandidates[model]=nil
        hub.combatTargets[model]=nil
        hub.trackedWorld[model]=nil
        return
    end
    -- If a wildlife-like model is later reparented under an avatar, discard
    -- cached NPC identities. Never remove the avatar's actual player ESP.
    if U.playerCharacterAncestor(model) then
        if not U.playerFromCharacter(model) then
            hub.combatCandidates[model]=nil
            hub.combatTargets[model]=nil
            local old=hub.trackedWorld[model]
            if old=="Boss" or old=="Elite" or old=="Mob" then
                hub.trackedWorld[model]=nil
                destroyObject(hub.highlights[model])
                destroyObject(hub.tags[model])
                hub.highlights[model]=nil
                hub.tags[model]=nil
            end
        end
        return
    end
    if not U.alive(model) then
        U.markDead(model,"combat refresh death")
        return
    end
    if not U.potentialNPC(model) then return end
    U.watchDeathModel(model)
    if not U.alive(model) then return end
    hub.combatCandidates[model]=true
    local cat=U.classifyModel(model)
    if cat=="Boss" or cat=="Elite" or cat=="Mob" then
        U.registryUpsert(model,cat,nil,"combat-refresh")
        hub.combatTargets[model]=cat
        -- Keep hostile ESP in sync even when species/hostility metadata streams
        -- in after the model itself was first inserted into Workspace.
        hub.trackedWorld[model]=cat
    else
        hub.combatTargets[model]=nil
        local old=hub.trackedWorld[model]
        if old=="Boss" or old=="Elite" or old=="Mob" then
            hub.trackedWorld[model]=nil
            destroyObject(hub.highlights[model])
            hub.highlights[model]=nil
            destroyObject(hub.tags[model])
            hub.tags[model]=nil
        end
    end
end

-- AnimalEvent metadata can arrive after the model. Process IDs in batches and
-- reclassify the matching streamed model, so late species data never leaves a
-- permanent hole in aim/ESP discovery.
task.spawn(function()
    while hub.active do
        if next(hub.pendingWildlifeIds) then
            local t=now()
            local unresolved={}
            for key,record in pairs(hub.pendingWildlifeIds) do
                if type(record)~="table" then
                    record={attempts=0,nextCheck=t,expires=t+2}
                    hub.pendingWildlifeIds[key]=record
                end
                if t>=(tonumber(record.expires) or 0) then
                    hub.pendingWildlifeIds[key]=nil
                elseif t>=(tonumber(record.nextCheck) or 0) then
                    local found=Workspace:FindFirstChild(key,true)
                    local model=found and (found:IsA("Model") and found or found:FindFirstAncestorOfClass("Model"))
                    if model then
                        U.refreshCombatModel(model)
                        hub.pendingWildlifeIds[key]=nil
                    else
                        record.attempts=(tonumber(record.attempts) or 0)+1
                        record.nextCheck=t+math.min(0.35+record.attempts*0.20,1.35)
                        unresolved[key]=true
                    end
                end
            end
            if next(unresolved) and U.deferBroadWorldScan() then
                hub.streamingGuard.broadScansDeferred+=1
            end
            if next(unresolved) and t>=(hub.runtime.nextWildlifeBroadScanAt or 0)
                and not U.deferBroadWorldScan() then
                hub.runtime.nextWildlifeBroadScanAt=t+2.8
                local scanned=0
                for _,d in ipairs(Workspace:GetDescendants()) do
                    if d:IsA("Model") then
                        local id=U.modelEntityId(d)
                        if id and unresolved[id] then
                            U.refreshCombatModel(d)
                            hub.pendingWildlifeIds[id]=nil
                            unresolved[id]=nil
                            if not next(unresolved) then break end
                        end
                    end
                    scanned+=1
                    if scanned%1200==0 then task.wait() end
                end
            end
        end
        task.wait(0.30)
    end
end)

-- Prefer the game's player-facing wildlife name instead of internal names like
-- EliteBull/ZombieSpear. Pinned Billboard labels are strongest, followed by
-- explicit metadata/species, then a cleaned internal fallback.
local displayNames=setmetatable({}, {__mode="k"})
function U.cleanDisplayText(value)
    if type(value)~="string" then return nil end
    local s=value:gsub("^%s+",""):gsub("%s+$","")
    if s=="" or #s>60 then return nil end
    if s:match("^%d+[%s%.]*$") or s:lower():find("stud",1,true) then return nil end
    return s
end
function U.humanizeName(value)
    local s=tostring(value or "")
    s=s:gsub("_"," "):gsub("%-"," ")
    s=s:gsub("(%l)(%u)","%1 %2")
    s=s:gsub("(%a)(%d)","%1 %2"):gsub("(%d)(%a)","%1 %2")
    s=s:gsub("%s+"," "):gsub("^%s+",""):gsub("%s+$","")
    return s
end
function U.explicitDisplayName(model)
    local node=model
    for _=1,3 do
        if not node or node==Workspace then break end
        for _,name in ipairs(CONST.displayAttrNames) do
            local v=U.cleanDisplayText(node:GetAttribute(name))
            if v then return v end
            local child=node:FindFirstChild(name)
            if child and child:IsA("StringValue") then
                v=U.cleanDisplayText(child.Value)
                if v then return v end
            end
        end
        node=node.Parent
    end
end
function U.billboardModel(gui)
    if not gui:IsA("BillboardGui") then return nil end
    local adornee=gui.Adornee
    if not adornee then return nil end
    if adornee:IsA("Model") then return adornee end
    return adornee:FindFirstAncestorOfClass("Model")
end
local pinnedBillboards=setmetatable({}, {__mode="k"})
function U.registerPinnedBillboard(obj)
    if obj and obj:IsA("BillboardGui") then pinnedBillboards[obj]=true end
end
function U.inspectPinnedBillboard(gui)
    if not gui or not gui.Parent then pinnedBillboards[gui]=nil return end
    local model=U.billboardModel(gui)
    if not model or not model:IsDescendantOf(Workspace) or not U.potentialNPC(model) then return end
    local context=(gui.Name.." "..(gui.Parent and gui.Parent.Name or "")):lower()
    local best
    for _,d in ipairs(gui:GetDescendants()) do
        if d:IsA("TextLabel") or d:IsA("TextButton") then
            local txt=U.cleanDisplayText(d.Text)
            if txt and not txt:find("HP",1,true) and not txt:find("%",1,true) then
                local low=txt:lower()
                local useful=context:find("pin",1,true) or context:find("track",1,true)
                    or context:find("marker",1,true) or context:find("animal",1,true)
                    or context:find("wild",1,true) or low:find("bull",1,true)
                    or low:find("zombie",1,true) or low:find("deer",1,true)
                    or low:find("horse",1,true) or low:find("cow",1,true)
                if useful and (not best or #txt>#best) then best=txt end
            end
        end
    end
    if best then displayNames[model]=best end
end
function U.refreshPinnedDisplayNames()
    for gui,_ in pairs(pinnedBillboards) do U.inspectPinnedBillboard(gui) end
end
local playerGuiForNames=LocalPlayer:FindFirstChildOfClass("PlayerGui")
if playerGuiForNames then
    for _,d in ipairs(playerGuiForNames:GetDescendants()) do U.registerPinnedBillboard(d) end
    connect(playerGuiForNames.DescendantAdded,U.registerPinnedBillboard)
end
local displayNameCache=setmetatable({}, {__mode="k"})
function U.creatureDisplayName(model)
    if not model then return "Unknown" end
    local t=now()
    local pinned=displayNames[model]
    if pinned then
        displayNameCache[model]={value=pinned,strong=true,expires=t+30}
        return pinned
    end
    local cached=displayNameCache[model]
    if cached and (cached.strong or cached.expires>t) then return cached.value end
    local explicit=U.explicitDisplayName(model)
    if explicit then
        displayNameCache[model]={value=explicit,strong=true,expires=t+30}
        return explicit
    end
    local species=U.modelSpecies(model)
    if species and species~="" then
        local value=U.humanizeName(species)
        displayNameCache[model]={value=value,strong=true,expires=t+30}
        return value
    end
    local value=U.humanizeName(model.Name)
    -- Internal/fallback names are intentionally short-lived so a streamed
    -- player-facing label can replace them as soon as Walls exposes it.
    displayNameCache[model]={value=value,strong=false,expires=t+1.25}
    return value
end
hub.creatureDisplayName=U.creatureDisplayName

function U.creatureRigModels(model)
    local out={}
    local seen={}
    local function add(m,allowPlayerCharacter)
        if m and m:IsA("Model") and not seen[m] and m:IsDescendantOf(Workspace)
            and (allowPlayerCharacter or not Players:GetPlayerFromCharacter(m)) then
            seen[m]=true
            out[#out+1]=m
        end
    end
    -- The direct model may legitimately be our character or another player.
    -- Only the outer-wrapper search excludes player characters.
    add(model,true)
    local node=model and model.Parent
    local modelLevels=0
    while node and node~=Workspace and modelLevels<3 do
        if node:IsA("Model") then
            modelLevels+=1
            local low=node.Name:lower()
            local id=U.modelEntityId(node)
            local species=U.modelSpecies(node)
            if id or species or U.containsAny(low,CONST.knownZombieTokens) or U.containsAny(low,CONST.wildlifeNameTokens)
                or U.strongCreatureRig(node) then
                add(node,false)
            end
        end
        node=node.Parent
    end
    return out
end

-- Only atypical player rigs need this fallback; avoid re-traversing large
-- inventories/armour trees on each high-frequency visual refresh.
local playerBodyRootCache=setmetatable({}, {__mode="k"})
function U.getRoot(model)
    if not model then return nil end
    if Players:GetPlayerFromCharacter(model) then
        -- Never substitute a helmet or accessory handle for a player body.
        for _,name in ipairs({"HumanoidRootPart","UpperTorso","Torso","LowerTorso","Head"}) do
            local part=model:FindFirstChild(name)
            if part and part:IsA("BasePart") then return part end
        end
        for _,part in ipairs(model:GetChildren()) do
            if part:IsA("BasePart") then return part end
        end
        -- Some Walls avatars stream their native rig into a nested wrapper.
        -- Do not confuse helmet/accessory handles with body parts.
        for _,name in ipairs({"HumanoidRootPart","UpperTorso","Torso","LowerTorso","Head"}) do
            local nested=model:FindFirstChild(name,true)
            if nested and nested:IsA("BasePart")
                and not nested:FindFirstAncestorOfClass("Accessory")
                and not nested:FindFirstAncestorOfClass("Tool") then
                return nested
            end
        end
        -- Final fallback for custom rigs that visibly replicate physical body
        -- parts but have no native named root. Never anchor an accessory or
        -- equipped tool, and throttle negative scans while parts stream in.
        local cached=playerBodyRootCache[model]
        if cached and cached.part and cached.part.Parent
            and cached.part:IsDescendantOf(model) then return cached.part end
        if cached and now()<(cached.nextScan or 0) then return nil end
        local best,bestScore=nil,-math.huge
        local visited=0
        for _,part in ipairs(model:GetDescendants()) do
            visited+=1
            if visited>320 then break end
            if part:IsA("BasePart") and part.Size.Magnitude>0.08
                and not part:FindFirstAncestorOfClass("Accessory")
                and not part:FindFirstAncestorOfClass("Tool") then
                local name=part.Name:lower()
                if not (name:find("armor",1,true) or name:find("armour",1,true)
                    or name:find("helmet",1,true) or name:find("vest",1,true)
                    or name:find("weapon",1,true)) then
                    local score=(name:find("root",1,true) and 100
                        or name:find("body",1,true) and 90
                        or name:find("chest",1,true) and 80
                        or name:find("head",1,true) and 70
                        or name:find("torso",1,true) and 70
                        or name:find("leg",1,true) and 60
                        or name:find("arm",1,true) and 60
                        or 15)+math.min(part.Size.Magnitude,30)*0.05
                    if score>bestScore then best,bestScore=part,score end
                end
            end
        end
        playerBodyRootCache[model]={part=best,nextScan=now()+0.65}
        return best
    end
    local rigs=U.creatureRigModels(model)
    for _,m in ipairs(rigs) do
        local root=m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("UpperTorso")
            or m:FindFirstChild("Torso") or m:FindFirstChild("Root") or m:FindFirstChild("RootPart")
            or m.PrimaryPart
        if root and root:IsA("BasePart") then return root end
    end
    for _,m in ipairs(rigs) do
        local any=m:FindFirstChildWhichIsA("BasePart",true)
        if any then return any end
    end
end
function U.partUsable(part)
    if not part or not part:IsA("BasePart") or part.Transparency>=1 or part.Size.Magnitude<=0.08 then return false end
    if part:FindFirstAncestorOfClass("Tool") or part:FindFirstAncestorOfClass("Accessory") then return false end
    return true
end
function U.namedHeadPart(model)
    -- Always prioritise the actual native player Head over nested armour/helmet
    -- models that may themselves contain a part named Head.
    if Players:GetPlayerFromCharacter(model) then
        local nativeHead=model:FindFirstChild("Head")
        if nativeHead and nativeHead:IsA("BasePart") and nativeHead.Size.Magnitude>0.08 then
            return nativeHead,"Head"
        end
    end
    for _,name in ipairs(CONST.headStrongNames) do
        local part=model:FindFirstChild(name,true)
        -- A transparent named Head/Skull can still be the game's real hit part.
        -- Accept strong anatomical names unless they belong to equipment.
        if part and part:IsA("BasePart") and part.Size.Magnitude>0.08
            and not part:FindFirstAncestorOfClass("Tool")
            and not part:FindFirstAncestorOfClass("Accessory") then
            return part,name
        end
    end
    local best,bestScore
    for _,d in ipairs(model:GetDescendants()) do
        if U.partUsable(d) then
            local low=d.Name:lower()
            local rejected=U.containsAny(low,CONST.headRejectTokens)
            if not rejected and U.containsAny(low,CONST.headNameTokens) then
                local score=100
                if low=="head" then score=1000
                elseif low:find("skull",1,true) then score=900
                elseif low:find("face",1,true) then score=820
                elseif low:find("muzzle",1,true) or low:find("snout",1,true) then score=760
                elseif low:find("cranium",1,true) then score=720 end
                score+=math.min(d.Size.Magnitude,8)
                if not bestScore or score>bestScore then best,bestScore=d,score end
            end
        end
    end
    if best then return best,best.Name end
end
function U.inferredHeadPart(model)
    local root=U.getRoot(model)
    if not root then return nil end
    local best,bestScore
    local rootCF=root.CFrame
    for _,p in ipairs(model:GetDescendants()) do
        if U.partUsable(p) and p~=root then
            local low=p.Name:lower()
            if not U.containsAny(low,CONST.headRejectTokens) then
                local lp=rootCF:PointToObjectSpace(p.Position)
                -- Roblox forward is -Z. Favor forward + upper anatomy, while
                -- penalizing tiny decorative pieces and obvious extremities.
                local score=(-lp.Z)*1.15 + lp.Y*0.72 + math.min(p.Size.Magnitude,5)*0.08
                if not bestScore or score>bestScore then best,bestScore=p,score end
            end
        end
    end
    return best
end
local headAimCache=setmetatable({}, {__mode="k"})
function U.cachedHeadStillValid(model,cached)
    if not cached or not cached.part or not cached.part.Parent
        or not cached.part:IsA("BasePart") or cached.part.Size.Magnitude<=0.08 then return false end
    -- A real named Head can be transparent because Walls owns an invisible hit
    -- volume. Cache it just as reliably as an opaque part; inferred head parts
    -- still need normal visual/assembly checks to reject accessories and props.
    if cached.named then
        if cached.part:FindFirstAncestorOfClass("Tool")
            or cached.part:FindFirstAncestorOfClass("Accessory") then return false end
    elseif not U.partUsable(cached.part) then return false end
    if Players:GetPlayerFromCharacter(model) then
        local nativeHead=model:FindFirstChild("Head")
        if nativeHead and nativeHead:IsA("BasePart") and cached.part~=nativeHead then return false end
    end
    for _,rig in ipairs(U.creatureRigModels(model)) do
        if cached.part:IsDescendantOf(rig) then return true end
    end
    return false
end
function U.resolveHeadAim(model)
    local cached=headAimCache[model]
    if U.cachedHeadStillValid(model,cached) then
        local lift=cached.named and math.clamp(cached.part.Size.Y*0.08,0,0.35)
            or math.clamp(cached.part.Size.Y*0.12,0.05,0.45)
        return cached.part.Position+cached.part.CFrame.UpVector*lift,cached.part,cached.label,cached.named
    end

    local rigs=U.creatureRigModels(model)
    for _,rig in ipairs(rigs) do
        local named,label=U.namedHeadPart(rig)
        if named then
            headAimCache[model]={part=named,label=label or "Head",named=true}
            local lift=math.clamp(named.Size.Y*0.08,0,0.35)
            return named.Position+named.CFrame.UpVector*lift,named,label or "Head",true
        end
    end
    for _,rig in ipairs(rigs) do
        local inferred=U.inferredHeadPart(rig)
        if inferred then
            headAimCache[model]={part=inferred,label="Upper head",named=false}
            local lift=math.clamp(inferred.Size.Y*0.12,0.05,0.45)
            return inferred.Position+inferred.CFrame.UpVector*lift,inferred,"Upper head",false
        end
    end

    local root=U.getRoot(model)
    if not root then return nil,nil,"none",false end
    local boundsModel=rigs[#rigs] or model
    local cf,size=boundsModel:GetBoundingBox()
    local point=cf.Position + root.CFrame.UpVector*(size.Y*0.20) + root.CFrame.LookVector*(size.Z*0.24)
    return point,root,"Head point",false
end

function U.categoryPriority(category)
    if category=="EnemyPlayer" then return -85 end
    if category=="Boss" then return -70 end
    if category=="Elite" then return -35 end
    if category=="Mob" then return 0 end
    return 1000
end
function U.modeAllows(category)
    local mode=cfg.combat.targetMode
    if mode=="Players" then return category=="EnemyPlayer" end
    if mode=="PvE" then return category=="Boss" or category=="Elite" or category=="Mob" end
    return category=="EnemyPlayer" or category=="Boss" or category=="Elite" or category=="Mob"
end

function U.creatureModelDistance(inner,outer,maxLevels)
    if not inner or not outer then return nil end
    local node=inner
    local modelLevels=0
    for _=1,10 do
        if not node or node==Workspace then break end
        if node==outer then return modelLevels end
        node=node.Parent
        if node and node:IsA("Model") then
            modelLevels+=1
            if modelLevels>(maxLevels or 3) then break end
        end
    end
end

function U.sameCreatureAssembly(hitInstance,targetModel)
    if not hitInstance or not targetModel then return false end
    if hitInstance:IsDescendantOf(targetModel) then return true end

    local hitModel=hitInstance:IsA("Model") and hitInstance or hitInstance:FindFirstAncestorOfClass("Model")
    if not hitModel then return false end
    if hitModel==targetModel then return true end

    -- Walls frequently nests a numeric/server entity model inside a rendered
    -- zombie rig (or the reverse). Accept only a very short model ancestry
    -- relationship so the target's own wrapper/body cannot occlude its head,
    -- while unrelated zombies and world geometry still block normally.
    local upFromTarget=U.creatureModelDistance(targetModel,hitModel,3)
    if upFromTarget~=nil then return true end
    local upFromHit=U.creatureModelDistance(hitModel,targetModel,3)
    if upFromHit~=nil then return true end

    -- Last conservative check: matching server entity IDs on nested wrappers.
    local targetId=U.modelEntityId(targetModel)
    local hitId=U.modelEntityId(hitModel)
    if targetId and hitId and targetId==hitId then return true end
    return false
end

function U.pointVisible(origin,point,targetModel)
    local own=LocalPlayer.Character
    local delta=point-origin
    if delta.Magnitude<0.01 then return true end
    local params=RaycastParams.new()
    params.FilterType=Enum.RaycastFilterType.Exclude
    params.IgnoreWater=true
    -- Walls renders first-person equipment through its own camera/viewmodel stack
    -- rather than standard Roblox Tools. Ignore both our character and the
    -- current camera subtree so local arms/weapons cannot falsely occlude a target.
    local ignore={}
    if own then ignore[#ignore+1]=own end
    local liveCamera=Workspace.CurrentCamera
    if liveCamera then ignore[#ignore+1]=liveCamera end
    -- In the wolf's over-the-shoulder view the camera can sit BEHIND the mount.
    -- Ignore only the player's own identified mount, never unrelated animals
    -- or opaque world cover, when testing visibility to a target.
    local mounted=U.mountedAimContext and U.mountedAimContext()
    if mounted and mounted.active and mounted.model and mounted.model.Parent then
        ignore[#ignore+1]=mounted.model
    end
    params.FilterDescendantsInstances=ignore
    for _=1,4 do
        local hit=Workspace:Raycast(origin,delta,params)
        if not hit then return true end
        if U.sameCreatureAssembly(hit.Instance,targetModel) then return true end
        local blocker=hit.Instance
        -- Ignore only invisible, non-collidable helper/trigger geometry. Solid or
        -- visible world cover still blocks acquisition normally.
        if blocker and blocker:IsA("BasePart") and blocker.Transparency>=0.95
            and blocker.CanCollide==false then
            ignore[#ignore+1]=blocker
            params.FilterDescendantsInstances=ignore
        else
            return false
        end
    end
    return false
end

-- Pure scheduling rules: nearby threats remain on the independent 0.70s
-- rescue loop; only lower-priority wide discovery backs off under load.
function U.viewScanInterval(candidateCount,frameMs)
    if candidateCount>=4 then return 0.68 end
    return frameMs>32 and 0.34 or 0.24
end
function U.outerScanEvery(frameMs)
    return frameMs>32 and 3 or 2
end
local function collectTargets(forceFresh)
    local t=now()
    local perf=hub.performance
    local fullScanStart=t
    local cache=hub.runtime.targetDiscoveryCache
    if not forceFresh and cache and type(cache.list)=="table" and t<(tonumber(cache.expires) or 0) then
        hub.aimDiagnostics.discoveryCandidates=#cache.list
        return cache.list
    end
    local list,seen,seenRoots={}, {}, {}
    local function add(model,category,player)
        if not model or seen[model] or not model.Parent or not U.alive(model) then return end
        if not (category=="EnemyPlayer" or category=="Boss" or category=="Elite" or category=="Mob") then return end
        if category~="EnemyPlayer" and U.playerCharacterAncestor(model) then return end
        local root=U.getRoot(model)
        if root and seenRoots[root] then
            seen[model]=true
            return
        end
        seen[model]=true
        if root then seenRoots[root]=true end
        U.registryUpsert(model,category,player,"aim-discovery")
        list[#list+1]={model=model,category=category,player=player}
    end
    for _,player in ipairs(Players:GetPlayers()) do
        if player~=LocalPlayer and not isFriendly(player) then add(player.Character,"EnemyPlayer",player) end
    end
    -- The shared registry is now the first aim-discovery source. Legacy
    -- caches below remain a compatibility fallback for late replication.
    for model,record in pairs(hub.entityRegistry.records) do
        if record and record.state=="alive" then
            if record.userId then
                local owner=Players:GetPlayerByUserId(record.userId)
                if owner and owner~=LocalPlayer and not isFriendly(owner)
                    and owner.Character==model then add(model,"EnemyPlayer",owner) end
            else
                add(model,record.category,nil)
            end
        end
    end
    for model,category in pairs(hub.combatTargets) do add(model,category,nil) end
    -- Re-check candidates live. This closes the streaming race where metadata changed
    -- after insertion but before the slower background refresh loop saw the model.
    -- Negative candidates are rate-limited so decorative streamed models cannot
    -- force a full classification/descendant scan on every rendered aim frame.
    for model,_ in pairs(hub.combatCandidates) do
        if model and model.Parent and not seen[model] then
            local category=hub.combatTargets[model]
            local due=hub.runtime.candidateClassifyDue[model] or 0
            if not category and t>=due then
                category=U.classifyModel(model)
                hub.runtime.candidateClassifyDue[model]=t+0.35
            end
            if category=="Boss" or category=="Elite" or category=="Mob" then
                hub.combatTargets[model]=category
                add(model,category,nil)
            end
        end
    end
    -- World tracking is a second source so aim does not silently fail just because
    -- a streamed hostile has not reached the combat cache yet.
    for model,category in pairs(hub.trackedWorld) do
        if category=="Boss" or category=="Elite" or category=="Mob" then add(model,category,nil) end
    end

    hub._nearbyDiscovery=hub._nearbyDiscovery or setmetatable({}, {__mode="k"})

    -- Prefer Walls' real streamed creature view containers. Live v4.1.42 evidence
    -- shows ordinary wildlife under Workspace.WildlifeViews; this path is cheaper
    -- and more complete than a broad physics query, and it also tolerates late
    -- species metadata because strong creature rigs can be promoted conservatively.
    if t-(hub._lastViewContainerRefreshAt or 0)>=2.0 or type(hub._viewContainerCache)~="table" then
        hub._lastViewContainerRefreshAt=t
        hub._viewContainerCache={}
        for _,container in ipairs(Workspace:GetChildren()) do
            local low=container.Name:lower()
            local looksLikeViews=(low:find("view",1,true)~=nil)
                and (low:find("wild",1,true) or low:find("animal",1,true)
                    or low:find("creature",1,true) or low:find("zombie",1,true)
                    or low:find("npc",1,true) or low:find("mob",1,true)
                    or low:find("enemy",1,true))
            if looksLikeViews and (container:IsA("Folder") or container:IsA("Model")) then
                hub._viewContainerCache[#hub._viewContainerCache+1]=container
                if #hub._viewContainerCache>=12 then break end
            end
        end
    end
    -- Once the shared registry has multiple confirmed targets, scan full view
    -- containers less often. Nearby rescue still runs independently.
    local viewScanInterval=U.deferBroadWorldScan() and 1.1
        or U.viewScanInterval(#list,perf.avgFrameMs)
    if t-(hub._lastViewContainerScanAt or 0)>=viewScanInterval then
        hub._lastViewContainerScanAt=t
        local containers=0
        local childrenSeen=0
        for _,container in ipairs(hub._viewContainerCache or {}) do
            if container and container.Parent then
                containers+=1
                for _,model in ipairs(container:GetChildren()) do
                    childrenSeen+=1
                    if childrenSeen>320 then break end
                    if model:IsA("Model") and not U.ownedCreature(model)
                        and U.alive(model) then
                        local category=U.classifyModel(model)
                        if not category and U.strongCreatureRig(model) then category="Mob" end
                        if category=="Boss" or category=="Elite" or category=="Mob" then
                            hub.combatCandidates[model]=true
                            hub.combatTargets[model]=category
                            hub.trackedWorld[model]=category
                            hub._nearbyDiscovery[model]=t+1.5
                            add(model,category,nil)
                        end
                    end
                end
                if childrenSeen>320 then break end
            end
        end
        hub.aimDiagnostics.viewContainers=containers
        hub.aimDiagnostics.viewChildren=childrenSeen
    end

    -- Spatial safety net for places/encounters that do not use a recognised view
    -- container. Run it less often, and only when the normal/container paths are
    -- sparse, so dense maps do not spend every few frames at the overlap-part cap.
    local proximityInterval=U.deferBroadWorldScan() and 2.0 or 0.70
    if #list<4 and t-(hub._lastProximityScanAt or 0)>=proximityInterval then
        hub._lastProximityScanAt=t
        local own=LocalPlayer.Character
        local ownRoot=own and U.getRoot(own)
        if ownRoot then
            local params=OverlapParams.new()
            params.FilterType=Enum.RaycastFilterType.Exclude
            params.FilterDescendantsInstances=own and {own} or {}
            params.MaxParts=U.deferBroadWorldScan() and 120 or 360
            local ok,parts=pcall(function()
                return Workspace:GetPartBoundsInRadius(
                    ownRoot.Position,
                    math.min(cfg.combat.maxDistance,420),
                    params
                )
            end)
            if ok and type(parts)=="table" then
                hub.aimDiagnostics.proximityParts=#parts
                for _,part in ipairs(parts) do
                    local model=part:FindFirstAncestorOfClass("Model")
                    local levels=0
                    while model and model~=Workspace and levels<4 do
                        levels+=1
                        local player=Players:GetPlayerFromCharacter(model)
                        if player then
                            if player~=LocalPlayer and not isFriendly(player) then
                                add(model,"EnemyPlayer",player)
                            end
                            break
                        end
                        if not U.ownedCreature(model) and U.alive(model)
                            and (U.potentialNPC(model) or U.strongCreatureRig(model)) then
                            local category=U.classifyModel(model)
                            if not category and U.strongCreatureRig(model) then category="Mob" end
                            if category=="Boss" or category=="Elite" or category=="Mob" then
                                hub.combatCandidates[model]=true
                                hub.combatTargets[model]=category
                                hub._nearbyDiscovery[model]=t+1.5
                                add(model,category,nil)
                                break
                            end
                        end
                        local parent=model.Parent
                        model=parent and (parent:IsA("Model") and parent or parent:FindFirstAncestorOfClass("Model")) or nil
                    end
                end
            end
        end
    end
    for model,expires in pairs(hub._nearbyDiscovery) do
        if model and model.Parent and expires>t then
            local category=hub.combatTargets[model] or U.classifyModel(model)
            if category=="Boss" or category=="Elite" or category=="Mob" then add(model,category,nil) end
        else
            hub._nearbyDiscovery[model]=nil
        end
    end
    hub.aimDiagnostics.discoveryCandidates=#list
    local elapsedMs=math.max(0,(now()-fullScanStart)*1000)
    perf.discoveryCalls+=1
    perf.discoveryAvgMs=perf.discoveryAvgMs*0.86+elapsedMs*0.14
    perf.discoveryMaxMs=math.max(perf.discoveryMaxMs,elapsedMs)
    if cache then
        cache.list=list
        -- Target membership can refresh at 10 Hz while head position and the
        -- already-selected target are still tracked every render frame.
        cache.expires=t+0.10
    end
    return list
end

local function currentOrigin()
    Camera=Workspace.CurrentCamera or Camera
    local char=LocalPlayer.Character
    local root=char and U.getRoot(char)
    return Camera and Camera.CFrame.Position or (root and root.Position)
end

-- The VIP wolf's Ctrl view is a game camera, not the hub freecam. Walls can
-- offset its Scriptable camera while CameraMode remains LockFirstPerson, so
-- detect the ACTUAL camera/head separation instead of relying on CameraMode.
-- Cache the result; never inspect the Workspace on every render frame.
function U.mountedAimContext()
    local t=now()
    local char=LocalPlayer.Character
    local camera=Workspace.CurrentCamera
    local ctrl=UserInputService:IsKeyDown(Enum.KeyCode.LeftControl)
    local cached=hub.runtime.mountedAimContext
    if cached and cached.character==char and cached.camera==camera
        and cached.ctrl==ctrl and cached.expires>t then return cached end
    local head=char and (char:FindFirstChild("Head") or U.getRoot(char))
    local root=char and U.getRoot(char)
    local hum=char and char:FindFirstChildOfClass("Humanoid")
    local separation=(camera and head) and (camera.CFrame.Position-head.Position).Magnitude or 0
    -- Ctrl may toggle or transition the native mount camera. Measure the real
    -- head/camera offset: do not require that Ctrl remains held every frame.
    local thirdPerson=separation>3.1 and cfg.camera.freeView~=true
    local mountModel=nil
    if thirdPerson and hum and hum.SeatPart then
        mountModel=hum.SeatPart:FindFirstAncestorOfClass("Model")
    end
    if thirdPerson and not mountModel and camera and camera.CameraSubject
        and not camera.CameraSubject:IsDescendantOf(char or Workspace) then
        mountModel=camera.CameraSubject:FindFirstAncestorOfClass("Model")
    end
    if thirdPerson and not mountModel and root then
        local params=OverlapParams.new()
        params.FilterType=Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances={char}
        params.MaxParts=90
        local ok,parts=pcall(function()
            return Workspace:GetPartBoundsInRadius(root.Position,9,params)
        end)
        if ok and type(parts)=="table" then
            local seen={}
            for _,part in ipairs(parts) do
                local node=part:FindFirstAncestorOfClass("Model")
                for _=1,3 do
                    if not node or seen[node] then break end
                    seen[node]=true
                    local name=node.Name:lower()
                    if name:find("wolf",1,true) or name:find("mount",1,true)
                        or name:find("horse",1,true) then
                        local linked=root.AssemblyRootPart~=nil and part.AssemblyRootPart==root.AssemblyRootPart
                        if U.ownedCreature(node) or linked
                            or (hum and hum.Sit and (part.Position-root.Position).Magnitude<5) then
                            mountModel=node
                            break
                        end
                    end
                    if node.Parent and node.Parent:IsA("Model") then
                        node=node.Parent
                    else
                        node=node.Parent and node.Parent:FindFirstAncestorOfClass("Model") or nil
                    end
                end
                if mountModel then break end
            end
        end
    end
    local info={
        active=thirdPerson,model=mountModel,character=char,camera=camera,ctrl=ctrl,
        origin=head and head.Position or (root and root.Position),separation=separation,
        expires=t+0.24
    }
    hub.runtime.mountedAimContext=info
    return info
end
hub.mountedAimContext=U.mountedAimContext

-- Walls' equipped bow wrapper is often generically named. These are the stable
-- descendant clues exposed by the first-person viewmodel while a bow is drawn.

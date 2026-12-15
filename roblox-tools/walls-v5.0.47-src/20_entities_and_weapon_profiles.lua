-- ---------- entity classification ----------
function U.containsAny(text, list)
    text = tostring(text or ""):lower()
    for _,token in ipairs(list) do if text:find(token,1,true) then return true end end
    return false
end
-- A creature's server identity and rendered rig can stream in separate
-- nested Models. Direct-child Humanoid/Root checks alone miss wolves and
-- numbered zombies whose animated body lives under a wrapper.
-- Exact wolf identity is stronger than a substring such as WolfStatue,
-- WolfPaw or WolfFur, yet works for an early replicated rig whose
-- Humanoid/Species attributes have not arrived.
function U.explicitWolfName(name)
    local key=tostring(name or ""):lower():gsub("[^%a]","")
    return key=="wolf" or key=="wildwolf" or key=="direwolf"
        or key=="graywolf" or key=="greywolf" or key=="alphawolf"
        or key=="packwolf" or key=="cavewolf" or key=="blackwolf"
        or key=="whitewolf" or key=="timberwolf" or key=="arcticwolf"
        or key=="snowwolf" or key=="frozenwolf"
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
    local likelyCreature=U.containsAny(model.Name,CONST.knownZombieTokens)
        or U.containsAny(model.Name,CONST.wildlifeNameTokens)
        or (U.creatureViewAncestor and U.creatureViewAncestor(model)~=nil)
    if likelyCreature and not ((hum or controller) and root) then
        if not hum then hum=model:FindFirstChildWhichIsA("Humanoid",true) end
        if not controller then controller=model:FindFirstChildWhichIsA("AnimationController",true) end
        root=root or model:FindFirstChild("HumanoidRootPart",true)
            or model:FindFirstChild("Root",true) or model:FindFirstChild("RootPart",true)
            or model:FindFirstChild("Torso",true) or model:FindFirstChild("Body",true)
            or model:FindFirstChild("Chest",true)
    end
    local animated=hum~=nil or controller~=nil
    local shaped=root~=nil and root:IsA("BasePart") and head~=nil
        and head:IsA("BasePart")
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
-- A ridden VIP wolf may have no Owner or Seat fields on its rendered
-- WildlifeViews Model. Record only confirmed player-rider relationships:
-- owner identity, a mounted seat, player/character ObjectValue, welded body,
-- shared physical assembly, or an explicit native riding state. Pure proximity
-- must NEVER make a wild wolf friendly.
local knownLocalMount=setmetatable({}, {__mode="k"})
local mountRiderCache=setmetatable({}, {__mode="k"})
hub.runtime.knownLocalMountModels=knownLocalMount
hub.runtime.localMountEvidence={confirmed=0,lookups=0,cacheHits=0,invalidated=0,lastReason="none"}
local ownMountAttrIds={"OwnerUserId","OwnerId","UserId","PlayerUserId",
    "RiderUserId","RiderId","MountedByUserId","MountOwnerId","SummonerUserId",
    "TamerUserId","SpawnedByUserId","ControllerUserId"}
local ownMountAttrNames={"Owner","OwnerName","PlayerName","Rider","RiderName",
    "MountedBy","MountOwner","Summoner","Tamer","SpawnedBy","Controller"}
local ownMountValueLinks={"Rider","RiderRef","Driver","MountRider","Owner",
    "OwnerPlayer","MountOwner","Player","Controller","RidingPlayer"}
function U.confirmOwnMountEvidence(mount,character,humanoid,localPlayer)
    if not mount or not character or not localPlayer then return false,"missing" end
    local playerId=localPlayer.UserId
    local playerName=tostring(localPlayer.Name):lower()
    local function sameOwner(v)
        if type(v)=="number" or type(v)=="string" then
            if tonumber(v)==playerId then return true end
            return type(v)=="string" and v:lower()==playerName
        end
        return v==localPlayer or v==character or (humanoid and v==humanoid)
    end
    local obj=mount
    for depth=1,4 do
        if not obj or not obj:IsA("Model") then break end
        for _,key in ipairs(ownMountAttrIds) do
            if sameOwner(obj:GetAttribute(key)) then return true,"owner-id" end
            local v=obj:FindFirstChild(key)
            if v and v:IsA("ValueBase") and sameOwner(v.Value) then return true,"owner-id-value" end
        end
        for _,key in ipairs(ownMountAttrNames) do
            if sameOwner(obj:GetAttribute(key)) then return true,"owner-name" end
            local v=obj:FindFirstChild(key)
            if v and v:IsA("ValueBase") and sameOwner(v.Value) then return true,"owner-name-value" end
        end
        for _,key in ipairs(ownMountValueLinks) do
            local v=obj:FindFirstChild(key)
            if v and v:IsA("ObjectValue") and sameOwner(v.Value) then return true,"rider-object" end
        end
        local parent=obj.Parent
        if depth>=4 or not parent or not parent:IsA("Model") then break end
        -- Owner on a genuine mount wrapper is relevant. An ambient parent
        -- such as the global WildlifeViews folder is never relevant.
        obj=parent
    end
    local seat=humanoid and humanoid.SeatPart
    if seat and seat:IsDescendantOf(mount) then return true,"rider-seat" end
    local myRoot=character:FindFirstChild("HumanoidRootPart") or character.PrimaryPart
    if not myRoot or not myRoot:IsA("BasePart") then return false,"no-player-root" end
    local mountPart=mount.PrimaryPart or mount:FindFirstChild("Torso",true)
        or mount:FindFirstChild("Body",true) or mount:FindFirstChild("Head",true)
        or mount:FindFirstChildWhichIsA("BasePart",true)
    if not mountPart or (mountPart.Position-myRoot.Position).Magnitude>19 then
        return false,"far"
    end
    -- Native game rider metadata can identify the exact summoned AnimalId.
    local id=U.directEntityId(mount)
    local nativeMounted=false
    for _,key in ipairs({"Mounted","IsMounted","Riding","IsRiding",
        "RidingWolf","WolfMounted","OnMount","MountedWolf"}) do
        if localPlayer:GetAttribute(key)==true or character:GetAttribute(key)==true then
            nativeMounted=true break
        end
    end
    for _,key in ipairs({"MountId","MountedAnimalId","RidingAnimalId","WolfId"}) do
        local declared=localPlayer:GetAttribute(key) or character:GetAttribute(key)
        if declared~=nil and id and tostring(declared)==id then
            return true,"native-mount-id"
        end
    end
    local camera=Workspace.CurrentCamera
    local subject=camera and camera.CameraSubject
    if subject and subject~=humanoid and subject:IsDescendantOf(mount) then
        return true,"native-camera-subject"
    end
    local rootAssembly=myRoot.AssemblyRootPart
    if rootAssembly then
        local partAssembly=mountPart.AssemblyRootPart
        if partAssembly and partAssembly==rootAssembly then
            return true,"physical-assembly"
        end
    end
    local scanned=0
    for _,desc in ipairs(mount:GetDescendants()) do
        scanned+=1
        if scanned>230 then break end
        if humanoid and (desc:IsA("Seat") or desc:IsA("VehicleSeat"))
            and desc.Occupant==humanoid then return true,"occupied-seat" end
        if desc:IsA("ObjectValue") and sameOwner(desc.Value) then
            local n=desc.Name:lower()
            if n:find("owner",1,true) or n:find("player",1,true)
                or n:find("rider",1,true) or n:find("mount",1,true)
                or n:find("controller",1,true) then
                return true,"nested-rider-object"
            end
        end
        if desc:IsA("Weld") or desc:IsA("WeldConstraint")
            or desc:IsA("Motor6D") then
            local a,b=desc.Part0,desc.Part1
            if a and b and ((a:IsDescendantOf(character) and b:IsDescendantOf(mount))
                or (b:IsDescendantOf(character) and a:IsDescendantOf(mount))) then
                return true,"rider-joint"
            end
        end
    end
    for _,desc in ipairs(character:GetDescendants()) do
        if desc:IsA("ObjectValue") and desc.Value
            and (desc.Value==mount or desc.Value:IsDescendantOf(mount)) then
            return true,"character-mount-object"
        end
        if desc:IsA("Weld") or desc:IsA("WeldConstraint")
            or desc:IsA("Motor6D") then
            local a,b=desc.Part0,desc.Part1
            if a and b and ((a:IsDescendantOf(mount) and b:IsDescendantOf(character))
                or (b:IsDescendantOf(mount) and a:IsDescendantOf(character))) then
                return true,"character-rider-joint"
            end
        end
    end
    -- Seatless custom controls: use a native riding flag PLUS rider elevated
    -- directly over the wolf body. Spatial contact alone is not ownership.
    if nativeMounted and not seat then
        local offset=myRoot.Position-mountPart.Position
        if offset.Magnitude<=4.6 and offset.Y>-0.5 and offset.Y<5.1 then
            return true,"native-ride-overlap"
        end
    end
    return false,"not-confirmed"
end
local function rememberLocalMount(model,reason)
    if not knownLocalMount[model] then
        local stats=hub.runtime.localMountEvidence
        stats.confirmed+=1
        stats.lastReason=reason
    end
    knownLocalMount[model]=true
    local parent=model.Parent
    for _=1,3 do
        if not parent or not parent:IsA("Model") then break end
        local low=parent.Name:lower()
        if not (low:find("wolf",1,true) or low:find("mount",1,true)
            or low:find("pet",1,true) or low:find("ride",1,true)) then break end
        knownLocalMount[parent]=true
        parent=parent.Parent
    end
end
function U.knownOwnMount(model)
    if not model then return false end
    if knownLocalMount[model] and model.Parent then return true end
    local parent=model.Parent
    for _=1,4 do
        if not parent or not parent:IsA("Model") then break end
        if knownLocalMount[parent] and parent.Parent then return true end
        parent=parent.Parent
    end
    return false
end

local occupiedSeatCache=setmetatable({}, {__mode="k"})
function U.ownedCreature(model)
    if not model or not model:IsA("Model") then return false end
    if U.knownOwnMount(model) then return true end
    local low=model.Name:lower()
    local species=tostring(model:GetAttribute("Species") or ""):lower()
    local possibleMount=U.explicitWolfName(model.Name) or species:find("wolf",1,true)~=nil
        or low:find("wolfmount",1,true)~=nil or low:find("vipwolf",1,true)~=nil
        or low:find("mountwolf",1,true)~=nil
    if possibleMount then
        local char=LocalPlayer.Character
        local hum=char and char:FindFirstChildOfClass("Humanoid")
        local t=now()
        local cache=mountRiderCache[model]
        if cache and cache.character==char and cache.expires>t then
            hub.runtime.localMountEvidence.cacheHits+=1
            if cache.owned then return true end
        else
            hub.runtime.localMountEvidence.lookups+=1
            local confirmed,why=U.confirmOwnMountEvidence(model,char,hum,LocalPlayer)
            mountRiderCache[model]={character=char,owned=confirmed,expires=t+(confirmed and 2 or 0.25)}
            if confirmed then
                rememberLocalMount(model,why)
                return true
            end
        end
    end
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
    -- VIP wolves can render as a nested "Wolf" rig beneath a named mount
    -- wrapper carrying the owner identity. Preserve the own-mount exclusion
    -- even if the inner Wolf body has no Owner attribute.
    if U.explicitWolfName(model.Name) then
        local wrapper=model.Parent
        for _=1,3 do
            if not wrapper or not wrapper:IsA("Model") then break end
            local name=wrapper.Name:lower()
            if not (name:find("wolf",1,true) or name:find("mount",1,true)
                or name:find("pet",1,true)) then break end
            for _,key in ipairs({"OwnerUserId","OwnerId","UserId","PlayerUserId"}) do
                if tonumber(wrapper:GetAttribute(key))==uid then return true end
                local marker=wrapper:FindFirstChild(key)
                if marker and (marker:IsA("StringValue") or marker:IsA("IntValue")
                    or marker:IsA("NumberValue"))
                    and tonumber(marker.Value)==uid then return true end
            end
            for _,key in ipairs({"Owner","OwnerName","PlayerName"}) do
                local v=wrapper:GetAttribute(key)
                if type(v)=="string" and v:lower()==uname then return true end
            end
            wrapper=wrapper.Parent
        end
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
-- Corpse/loot-body evidence is deliberately independent of health: static
-- dead rigs may retain a positive default Humanoid.Health, and live creatures
-- may temporarily stream with missing health. Only concrete loot/death signals
-- can classify an otherwise living-shaped model as a body.
function U.corpseName(name)
    local n=tostring(name or ""):lower():gsub("[^%w]","")
    return n:find("corpse",1,true)~=nil
        or n:find("carcass",1,true)~=nil
        or n:find("remains",1,true)~=nil
        or n:find("deadbody",1,true)~=nil
        or n:find("deadplayer",1,true)~=nil
        or n:find("deadnpc",1,true)~=nil
        or n:find("lootbody",1,true)~=nil
        or n:find("bodyloot",1,true)~=nil
        or n:find("lootablebody",1,true)~=nil
        or n=="ragdoll" or n=="deceased"
end
local corpseFolderNames={
    bodies=true,deadbodies=true,corpses=true,carcasses=true,
    remains=true,ragdolls=true,lootbodies=true,deathloot=true,
}
local corpseEvidenceCache=setmetatable({}, {__mode="k"})
function U.corpseEvidence(model)
    if not model or not model:IsA("Model") or not model.Parent then return false end
    -- Live/retired player characters are governed by their own death lifecycle,
    -- not by the appearance of a loot prompt inside an inventory or accessory.
    if Players:GetPlayerFromCharacter(model) then return false end
    if U.playerCharacterAncestor and U.playerCharacterAncestor(model) then return false end
    local t=now()
    local old=corpseEvidenceCache[model]
    if old and old.expires>t and old.name==model.Name then return old.value end
    local corpse=U.corpseName(model.Name)
    if not corpse then
        local parent=model.Parent
        for _=1,4 do
            if not parent or parent==Workspace then break end
            if parent:IsA("Folder") or parent:IsA("Model") then
                local compact=parent.Name:lower():gsub("[^%w]","")
                if U.corpseName(parent.Name) or corpseFolderNames[compact] then
                    corpse=true
                    break
                end
            end
            parent=parent.Parent
        end
    end
    if not corpse then
        for _,child in ipairs(model:GetChildren()) do
            if (child:IsA("Model") or child:IsA("Folder"))
                and U.corpseName(child.Name) then corpse=true break end
        end
    end
    if not corpse then
        for _,name in ipairs({"IsCorpse","Corpse","IsDeadBody","DeadBody",
                "LootBody","LootableBody","LootableCorpse","DeathLoot"}) do
            if model:GetAttribute(name)==true then corpse=true break end
            local node=model:FindFirstChild(name)
            if node and node:IsA("BoolValue") and node.Value==true then
                corpse=true
                break
            end
        end
    end
    if not corpse then
        pcall(function()
            for _,tag in ipairs(CollectionService:GetTags(model)) do
                if U.corpseName(tag) then corpse=true break end
            end
        end)
    end
    -- A rig with a body-looting prompt is not a combatant, even if it still
    -- contains the Humanoid/Head parts used by the ordinary NPC fallback.
    if not corpse and U.hasCreatureRig(model) then
        local prompt=model:FindFirstChildWhichIsA("ProximityPrompt",true)
        if prompt then
            local action=tostring(prompt.ActionText or ""):lower()
            local object=tostring(prompt.ObjectText or ""):lower()
            if action:find("loot",1,true) or action:find("scavenge",1,true)
                or action:find("search",1,true)
                or (action:find("harvest",1,true)
                    and (U.corpseName(object) or object:find("body",1,true)))
                or ((action:find("open",1,true) or action:find("interact",1,true))
                    and (U.corpseName(object) or object:find("dead body",1,true))) then
                corpse=true
            end
        end
    end
    corpseEvidenceCache[model]={value=corpse,expires=t+(corpse and 1.5 or 0.55),name=model.Name}
    return corpse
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
-- Per-player character evidence lives on the model (not the reused username).
-- A transient initial Health=0 can recover, but Health=0 AFTER confirmed life
-- is terminal for that particular character, even with stale positive snapshots.
local playerLifeEvidence=setmetatable({}, {__mode="k"})
local function playerLife(model)
    local evidence=playerLifeEvidence[model]
    if not evidence then
        evidence={sawPositiveHealth=false,hadHumanoid=false,missingSince=nil,aliveFlags={},modelAliveFlags={}}
        playerLifeEvidence[model]=evidence
    end
    return evidence
end
-- NPC activation evidence is instance-specific. Initial Alive=false or
-- Health=0 while an NPC streams in must not permanently mark it as a corpse.
U.npcLifeEvidence=setmetatable({}, {__mode="k"})
function U.npcLife(model)
    local life=U.npcLifeEvidence[model]
    if not life then
        life={aliveFlags={},sawPositiveHealth=false}
        U.npcLifeEvidence[model]=life
    end
    return life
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
    local playerEvidence=playerLifeEvidence[model]
    local npcEvidence=U.npcLifeEvidence[model]
    if provisional and ((playerEvidence and playerEvidence.sawPositiveHealth)
        or (npcEvidence and npcEvidence.sawPositiveHealth)) then
        provisional=false -- actual post-life death is terminal on this model
    end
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
    -- A detected loot body stays dead even if its decorative rig reports
    -- positive health. This guard also runs on cached aim locks every frame.
    if U.corpseEvidence(model) then
        if not hub.runtime.deadModels[model] then U.markDead(model,"loot body evidence") end
        return true
    end
    local currentPlayer=Players:GetPlayerFromCharacter(model)
    local npcEvidence
    if not currentPlayer then
        npcEvidence=U.npcLifeEvidence[model]
        -- Most Workspace Models are buildings/props. Do not allocate permanent
        -- lifecycle tables for them during the global survey.
        local possibleActor=npcEvidence~=nil
            or model:FindFirstChildOfClass("Humanoid")~=nil
            or model:FindFirstChildOfClass("AnimationController")~=nil
            or model:GetAttribute("Health")~=nil or model:GetAttribute("HP")~=nil
            or model:GetAttribute("Alive")~=nil or model:GetAttribute("IsAlive")~=nil
            or U.containsAny(model.Name,CONST.knownZombieTokens)
        if possibleActor then
            npcEvidence=U.npcLife(model)
            local earlyHealth=U.getHealthObject(model)
            local positive=earlyHealth and ((earlyHealth:IsA("Humanoid") and earlyHealth.Health>0)
                or ((earlyHealth:IsA("NumberValue") or earlyHealth:IsA("IntValue"))
                    and earlyHealth.Value>0))
            if positive then npcEvidence.sawPositiveHealth=true end
            for _,name in ipairs({"Alive","IsAlive"}) do
                if model:GetAttribute(name)==true then npcEvidence.aliveFlags[name]=true end
                local flag=model:FindFirstChild(name)
                if flag and flag:IsA("BoolValue") and flag.Value==true then
                    npcEvidence.aliveFlags[name]=true
                end
            end
        end
    end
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
            local flags=currentPlayer and playerLife(model).modelAliveFlags
                or (npcEvidence and npcEvidence.aliveFlags or {})
            -- False during initial replication is not proof of death. Only
            -- a transition AFTER a known true Alive/IsAlive value is terminal.
            local notAlive=(model:GetAttribute("Alive")==false and flags.Alive==true)
                or (model:GetAttribute("IsAlive")==false and flags.IsAlive==true)
            if not currentPlayer and npcEvidence and npcEvidence.sawPositiveHealth then
                positive=positive or npcEvidence.sawPositiveHealth
            end
            local explicitKill=model:GetAttribute("Dead")==true or model:GetAttribute("IsDead")==true
                or model:GetAttribute("Eliminated")==true or model:GetAttribute("Killed")==true
            for _,name in ipairs({"Dead","IsDead","Killed","Eliminated"}) do
                local flag=model:FindFirstChild(name)
                if flag and flag:IsA("BoolValue") and flag.Value then explicitKill=true break end
            end
            for _,name in ipairs({"Alive","IsAlive"}) do
                local flag=model:FindFirstChild(name)
                if flag and flag:IsA("BoolValue") and flag.Value==false
                    and flags[name]==true then notAlive=true end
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
    local h=U.getHealthObject(model)
    if npcEvidence and not npcEvidence.sawPositiveHealth then
        for _,name in ipairs({"Health","HP","HitPoints","health","hp"}) do
            local amount=model:GetAttribute(name)
            if type(amount)=="number" and amount>0 then
                npcEvidence.sawPositiveHealth=true
                break
            end
        end
    end
    if currentPlayer then
        local evidence=playerLife(model)
        if currentPlayer.Character~=model or not model:IsDescendantOf(Workspace) then
            U.markDead(model,"retired or unparented player character")
            return true
        end
        local humanoid=model:FindFirstChildOfClass("Humanoid")
        if humanoid then
            evidence.hadHumanoid=true
            evidence.missingSince=nil
            if humanoid.Health>0 then evidence.sawPositiveHealth=true end
            local stateOk,state=pcall(function() return humanoid:GetState() end)
            if stateOk and state==Enum.HumanoidStateType.Dead then
                U.markDead(model,"player humanoid dead state")
                return true
            end
            if humanoid.Health<=0 and evidence.sawPositiveHealth then
                U.markDead(model,"player health depleted after life")
                return true
            end
        elseif evidence.hadHumanoid then
            evidence.missingSince=evidence.missingSince or now()
            if now()-evidence.missingSince>0.4 then
                U.markDead(model,"player humanoid removed")
                return true
            end
        end
        -- Player-level replicated death state may precede a rig change. A
        -- FALSE Alive flag is terminal only if TRUE was seen on this character.
        for _,name in ipairs({"Dead","IsDead","Killed","Eliminated"}) do
            if currentPlayer:GetAttribute(name)==true then
                U.markDead(model,"player death attribute "..name)
                return true
            end
            local flag=currentPlayer:FindFirstChild(name)
            if flag and flag:IsA("BoolValue") and flag.Value==true then
                U.markDead(model,"player death value "..name)
                return true
            end
        end
        for _,name in ipairs({"Alive","IsAlive"}) do
            local value=currentPlayer:GetAttribute(name)
            if value==true then evidence.aliveFlags[name]=true
            elseif value==false and evidence.aliveFlags[name] then
                U.markDead(model,"player alive transition "..name)
                return true
            end
        end
        -- Death flags on the current CHARACTER must transition from true to
        -- false; an initial false is not proof of death during replication.
        for _,name in ipairs({"Alive","IsAlive"}) do
            local value=model:GetAttribute(name)
            local flag=model:FindFirstChild(name)
            local childValue=nil
            if flag and flag:IsA("BoolValue") then childValue=flag.Value end
            if value==true or childValue==true then
                evidence.modelAliveFlags[name]=true
            elseif evidence.modelAliveFlags[name] and (value==false or childValue==false) then
                U.markDead(model,"player character alive transition "..name)
                return true
            end
        end
        for _,name in ipairs({"State","Status","LifeState"}) do
            local value=currentPlayer:GetAttribute(name)
            if type(value)=="string" and CONST.deathStateTokens[value:lower()] then
                U.markDead(model,"player death state "..name)
                return true
            end
        end
    else
        -- Detached ragdolls/loot copies can retain a real player's name and rig.
        -- They are not current player characters and must never be NPC targets.
        local namedPlayer=Players:FindFirstChild(model.Name)
        if namedPlayer and namedPlayer:IsA("Player") and namedPlayer.Character~=model
            and (model:FindFirstChildOfClass("Humanoid") or model:FindFirstChild("Head")) then
            U.markDead(model,"detached player corpse")
            return true
        end
    end
    -- Do not interpret a player's armour/item IDs as wildlife death IDs.
    if not currentPlayer then
        local entityId=U.creatureEntityId(model)
        if entityId and U.wildlifeDeathTargetsModel(hub.wildlifeDeadById[entityId],model) then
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
    if not currentPlayer then
        for _,name in ipairs({"Alive","IsAlive"}) do
            -- NPCs can be created with default false before the first update.
            -- Treat only TRUE -> FALSE as a definitive death transition.
            local wasAlive=npcEvidence and npcEvidence.aliveFlags[name]==true
            if wasAlive and model:GetAttribute(name)==false then
                U.markDead(model,"alive false") return true
            end
            local child=model:FindFirstChild(name)
            if wasAlive and child and child:IsA("BoolValue") and child.Value==false then
                U.markDead(model,"alive BoolValue false")
                return true
            end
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
        if not player or player==LocalPlayer or player.Character~=model or not U.alive(model) then return nil end
    elseif U.playerCharacterAncestor(model) or U.ownedCreature(model)
        or U.corpseEvidence(model) or not U.alive(model) then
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
        local owner=Players:GetPlayerFromCharacter(model)
        if not owner and h.Health>0 then U.npcLife(model).sawPositiveHealth=true end
        if owner then
            local evidence=playerLife(model)
            evidence.hadHumanoid=true
            if h.Health>0 then evidence.sawPositiveHealth=true end
        end
        watch(h.StateChanged,function(_,state)
            if hub.active and state==Enum.HumanoidStateType.Dead then
                U.markDead(model,"Humanoid.StateChanged dead")
            end
        end)
        watch(h.Died,function()
            if hub.active then U.markDead(model,"Humanoid.Died") end
        end)
        watch(h.HealthChanged,function(health)
            if owner and health>0 then playerLife(model).sawPositiveHealth=true end
            if not owner and health>0 then U.npcLife(model).sawPositiveHealth=true end
            if hub.active and health<=0 then U.markDead(model,"Humanoid.HealthChanged") end
        end)
    elseif h:IsA("NumberValue") or h:IsA("IntValue") then
        if not Players:GetPlayerFromCharacter(model) and h.Value>0 then
            U.npcLife(model).sawPositiveHealth=true
        end
        watch(h:GetPropertyChangedSignal("Value"),function()
            if h.Value>0 and not Players:GetPlayerFromCharacter(model) then
                U.npcLife(model).sawPositiveHealth=true
            end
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
    for _=1,8 do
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
    if U.corpseEvidence(model) then return nil end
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
    -- The game may encode the same signals as BoolValue children rather than
    -- attributes. These can arrive or change after the model has spawned.
    local function signal(name)
        local value=model:GetAttribute(name)
        if value==true then return true end
        local child=model:FindFirstChild(name)
        return child and child:IsA("BoolValue") and child.Value==true or false
    end
    local hostileAttr=signal("Hostile") or signal("Enemy") or signal("Aggressive")
    local bossAttr=signal("Boss") or signal("IsBoss")
    local npcAttr=signal("NPC") or signal("Mob") or signal("IsNPC")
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
    if U.containsAny(identity,CONST.wildlifeNameTokens)
        and (U.hasCreatureRig(model) or
            (U.creatureViewAncestor(model) and model:FindFirstChildWhichIsA("BasePart",true))
            or (U.explicitWolfName(model.Name)
                and model:FindFirstChildWhichIsA("BasePart",true)))
        then return "Mob" end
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
        and (U.directEntityId(model) or U.hasCreatureRig(model)
            or U.containsAny(model.Name,CONST.knownZombieTokens)
            or U.containsAny(model.Name,CONST.wildlifeNameTokens))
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
    if U.containsAny(n,CONST.wildlifeNameTokens) and (
        U.hasCreatureRig(model) or
        (U.creatureViewAncestor(model)
            and model:FindFirstChildWhichIsA("BasePart",true))
        or (U.explicitWolfName(model.Name)
            and model:FindFirstChildWhichIsA("BasePart",true))) then return true end
    -- Animated doors/windows are not animals without an anatomical rig.
    if model:FindFirstChildOfClass("Humanoid")
        or (model:FindFirstChildOfClass("AnimationController")
            and U.strongCreatureRig(model)) then return true end
    if U.creatureViewAncestor(model)
        and (U.directEntityId(model) or U.hasCreatureRig(model)
            or U.containsAny(n,CONST.wildlifeNameTokens)
            or U.containsAny(n,CONST.knownZombieTokens))
        and model:FindFirstChildWhichIsA("BasePart",true) then return true end
    local id=U.modelEntityId(model)
    if id and hub.wildlifeSpeciesById[id] then return true end
    if U.modelSpecies(model) then return true end
    for _,name in ipairs({"Hostile","Enemy","Aggressive","NPC","Mob","IsNPC","Boss","IsBoss"}) do
        if model:GetAttribute(name)~=nil then return true end
        local value=model:FindFirstChild(name)
        if value and value:IsA("BoolValue") then return true end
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
    -- Even strong names must expire, so streaming a species rename cannot
    -- leave a stale animal/elite label for the remainder of a long session.
    if cached and cached.expires>t then return cached.value end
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
        local queue={model}
        local cursor,visited=1,0
        -- BFS over body wrappers instead of truncating the first 320
        -- descendants, which were often entirely helmets and accessories.
        while cursor<=#queue and visited<560 do
            local node=queue[cursor]
            cursor+=1
            for _,child in ipairs(node:GetChildren()) do
                visited+=1
                if visited>560 then break end
                local name=child.Name:lower()
                local cosmetic=name:find("armor",1,true) or name:find("armour",1,true)
                    or name:find("helmet",1,true) or name:find("vest",1,true)
                    or name:find("weapon",1,true)
                if child:IsA("Model") or child:IsA("Folder") then
                    if not cosmetic then queue[#queue+1]=child end
                elseif child:IsA("BasePart") and child.Size.Magnitude>0.08
                    and not cosmetic then
                    local score=(name:find("root",1,true) and 100
                        or name:find("body",1,true) and 90
                        or name:find("chest",1,true) and 80
                        or name:find("head",1,true) and 70
                        or name:find("torso",1,true) and 70
                        or name:find("leg",1,true) and 60
                        or name:find("arm",1,true) and 60
                        or 15)+math.min(child.Size.Magnitude,30)*0.05
                    if score>bestScore then best,bestScore=child,score end
                end
            end
        end
        playerBodyRootCache[model]={part=best,nextScan=now()+0.40}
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
        if category~="EnemyPlayer" and U.corpseEvidence(model) then return end
        if category=="EnemyPlayer" and (not player or player.Character~=model or isFriendly(player)) then return end
        if not (category=="EnemyPlayer" or category=="Boss" or category=="Elite" or category=="Mob") then return end
        if category~="EnemyPlayer" and
            (U.playerCharacterAncestor(model) or U.ownedCreature(model)) then return end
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
local function objectMatchesTokens(obj,tokens)
    if typeof(obj)~="Instance" then return false end
    local n=obj.Name:lower()
    for _,token in ipairs(tokens) do
        if n:find(token,1,true) then return true end
    end
    return false
end
local function descendantMatchesTokens(obj,tokens)
    if typeof(obj)~="Instance" then return false end
    local t=now()
    local objectCache=hub.runtime.descendantTokenCache[obj]
    local cached=objectCache and objectCache[tokens]
    if cached and cached.expires>t then return cached.value end
    local matched=false
    for _,d in ipairs(obj:GetDescendants()) do
        if objectMatchesTokens(d,tokens) then matched=true break end
    end
    if not objectCache then
        objectCache=setmetatable({}, {__mode="k"})
        hub.runtime.descendantTokenCache[obj]=objectCache
    end
    objectCache[tokens]={value=matched,expires=t+0.22}
    return matched
end
local function itemIdentity(obj)
    if typeof(obj)~="Instance" then return "" end
    local out={obj.Name}
    for _,name in ipairs({"Item","ItemName","Weapon","WeaponName","Type","WeaponType"}) do
        local v=obj:GetAttribute(name)
        if type(v)=="string" and v~="" then out[#out+1]=v end
    end
    return table.concat(out," "):lower()
end
-- Building hammer/repair equipment uses native Walls input. Treat it as a
-- utility, never a ranged weapon merely because shared viewmodels contain
-- generic bullet/arrow asset names.
local repairToolTokens={"hammer","repair","build tool","buildtool","construction","builder","upgrade tool"}
function U.isBuildRepairObject(obj)
    if typeof(obj)~="Instance" then return false end
    local identity=itemIdentity(obj)
    return U.containsAny(identity,repairToolTokens)
        and not U.containsAny(identity,CONST.specificFirearmTokens)
end
function U.isThrowingSpearObject(obj)
    if typeof(obj)~="Instance" then return false end
    local identity=itemIdentity(obj)
    -- Never misclassify a named hostile zombie/decoration as held equipment.
    if U.containsAny(identity,{"zombiespear","speartrap","spear trap"}) then return false end
    if U.containsAny(identity,CONST.throwableSpearTokens) then return true end
    return descendantMatchesTokens(obj,CONST.throwableSpearTokens)
end
local function isRangedWeaponObject(obj)
    if typeof(obj)~="Instance" then return false end
    local t=now()
    local cached=hub.runtime.rangedEvidenceCache[obj]
    if cached and cached.expires>t then return cached.value end
    local identity=itemIdentity(obj)
    if U.isBuildRepairObject(obj) then
        hub.runtime.rangedEvidenceCache[obj]={value=false,expires=t+0.2}
        return false
    end
    -- A confirmed sniper/pistol/bow Tool can contain harmless parts such as
    -- Hammer/Blade named by the game's asset author. Never let those internal
    -- names override a strongly identified equipped ranged weapon.
    local directRanged=U.containsAny(identity,CONST.gunWeaponTokens)
        or U.containsAny(identity,CONST.bowWeaponTokens)
        or U.containsAny(identity,CONST.throwableSpearTokens)
    local melee=U.containsAny(identity,CONST.obviousMeleeTokens)
        or (not directRanged and descendantMatchesTokens(obj,CONST.obviousMeleeTokens))
    if melee then
        hub.runtime.rangedEvidenceCache[obj]={value=false,expires=t+0.18}
        return false
    end
    local ranged=false
    if U.containsAny(identity,CONST.bowWeaponTokens) or U.containsAny(identity,CONST.gunWeaponTokens)
        or U.isThrowingSpearObject(obj)
        or descendantMatchesTokens(obj,CONST.bowWeaponTokens) or descendantMatchesTokens(obj,CONST.bowViewmodelTokens)
        or descendantMatchesTokens(obj,CONST.gunWeaponTokens) then
        ranged=true
    end
    if not ranged then
        for _,name in ipairs({"IsRanged","Ranged"}) do
            if obj:GetAttribute(name)==true then ranged=true break end
        end
    end
    if not ranged then
        for _,name in ipairs({"ProjectileSpeed","ProjectileVelocity","BulletSpeed","ArrowSpeed","MuzzleVelocity"}) do
            local v=obj:GetAttribute(name)
            if type(v)=="number" and v>0 then ranged=true break end
        end
    end
    hub.runtime.rangedEvidenceCache[obj]={value=ranged,expires=t+0.18}
    return ranged
end
function U.actualRangedWeaponModel(obj)
    if typeof(obj)~="Instance" then return obj end
    local n=obj.Name:lower()
    if n~="viewmodel" and n~="view model" and n~="arms" then return obj end
    -- An active scoped firearm can share a viewmodel wrapper with bow/arrow
    -- cosmetics or stale equipment. Select the strongest explicit named item,
    -- not whichever child happens to come first.
    local best,bestScore=nil,0
    local checked=0
    for _,child in ipairs(obj:GetDescendants()) do
        checked+=1
        if checked>180 then break end
        if (child:IsA("Model") or child:IsA("Folder") or child:IsA("Tool"))
            and child~=obj and child.Name:lower()~="arms" then
            local identity=itemIdentity(child)
            local score=U.containsAny(identity,CONST.specificFirearmTokens) and 100
                or (U.containsAny(identity,CONST.bowWeaponTokens) and 88)
                or (U.containsAny(identity,CONST.throwableSpearTokens) and 84)
                or (U.containsAny(identity,CONST.bowViewmodelTokens) and 20)
                or 0
            if score>bestScore then best,bestScore=child,score end
        end
    end
    return best or obj
end
function hub.rememberEquippedObject(obj,char,cam,t)
    obj=U.actualRangedWeaponModel(obj)
    hub.runtime.equippedObjectCache.object=obj
    hub.runtime.equippedObjectCache.character=char
    hub.runtime.equippedObjectCache.camera=cam
    hub.runtime.equippedObjectCache.expires=t+0.10
    return obj
end
local function equippedAimObject()
    local char=LocalPlayer.Character
    if not char then return nil end
    local cam=Workspace.CurrentCamera
    local t=now()
    if hub.runtime.equippedObjectCache.character==char and hub.runtime.equippedObjectCache.camera==cam
        and hub.runtime.equippedObjectCache.expires>t
        and (not hub.runtime.equippedObjectCache.object or hub.runtime.equippedObjectCache.object.Parent) then
        return hub.runtime.equippedObjectCache.object
    end

    -- Compatibility path for games/places that still expose a conventional Tool.
    -- Never accept an arbitrary Tool here: food, healing items and utilities often
    -- use RMB too, and treating them as weapons makes normal use trigger aim.
    for _,child in ipairs(char:GetChildren()) do
        if child:IsA("Tool") and isRangedWeaponObject(child) then return hub.rememberEquippedObject(child,char,cam,t) end
    end

    -- CurrentCamera is the authoritative active first-person viewmodel in Walls.
    -- Check it before character-worn models, which can include holstered bows,
    -- arrows or decorative gear while a sniper is actually equipped.
    if cam then
        for _,child in ipairs(cam:GetChildren()) do
            if (child:IsA("Model") or child:IsA("Folder"))
                and (isRangedWeaponObject(child)
                    or descendantMatchesTokens(child,CONST.bowViewmodelTokens)
                    or descendantMatchesTokens(child,CONST.gunWeaponTokens)) then
                local actual=U.actualRangedWeaponModel(child)
                if isRangedWeaponObject(actual) then
                    return hub.rememberEquippedObject(actual,char,cam,t)
                end
            end
        end
        for _,d in ipairs(cam:GetDescendants()) do
            if (d:IsA("Model") or d:IsA("Folder"))
                and isRangedWeaponObject(d) then
                local actual=U.actualRangedWeaponModel(d)
                if isRangedWeaponObject(actual) then
                    return hub.rememberEquippedObject(actual,char,cam,t)
                end
            end
        end
    end

    -- Native third-person/wolf mode can temporarily remove the camera viewmodel.
    -- Fall back to character equipment only when no active camera weapon exists.
    for _,child in ipairs(char:GetChildren()) do
        if (child:IsA("Model") or child:IsA("Folder"))
            and (isRangedWeaponObject(child) or descendantMatchesTokens(child,CONST.bowWeaponTokens)
                or descendantMatchesTokens(child,CONST.throwableSpearTokens)
                or descendantMatchesTokens(child,CONST.gunWeaponTokens)) then
            return hub.rememberEquippedObject(child,char,cam,t)
        end
    end

    -- Unknown equipment stays paused. This is deliberate: an unidentified item may
    -- be food or a utility that also uses RMB, so combat input must never guess.
    return hub.rememberEquippedObject(nil,char,cam,t)
end

local nonRangedUseTokens={
    "hammer","repair","build tool","buildtool","construction","builder","upgrade tool",
    "food","eat","edible","consume","consumable","drink","water","canteen","bottle",
    "meat","steak","berry","berries","apple","bread","fish","soup","stew","ration",
    "bandage","medkit","medicine","heal","healing","potion","antidote","torch","lantern"
}
local function isNonRangedUseObject(obj)
    if typeof(obj)~="Instance" then return false end
    if U.isBuildRepairObject(obj) then return true end
    if isRangedWeaponObject(obj) then return false end
    local identity=itemIdentity(obj)
    if U.containsAny(identity,nonRangedUseTokens) then return true end
    for _,name in ipairs({"Consumable","IsConsumable","Edible","IsEdible","Food","IsFood","Drink","IsDrink","Healing","IsHealing"}) do
        if obj:GetAttribute(name)==true then return true end
    end
    for _,name in ipairs({"Use","UseAction","Action","ActionType","ItemType","Category"}) do
        local value=obj:GetAttribute(name)
        if type(value)=="string" and U.containsAny(value,nonRangedUseTokens) then return true end
    end
    return false
end
local function heldNonRangedUseObject()
    local char=LocalPlayer.Character
    if char then
        for _,child in ipairs(char:GetChildren()) do
            if child:IsA("Tool") and not isRangedWeaponObject(child) then
                return child
            end
            if (child:IsA("Model") or child:IsA("Folder")) and isNonRangedUseObject(child) then
                return child
            end
        end
    end
    local cam=Workspace.CurrentCamera
    if cam then
        local viewmodel=cam:FindFirstChild("Viewmodel") or cam:FindFirstChild("ViewModel")
        if viewmodel then
            if U.isBuildRepairObject(viewmodel) then return viewmodel end
            for _,child in ipairs(viewmodel:GetChildren()) do
                if isNonRangedUseObject(child) then return child end
                -- Hammer meshes can be nested under cosmetic folders. Only
                -- consider named Tool/Model/Folder assets, never a firearm's
                -- internal BasePart named Hammer.
                for _,sub in ipairs(child:GetChildren()) do
                    if (sub:IsA("Tool") or sub:IsA("Model") or sub:IsA("Folder"))
                        and U.isBuildRepairObject(sub) then return sub end
                end
            end
        end
    end
end
hub.heldNonRangedUseObject=heldNonRangedUseObject

local function isObviousMelee(obj)
    if typeof(obj)~="Instance" then return false end
    local identity=itemIdentity(obj)
    return U.containsAny(identity,CONST.obviousMeleeTokens) or descendantMatchesTokens(obj,CONST.obviousMeleeTokens)
end

local function worldPositionOf(obj)
    if not obj then return nil end
    if obj:IsA("Attachment") then return obj.WorldPosition end
    if obj:IsA("BasePart") then return obj.Position end
    return nil
end
local function projectileLaunchOrigin(obj)
    if typeof(obj)~="Instance" then return nil,nil end
    for _,name in ipairs(CONST.launchPointNames) do
        local found=obj:FindFirstChild(name,true)
        local point=worldPositionOf(found)
        if point then return point,found end
    end
    local best,bestScore
    for _,d in ipairs(obj:GetDescendants()) do
        if d:IsA("Attachment") or d:IsA("BasePart") then
            local low=d.Name:lower()
            local score=U.containsAny(low,CONST.launchPointTokens) and 100 or 0
            if d:IsA("Attachment") then score+=12 end
            if low=="muzzle" or low=="firepoint" or low=="shootpoint" then score+=50 end
            if score>0 and (not bestScore or score>bestScore) then best,bestScore=d,score end
        end
    end
    return worldPositionOf(best),best
end

local function numberFromObject(obj,names)
    local cursor=obj
    for _=1,3 do
        if not cursor then break end
        for _,name in ipairs(names) do
            local value=cursor:GetAttribute(name)
            if type(value)=="number" and value>0 then return value end
            local child=cursor:FindFirstChild(name)
            if child and (child:IsA("NumberValue") or child:IsA("IntValue")) and child.Value>0 then return child.Value end
        end
        cursor=cursor.Parent
    end
end
local weaponProfileCache=setmetatable({}, {__mode="k"})

-- v4.1.26 adaptive ballistics: learn Walls' real launched projectile during ordinary
-- gameplay. Measurements stay in memory only; no diagnostics, exports, remotes, or decompile.
local learnedBallistics={}
local ballisticLearnWindow={untilAt=0,releasedAt=0,origin=nil,look=nil,key=nil,kind=nil,sequence=0}
-- Keep weapon-specific trajectory measurements across reconnects without
-- mixing spear, bow or crossbow models. The new schema quarantines previously
-- unverified bow gravity measurements, which could persist large arc errors.
local BALLISTIC_SCHEMA=2
function U.isBowProjectileKind(kind)
    return kind=="bow" or kind=="longbow" or kind=="crossbow"
end
-- Strict shot-kind evidence: a nearby spear, firearm round, or cosmetic part
-- must not teach the local bow a wildly inaccurate muzzle speed/arc.
function U.projectileSampleMatchesKind(kind,partAndParentName)
    local n=tostring(partAndParentName or ""):lower()
    if U.isBowProjectileKind(kind) then
        if U.containsAny(n,{"spear","javelin","bullet","pellet","rocket","shell","grenade"}) then
            return false
        end
        return U.containsAny(n,{"arrow","bolt","dart","projectile"})
    end
    if kind=="spear" then
        if U.containsAny(n,{"arrow","bolt","bullet","pellet","rocket","shell"}) then
            return false
        end
        return U.containsAny(n,{"spear","javelin","projectile"})
    end
    return false
end
-- Dynamic provisional gravity for a bow not yet backed by multiple reliable
-- arrow flights. The old fixed 18% was far too flat at medium/long range.
function U.projectileGravityFraction(profile,distance)
    if not profile or profile.gravityMeasured==true or profile.projectile~=true then
        return 1
    end
    if U.isBowProjectileKind(profile.kind) then
        local d=tonumber(distance) or 0
        return 0.48+0.28*math.clamp((d-35)/240,0,1)
    end
    return 0.18
end
function U.saveBallistics()
    if not hub.capability.persistence or type(writefile)~="function" then return end
    local records={}
    local count=0
    for key,record in pairs(learnedBallistics) do
        if type(key)=="string" and #key<=180 and type(record)=="table"
            and (key:find("^spear") or key:find("^bow") or key:find("^longbow")
                or key:find("^crossbow")) and count<36 then
            local speed=tonumber(record.speed)
            if speed and speed>=45 and speed<=4000 then
                records[key]={
                    speed=speed,gravity=tonumber(record.gravity),
                    releaseDelay=tonumber(record.releaseDelay),
                    samples=math.clamp(tonumber(record.samples) or 1,1,200),
                    gravitySamples=math.clamp(tonumber(record.gravitySamples) or 0,0,200),
                    delaySamples=math.clamp(tonumber(record.delaySamples) or 0,0,200)
                }
                count+=1
            end
        end
    end
    local ok=pcall(function()
        writefile(settingsFolder.."/Walls-Ballistics.json",
            HttpService:JSONEncode({schema=BALLISTIC_SCHEMA,records=records}))
    end)
    hub.runtime.ballisticsPersisted=ok
end
function U.loadBallistics()
    if not hub.capability.persistence or type(readfile)~="function"
        or type(isfile)~="function" then return end
    pcall(function()
        local path=settingsFolder.."/Walls-Ballistics.json"
        if not isfile(path) then return end
        local raw=readfile(path)
        if type(raw)~="string" or #raw>28000 then return end
        local decoded=HttpService:JSONDecode(raw)
        if type(decoded)~="table" or (decoded.schema~=1 and decoded.schema~=BALLISTIC_SCHEMA)
            or type(decoded.records)~="table" then return end
        local count=0
        for key,record in pairs(decoded.records) do
            if count>=36 then break end
            local legacyBow=decoded.schema==1 and type(key)=="string"
                and (key:find("^bow") or key:find("^longbow") or key:find("^crossbow"))
            if not legacyBow and type(key)=="string" and #key<=180 and type(record)=="table"
                and (key:find("^spear") or key:find("^bow")
                    or key:find("^longbow") or key:find("^crossbow")) then
                local speed=tonumber(record.speed)
                local gravity=tonumber(record.gravity)
                if speed and speed>=45 and speed<=4000 then
                    if gravity and (gravity<Workspace.Gravity*0.08
                        or gravity>Workspace.Gravity*1.6) then gravity=nil end
                    learnedBallistics[key]={
                        speed=speed,gravity=gravity,
                        releaseDelay=math.clamp(tonumber(record.releaseDelay) or 0,0,0.22),
                        samples=math.clamp(tonumber(record.samples) or 1,1,200),
                        gravitySamples=math.clamp(tonumber(record.gravitySamples) or 0,0,200),
                        delaySamples=math.clamp(tonumber(record.delaySamples) or 0,0,200),
                        updatedAt=now()
                    }
                    count+=1
                end
            end
        end
        hub.runtime.ballisticsRestored=count
    end)
end
U.loadBallistics()
local function ballisticKey(obj,kind)
    local generic=tostring(kind or "projectile")
    local id=typeof(obj)=="Instance" and itemIdentity(obj) or ""
    if id=="" then return generic end
    -- Keep calibration separated by projectile class as well as the visible item
    -- identity. Generic viewmodel wrapper names can otherwise mix a bow/crossbow.
    return generic.."|"..id
end
local function learnedProfileFor(obj,kind)
    local key=ballisticKey(obj,kind)
    local learned=learnedBallistics[key]
    if learned then return learned end
    -- Only unidentified weapons use a kind-wide profile. A newly equipped named
    -- bow must earn its own calibration instead of inheriting another bow's arc.
    local generic=tostring(kind or "projectile")
    if key==generic then return learnedBallistics[generic] end
    return nil
end
local function rememberBallistics(key,kind,speed,gravity,releaseDelay)
    speed=tonumber(speed)
    gravity=tonumber(gravity)
    releaseDelay=tonumber(releaseDelay)
    if not speed or speed<(kind=="spear" and 45 or 90) or speed>4000 then return end
    if U.isBowProjectileKind(kind) then
        -- Camera decorations and non-arrow effects can report very high
        -- velocities that are valid physical values but invalid bow samples.
        if speed>1150 then return end
        if gravity and (gravity<Workspace.Gravity*0.22
            or gravity>Workspace.Gravity*1.30) then gravity=nil end
    elseif gravity and (gravity<Workspace.Gravity*0.08
        or gravity>Workspace.Gravity*1.6) then
        gravity=nil
    end
    if releaseDelay and (releaseDelay<0 or releaseDelay>0.22) then releaseDelay=nil end
    local generic=tostring(kind or "projectile")
    local old=learnedBallistics[key]
    if old and tonumber(old.speed) then
        local ratio=speed/math.max(old.speed,1)
        local low=(tonumber(old.samples) or 0)>=2 and 0.58 or 0.48
        local high=(tonumber(old.samples) or 0)>=2 and 1.72 or 2.08
        if ratio<low or ratio>high then return end
    end
    if gravity and old and tonumber(old.gravity) and old.gravity>1 then
        local gravityRatio=gravity/old.gravity
        if gravityRatio<0.48 or gravityRatio>1.95 then gravity=nil end
    end

    local n=(old and tonumber(old.samples) or 0)+1
    local blend=math.clamp(1/n,0.18,1)

    local priorGravitySamples=old and tonumber(old.gravitySamples) or 0
    if priorGravitySamples<=0 and old and tonumber(old.gravity) then priorGravitySamples=1 end
    local gravitySamples=priorGravitySamples+(gravity and 1 or 0)
    local gravityBlend=gravity and math.clamp(1/math.max(gravitySamples,1),0.18,1) or 0

    local priorDelaySamples=old and tonumber(old.delaySamples) or 0
    if priorDelaySamples<=0 and old and tonumber(old.releaseDelay) then priorDelaySamples=1 end
    local delaySamples=priorDelaySamples+(releaseDelay and 1 or 0)
    local delayBlend=releaseDelay and math.clamp(1/math.max(delaySamples,1),0.18,1) or 0

    local learned={
        speed=old and (old.speed+(speed-old.speed)*blend) or speed,
        gravity=gravity and (old and old.gravity and (old.gravity+(gravity-old.gravity)*gravityBlend) or gravity) or (old and old.gravity),
        releaseDelay=releaseDelay and (old and old.releaseDelay and (old.releaseDelay+(releaseDelay-old.releaseDelay)*delayBlend) or releaseDelay) or (old and old.releaseDelay),
        samples=n,
        gravitySamples=gravitySamples,
        delaySamples=delaySamples,
        updatedAt=now(),
    }
    learnedBallistics[key]=learned
    if key==generic then learnedBallistics[generic]=learned end
    table.clear(weaponProfileCache)
    hub.learnedBallistics=learnedBallistics
    -- A short debounce prevents a disk write on each observed projectile.
    if not hub.runtime.ballisticsSavePending then
        hub.runtime.ballisticsSavePending=true
        task.delay(5,function()
            hub.runtime.ballisticsSavePending=false
            if hub.active then U.saveBallistics() end
        end)
    end
end

local function inspectLaunchedPart(part)
    if not hub.active or not part or not part:IsA("BasePart") then return end
    local observedAt=now()
    local window=ballisticLearnWindow
    if observedAt>window.untilAt or typeof(window.origin)~="Vector3" or typeof(window.look)~="Vector3" then return end
    local sequence=window.sequence
    if hub.runtime.observedProjectileParts[part]==sequence then return end
    hub.runtime.observedProjectileParts[part]=sequence
    local sample={
        untilAt=window.untilAt,releasedAt=window.releasedAt,origin=window.origin,look=window.look,
        key=window.key,kind=window.kind,sequence=sequence,
    }
    local observedDelay=(tonumber(sample.releasedAt) or 0)>0
        and math.clamp(observedAt-sample.releasedAt,0,0.30) or nil
    task.defer(function()
        if not hub.active or not part.Parent or now()>sample.untilAt then return end
        local probeStartPos=part.Position
        local probeStartAt=now()
        local pos0=probeStartPos
        local vel0=part.AssemblyLinearVelocity
        local lowName=(part.Name.." "..(part.Parent and part.Parent.Name or "")):lower()
        local projectileNamed=U.containsAny(lowName,{"arrow","bolt","projectile","bullet","dart","shot","javelin","spear"})
        if not U.projectileSampleMatchesKind(sample.kind,lowName) then return end
        -- A held spear moves with the player's hands but is NOT a thrown
        -- projectile. Never teach ballistics from our own character/viewmodel.
        if (LocalPlayer.Character and part:IsDescendantOf(LocalPlayer.Character))
            or (Workspace.CurrentCamera and part:IsDescendantOf(Workspace.CurrentCamera)) then return end
        local originLimit=projectileNamed and 30 or 18
        if (pos0-sample.origin).Magnitude>originLimit then return end
        local speed0=vel0.Magnitude
        local minSpeed=sample.kind=="spear" and 45
            or ((sample.kind=="bow" or sample.kind=="longbow" or sample.kind=="crossbow") and 105 or 90)

        -- Some Walls projectile instances are pooled or receive velocity a few
        -- frames after reparenting. Observe briefly instead of rejecting them on
        -- the first zero-velocity frame. Position delta also catches CFrame-driven
        -- projectiles whose AssemblyLinearVelocity is not populated immediately.
        for _=1,5 do
            if speed0>=minSpeed then break end
            RunService.Heartbeat:Wait()
            if not hub.active or not part.Parent or now()>sample.untilAt then return end
            local dtProbe=math.max(now()-probeStartAt,1/240)
            local positional=(part.Position-probeStartPos)/dtProbe
            local assemblyNow=part.AssemblyLinearVelocity
            if positional.Magnitude>assemblyNow.Magnitude then
                vel0=positional
                speed0=positional.Magnitude
            else
                vel0=assemblyNow
                speed0=assemblyNow.Magnitude
            end
        end
        if speed0<minSpeed then return end
        local alignment=vel0.Magnitude>0 and vel0.Unit:Dot(sample.look) or -1
        local minAlignment=projectileNamed and 0.55 or 0.72
        if alignment<minAlignment then return end
        local projectileRoot=part:FindFirstAncestorOfClass("Model") or part
        -- Walls may recycle projectile instances. Dedupe only within this launch
        -- sequence so a pooled arrow/bolt can contribute again on the next shot.
        if hub.runtime.observedProjectileRoots[projectileRoot]==sequence then return end
        hub.runtime.observedProjectileRoots[projectileRoot]=sequence
        local t0=now()
        local p0=part.Position
        local v0=part.AssemblyLinearVelocity
        task.wait(0.08)
        if not part.Parent then
            rememberBallistics(sample.key,sample.kind,speed0,nil,observedDelay)
            return
        end
        local dt=math.max(now()-t0,1/120)
        local p1=part.Position
        local v1=part.AssemblyLinearVelocity
        local travel=(p1-p0).Magnitude/dt
        local measuredSpeed=travel>60 and travel or speed0
        local measuredGravity=nil
        if v0.Magnitude>20 and v1.Magnitude>20 then
            local ay=(v1.Y-v0.Y)/dt
            if ay<0 then measuredGravity=math.clamp(-ay,0,Workspace.Gravity*2.5) end
        end
        rememberBallistics(sample.key,sample.kind,measuredSpeed,measuredGravity,observedDelay)
    end)
end
connect(Workspace.DescendantAdded,function(obj)
    if now()>ballisticLearnWindow.untilAt then return end
    if obj:IsA("BasePart") then
        inspectLaunchedPart(obj)
    elseif obj:IsA("Model") then
        task.defer(function()
            local p=obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart",true)
            if p then inspectLaunchedPart(p) end
        end)
    end
end)

-- Input/weapon profiles must be mutually exclusive. The invariant guard
-- protects both the rendering guide and the ballistic observer from a shared
-- viewmodel being classified simultaneously as a firearm and projectile.
function U.normalizeWeaponProfile(profile)
    if type(profile)~="table" then return profile,false end
    local corrected=false
    if profile.kind=="utility" then
        if profile.firearm or profile.projectile or profile.direct then corrected=true end
        profile.firearm=false
        profile.projectile=false
        profile.direct=false
        profile.gravity=0
    elseif profile.firearm==true then
        if profile.projectile or profile.direct~=true or profile.gravity~=0
            or profile.kind~="firearm" then corrected=true end
        profile.kind="firearm"
        profile.projectile=false
        profile.direct=true
        profile.gravity=0
    elseif profile.projectile==true then
        if profile.direct then corrected=true end
        profile.direct=false
    end
    return profile,corrected
end
local function weaponProfile(preferred)
    local obj=preferred
    if obj and U.isBuildRepairObject(obj) then
        return {object=obj,name=obj.Name,kind="utility",speed=nil,
            gravity=0,projectile=false,firearm=false,direct=false,
            maxTime=0,trackGain=1,releaseDelay=0,calibrated=false,
            calibrationSamples=0,gravityMeasured=false}
    end
    if not obj then
        return {
            object=nil,name="",kind="unknown",speed=nil,gravity=0,projectile=false,firearm=false,
            maxTime=0,trackGain=1,releaseDelay=0,calibrated=false,calibrationSamples=0,gravityMeasured=false
        }
    end
    local t=now()
    local cached=weaponProfileCache[obj]
    if cached and cached.expires>t and (obj.Parent or hub.aimReleaseCommit==true) then return cached.profile end
    local name=obj.Name
    local low=itemIdentity(obj)
    local speed=numberFromObject(obj,CONST.speedAttrs)
    local gravity=numberFromObject(obj,CONST.gravityAttrs)
    local explicitFirearm=U.containsAny(low,CONST.specificFirearmTokens) or descendantMatchesTokens(obj,CONST.specificFirearmTokens)
    local isCrossbow=not explicitFirearm and (low:find("crossbow",1,true)~=nil or descendantMatchesTokens(obj,{"crossbow"}))
    local isLongbow=not explicitFirearm and (low:find("longbow",1,true)~=nil or descendantMatchesTokens(obj,{"longbow"}))
    local isBow=(not explicitFirearm) and (not isCrossbow) and (not isLongbow)
        and (U.containsAny(low,CONST.bowWeaponTokens) or descendantMatchesTokens(obj,CONST.bowWeaponTokens)
            or U.containsAny(low,CONST.bowViewmodelTokens) or descendantMatchesTokens(obj,CONST.bowViewmodelTokens))
    local isSpear=not explicitFirearm and not isCrossbow and not isLongbow and not isBow
        and U.isThrowingSpearObject(obj)
    local firearm=explicitFirearm or ((not isBow) and (not isSpear)
        and (U.containsAny(low,CONST.gunWeaponTokens) or descendantMatchesTokens(obj,CONST.gunWeaponTokens)))
    local kind="unknown"
    if firearm then kind="firearm"
    elseif isCrossbow then kind="crossbow"
    elseif isLongbow then kind="longbow"
    elseif isBow then kind="bow"
    elseif isSpear then kind="spear" end
    if not speed then
        if isCrossbow then speed=360
        elseif isLongbow then speed=305
        elseif isBow and low:find("blowgun",1,true) then speed=220
        elseif isBow then speed=270
        elseif isSpear then speed=145 -- provisional only; learn real throw from launched spear
        elseif firearm then speed=1700 end
    end
    if not gravity then
        if isCrossbow then gravity=Workspace.Gravity*0.46
        elseif isLongbow then gravity=Workspace.Gravity*0.53
        elseif isBow then gravity=Workspace.Gravity*0.58
        elseif isSpear then gravity=Workspace.Gravity*0.90 -- independently learned arc
        else gravity=0 end
    end
    -- Firearms must never enter ballistic bow/spear aiming or show its lead icon.
    local projectile=(not firearm) and (isCrossbow or isLongbow or isBow or isSpear)
    local releaseDelay=isCrossbow and 0.035 or (isLongbow and 0.065 or (isBow and 0.085 or (isSpear and 0.10 or 0)))
    local learned=projectile and learnedProfileFor(obj,kind) or nil
    local calibrationSamples=learned and math.max(tonumber(learned.samples) or 0,0) or 0
    local gravitySamples=learned and math.max(tonumber(learned.gravitySamples) or 0,0) or 0
    local calibrated=calibrationSamples>=2
    -- Full drop compensation requires two independent gravity observations, not
    -- merely two speed samples with one inherited/noisy vertical measurement.
    local gravityMeasured=gravitySamples>=2 and tonumber(learned and learned.gravity)~=nil
    if learned then
        if tonumber(learned.speed) and learned.speed>1 then speed=learned.speed end
        -- One observed frame is enough to improve launch speed, but not enough to
        -- trust a vertical acceleration sample. Requiring a second launch prevents
        -- replication jitter from turning a bow estimate into a sky-high lock.
        if gravityMeasured then gravity=learned.gravity end
        if tonumber(learned.releaseDelay) then releaseDelay=math.clamp(learned.releaseDelay,0,0.30) end
    end
    local maxTime=firearm and 0.65 or (isSpear and 2.40 or (isCrossbow and 3.0 or (isLongbow and 3.6 or 4.0)))
    local trackGain=firearm and 1.12 or (isSpear and 1.0 or (isCrossbow and 1.04 or 0.98))
    local profile={
        object=obj,name=name,kind=kind,speed=speed,gravity=gravity or 0,
        projectile=projectile,firearm=firearm,direct=firearm,maxTime=maxTime,trackGain=trackGain,
        releaseDelay=releaseDelay,calibrated=calibrated,calibrationSamples=calibrationSamples,
        gravitySamples=gravitySamples,gravityMeasured=gravityMeasured
    }
    local corrected
    profile,corrected=U.normalizeWeaponProfile(profile)
    if corrected then hub.weaponProfileCorrections+=1 end
    weaponProfileCache[obj]={profile=profile,expires=t+0.75}
    return profile
end

local function weaponDisplayName(obj,profile)
    if typeof(obj)~="Instance" then return "UNKNOWN" end
    local identity=itemIdentity(obj)
    local function has(tokens)
        return U.containsAny(identity,tokens) or descendantMatchesTokens(obj,tokens)
    end
    if has({"flintlock","flint lock"}) then return "FLINTLOCK PISTOL" end
    if has({"crossbow"}) then return "CROSSBOW" end
    if has({"longbow"}) then return "LONGBOW" end
    if has({"blowgun"}) then return "BLOWGUN" end
    if has({"shotgun"}) then return "SHOTGUN" end
    if has({"revolver"}) then return "REVOLVER" end
    if has({"pistol"}) then return "PISTOL" end
    if has({"spear","javelin"}) then return "THROWING SPEAR" end
    if has({"musket"}) then return "MUSKET" end
    if has({"sniper"}) then return "CONSTRUCT SNIPER" end
    if has({"rifle"}) then return "RIFLE" end
    if has({"carbine"}) then return "CARBINE" end
    if has({"smg"}) then return "SMG" end
    if profile and profile.kind=="bow" then return "BOW" end
    local raw=tostring(obj.Name or "UNKNOWN")
    if #raw>24 then raw=raw:sub(1,24) end
    return raw:upper()
end
hub.weaponDisplayName=weaponDisplayName

local motionCache=setmetatable({}, {__mode="k"})
-- Pure numeric motion rules shared by projectile lead and gun tracking.
-- Dot-product reversals cannot be predicted accurately with a long, stale lead.
function U.motionReversal2D(ax,az,bx,bz)
    ax=tonumber(ax) or 0
    az=tonumber(az) or 0
    bx=tonumber(bx) or 0
    bz=tonumber(bz) or 0
    local before=math.sqrt(ax*ax+az*az)
    local after=math.sqrt(bx*bx+bz*bz)
    if before<3 or after<3 then return false end
    return ax*bx+az*bz < -0.18*before*after
end
local function smoothedVelocity(part)
    if not part or not part:IsA("BasePart") then return Vector3.zero,Vector3.zero end
    local t=now()
    local position=part.Position
    local assembly=part.AssemblyLinearVelocity
    if assembly.Magnitude>220 then assembly=assembly.Unit*220 end
    local state=motionCache[part]
    if not state or t-state.t>0.35 then
        state={v=assembly,a=Vector3.zero,p=position,t=t,turnUntil=0}
    elseif t-state.t<1/300 and (position-state.p).Magnitude<0.005 then
        -- Aim selection and native trajectory tracking can request this twice
        -- in one frame. Do not manufacture acceleration from a near-zero dt.
        return state.v,state.a,t<(state.turnUntil or 0)
    else
        local dt=math.max(t-state.t,1/240)
        local positional=(position-state.p)/dt
        if positional.Magnitude>220 then positional=positional.Unit*220 end
        local raw
        if positional.Magnitude>3 and assembly.Magnitude<1 then
            raw=positional
        elseif positional.Magnitude>1 and assembly.Magnitude>1 then
            local alignment=positional.Unit:Dot(assembly.Unit)
            -- Remote AssemblyLinearVelocity can lag a sudden strafe reversal.
            -- Trust an actual, plausible position delta instead of continuing to
            -- extrapolate the old direction, but reject single-frame teleports.
            local credibleTurn=alignment< -0.24 and dt>=0.012 and dt<=0.14
                and positional.Magnitude>=5 and positional.Magnitude<=100
                and (position-state.p).Magnitude<=10
            local positionalWeight=credibleTurn and 0.78
                or (alignment>0.75 and 0.42 or (alignment>0.25 and 0.18 or 0))
            raw=assembly:Lerp(positional,positionalWeight)
        elseif positional.Magnitude>1 then
            raw=positional
        else
            raw=assembly
        end
        if raw.Magnitude>110 then raw=raw.Unit*110 end
        local reversed=U.motionReversal2D(state.v.X,state.v.Z,raw.X,raw.Z)
        local measuredA=(raw-state.v)/dt
        if measuredA.Magnitude>90 then measuredA=measuredA.Unit*90 end
        local blend=reversed and 0.84 or math.clamp(dt*8,0.16,0.56)
        if reversed then
            -- Abandon stale horizontal velocity quickly; do not extrapolate an
            -- estimated acceleration through unpredictable side-to-side dodges.
            state.turnUntil=t+0.17
            state.a=Vector3.zero
        else
            state.a=state.a:Lerp(measuredA,math.clamp(dt*3.2,0.08,0.28))
        end
        state.v=state.v:Lerp(raw,blend)
        state.p=position
        state.t=t
    end
    local horizontal=Vector3.new(state.v.X,0,state.v.Z)
    if horizontal.Magnitude>110 then horizontal=horizontal.Unit*110 end
    state.v=Vector3.new(horizontal.X,math.clamp(state.v.Y,-48,48),horizontal.Z)
    motionCache[part]=state
    return state.v,state.a,t<(state.turnUntil or 0)
end

local function interceptTime(relative,velocity,speed,fallback,maxTime)
    local a=velocity:Dot(velocity)-speed*speed
    local b=2*relative:Dot(velocity)
    local c=relative:Dot(relative)
    local t=nil
    if math.abs(a)<1e-5 then
        if math.abs(b)>1e-5 then
            local candidate=-c/b
            if candidate>0 then t=candidate end
        end
    else
        local disc=b*b-4*a*c
        if disc>=0 then
            local root=math.sqrt(disc)
            local t1=(-b-root)/(2*a)
            local t2=(-b+root)/(2*a)
            if t1>0 and t2>0 then t=math.min(t1,t2)
            elseif t1>0 then t=t1
            elseif t2>0 then t=t2 end
        end
    end
    return math.clamp(t or fallback,0,maxTime)
end

local function predictedAimPoint(basePoint,motionPart,launchOrigin,profile)
    if not cfg.combat.prediction or not profile or not profile.speed or profile.speed<=1 then return basePoint,true end
    local velocity,acceleration,turning=smoothedVelocity(motionPart)
    local scale=1.0
    local maxTime=math.max(tonumber(profile.maxTime) or 1.5,0.08)
    -- Acceleration is too noisy to extrapolate with t^2, but it is useful as a
    -- confidence signal. Rapid replication/animation changes gently reduce lead
    -- rather than throwing the intercept point around.
    local stability=math.clamp(1-(acceleration.Magnitude/320),0.72,1)
    if turning then stability=math.min(stability,0.58) end
    local leadVelocity=Vector3.new(
        velocity.X*stability,
        math.clamp(velocity.Y,-42,42)*math.max(stability,0.82),
        velocity.Z*stability
    )*scale
    -- Re-solve from current velocity every rendered frame. Root-part acceleration is
    -- extremely noisy on animated animals (landing, slopes and replication snaps),
    -- and the old t^2 term could amplify one vertical spike into a point in the sky.
    local leadAcceleration=Vector3.zero
    local launchDelay=profile.projectile and math.clamp(tonumber(profile.releaseDelay) or 0,0,0.18) or 0
    local directDistance=(basePoint-launchOrigin).Magnitude

    -- Point-blank mode: at very short range, full ballistic arc compensation is
    -- counterproductive and can throw the guide far above a target. Keep only the
    -- tiny amount of movement lead that can matter before impact.
    if profile.projectile and directDistance<=32 then
        local travel=math.clamp(directDistance/profile.speed,0,0.12)
        local lead=leadVelocity*travel
        local maxLead=math.max(1.5,directDistance*0.20)
        if lead.Magnitude>maxLead then lead=lead.Unit*maxLead end
        return basePoint+lead,true
    end

    local delayedBase=basePoint
        + leadVelocity*launchDelay
        + leadAcceleration*(0.5*launchDelay*launchDelay)
    local delayedVelocity=leadVelocity + leadAcceleration*launchDelay
    local relative=delayedBase-launchOrigin
    local fallback=relative.Magnitude/profile.speed
    local gravity=math.max(tonumber(profile.gravity) or 0,0)
    if profile.projectile and profile.gravityMeasured~=true then
        -- Before Walls has supplied two real projectile samples, retain just a
        -- conservative amount of drop compensation. Horizontal motion lead remains
        -- active, while an assumed gravity value cannot pull the camera off the head.
        gravity*=U.projectileGravityFraction(profile,directDistance)
    end

    if gravity<=0 then
        local travel=interceptTime(relative,delayedVelocity,profile.speed,fallback,maxTime)
        local predicted=delayedBase
        for _=1,4 do
            predicted=delayedBase + delayedVelocity*travel + leadAcceleration*(0.5*travel*travel)
            travel=math.clamp((predicted-launchOrigin).Magnitude/profile.speed,0,maxTime)
        end
        return predicted,true
    end

    local function compensatedDelta(t)
        return relative
            + delayedVelocity*t
            + leadAcceleration*(0.5*t*t)
            + Vector3.yAxis*(0.5*gravity*t*t)
    end
    local function residual(t)
        return compensatedDelta(t).Magnitude-profile.speed*t
    end

    local previousT=0
    local previousResidual=relative.Magnitude
    local low,high=nil,nil
    for i=1,40 do
        local t=maxTime*(i/40)
        local value=residual(t)
        if value<=0 and previousResidual>0 then
            low,high=previousT,t
            break
        end
        previousT=t
        previousResidual=value
    end
    if low then
        for _=1,16 do
            local mid=(low+high)*0.5
            if residual(mid)>0 then low=mid else high=mid end
        end
        return launchOrigin+compensatedDelta((low+high)*0.5),true
    end

    local travel=math.clamp(fallback,0,maxTime)
    return launchOrigin+compensatedDelta(travel),false
end

local function sanitizeProjectilePrediction(basePoint,predicted,launchOrigin,profile,motionPart)
    if typeof(predicted)~="Vector3" or typeof(basePoint)~="Vector3" then return basePoint,true end
    if not profile or profile.projectile~=true then return predicted,false end
    local distance=(basePoint-launchOrigin).Magnitude
    local offset=predicted-basePoint
    local horizontalOffset=Vector3.new(offset.X,0,offset.Z)
    local horizontal=horizontalOffset.Magnitude
    local calibrated=profile.calibrated==true and profile.gravityMeasured==true

    -- Provisional profiles stay tightly head-anchored. A measured profile is given
    -- enough room for a genuine long-range arc, but remains finite if the game emits
    -- a bad sample or the target teleports.
    local maxHorizontal=calibrated and math.max(12,distance*0.62) or math.max(5,distance*0.28)
    -- Uncalibrated bows still need enough upward room to counter their
    -- ballistic falloff. The old 4.5%-of-range cap discarded most correction.
    local maxUp=calibrated and math.max(14,distance*0.55)
        or math.max(4,distance*0.23)
    local maxDown=calibrated and math.max(10,distance*0.32) or math.max(3,distance*0.10)
    local bounded=false
    if horizontal>maxHorizontal and horizontal>0 then
        horizontalOffset=horizontalOffset.Unit*maxHorizontal
        bounded=true
    end
    local vertical=math.clamp(offset.Y,-maxDown,maxUp)
    if math.abs(vertical-offset.Y)>1e-3 then bounded=true end
    local safe=basePoint+horizontalOffset+Vector3.yAxis*vertical

    -- Final finite-distance guard. This is deliberately independent of calibration
    -- so a corrupt learned value can never create an unlimited camera excursion.
    local absoluteLimit=math.max(18,distance*0.90)
    local safeOffset=safe-basePoint
    if safeOffset.Magnitude>absoluteLimit then
        safe=basePoint+safeOffset.Unit*absoluteLimit
        bounded=true
    end
    return safe,bounded
end

-- A third-person mounted camera may free the native mouse pointer.
-- When it does, Walls can aim at that pointer rather than at screen centre.
-- Use the actual reticle coordinate only in that case; preserve the proven
-- locked-centre first-person/sniper path byte-for-byte.
function U.aimReticleCentre(mounted)
    local camera=Workspace.CurrentCamera
    local centre=camera and camera.ViewportSize*0.5 or Vector2.zero
    local pointerMode=mounted and mounted.active
        and UserInputService.MouseBehavior==Enum.MouseBehavior.Default
        and UserInputService.MouseIconEnabled
        and not UserInputService:GetFocusedTextBox()
    if pointerMode and camera then
        local mouse=UserInputService:GetMouseLocation()
        local inset=Vector2.zero
        pcall(function()
            local topLeft=GuiService:GetGuiInset()
            if typeof(topLeft)=="Vector2" then inset=topLeft end
        end)
        local pointer=mouse-inset
        if pointer.X>=0 and pointer.Y>=0
            and pointer.X<=camera.ViewportSize.X
            and pointer.Y<=camera.ViewportSize.Y then
            hub.aimDiagnostics.mountedAimPointer=true
            return pointer
        end
    end
    hub.aimDiagnostics.mountedAimPointer=false
    return centre
end

-- Narrow, viewport-scaled initial acquisition. Never widen merely because
-- a creature exists somewhere on-screen; retention gets a separate tolerance.
function U.combatAcquisitionRadius(height,scoped,retention,closeRange)
    local h=math.clamp(tonumber(height) or 720,200,2400)
    local radius=scoped and math.clamp(h*0.12,76,158)
        or math.clamp(h*0.18,105,238)
    if closeRange then radius*=1.28 end
    if retention then radius*=1.55 end
    return radius
end

-- Cheap broad-phase spatial screening. All player characters remain eligible;
-- the cap applies only to NPC precision checks. Never hide actual ESP here.
function U.shouldBroadPhaseAimNPC(distance,screenPixels,viewDepth,radius)
    local d=tonumber(distance) or math.huge
    if d<=42 then return true end
    if d==math.huge or d>5000 or (tonumber(viewDepth) or -1)<=0 then return false end
    return (tonumber(screenPixels) or math.huge)
        <=(tonumber(radius) or 150)+360
end

-- Pure reticle-intent rules. Covered players require tighter deliberate aim
-- than visible opponents; this avoids pulling toward distant ESP-only targets.
function U.firearmIntentRadius(screenHeight,scoped,covered)
    local h=math.max(tonumber(screenHeight) or 720,200)
    if covered then
        return scoped and math.clamp(h*0.026,18,30)
            or math.clamp(h*0.038,25,50)
    end
    return scoped and math.clamp(h*0.040,25,43)
        or math.clamp(h*0.055,37,76)
end
function U.shouldSwitchFirearmTarget(oldPixels,newPixels,oldVisible,newVisible,scoped)
    oldPixels=tonumber(oldPixels) or math.huge
    newPixels=tonumber(newPixels)
    if not newPixels or newPixels<0 then return false end
    if oldPixels==math.huge then return true end
    -- A newly exposed player right on the reticle beats a covered old lock,
    -- even when both bodies project nearly on top of each other.
    if not oldVisible and newVisible and newPixels<=(scoped and 18 or 30) then
        return true
    end
    local advantage=scoped and 12 or 19
    if oldVisible and not newVisible then advantage+=12 end
    return newPixels+advantage<oldPixels
end

local aimRuntime={lockedModel=nil,lockedCategory=nil,lockedPlayer=nil,lastVisibleAt=0,lockStartedAt=0,lastPoint=nil,lastPredictionOffset=nil,lastAppliedLook=nil,intentSwitchAt=0}
hub.aimDiagnostics={
    reason="IDLE",weapon="UNKNOWN",candidates=0,visible=0,blocked=0,range=0,fov=0,arc=0,
    invalid=0,dead=0,gone=0,behind=0,screen=0,selfOcclusionAccepted=0
}
local function selectTarget(fresh,preferredWeapon)
    Camera=Workspace.CurrentCamera or Camera
    if not Camera then return nil end
    local mounted=U.mountedAimContext()
    local origin=(mounted.active and mounted.origin) or currentOrigin()
    if not origin then return nil end
    local centre=U.aimReticleCentre(mounted)
    local weaponObject=preferredWeapon or equippedAimObject()
    if not weaponObject and lastAimWeapon and lastAimWeapon.Parent then weaponObject=lastAimWeapon end
    local profile=weaponProfile(weaponObject)
    -- A confirmed sniper lock must survive the narrow-FOV transition.
    -- This applies only to retention of the SAME previously acquired model.
    local scopedSniper=profile.firearm and weaponObject and (
        itemIdentity(weaponObject):find("sniper",1,true)~=nil
        or descendantMatchesTokens(weaponObject,{"sniper"}))
    -- Scoped zoom can move the crosshair onto a human after RMB originally
    -- locked a wild animal. Keep the player's *visible* reticle intent separate
    -- from ordinary sticky target retention.
    local firearmPlayerIntent=profile.firearm==true and not mounted.active
    local scopedPeopleMode=firearmPlayerIntent
        and (scopedSniper or (tonumber(Camera.FieldOfView) or 70)<43)
    local muzzle,muzzleObject=projectileLaunchOrigin(weaponObject)
    -- A stale bow viewmodel sometimes exposes a decorative muzzle attachment
    -- nowhere near the actual camera/hand. Solving drop from that location
    -- produces a trajectory that visibly disagrees with the reticle.
    local muzzleRejected=false
    if profile.projectile and muzzle and (muzzle-origin).Magnitude>
        (mounted.active and 18 or 9) then
        muzzle=nil
        muzzleObject=nil
        muzzleRejected=true
    end
    -- In native third person the camera is behind the rider. Spear/bow drop
    -- should be solved from the weapon or rider, not from behind the wolf.
    local launchOrigin=muzzle or (mounted.active and mounted.origin) or origin
    hub.aimDiagnostics.projectileMuzzleRejected=muzzleRejected
    hub.aimLaunchPoint=muzzleObject and muzzleObject:GetFullName()
        or (mounted.active and "Rider head (estimated)" or "Camera")
    local tNow=now()
    local diag=hub.aimDiagnostics

    local function buildCandidate(model,category,player,retention)
        if not model or not model.Parent then return nil,"gone" end
        -- Never trust a stale hostile category or lock when a loot prompt/body
        -- is revealed after the original NPC classification.
        if category~="EnemyPlayer" and U.corpseEvidence(model) then return nil,"dead" end
        if not U.alive(model) then return nil,"dead" end
        if category=="EnemyPlayer" then
            player=player or Players:GetPlayerFromCharacter(model)
            if not player or player.Character~=model then return nil,"dead" end
        end
        if not U.modeAllows(category) then return nil,"invalid" end
        if category~="EnemyPlayer" and
            (U.playerCharacterAncestor(model) or U.ownedCreature(model)) then
            return nil,"own-mount"
        end
        if player and isFriendly(player) then return nil,"invalid" end
        if mounted.active and mounted.model and
            (model==mounted.model or model:IsDescendantOf(mounted.model)) then
            return nil,"invalid"
        end
        local root=U.getRoot(model)
        if not root then return nil,"invalid" end
        local distance=(root.Position-origin).Magnitude
        local maxDistance=cfg.combat.maxDistance*(retention and 1.12 or 1)
        -- Long-range scope acquisition applies only to replicated enemy players;
        -- preserve the configured ranges for animals, normal ADS and bows.
        if scopedPeopleMode and category=="EnemyPlayer" then
            maxDistance=math.max(maxDistance,5000)
        end
        if distance>maxDistance then return nil,"range" end
        local pointBlank=distance<=18
        local closeRange=distance<=40
        -- Cheap screen rejection BEFORE anatomy scanning or raycasts. Keep a
        -- generous root-to-head allowance for tall/moving rigs, and do not
        -- reject close attackers or a previously held target here.
        if not retention and not closeRange then
            local rootScreen=Camera:WorldToViewportPoint(root.Position)
            if rootScreen.Z<=0 then return nil,"screen" end
            local rootError=(Vector2.new(rootScreen.X,rootScreen.Y)-centre).Magnitude
            local broad=U.combatAcquisitionRadius(Camera.ViewportSize.Y,
                scopedPeopleMode,false,false)
            local anatomyAllowance=math.clamp(Camera.ViewportSize.Y*0.28,120,320)
            if rootError>broad+anatomyAllowance then return nil,"fov" end
        end
        local headPoint,headPart,headLabel,headNamed
        if cfg.combat.headPriority then headPoint,headPart,headLabel,headNamed=U.resolveHeadAim(model) end
        local fallback=root.Position + root.CFrame.UpVector*math.clamp(root.Size.Y*0.35,0.25,1.4)
        local aimPoint=headPoint or fallback
        -- Named anatomy is already a real hit part. Aim through its centre instead
        -- of carrying the resolver's small visual lift into firearm/projectile math.
        -- Inferred anatomy keeps the lift because its part may sit below the skull.
        if headNamed and headPart then aimPoint=headPart.Position end
        local aimPart=headPart or root
        headLabel=headLabel or (cfg.combat.headPriority and "Body fallback" or "Upper body")
        local acquireScreen,onScreen=Camera:WorldToViewportPoint(aimPoint)

        -- When standing almost on top of a target, its head can leave the viewport
        -- even though the creature is directly in front of us. Use the upper body as
        -- a temporary pull point until the head re-enters view instead of dropping it.
        if closeRange and (acquireScreen.Z<=0 or not onScreen) then
            local fallbackScreen,fallbackOnScreen=Camera:WorldToViewportPoint(fallback)
            if fallbackScreen.Z>0 then
                local headError=(Vector2.new(acquireScreen.X,acquireScreen.Y)-centre).Magnitude
                local bodyError=(Vector2.new(fallbackScreen.X,fallbackScreen.Y)-centre).Magnitude
                if acquireScreen.Z<=0 or fallbackOnScreen or bodyError<headError then
                    aimPoint=fallback
                    aimPart=root
                    headLabel="Close pull"
                    acquireScreen,onScreen=fallbackScreen,fallbackOnScreen
                end
            end
        end
        if acquireScreen.Z<=0 then return nil,"screen" end
        local screenDist=(Vector2.new(acquireScreen.X,acquireScreen.Y)-centre).Magnitude
        local scopedRecovery=false
        if retention and scopedSniper and aimRuntime.lockedModel==model
            and tNow-(aimRuntime.lockStartedAt or 0)<=1.15 then
            -- A scope FOV change can push the head outside the viewport even
            -- while it remains directly ahead. Keep this single locked target
            -- within a bounded forward cone until the crosshair catches up.
            local offset=aimPoint-Camera.CFrame.Position
            if offset.Magnitude>0.01 and Camera.CFrame.LookVector:Dot(offset.Unit)>0.72 then
                scopedRecovery=true
            end
        end
        -- The historical radius=900 plus a half-screen floor could pull to
        -- unrelated players/animals. Retain the user's smaller custom limit,
        -- but cap default acquisition to a deliberate crosshair region.
        local desired=math.clamp(tonumber(cfg.combat.radius) or 900,18,2000)
        local radius=math.min(desired*(retention and 1.16 or 1),
            U.combatAcquisitionRadius(Camera.ViewportSize.Y,
                scopedPeopleMode,retention,closeRange))
        if not pointBlank and (not onScreen and not closeRange) and not scopedRecovery then
            return nil,"screen"
        end
        if not pointBlank and screenDist>radius and not scopedRecovery then
            return nil,"fov"
        end
        local visible=U.pointVisible(origin,aimPoint,model)
        local partialExposureBody=false
        -- Rifles should not aim into a wall just because a player's HEAD is
        -- obscured while the torso is exposed. Only accept an actually
        -- unobstructed body ray; re-check the head every subsequent frame.
        if not visible and profile.firearm and U.pointVisible(origin,fallback,model) then
            aimPoint=fallback
            aimPart=root
            headLabel="Exposed body"
            visible=true
            partialExposureBody=true
            local bodyScreen=Camera:WorldToViewportPoint(aimPoint)
            if bodyScreen.Z>0 then
                acquireScreen=bodyScreen
                screenDist=(Vector2.new(bodyScreen.X,bodyScreen.Y)-centre).Magnitude
            end
        elseif not visible and closeRange and U.pointVisible(origin,fallback,model) then
            -- At close range do not drop a whole creature merely because the exact
            -- head point is hidden by its own animation/rig for a frame. Pull using
            -- the visible upper body, then return to the head as soon as it clears.
            aimPoint=fallback
            aimPart=root
            headLabel="Close body pull"
            visible=true
        elseif not visible and not cfg.combat.headPriority then
            if U.pointVisible(origin,fallback,model) then
                aimPoint=fallback
                aimPart=root
                headLabel="Upper body"
                visible=true
            end
        end
        -- Guns/hitscan should sit directly on the resolved head point. Projectile
        -- weapons retain the lead/drop point because that is the useful launch solution.
        local predicted,reachable,predictionBounded
        local predictionPart=profile.projectile and root or aimPart
        if profile.firearm then
            predicted,reachable=aimPoint,true
        else
            predicted,reachable=predictedAimPoint(aimPoint,predictionPart,launchOrigin,profile)
            predicted,predictionBounded=sanitizeProjectilePrediction(aimPoint,predicted,launchOrigin,profile,predictionPart)
        end
        -- A spear with a live native trajectory guide may be reachable even
        -- when our uncalibrated ballistic guess says otherwise.
        if profile.projectile and not reachable and not closeRange
            and profile.kind~="spear" then return nil,"arc" end
        local candidate={
            model=model,player=player,category=category,origin=origin,distance=distance,
            screenDistance=screenDist,profile=profile,basePoint=aimPoint,motionPart=predictionPart,
            aimPart=aimPart,aimLabel=headLabel,visible=visible,launchOrigin=launchOrigin,
            point=predicted,ballisticReachable=reachable,predictionBounded=predictionBounded==true,
            closeRange=closeRange,pointBlank=pointBlank,
            scopedRecovery=scopedRecovery,partialExposureBody=partialExposureBody
        }
        -- This changes only camera acquisition, never the shot's ray or hit rules.
        -- Keep PvE line-of-sight behaviour intact; cover-prefire is player-only.
        local coverPrefire=category=="EnemyPlayer" and cfg.combat.prefireCover==true
        return candidate,visible and "visible" or (coverPrefire and "cover" or "occluded")
    end

    -- Evaluate player intention every firearm frame, including while a human
    -- is already locked. Do NOT make normal locks switch targets merely because
    -- another character exists on screen: require clear crosshair advantage.
    local visibleIntentRadius=U.firearmIntentRadius(Camera.ViewportSize.Y,scopedPeopleMode,false)
    local coveredIntentRadius=U.firearmIntentRadius(Camera.ViewportSize.Y,scopedPeopleMode,true)
    local function humanScreenPixels(model)
        if not model or not model.Parent then return math.huge end
        local root=U.getRoot(model)
        if not root then return math.huge end
        local pixels=math.huge
        local torso,onScreen=Camera:WorldToViewportPoint(root.Position)
        if onScreen and torso.Z>0 then
            pixels=(Vector2.new(torso.X,torso.Y)-centre).Magnitude
        end
        local head=model:FindFirstChild("Head")
        if head and head:IsA("BasePart") and head.Parent then
            local pos,visibleOnScreen=Camera:WorldToViewportPoint(head.Position)
            if visibleOnScreen and pos.Z>0 then
                pixels=math.min(pixels,(Vector2.new(pos.X,pos.Y)-centre).Magnitude)
            end
        end
        return pixels
    end
    local function focusedFirearmPlayer()
        if not firearmPlayerIntent or not U.modeAllows("EnemyPlayer") then
            return nil,nil,nil
        end
        local maxRange=scopedPeopleMode
            and math.max(tonumber(cfg.combat.maxDistance) or 1800,5000)
            or (tonumber(cfg.combat.maxDistance) or 1800)
        local nearest,nearestPixels,nearestState,nearestScore
        for _,person in ipairs(Players:GetPlayers()) do
            if person~=LocalPlayer and not isFriendly(person) then
                local model=person.Character
                local root=model and U.getRoot(model)
                if root and root.Parent and (root.Position-origin).Magnitude<=maxRange then
                    local pixels=humanScreenPixels(model)
                    if pixels<=visibleIntentRadius then
                        local candidate,state=buildCandidate(model,"EnemyPlayer",person,false)
                        local allowed=candidate and (state=="visible"
                            or (state=="cover" and cfg.combat.prefireCover==true
                                and pixels<=coveredIntentRadius))
                        if allowed then
                            local score=pixels+(state=="visible" and 0 or 8)
                            if nearestScore==nil or score<nearestScore then
                                nearest,nearestPixels,nearestState,nearestScore=
                                    candidate,pixels,state,score
                            end
                        end
                    end
                end
            end
        end
        return nearest,nearestPixels,nearestState
    end
    local focusedPlayer,focusedPixels,focusedState
    diag.scopedPlayerOverride=false
    diag.intentPlayerSwitch=false
    diag.coverLockReleased=false
    diag.scopedPlayerFocusPixels=nil
    diag.scopedPlayerFocusName=nil
    diag.coverIntent=false
    if firearmPlayerIntent then
        focusedPlayer,focusedPixels,focusedState=focusedFirearmPlayer()
        if focusedPlayer then
            diag.scopedPlayerFocusPixels=focusedPixels
            diag.scopedPlayerFocusName=focusedPlayer.player
                and focusedPlayer.player.Name
            diag.coverIntent=focusedState=="cover"
            if aimRuntime.lockedModel and aimRuntime.lockedModel~=focusedPlayer.model then
                local previousCategory=aimRuntime.lockedCategory
                local switchAllowed=previousCategory~="EnemyPlayer"
                if not switchAllowed then
                    local previous,previousState=buildCandidate(aimRuntime.lockedModel,
                        previousCategory,aimRuntime.lockedPlayer,true)
                    local oldPixels=humanScreenPixels(aimRuntime.lockedModel)
                    switchAllowed=not previous
                        or (tNow-(aimRuntime.intentSwitchAt or 0)>=0.12
                        and U.shouldSwitchFirearmTarget(
                            oldPixels,focusedPixels,previousState=="visible",
                            focusedState=="visible",scopedPeopleMode))
                end
                if switchAllowed then
                    aimRuntime.lockedModel=nil
                    aimRuntime.lockedCategory=nil
                    aimRuntime.lockedPlayer=nil
                    aimRuntime.lastPoint=nil
                    aimRuntime.lastPredictionOffset=nil
                    aimRuntime.intentSwitchAt=tNow
                    diag.scopedPlayerOverride=true
                    diag.intentPlayerSwitch=previousCategory=="EnemyPlayer"
                else
                    -- No deliberate reticle advantage: keep the original lock.
                    focusedPlayer=nil
                end
            end
        end
    end

    -- A held RMB session owns one target. Do not continuously re-shop for a marginally
    -- better target; release only for death/range/FOV or sustained real occlusion.
    if (cfg.combat.stickiness or scopedSniper) and aimRuntime.lockedModel then
        local player=aimRuntime.lockedPlayer
        local category=aimRuntime.lockedCategory
        if player and player.Character~=aimRuntime.lockedModel then
            aimRuntime.lockedModel=nil
        else
            local candidate,state=buildCandidate(aimRuntime.lockedModel,category,player,true)
            -- Covered prefire must not tug the camera after the user turns away.
            -- A short grace interval preserves a normal peek without indefinite
            -- magnetic tracking of an ESP-only player behind solid geometry.
            if candidate and category=="EnemyPlayer" and state=="cover"
                and firearmPlayerIntent
                and tNow-(aimRuntime.lockStartedAt or 0)>0.22
                and humanScreenPixels(aimRuntime.lockedModel)>
                    math.max(scopedPeopleMode and 90 or 135,coveredIntentRadius*2.2) then
                candidate=nil
                state="cover-intent-lost"
                diag.coverLockReleased=true
            end
            if candidate and (state=="visible" or state=="cover") then
                if state=="visible" then aimRuntime.lastVisibleAt=tNow end
                diag.coverTarget=category=="EnemyPlayer" and state=="cover"
                diag.partialExposureBody=candidate.partialExposureBody==true
                if state=="cover" then diag.reason="PREFIRE" end
                if not profile.projectile and not U.pointVisible(origin,candidate.point,candidate.model) then
                    candidate.point=candidate.basePoint
                end
                hub.lastTarget=candidate.model
                hub.lastTargetAt=tNow
                return candidate
            end
            if candidate and state=="occluded" and tNow-aimRuntime.lastVisibleAt<=0.34 then
                diag.reason="HOLD"
                hub.lastTarget=candidate.model
                hub.lastTargetAt=tNow
                return nil
            end
            if state=="dead" or state=="gone" then
                diag.reason="DEAD"
                hub.lastTarget=nil
                hub.lastTargetAt=0
            end
            aimRuntime.lockedModel=nil
            aimRuntime.lockedCategory=nil
            aimRuntime.lockedPlayer=nil
            aimRuntime.lastPoint=nil
            aimRuntime.lastPredictionOffset=nil
        end
    elseif aimRuntime.lockedModel then
        aimRuntime.lockedModel=nil
        aimRuntime.lockedCategory=nil
        aimRuntime.lockedPlayer=nil
        aimRuntime.lastPoint=nil
        aimRuntime.lastPredictionOffset=nil
    end

    -- A focused human takes priority ONLY while the scope truly overlaps them.
    -- Normal sticky retention resumes once the human has been acquired.
    local best,bestScore=focusedPlayer,(focusedPlayer and -math.huge or nil)
    local targetList=collectTargets(fresh==true)
    diag.weaponKind=profile.kind
    diag.projectile=profile.projectile==true
    diag.coverTarget=false
    diag.partialExposureBody=false
    diag.candidates=#targetList
    diag.visible=0
    diag.cover=0
    diag.blocked=0
    diag.range=0
    diag.fov=0
    diag.arc=0
    diag.invalid=0
    diag.dead=0
    diag.gone=0
    diag.behind=0
    diag.screen=0
    -- Probe all enemy players, but only a limited, screen-near subset of
    -- NPCs per rendered frame. The target cache and ESP are independent, so
    -- this cannot suppress zombie visibility. Costly raycasts are limited to
    -- likely targets and targets near the user's own aim.
    local shortlist={}
    local ignored=0
    local broadRadius=U.combatAcquisitionRadius(Camera.ViewportSize.Y,
        scopedPeopleMode,false,false)
    for _,entry in ipairs(targetList) do
        if entry.category=="EnemyPlayer" then
            shortlist[#shortlist+1]={entry=entry,score=-100000}
        else
            local root=U.getRoot(entry.model)
            if root then
                local distance=(root.Position-origin).Magnitude
                local projection=Camera:WorldToViewportPoint(root.Position)
                local pixels=(Vector2.new(projection.X,projection.Y)-centre).Magnitude
                if U.shouldBroadPhaseAimNPC(distance,pixels,projection.Z,broadRadius) then
                    shortlist[#shortlist+1]={entry=entry,
                        score=pixels+distance*0.008+
                            U.categoryPriority(entry.category)*0.04}
                else ignored+=1 end
            else
                ignored+=1
            end
        end
    end
    table.sort(shortlist,function(a,b) return a.score<b.score end)
    local npcChecks=0
    local npcBudget=(hub.performance.avgFrameMs>32) and 18 or 32
    diag.broadPhaseRejected=ignored
    diag.broadPhaseEligible=#shortlist
    diag.precisionBudget=npcBudget
    diag.precisionChecks=0
    diag.precisionSkipped=0
    for _,listed in ipairs(shortlist) do
        local entry=listed.entry
        if entry.category=="EnemyPlayer" or npcChecks<npcBudget then
            if entry.category~="EnemyPlayer" then npcChecks+=1 end
            diag.precisionChecks+=1
        local candidate,state=buildCandidate(entry.model,entry.category,entry.player,false)
        if candidate and (state=="visible" or state=="cover") then
            if state=="visible" then diag.visible+=1 else diag.cover+=1 end
            -- Crosshair proximity dominates, but point-blank/close targets should
            -- never lose merely because their head is near an edge of the screen.
            local screenWeight=candidate.pointBlank and 0.24 or (candidate.closeRange and 0.58 or 1)
            local score=candidate.screenDistance*screenWeight + candidate.distance*0.006 + U.categoryPriority(entry.category)*0.08
            if state=="visible" then
                if not bestScore or score<bestScore then bestScore=score best=candidate end
            end
            -- Covered players never enter the generic score fallback: only a
            -- deliberately reticle-centred focusedFirearmPlayer may prefire.
        elseif state=="occluded" then
            diag.blocked+=1
        elseif state=="range" then
            diag.range+=1
        elseif state=="arc" then
            diag.arc+=1
        elseif state=="fov" then
            diag.fov+=1
        elseif state=="screen" then
            diag.screen+=1
        elseif state=="dead" then
            diag.dead+=1
        elseif state=="gone" then
            diag.gone+=1
        elseif state=="invalid" then
            diag.invalid+=1
        end
        else
            diag.precisionSkipped+=1
        end
    end
    if best then
        diag.reason=best.visible and "LEAD" or "PREFIRE"
        diag.coverTarget=best.category=="EnemyPlayer" and not best.visible
        diag.partialExposureBody=best.partialExposureBody==true
        aimRuntime.lockedModel=best.model
        aimRuntime.lockedCategory=best.category
        aimRuntime.lockedPlayer=best.player
        aimRuntime.lastVisibleAt=best.visible and tNow or 0
        aimRuntime.lockStartedAt=tNow
        aimRuntime.lastPoint=nil
        if not profile.projectile and not U.pointVisible(origin,best.point,best.model) then best.point=best.basePoint end
        hub.lastTarget=best.model
        hub.lastTargetAt=tNow
    else
        if diag.arc>0 then diag.reason="OUT OF ARC"
        elseif diag.blocked>0 then diag.reason="BLOCKED"
        elseif diag.screen>0 then diag.reason="OFF SCREEN"
        elseif diag.fov>0 then diag.reason="OUTSIDE FOV"
        elseif diag.range>0 then diag.reason="OUT OF RANGE"
        elseif diag.dead>0 and diag.dead>=diag.candidates then diag.reason="DEAD"
        elseif diag.invalid>0 or diag.gone>0 then diag.reason="NO VALID TARGET"
        elseif diag.candidates>0 then diag.reason="NO VISIBLE TARGET"
        else diag.reason="NO TARGET" end
        if fresh then hub.lastTarget=nil end
    end
    return best
end
hub.selectTarget=selectTarget

function hub:debugAimSnapshot()
    local list=collectTargets(true)
    local ownRoot=LocalPlayer.Character and U.getRoot(LocalPlayer.Character)
    local nearby={}
    for _,entry in ipairs(list) do
        local root=U.getRoot(entry.model)
        local head,_,headLabel=U.resolveHeadAim(entry.model)
        local dist=(root and ownRoot) and (root.Position-ownRoot.Position).Magnitude or math.huge
        nearby[#nearby+1]={
            name=U.creatureDisplayName(entry.model),
            model=entry.model:GetFullName(),
            category=entry.category,
            distance=math.floor(dist+0.5),
            root=root and root.Name or "none",
            head=headLabel or "none",
            hasHead=head~=nil,
            alive=U.alive(entry.model),
        }
    end
    table.sort(nearby,function(a,b) return a.distance<b.distance end)
    while #nearby>12 do table.remove(nearby) end
    return {
        version=VERSION,
        aimState=hub.aimState,
        aimTarget=hub.aimTargetName,
        inputRoute=hub.aimInputRoute,
        inputAvailable=hub.capability.aimInput,
        diagnostics=deepCopy(hub.aimDiagnostics),
        candidateCount=#list,
        nearby=nearby,
    }
end


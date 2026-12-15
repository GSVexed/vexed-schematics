-- ---------- relationship / faction safety ----------
local function relationValue(player)
    if not player then return nil end
    for _,name in ipairs(CONST.relationAttrs) do
        local value = player:GetAttribute(name)
        if value ~= nil and value ~= "" and value ~= 0 then return name, tostring(value) end
    end
    local character = player.Character
    if character then
        for _,name in ipairs(CONST.relationAttrs) do
            local value = character:GetAttribute(name)
            if value ~= nil and value ~= "" and value ~= 0 then return name, tostring(value) end
        end
    end
end
-- Walls exposes FactionAllies and FactionId; accept exact game IDs only.
-- Cached parsing avoids JSON work inside per-frame target filtering.
function U.explicitFactionAlly(player)
    if not player then return false end
    local theirId=player:GetAttribute("FactionId")
    if theirId==nil and player.Character then
        theirId=player.Character:GetAttribute("FactionId")
    end
    if theirId==nil then return false end
    local raw=LocalPlayer:GetAttribute("FactionAllies")
    if type(raw)~="string" or raw=="" then return false end
    local cache=hub.runtime.explicitAlliesCache
    if not cache or cache.raw~=raw then
        local ids={[raw]=true}
        local ok,decoded=pcall(function() return HttpService:JSONDecode(raw) end)
        if ok and type(decoded)=="table" then
            for key,item in pairs(decoded) do
                if type(item)=="string" or type(item)=="number" then
                    ids[tostring(item)]=true
                elseif item==true then
                    ids[tostring(key)]=true
                end
            end
        end
        for token in raw:gmatch("[^,%s;|]+") do
            local cleaned=token:gsub('^[%[{}"]+',""):gsub('[%]{}"]+$',"")
            if cleaned~="" then ids[cleaned]=true end
        end
        cache={raw=raw,ids=ids}
        hub.runtime.explicitAlliesCache=cache
    end
    return cache.ids[tostring(theirId)]==true
end

-- Stable faction identity protects allies even when squad/party metadata
-- differs. Empty and sentinel values cannot accidentally imply an alliance.
function U.sameKnownFactionId(ours,theirs)
    if ours==nil or theirs==nil then return false end
    local a=tostring(ours):match("^%s*(.-)%s*$")
    local b=tostring(theirs):match("^%s*(.-)%s*$")
    return a~=nil and b~=nil and a~="" and a~="0" and a==b
end
local function playerFactionId(player)
    if not player then return nil end
    local v=player:GetAttribute("FactionId")
    if v==nil and player.Character then
        v=player.Character:GetAttribute("FactionId")
    end
    return v
end
local function isFriendly(player)
    if not player or player == LocalPlayer then return true end
    if hub.factionMates[player.UserId] or hub.factionGuiMates[player.UserId]
        or U.explicitFactionAlly(player)
        or U.sameKnownFactionId(playerFactionId(LocalPlayer),
            playerFactionId(player)) then return true end
    if LocalPlayer.Team and player.Team and not LocalPlayer.Neutral and not player.Neutral and LocalPlayer.Team == player.Team then return true end
    local lk,lv = relationValue(LocalPlayer)
    local pk,pv = relationValue(player)
    if lk and pk and lk == pk and lv == pv then return true end
    return false
end
hub.isFriendly = isFriendly

local function absorbFactionValue(value, hint, depth)
    depth = depth or 0
    if depth > 5 then return end
    if typeof(value) == "Instance" and value:IsA("Player") then
        hub.factionMates[value.UserId] = true
        return
    end
    if type(value) == "number" and type(hint) == "string" then
        local h = hint:lower()
        if h:find("userid",1,true) or h:find("playerid",1,true) or h:find("member",1,true) or h:find("mate",1,true) or h:find("player",1,true) then
            hub.factionMates[value] = true
        end
        return
    end
    if type(value) ~= "table" then return end
    for k,v in pairs(value) do
        local ks = tostring(k)
        local low = ks:lower()
        if low:find("member",1,true) or low:find("mate",1,true) or low:find("player",1,true) or low:find("faction",1,true) then
            absorbFactionValue(v, ks, depth+1)
        elseif depth < 2 then
            absorbFactionValue(v, hint, depth+1)
        end
    end
end

local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
if not Remotes then
    for _,d in ipairs(ReplicatedStorage:GetDescendants()) do
        if d:IsA("Folder") and d.Name == "Remotes" then Remotes = d break end
    end
end
hub.capability.shootRemote = Remotes and Remotes:FindFirstChild("Shoot") ~= nil
local FactionSyncRemote = Remotes and Remotes:FindFirstChild("FactionSync")
local MapMatesRemote = Remotes and Remotes:FindFirstChild("MapMates")
local AnimalEventRemote = Remotes and Remotes:FindFirstChild("AnimalEvent")
local VipMountRemote = Remotes and Remotes:FindFirstChild("VipMount")
hub.capability.vipMount = VipMountRemote ~= nil and VipMountRemote:IsA("RemoteFunction")

-- Observe the game's wolf button without invoking the summon remote.
-- All server summon requests belong to Walls' own native WolfPaw handler.
local mountState={cachedWolfPaw=nil,nextWolfPawScanAt=0}
hub.mountState=mountState

local function findWolfPaw()
    if mountState.cachedWolfPaw and mountState.cachedWolfPaw.Parent then return mountState.cachedWolfPaw end
    local t=now()
    if t<mountState.nextWolfPawScanAt then return nil end
    mountState.nextWolfPawScanAt=t+1.25
    local pg=LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then return nil end
    for _,obj in ipairs(pg:GetDescendants()) do
        if obj:IsA("GuiButton") and obj.Name=="WolfPaw" then
            mountState.cachedWolfPaw=obj
            return obj
        end
    end
    return nil
end

local function passiveWolfMountStatus()
    local paw=findWolfPaw()
    if paw then
        return paw.Visible and "GAME PAW VISIBLE" or "GAME PAW HIDDEN"
    end
    return "GAME PAW NOT FOUND"
end
hub.passiveWolfMountStatus=passiveWolfMountStatus

-- Passive only: Walls tells the client which streamed wildlife IDs/species exist.
-- This lets numeric zombie models be identified without firing or mutating remotes.
function hub.queueWildlifeRefresh(key,ttl)
    key=tostring(key)
    local t=now()
    local record=hub.pendingWildlifeIds[key]
    if type(record)~="table" then record={attempts=0,nextCheck=t} end
    record.expires=math.max(tonumber(record.expires) or 0,t+math.max(tonumber(ttl) or 2,0.5))
    hub.pendingWildlifeIds[key]=record
end
-- Numeric AnimalIds are reused and can arrive before a streamed render model.
-- An initial Alive=false is not proof of death. Never store death as an
-- ID-wide permanent tombstone: a later live zombie can carry the same ID.
function U.wildlifeEventTerminal(kind,explicitDeath,aliveFalse,seenAlive)
    local label=tostring(kind or ""):lower()
    local named=label=="death" or label=="dead" or label=="died"
        or label=="kill" or label=="killed" or label=="despawn"
        or label=="remove" or label=="removed"
    return named or explicitDeath==true or (aliveFalse==true and seenAlive==true)
end
function U.wildlifeDeathTargetsModel(record,model)
    return type(record)=="table" and type(record.models)=="table"
        and record.models[model]==true
end
local function bindWildlifeDeathToObservedModels(key)
    local models=setmetatable({}, {__mode="k"})
    local count,checked=0,0
    local seen=setmetatable({}, {__mode="k"})
    local function consider(model)
        if checked>=380 or not model or seen[model] or not model.Parent then return end
        seen[model]=true
        checked+=1
        if type(U.creatureEntityId)=="function"
            and U.creatureEntityId(model)==key then
            models[model]=true
            count+=1
        end
    end
    for model in pairs(hub.combatTargets) do consider(model) end
    for model in pairs(hub.trackedWorld) do consider(model) end
    for model in pairs(hub.combatCandidates) do consider(model) end
    return models,count
end
local function absorbAnimalEvent(value,depth)
    if type(value)~="table" or (depth or 0)>3 then return end
    local id=value.id or value.Id or value.entityId or value.EntityId or value.animalId or value.AnimalId
    local species=value.species or value.Species or value.animal or value.Animal or value.mob or value.Mob
    local kind=tostring(value.kind or value.Kind or value.event or value.Event or value.action or value.Action or ""):lower()
    if id~=nil then
        local key=tostring(id)
        local flagsDead=value.dead==true or value.Dead==true
            or value.isDead==true or value.IsDead==true
        local flagsAlive=value.alive==true or value.Alive==true
            or value.isAlive==true or value.IsAlive==true
        local flagsNotAlive=value.alive==false or value.Alive==false
            or value.isAlive==false or value.IsAlive==false
        local seenAlive=hub.wildlifeLiveById[key]==true
        local terminal=U.wildlifeEventTerminal(kind,flagsDead,flagsNotAlive,seenAlive)
        local revived=kind=="spawn" or kind=="spawned" or kind=="create" or kind=="created"
            or kind=="add" or kind=="added" or kind=="respawn" or kind=="respawned"
            or flagsAlive
        local stats=hub.wildlifeEventStats
        stats.events+=1
        if terminal then
            local models,count=bindWildlifeDeathToObservedModels(key)
            if count>0 then
                hub.wildlifeDeadById[key]={models=models,at=now(),kind=kind,bound=count}
                stats.boundDeaths+=count
                if type(U.markDead)=="function" then
                    for model in pairs(models) do U.markDead(model,"AnimalEvent death") end
                end
            else
                -- Unknown past ID: do not poison a future live instance.
                hub.wildlifeDeadById[key]=nil
                stats.unboundDeaths+=1
            end
            hub.wildlifeLiveById[key]=false
            if kind=="despawn" or kind=="remove" or kind=="removed" then
                hub.wildlifeSpeciesById[key]=nil
                hub.pendingWildlifeIds[key]=nil
            else
                hub.queueWildlifeRefresh(key,1.5)
            end
        elseif revived then
            hub.wildlifeDeadById[key]=nil
            hub.wildlifeLiveById[key]=true
            stats.revivals+=1
            hub.queueWildlifeRefresh(key,6)
            if type(species)=="string" and species~="" then
                hub.wildlifeSpeciesById[key]=species:lower()
            end
        else
            if flagsNotAlive and not seenAlive then stats.initialFalseIgnored+=1 end
            if type(species)=="string" and species~="" then
                hub.wildlifeSpeciesById[key]=species:lower()
                hub.queueWildlifeRefresh(key,6)
            end
        end
    end
    for _,child in pairs(value) do
        if type(child)=="table" then absorbAnimalEvent(child,(depth or 0)+1) end
    end
end
function hub:debugWildlifeEventLifecycle()
    local ids,bound=0,0
    for _,record in pairs(self.wildlifeDeadById) do
        if type(record)=="table" then
            ids+=1
            bound+=tonumber(record.bound) or 0
        end
    end
    return {version=VERSION,tombstoneIds=ids,boundInstances=bound,
        events=self.wildlifeEventStats.events,
        boundDeaths=self.wildlifeEventStats.boundDeaths,
        unboundDeaths=self.wildlifeEventStats.unboundDeaths,
        initialFalseIgnored=self.wildlifeEventStats.initialFalseIgnored,
        revivals=self.wildlifeEventStats.revivals}
end
if AnimalEventRemote and AnimalEventRemote:IsA("RemoteEvent") then
    connect(AnimalEventRemote.OnClientEvent,function(...)
        local args=table.pack(...)
        for i=1,args.n do absorbAnimalEvent(args[i],0) end
    end)
end
for _,remote in ipairs({FactionSyncRemote, MapMatesRemote}) do
    if remote and remote:IsA("RemoteEvent") then
        connect(remote.OnClientEvent, function(...)
            local args = table.pack(...)
            for i=1,args.n do absorbFactionValue(args[i], remote.Name, 0) end
            hub.factionMates[LocalPlayer.UserId] = true
        end)
    end
end

-- The capture did not include a live FactionSync/MapMates payload.  Walls does,
-- however, keep a FactionScreen in PlayerGui.  Treat exact player-name labels
-- inside faction/member UI as a second, deliberately conservative source of
-- friendly evidence.  False positives here only make silent aim refuse a PvP
-- target; they never make it attack somebody.
local function factionUiContext(guiObject)
    local node = guiObject
    local sawFaction = false
    local sawMemberList = false
    for _=1,7 do
        if not node or node == LocalPlayer.PlayerGui then break end
        local low = node.Name:lower()
        if low:find("faction",1,true) or low:find("clan",1,true) or low:find("tribe",1,true) then sawFaction = true end
        if low:find("member",1,true) or low:find("roster",1,true) or low:find("mate",1,true)
            or low:find("party",1,true) or low:find("squad",1,true) or low:find("list",1,true) then
            sawMemberList = true
        end
        node = node.Parent
    end
    return sawFaction and sawMemberList
end
-- Only unique roster names are trusted. DisplayName collisions must
-- never mark an unrelated player as friendly (or hostile) during a fight.
function U.uniqueRosterNames(players,localPlayer)
    local names,collisions={},{}
    for _,player in ipairs(players) do
        if player~=localPlayer then
            local id=player.UserId
            local actual=tostring(player.Name or ""):lower()
            if actual~="" then
                if names[actual] and names[actual]~=id then collisions[actual]=true end
                names[actual]=id
            end
        end
    end
    for _,player in ipairs(players) do
        if player~=localPlayer then
            local actual=tostring(player.Name or ""):lower()
            local display=tostring(player.DisplayName or ""):lower()
            if display~="" and display~=actual then
                if names[display] and names[display]~=player.UserId then
                    collisions[display]=true
                else
                    names[display]=player.UserId
                end
            end
        end
    end
    for name,_ in pairs(collisions) do names[name]=nil end
    return names
end
local factionGuiTextWatchers=setmetatable({}, {__mode="k"})
hub.runtime.factionGuiTextWatchers=factionGuiTextWatchers
local function watchFactionRosterText(obj)
    if not obj or factionGuiTextWatchers[obj]
        or not (obj:IsA("TextLabel") or obj:IsA("TextButton"))
        or not factionUiContext(obj) then return end
    local ok,connection=pcall(function()
        return obj:GetPropertyChangedSignal("Text"):Connect(function()
            if hub.active then
                hub.runtime.factionGuiDirty=true
                if hub.runtime.targetDiscoveryCache then
                    hub.runtime.targetDiscoveryCache.expires=0
                end
            end
        end)
    end)
    if ok and connection then factionGuiTextWatchers[obj]=connection end
end
local function refreshFactionGuiMates()
    table.clear(hub.factionGuiMates)
    hub.runtime.factionGuiDirty=false
    hub.runtime.factionGuiLastScanAt=now()
    local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then return end
    local roster=U.uniqueRosterNames(Players:GetPlayers(),LocalPlayer)
    for _,obj in ipairs(pg:GetDescendants()) do
        if (obj:IsA("TextLabel") or obj:IsA("TextButton")) and factionUiContext(obj) then
            watchFactionRosterText(obj)
            local label = tostring(obj.Text or ""):gsub("^%s+",""):gsub("%s+$",""):lower()
            local userId=roster[label]
            if userId then hub.factionGuiMates[userId]=true end
        end
    end
    if hub.runtime.targetDiscoveryCache then hub.runtime.targetDiscoveryCache.expires=0 end
end
hub.refreshFactionGuiMates = refreshFactionGuiMates
local factionPlayerGui=LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:FindFirstChild("PlayerGui")
local function markFactionGuiDirty(obj)
    if obj then
        if factionGuiTextWatchers[obj] and not obj:IsDescendantOf(LocalPlayer) then
            pcall(function() factionGuiTextWatchers[obj]:Disconnect() end)
            factionGuiTextWatchers[obj]=nil
        end
        watchFactionRosterText(obj)
    end
    hub.runtime.factionGuiDirty=true
end
refreshFactionGuiMates()
connect(Players.PlayerAdded, function()
    hub.runtime.factionGuiDirty=true
end)
connect(Players.PlayerRemoving, function(player)
    hub.factionMates[player.UserId] = nil
    hub.factionGuiMates[player.UserId] = nil
    hub.runtime.factionGuiDirty=true
end)
local observedFactionGuis=setmetatable({}, {__mode="k"})
local function bindFactionGui(pg)
    if not pg or observedFactionGuis[pg] then return end
    observedFactionGuis[pg]=true
    connect(pg.DescendantAdded,markFactionGuiDirty)
    connect(pg.DescendantRemoving,markFactionGuiDirty)
    hub.runtime.factionGuiDirty=true
end
bindFactionGui(factionPlayerGui)
connect(LocalPlayer.ChildAdded,function(obj)
    if obj and obj:IsA("PlayerGui") then bindFactionGui(obj) end
end)
task.spawn(function()
    while hub.active do
        task.wait(1)
        if not hub.active then break end
        local t=now()
        if hub.runtime.factionGuiDirty or t-(hub.runtime.factionGuiLastScanAt or 0)>=5 then
            pcall(refreshFactionGuiMates)
        end
    end
end)

-- Faction and team membership can change mid-session. Invalidate target
-- discovery immediately rather than leaving an obsolete ally in a cached
-- candidate list. Every per-player connection is released on PlayerRemoving
-- and on the hub's own unload.
hub.runtime.factionAttrConnections=setmetatable({}, {__mode="k"})
local function invalidateFactionTargets(key)
    if not hub.active then return end
    local changed=tostring(key or ""):lower()
    if changed=="factionallies" or changed=="factionid" or changed=="faction"
        or changed=="squadid" or changed=="partyid" or changed=="clanid"
        or changed=="tribeid" or changed=="team" or changed=="neutral" then
        hub.runtime.factionGuiDirty=true
        if hub.runtime.targetDiscoveryCache then
            hub.runtime.targetDiscoveryCache.expires=0
        end
        hub.runtime.factionIdentityChanges=(hub.runtime.factionIdentityChanges or 0)+1
    end
end
local function watchFactionPlayer(player)
    if hub.runtime.factionAttrConnections[player] then return end
    local watchers={}
    watchers[#watchers+1]=player.AttributeChanged:Connect(invalidateFactionTargets)
    watchers[#watchers+1]=player:GetPropertyChangedSignal("Team"):Connect(function()
        invalidateFactionTargets("Team")
    end)
    watchers[#watchers+1]=player:GetPropertyChangedSignal("Neutral"):Connect(function()
        invalidateFactionTargets("Neutral")
    end)
    hub.runtime.factionAttrConnections[player]=watchers
end
for _,player in ipairs(Players:GetPlayers()) do watchFactionPlayer(player) end
connect(Players.PlayerAdded,watchFactionPlayer)
connect(Players.PlayerRemoving,function(player)
    local watchers=hub.runtime.factionAttrConnections[player]
    if watchers then
        for _,watcher in ipairs(watchers) do
            pcall(function() watcher:Disconnect() end)
        end
        hub.runtime.factionAttrConnections[player]=nil
    end
end)
function hub:debugFactionRelations()
    local report={version=VERSION,identityChanges=hub.runtime.factionIdentityChanges or 0,
        players={}}
    for _,player in ipairs(Players:GetPlayers()) do
        if player~=LocalPlayer then
            local theirs=player:GetAttribute("FactionId")
            local ally=U.explicitFactionAlly(player)
            report.players[#report.players+1]={
                name=player.Name,friendly=isFriendly(player),
                faction=tostring(theirs or "?"),
                explicitAlly=ally,remoteMate=hub.factionMates[player.UserId]==true,
                guiMate=hub.factionGuiMates[player.UserId]==true,
                sameTeam=LocalPlayer.Team~=nil and player.Team==LocalPlayer.Team,
            }
        end
        if #report.players>=25 then break end
    end
    return report
end

-- F6 is intentionally left unbound; only the native WolfPaw button summons.


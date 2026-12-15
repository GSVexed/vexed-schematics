do -- isolated ESP scope: all private locals expire before later bundled modules
-- ---------- visual system ----------
local colours = {
    FriendlyPlayer = Color3.fromRGB(92,174,255),
    EnemyPlayer = Color3.fromRGB(255,92,106),
    Boss = Color3.fromRGB(255,174,64),
    Elite = Color3.fromRGB(235,111,255),
    Mob = Color3.fromRGB(255,214,94),
    LootBody = Color3.fromRGB(170,196,184),
    SleepingBag = Color3.fromRGB(120,220,184),
    Airdrop = Color3.fromRGB(107,190,255),
    AirdropOpened = Color3.fromRGB(132,139,151),
    DrillDeposit = Color3.fromRGB(100,233,169),
    OreNode = Color3.fromRGB(208,172,255),
}
-- Keep all ESP UI outside player/NPC/armour assemblies: never mutate their
-- character hierarchy just to draw an outline or name tag.
local oldVisualContainer=Workspace:FindFirstChild("VexedWallsVisuals")
if oldVisualContainer and oldVisualContainer:IsA("Folder") then
    destroyObject(oldVisualContainer)
end
local visualContainer=Instance.new("Folder")
visualContainer.Name="VexedWallsVisuals"
visualContainer.Parent=Workspace
hub.visualContainer=visualContainer
-- Roblox has finite Highlight rendering slots. Preserve space for native
-- game highlights by prioritising players and nearby hostile mobs.
local MAX_HUB_OUTLINES=200
local MAX_WORLD_OUTLINES=155
local MAX_DECOR_OUTLINES=88
local MAX_ORE_OUTLINES=70
-- The client has a shared 255-Highlight limit, including disabled instances.
-- Track *native* Highlights incrementally, without per-frame GetDescendants
-- calls. Scan the existing DataModel in small yields once after startup.
local nativeHighlights=setmetatable({}, {__mode="k"})
local nativeHighlightCount=0
local nativeScanComplete=false
local function isNativeHighlight(node)
    return node and node:IsA("Highlight")
        and not node:IsDescendantOf(visualContainer)
end
local function accountNativeHighlight(node)
    if isNativeHighlight(node) and not nativeHighlights[node] then
        nativeHighlights[node]=true
        nativeHighlightCount+=1
        hub.highlightStats.nativeCount=nativeHighlightCount
    end
end
connect(game.DescendantAdded,function(node)
    if hub.active and node:IsA("Highlight") then accountNativeHighlight(node) end
end)
connect(game.DescendantRemoving,function(node)
    if nativeHighlights[node] then
        nativeHighlights[node]=nil
        nativeHighlightCount=math.max(0,nativeHighlightCount-1)
        hub.highlightStats.nativeCount=nativeHighlightCount
    end
end)
function U.effectiveHubHighlightLimit(nativeCount,complete)
    local native=math.max(0,tonumber(nativeCount) or 0)
    -- Reserve twenty engine slots so transient game effects still render.
    -- Before initial reconciliation, be conservative about native usage.
    return math.min(MAX_HUB_OUTLINES,complete and math.max(0,235-native) or 150)
end
local function currentHubHighlightLimit()
    local cap=U.effectiveHubHighlightLimit(nativeHighlightCount,nativeScanComplete)
    hub.highlightStats.effectiveLimit=cap
    hub.highlightStats.nativeCount=nativeHighlightCount
    hub.highlightStats.nativeScanComplete=nativeScanComplete
    return cap
end
task.spawn(function()
    local stack={game}
    local visited=0
    while hub.active and #stack>0 do
        for _=1,180 do
            local node=table.remove(stack)
            if not node then break end
            if node~=visualContainer and (node==game or node.Parent~=nil) then
                if node:IsA("Highlight") then accountNativeHighlight(node) end
                for _,child in ipairs(node:GetChildren()) do
                    if child~=visualContainer then stack[#stack+1]=child end
                end
            end
            visited+=1
        end
        task.wait(0.04)
    end
    nativeScanComplete=true
    currentHubHighlightLimit()
    hub.highlightStats.nativeScanVisited=visited
end)
local highlightRetryAt=setmetatable({}, {__mode="k"})
local outlineDirty=setmetatable({}, {__mode="k"})
local outlineRefreshAt=setmetatable({}, {__mode="k"})
local function markOutlineAssemblyChanged(child)
    -- Rebuilding rigs and adding armour can invalidate Roblox' outline cache.
    -- Mark only existing highlighted ancestors and debounce the subsequent pulse.
    local node=child and child.Parent
    for _=1,8 do
        if not node or node==Workspace then break end
        if hub.highlights[node] then outlineDirty[node]=true end
        node=node.Parent
    end
end
local function isPlayerVisual(cat)
    return cat=="EnemyPlayer" or cat=="FriendlyPlayer"
end
local function isOreVisual(cat)
    return cat=="DrillDeposit" or cat=="OreNode"
end
-- Freecam can move to a fully replicated player while the avatar remains
-- thousands of studs behind. Distance gates must follow the viewing camera.
function U.espObserverPosition()
    local camera=Workspace.CurrentCamera
    if cfg.camera.freeView and camera then return camera.CFrame.Position,"freecam" end
    local own=LocalPlayer.Character and U.getRoot(LocalPlayer.Character)
    return own and own.Position or (camera and camera.CFrame.Position),
        own and "character" or "camera"
end
local function isThreatVisual(cat)
    return cat=="Boss" or cat=="Elite" or cat=="Mob"
end
-- Hostile PvE is a separately persisted category, not a child of World ESP.
-- The Z / World ESP toggle controls loot bodies, bags and airdrops only;
-- no hidden dependency may suppress combat mobs or their repair workers.
function U.worldVisualCategoryEnabled(cat,worldEnabled,hostileEnabled)
    if cat=="Mob" or cat=="Elite" or cat=="Boss" then
        return hostileEnabled~=false
    end
    return worldEnabled~=false
end
-- Outline and backup marker are independent coverage paths, not both needed.
function U.visualCoverageSufficient(outlineReady,backupReady)
    return outlineReady==true or backupReady==true
end
local function hasAnyThreatVisual(model)
    local highlight=hub.highlights[model]
    local marker=hub.emergencyMarkers[model]
    local outlined=highlight and highlight.Parent and highlight.Enabled
        and highlight.Adornee==model
    local backed=marker and marker.Parent and marker.Adornee
        and marker.Adornee:IsDescendantOf(model)
    return U.visualCoverageSufficient(outlined==true,backed==true)
end
local function distanceToVisual(obj)
    local root=U.getRoot(obj)
    local origin=U.espObserverPosition()
    return root and origin and (root.Position-origin).Magnitude or math.huge
end
local function addHighlight(model,category,distance)
    if not model or not model.Parent then return nil end
    local existing=hub.highlights[model]
    if existing and existing.Parent then
        if existing.Adornee~=model then existing.Adornee=model end
        if existing.Enabled~=true then existing.Enabled=true hub.highlightStats.repairs+=1 end
        if existing.OutlineTransparency~=0 then existing.OutlineTransparency=0 end
        if existing.FillTransparency~=1 then existing.FillTransparency=1 end
        local t=now()
        if outlineDirty[model] and t>=(outlineRefreshAt[model] or 0) then
            outlineDirty[model]=nil
            outlineRefreshAt[model]=t+0.72
            existing.Enabled=false
            local pulse=existing
            task.delay(0.04,function()
                if hub.active and hub.highlights[model]==pulse and pulse.Parent then
                    pulse.Enabled=true
                end
            end)
            hub.highlightStats.geometryRefreshes=(hub.highlightStats.geometryRefreshes or 0)+1
        end
        hub.highlightInfo[model]={category=category,distance=distance or distanceToVisual(model)}
        return existing
    end
    local t=now()
    if t<(highlightRetryAt[model] or 0) then return nil end
    local total,world,decor,ore=0,0,0,0
    local victims={}
    for other,h in pairs(hub.highlights) do
        if h and h.Parent and h.Adornee and h.Adornee.Parent then
            total+=1
            local info=hub.highlightInfo[other]
            local cat=info and info.category or "Other"
            if not isPlayerVisual(cat) then
                world+=1
                if not isThreatVisual(cat) then decor+=1 end
                if isOreVisual(cat) then ore+=1 end
                victims[#victims+1]={model=other,category=cat,
                    distance=info and info.distance or distanceToVisual(other)}
            end
        else
            hub.highlights[other]=nil
            hub.highlightInfo[other]=nil
        end
    end
    local incomingPlayer=isPlayerVisual(category)
    local incomingThreat=isThreatVisual(category)
    local incomingOre=isOreVisual(category)
    local incomingDistance=distance or distanceToVisual(model)
    hub.highlightStats.peak=math.max(hub.highlightStats.peak,total)
    local effectiveLimit=currentHubHighlightLimit()
    -- If the game added many native highlights, the low-rate quota worker
    -- first frees capacity. Never create new hidden/silent-overflow slots.
    if effectiveLimit<=0 or total>effectiveLimit then
        highlightRetryAt[model]=t+0.85
        hub.highlightStats.atBudget+=1
        hub.highlightStats.denied+=1
        return nil
    end
    if total>=effectiveLimit
        or (not incomingPlayer and world>=MAX_WORLD_OUTLINES)
        or (not incomingPlayer and not incomingThreat and decor>=MAX_DECOR_OUTLINES)
        or (incomingOre and ore>=MAX_ORE_OUTLINES) then
        hub.highlightStats.atBudget+=1
        local victim,highest=nil,-math.huge
        for _,v in ipairs(victims) do
            local decorative=not isThreatVisual(v.category)
            local canEvict=(incomingPlayer or
                (incomingThreat and (decorative or incomingDistance+65<v.distance))
                or (not incomingThreat and decorative and incomingDistance+100<v.distance))
                and (not (incomingOre and ore>=MAX_ORE_OUTLINES) or isOreVisual(v.category))
            if canEvict then
                local score=v.distance+(decorative and 100000 or 0)
                if score>highest then highest=score victim=v.model end
            end
        end
        if not victim then
            highlightRetryAt[model]=t+0.85
            hub.highlightStats.denied+=1
            local key=tostring(category or "Other")
            hub.highlightStats.deniedByCategory[key]=(hub.highlightStats.deniedByCategory[key] or 0)+1
            return nil
        end
        destroyObject(hub.highlights[victim])
        hub.highlights[victim]=nil
        hub.highlightInfo[victim]=nil
        highlightRetryAt[victim]=t+0.85
        hub.highlightStats.evicted+=1
    end
    local h=Instance.new("Highlight")
    h.Name="VexedWallsOutline"
    h.Adornee=model
    h.Enabled=true
    h.FillTransparency=1
    h.OutlineTransparency=0
    h.OutlineColor=colours[category] or Color3.new(1,1,1)
    h.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop
    h.Parent=visualContainer
    hub.highlights[model]=h
    hub.highlightInfo[model]={category=category,distance=incomingDistance}
    hub.highlightStats.created+=1
    return h
end
local function removeHighlight(model)
    destroyObject(hub.highlights[model])
    hub.highlights[model]=nil
    hub.highlightInfo[model]=nil
    highlightRetryAt[model]=nil
    outlineDirty[model]=nil
    outlineRefreshAt[model]=nil
end
-- Periodically release decorative/far-away Highlight slots when the game
-- introduces native Highlights. Player and nearby-threat rings remain.
task.spawn(function()
    while hub.active do
        local limit=currentHubHighlightLimit()
        local count=0
        local candidates={}
        for model,h in pairs(hub.highlights) do
            if h and h.Parent then
                count+=1
                local info=hub.highlightInfo[model]
                local category=info and info.category or "Other"
                local player=isPlayerVisual(category)
                local threat=isThreatVisual(category)
                candidates[#candidates+1]={model=model,
                    score=(player and -1000000 or (threat and 0 or 100000))
                        +(info and info.distance or distanceToVisual(model))}
            end
        end
        if count>limit then
            table.sort(candidates,function(a,b) return a.score>b.score end)
            for i=1,math.min(count-limit,#candidates) do
                local model=candidates[i].model
                destroyObject(hub.highlights[model])
                hub.highlights[model]=nil
                hub.highlightInfo[model]=nil
                highlightRetryAt[model]=now()+2.2
                hub.highlightStats.evicted+=1
            end
            hub.highlightStats.nativeQuotaPrunes=
                (hub.highlightStats.nativeQuotaPrunes or 0)+1
        end
        task.wait(1.35)
    end
end)
local function tagAnchor(model)
    if model:IsA("Model") then
        if Players:GetPlayerFromCharacter(model) then
            local direct=model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart")
                or model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")
            return direct or U.getRoot(model)
        end
        return model:FindFirstChild("Head",true) or U.getRoot(model)
    end
    if model:IsA("BasePart") then return model end
end
-- Minimal non-Highlight fallback for a nearby confirmed living threat when
-- Roblox has exhausted its finite outline allocation. Kept inside PlayerGui,
-- not attached to or modifying the game's character/armour hierarchy.
local function removeEmergencyMarker(model)
    destroyObject(hub.emergencyMarkers[model])
    hub.emergencyMarkers[model]=nil
end
local function ensureEmergencyMarker(model,category,distance)
    if not model or not model.Parent then
        removeEmergencyMarker(model)
        return
    end
    local anchor=tagAnchor(model)
    if not anchor or not anchor.Parent then return end
    local old=hub.emergencyMarkers[model]
    if old and old.Parent then
        if old.Adornee~=anchor then old.Adornee=anchor end
        local mark=old:FindFirstChild("Mark")
        local stroke=mark and mark:FindFirstChildOfClass("UIStroke")
        if stroke then stroke.Color=colours[category] or Color3.fromRGB(255,92,106) end
        return
    end
    local uiHost=LocalPlayer:FindFirstChildOfClass("PlayerGui")
    if not uiHost then return end
    local gui=Instance.new("BillboardGui")
    gui.Name="VexedWallsEmergencyDot"
    gui.AlwaysOnTop=true
    gui.Adornee=anchor
    gui.Size=UDim2.fromOffset(19,19)
    gui.StudsOffset=Vector3.new(0,1.05,0)
    gui.MaxDistance=0 -- unlimited, but shown only if a Highlight could not be allocated
    gui.Parent=uiHost
    local dot=Instance.new("Frame")
    dot.Name="Mark"
    dot.Size=UDim2.fromOffset(13,13)
    dot.Position=UDim2.fromOffset(3,3)
    dot.BorderSizePixel=0
    dot.BackgroundTransparency=1 -- hollow outline, no fill on characters
    dot.Parent=gui
    local rounded=Instance.new("UICorner")
    rounded.CornerRadius=UDim.new(1,0)
    rounded.Parent=dot
    local stroke=Instance.new("UIStroke")
    stroke.Thickness=1.65
    stroke.Color=colours[category] or Color3.fromRGB(255,92,106)
    stroke.Parent=dot
    hub.emergencyMarkers[model]=gui
end
local tagRenderState=setmetatable({}, {__mode="k"})
-- Range 0 means full replicated-sector ESP coverage, not an automatic
-- request to draw every category's text labels across the entire sector.
-- Player names and drill-deposit names remain unlimited when requested.
function U.visualLabelRange(globalRange,desiredRange)
    local bound=math.max(0,tonumber(globalRange) or 0)
    local wanted=math.max(0,tonumber(desiredRange) or 0)
    if bound==0 then return wanted end
    if wanted==0 then return bound end
    return math.min(bound,wanted)
end
local function addTag(model, category, text, maxDistance, textSize, physicalAnchor)
    local categoryLimit=(category=="FriendlyPlayer" or category=="EnemyPlayer")
        and cfg.visuals.playerRange
        or (isOreVisual(category) and cfg.visuals.oreRange or cfg.visuals.maxDistance)
    maxDistance=U.visualLabelRange(categoryLimit,maxDistance)
    textSize=math.clamp(tonumber(textSize) or 10,9,12)
    local existing=hub.tags[model]
    -- OreNode labels should attach to an actual visible rock mesh, not an
    -- invisible Model PrimaryPart/pivot metres away in empty space.
    -- All other ESP categories keep their existing native anchor behaviour.
    local anchor=physicalAnchor and physicalAnchor.Parent
        and physicalAnchor:IsA("BasePart")
        and (physicalAnchor==model or physicalAnchor:IsDescendantOf(model))
        and physicalAnchor or tagAnchor(model)
    if not anchor or not anchor.Parent then
        if existing then destroyObject(existing) hub.tags[model]=nil tagRenderState[model]=nil end
        return nil
    end
    local uiHost=LocalPlayer:FindFirstChildOfClass("PlayerGui")
    if existing and existing.Parent then
        if existing.Adornee~=anchor then existing.Adornee=anchor end
        if uiHost and existing.Parent~=uiHost then existing.Parent=uiHost end
        local state=tagRenderState[model]
        local label=existing:FindFirstChild("Text")
        if label and (not state or state.text~=text) then label.Text=text end
        if label and (not state or state.category~=category) then label.TextColor3=colours[category] or Color3.new(1,1,1) end
        if label and (not state or state.textSize~=textSize) then label.TextSize=textSize end
        if not state or state.maxDistance~=maxDistance then existing.MaxDistance=maxDistance end
        tagRenderState[model]={text=text,category=category,maxDistance=maxDistance,textSize=textSize}
        return existing
    end
    local gui=Instance.new("BillboardGui")
    gui.Name="VexedWallsTag"
    gui.AlwaysOnTop=true
    gui.Size=UDim2.fromOffset(154,20)
    gui.StudsOffset=Vector3.new(0,2.35,0)
    gui.MaxDistance=maxDistance
    gui.Adornee=anchor
    -- Roblox documents PlayerGui + Adornee as the stable client-side label path.
    -- Keep Workspace only as a temporary fallback before PlayerGui appears.
    gui.Parent=uiHost or visualContainer
    local label=Instance.new("TextLabel")
    label.Name="Text"
    label.BackgroundTransparency=1
    label.Size=UDim2.fromScale(1,1)
    label.Font=Enum.Font.GothamMedium
    label.TextSize=textSize
    label.TextColor3=colours[category] or Color3.new(1,1,1)
    label.TextStrokeTransparency=0.55
    label.Text=text
    label.TextTruncate=Enum.TextTruncate.AtEnd
    label.Parent=gui
    hub.tags[model]=gui
    tagRenderState[model]={text=text,category=category,maxDistance=maxDistance,textSize=textSize}
    return gui
end
local function removeTag(model)
    destroyObject(hub.tags[model])
    hub.tags[model]=nil
    tagRenderState[model]=nil
end
local function clearVisual(model)
    removeHighlight(model)
    removeTag(model)
    removeEmergencyMarker(model)
end
-- One eviction path for ESP and the aim cache. Never change the game's
-- corpse, Humanoid, health value, or armour: this cleans only our UI/state.
function hub.onTargetDeath(model,reason)
    if U.registryDeath then U.registryDeath(model,reason) end
    hub.combatTargets[model]=nil
    hub.combatCandidates[model]=nil
    local category=hub.trackedWorld[model]
    if U.corpseEvidence(model) then
        -- A dead lootable rig moves to World ESP, never back to combat ESP.
        hub.trackedWorld[model]="LootBody"
    elseif category=="Mob" or category=="Elite" or category=="Boss"
        or category=="FriendlyPlayer" or category=="EnemyPlayer" then
        hub.trackedWorld[model]=nil
    end
    clearVisual(model)
    if hub.runtime.targetDiscoveryCache then hub.runtime.targetDiscoveryCache.expires=0 end
    if aimRuntime.lockedModel==model then
        aimRuntime.lockedModel=nil
        aimRuntime.lockedCategory=nil
        aimRuntime.lockedPlayer=nil
        aimRuntime.lastPoint=nil
        aimRuntime.lastPredictionOffset=nil
        aimRuntime.lastVisibleAt=0
    end
    if hub.lastTarget==model then
        hub.lastTarget=nil
        hub.lastTargetAt=0
        hub.lastAimPoint=nil
        hub.aimState="SEARCH"
        hub.aimPart="none"
        hub.aimTargetName="none"
        hub.aimTargetDistance=nil
        if hub.aimDiagnostics then hub.aimDiagnostics.reason="DEAD" end
    end
end
-- Read-only check for the high-value-sector loot bodies. A corpse should
-- have a World ESP record, but zero combat records and no active aim lock.
function hub:debugCorpseTargetAudit()
    local count,leaks,samples=0,0,{}
    for model,category in pairs(self.trackedWorld) do
        if model and model.Parent and (category=="LootBody" or U.corpseEvidence(model)) then
            count+=1
            if #samples<10 then
                samples[#samples+1]={name=tostring(model.Name):sub(1,60),
                    worldCategory=category,
                    inCombat=self.combatTargets[model]~=nil}
            end
        end
    end
    for model,_ in pairs(self.combatTargets) do
        if model and model.Parent and U.corpseEvidence(model) then leaks+=1 end
    end
    local target=self.lastTarget
    local locked=aimRuntime.lockedModel
    return {version=VERSION,worldLootBodies=count,combatLeaks=leaks,
        lockedOnLootBody=locked and U.corpseEvidence(locked) or false,
        lastTargetIsLootBody=target and U.corpseEvidence(target) or false,
        worldESP=cfg.visuals.worldESP~=false,bodySamples=samples}
end

function hub:debugDeathState()
    return {version=VERSION,evicted=self.deathDiagnostics and self.deathDiagnostics.evicted or 0,
        lastReason=self.deathDiagnostics and self.deathDiagnostics.lastReason or "none",
        recovered=self.deathDiagnostics and self.deathDiagnostics.recovered or 0,
        locked=aimRuntime.lockedModel and aimRuntime.lockedModel.Name or "none",
        lastTarget=self.lastTarget and self.lastTarget.Name or "none"}
end

local function isSleepingBag(obj)
    local n=obj.Name:lower()
    return n=="sleepingbag" or n=="sleeping bag" or n:find("sleepingbag",1,true)~=nil
end
local function hasAirdropEvidence(obj)
    local cursor=obj
    for _=1,5 do
        if not cursor or cursor==Workspace then break end
        local n=cursor.Name:lower()
        if n=="airdrop" or n=="air drop" or n=="supplydrop" or n=="supply drop"
            or n:find("airdrop",1,true) or n:find("supplydrop",1,true) then
            return true
        end
        for _,attr in ipairs({"AirDrop","Airdrop","IsAirDrop","SupplyDrop","IsSupplyDrop"}) do
            if cursor:GetAttribute(attr)==true then return true end
        end
        local tagged=false
        pcall(function()
            for _,tag in ipairs(CollectionService:GetTags(cursor)) do
                local low=tag:lower()
                if low:find("airdrop",1,true) or low:find("supplydrop",1,true) then tagged=true break end
            end
        end)
        if tagged then return true end
        cursor=cursor.Parent
    end
    return false
end
local function isAirdrop(obj)
    local n=obj.Name:lower()
    if n=="airdrop" or n=="air drop" or n=="supplydrop" or n=="supply drop" then return true end
    if n:find("airdrop",1,true) or n:find("supplydrop",1,true) then return true end
    -- Generic SupplyCrate/Crate objects are common at POIs (including the mine);
    -- require explicit drop evidence so static loot boxes are never labelled AIRDROP.
    if n=="supplycrate" or n=="supply crate" then return hasAirdropEvidence(obj) end
    return false
end
local airdropStateCache=setmetatable({}, {__mode="k"})
local function stateWord(value)
    if type(value)~="string" then return nil end
    local s=value:lower()
    if s:find("opened",1,true) or s=="open" or s:find("looted",1,true)
        or s:find("empty",1,true) or s:find("depleted",1,true) or s:find("claimed",1,true) then return "OPENED" end
    if s:find("closed",1,true) or s:find("sealed",1,true) or s:find("unopened",1,true)
        or s=="full" or s=="ready" then return "UNOPENED" end
end
local function computeAirdropState(obj)
    local scope=obj
    if not scope:IsA("Model") then scope=scope:FindFirstAncestorOfClass("Model") or scope end
    local opened=false
    local unopened=false
    local function inspect(node)
        local low=node.Name:lower():gsub("[%s_%-]","")
        if low=="crateempty" or low=="emptycrate" or low=="openedcrate" or low=="opencrate"
            or low=="lootedcrate" or low=="depletedcrate" then opened=true end
        for _,name in ipairs(CONST.openedStateAttrs) do
            local v=node:GetAttribute(name)
            if v==true or stateWord(v)=="OPENED" then opened=true end
        end
        for _,name in ipairs(CONST.unopenedStateAttrs) do
            local v=node:GetAttribute(name)
            if v==true or stateWord(v)=="UNOPENED" then unopened=true end
        end
        if node:IsA("BoolValue") then
            local n=node.Name:lower()
            if (n:find("open",1,true) or n:find("loot",1,true) or n:find("empty",1,true)
                or n:find("claim",1,true) or n:find("deplet",1,true)) and node.Value==true then opened=true end
            if (n:find("closed",1,true) or n:find("sealed",1,true) or n:find("unopened",1,true)) and node.Value==true then unopened=true end
        elseif node:IsA("StringValue") then
            local word=stateWord(node.Value)
            if word=="OPENED" then opened=true elseif word=="UNOPENED" then unopened=true end
        elseif node:IsA("ProximityPrompt") then
            local action=(tostring(node.ActionText or "").." "..tostring(node.ObjectText or "")):lower()
            if node.Enabled and (action:find("open",1,true) or action:find("loot",1,true)
                or action:find("search",1,true) or action:find("unlock",1,true)) then unopened=true end
            if action:find("close",1,true) then opened=true end
        end
    end
    inspect(scope)
    if scope:IsA("Model") or scope:IsA("Folder") then
        local count=0
        for _,d in ipairs(scope:GetDescendants()) do
            inspect(d)
            count+=1
            if count>=320 then break end
        end
    end
    if opened then return "OPENED" end
    if unopened then return "UNOPENED" end
    return "UNKNOWN"
end
local function airdropState(obj)
    local t=now()
    local cached=airdropStateCache[obj]
    if cached and cached.expires>t then return cached.value end
    local value=computeAirdropState(obj)
    airdropStateCache[obj]={value=value,expires=t+0.65}
    return value
end
hub.airdropState=airdropState

local function worldCategory(obj)
    if U.playerCharacterAncestor(obj) then return nil end
    if obj:IsA("Model") and U.corpseEvidence(obj) then return "LootBody" end
    if obj:IsA("Model") then
        local class=U.classifyModel(obj)
        if class == "Boss" or class == "Elite" or class == "Mob" then return class end
    end
    if isSleepingBag(obj) then return "SleepingBag" end
    if isAirdrop(obj) then return "Airdrop" end
end
-- Local must be visible to world-discovery, not first declared below it.
-- RC36 referenced a nil global here, silently losing the fast spawn path.
local queueUrgentCombat
local function registerWorld(obj)
    if not hub.active or not obj or not obj.Parent then return end
    if U.playerCharacterAncestor(obj) then
        hub.trackedWorld[obj]=nil
        clearVisual(obj)
        return
    end
    local cat=worldCategory(obj)
    if cat then
        hub.trackedWorld[obj]=cat
        if (cat=="Boss" or cat=="Elite" or cat=="Mob") and obj:IsA("Model") then
            U.registryUpsert(obj,cat,nil,"world-discovery")
            U.watchDeathModel(obj)
            -- Make new nearby mobs bypass the slow global visual iteration.
            if queueUrgentCombat then
                local root=U.getRoot(obj)
                local origin=U.espObserverPosition()
                if root and origin and (root.Position-origin).Magnitude<200 then
                    queueUrgentCombat(obj,"discovered")
                end
            end
        end
    end
end
-- Forward declarations are intentionally BEFORE the asynchronous first scan.
-- Previously the initial scan's watchActorAttributes name resolved as a global
-- nil (its local was declared below task.spawn), skipping late metadata watches.
local watchActorAttributes
local watchActorValue
local updateWorldVisual
-- Incremental DFS avoids materialising every Workspace descendant in a
-- single giant table at join. Yield on TOTAL nodes, not just models (the old
-- scanner could traverse thousands of decorative parts without yielding).
local function initialWorldScan()
    local guard=hub.streamingGuard
    -- Let Roblox deliver the closest terrain/character before broad discovery.
    task.wait(2.5)
    local stack=Workspace:GetChildren()
    local visited=0
    while hub.active and #stack>0 do
        local d=stack[#stack]
        stack[#stack]=nil
        if d and d.Parent then
            if d:IsA("BillboardGui") then U.registerPinnedBillboard(d) end
            if d:IsA("ValueBase") and watchActorValue then watchActorValue(d) end
            if d:IsA("Model") or (d:IsA("BasePart") and (isSleepingBag(d) or isAirdrop(d))) then
                registerWorld(d)
                if d:IsA("Model") then
                    if watchActorAttributes then watchActorAttributes(d) end
                    if U.potentialNPC(d) then U.refreshCombatModel(d) end
                end
            end
            local children=d:GetChildren()
            for i=#children,1,-1 do stack[#stack+1]=children[i] end
        end
        visited+=1
        if visited%110==0 then
            guard.fullScanNodes=visited
            guard.fullScanYields+=1
            task.wait(U.deferBroadWorldScan() and 0.045 or 0.012)
        end
    end
    guard.fullScanNodes=visited
    guard.fullScanCompleted=hub.active
end

task.spawn(function()
    local ok=U.safeSubsystemCall("initialWorldScan",initialWorldScan)
    if not ok and hub.active then
        task.wait(1.5)
        U.safeSubsystemCall("initialWorldScanRetry",initialWorldScan)
    end
end)
-- Streaming dense settlements can introduce thousands of descendants in one
-- burst. Queue and deduplicate world/NPC registrations instead of spawning a
-- separate deferred task for every part/model.
local pendingWorldModels=setmetatable({}, {__mode="k"})
local pendingCombatModels=setmetatable({}, {__mode="k"})
local function queueWorldModel(obj)
    if obj and obj.Parent then pendingWorldModels[obj]=true end
end
local function queueCombatModel(obj)
    if obj and obj.Parent then pendingCombatModels[obj]=true end
end
-- Urgent stream-in work is kept OUT of the general model queue, where
-- thousands of terrain/decorative additions can delay a nearby attacker.
local pendingUrgentCombat=setmetatable({}, {__mode="k"})
local urgentNextAttempt=setmetatable({}, {__mode="k"})
local urgentFirstSeen=setmetatable({}, {__mode="k"})
local urgentLastGap=setmetatable({}, {__mode="k"})
local urgentRetryAttempts=setmetatable({}, {__mode="k"})
-- A failed initial classification is not proof that a streamed zombie/wolf
-- has disappeared. Retry with a bounded backoff, not every render frame.
function U.urgentCreatureRetryDelay(attempts,ageSeconds,classified)
    if attempts>=14 or ageSeconds>18 then return nil end
    return math.min((classified and 0.24 or 0.36)+attempts*0.21,2.2)
end
hub.urgentGapHistory={}
local urgentStats={queued=0,attempted=0,classified=0,visuals=0,skipped=0,
    nearPasses=0,nearParts=0,nearMax=0,nearQueryErrors=0,nearCandidateModels=0,
    nearProcessed=0,backoffs=0,lastAt=0,missingMarkers=0,unclassified=0,
    withoutRoot=0,repairFailed=0,maxQueue=0,avgVisibleMs=0,lastVisibleMs=0,
    lateMetadata=0,foundBySpawn=0,coveragePasses=0,
    retried=0,retryExhausted=0,classificationRetries=0,markerRetries=0}
hub.urgentThreatStats=urgentStats
queueUrgentCombat=function(model,reason)
    if not hub.active or not model or not model:IsA("Model")
        or not model:IsDescendantOf(Workspace) or U.playerCharacterAncestor(model)
        or U.ownedCreature(model) then return end
    if reason=="close" and now()<(urgentNextAttempt[model] or 0) then return end
    if not urgentFirstSeen[model] then
        urgentFirstSeen[model]=now()
        if reason=="stream" or reason=="discovered" then urgentStats.foundBySpawn+=1 end
    end
    if reason=="metadata" then
        urgentStats.lateMetadata+=1
        urgentRetryAttempts[model]=nil -- new evidence permits a fresh cycle
        urgentNextAttempt[model]=nil
    end
    if not pendingUrgentCombat[model] then urgentStats.queued+=1 end
    pendingUrgentCombat[model]=reason or "unknown"
end
-- Sort urgent work by actual proximity, never by unpredictable pairs order.
task.spawn(function()
    while hub.active do
        local startedAt=now()
        local t=startedAt
        local observer=U.espObserverPosition()
        local jobs={}
        for model,reason in pairs(pendingUrgentCombat) do
            if not model.Parent then
                pendingUrgentCombat[model]=nil
            elseif t>=(urgentNextAttempt[model] or 0) then
                local root=U.getRoot(model)
                local dist=root and observer and (root.Position-observer).Magnitude or math.huge
                jobs[#jobs+1]={model=model,distance=dist,reason=reason,
                    first=urgentFirstSeen[model] or t}
            end
        end
        urgentStats.maxQueue=math.max(urgentStats.maxQueue,#jobs)
        table.sort(jobs,function(a,b)
            if a.distance~=b.distance then return a.distance<b.distance end
            return a.first<b.first
        end)
        local budget=U.deferBroadWorldScan() and 12 or 24
        for i=1,math.min(budget,#jobs) do
            local item=jobs[i]
            local model=item.model
            pendingUrgentCombat[model]=nil
            urgentNextAttempt[model]=t+0.16
            urgentStats.attempted+=1
            if model.Parent and not U.playerCharacterAncestor(model) then
                local refreshed=U.safeSubsystemCall("urgentRefresh",U.refreshCombatModel,model)
                local cat=refreshed and (hub.combatTargets[model] or hub.trackedWorld[model]) or nil
                if cat=="Mob" or cat=="Elite" or cat=="Boss" then
                    urgentStats.classified+=1
                    if cfg.visuals.hostiles~=false
                        and updateWorldVisual and U.alive(model) then
                        local drawn=U.safeSubsystemCall("urgentVisual",updateWorldVisual,model,cat)
                        if not drawn then urgentStats.repairFailed+=1 end
                        local h=hub.highlights[model]
                        local ring=hub.emergencyMarkers[model]
                        if (h and h.Parent and h.Enabled) or (ring and ring.Parent) then
                            urgentStats.visuals+=1
                            local first=urgentFirstSeen[model] or t
                            local latency=math.max(0,(now()-first)*1000)
                            urgentStats.lastVisibleMs=latency
                            urgentStats.avgVisibleMs=urgentStats.visuals==1 and latency
                                or urgentStats.avgVisibleMs*0.92+latency*0.08
                            urgentFirstSeen[model]=nil
                        else
                            urgentStats.repairFailed+=1
                        end
                    end
                else
                    urgentStats.skipped+=1
                end
                local isHostile=cat=="Mob" or cat=="Elite" or cat=="Boss"
                local name=model.Name:lower()
                local relevant=isHostile or name:find("zombie",1,true)
                    or name:find("undead",1,true) or U.explicitWolfName(name)
                    or (U.creatureViewAncestor(model) and
                        model:FindFirstChildWhichIsA("BasePart",true))
                if relevant and cfg.visuals.hostiles~=false
                    and not hasAnyThreatVisual(model)
                    and not U.ownedCreature(model) then
                    local retry=(urgentRetryAttempts[model] or 0)+1
                    local nextDelay=U.urgentCreatureRetryDelay(
                        retry,t-(urgentFirstSeen[model] or t),isHostile)
                    if nextDelay then
                        urgentRetryAttempts[model]=retry
                        urgentNextAttempt[model]=t+nextDelay
                        pendingUrgentCombat[model]="retry"
                        urgentStats.retried+=1
                        if isHostile then urgentStats.markerRetries+=1
                        else urgentStats.classificationRetries+=1 end
                    else
                        urgentStats.retryExhausted+=1
                        urgentRetryAttempts[model]=nil
                        urgentFirstSeen[model]=nil
                    end
                else
                    urgentRetryAttempts[model]=nil
                end
            end
        end
        U.profileWork("urgentCombat",startedAt)
        task.wait(0.055)
    end
end)
task.spawn(function()
    while hub.active do
        local budget=U.deferBroadWorldScan() and 22 or 70
        for obj,_ in pairs(pendingWorldModels) do
            pendingWorldModels[obj]=nil
            if obj.Parent then
                U.safeSubsystemCall("pendingWorld",registerWorld,obj)
            end
            budget-=1
            if budget<=0 then break end
        end
        budget=U.deferBroadWorldScan() and 28 or 70
        for obj,_ in pairs(pendingCombatModels) do
            pendingCombatModels[obj]=nil
            if obj.Parent then
                U.safeSubsystemCall("pendingCombat",U.refreshCombatModel,obj)
            end
            budget-=1
            if budget<=0 then break end
        end
        task.wait(0.05)
    end
end)
-- Passive actor metadata watchers: species, hostility and NPC attributes
-- often arrive AFTER the streamed model. A new descendant is not guaranteed.
local actorAttributeConnections=setmetatable({}, {__mode="k"})
local actorValueConnections=setmetatable({}, {__mode="k"})
local actorAttrKeys={
    Species=true,species=true,AnimalSpecies=true,EntitySpecies=true,
    MobSpecies=true,NPCSpecies=true,AnimalType=true,MobType=true,NPCType=true,
    Hostile=true,Enemy=true,Aggressive=true,NPC=true,Mob=true,IsNPC=true,
    Boss=true,IsBoss=true,Health=true,HP=true,Dead=true,IsDead=true,
    Alive=true,IsAlive=true,EntityId=true,AnimalId=true,NetworkId=true,
    State=true,Status=true,LifeState=true
}
watchActorAttributes=function(model)
    if not model or not model:IsA("Model") or actorAttributeConnections[model]
        or not model:IsDescendantOf(Workspace) or U.playerCharacterAncestor(model) then return end
    -- Attach before positive health/species exists. Spawns may initially have
    -- 0 Health and thus fail U.potentialNPC's "alive" prerequisite.
    local n=model.Name:lower()
    local earlyRig=model:FindFirstChildOfClass("Humanoid")
        or model:FindFirstChildOfClass("AnimationController")
        or n:find("zombie",1,true) or n:find("undead",1,true)
        or U.explicitWolfName(n)
        or ((U.creatureViewAncestor(model) or
            U.containsAny(n,CONST.wildlifeNameTokens))
            and U.hasCreatureRig(model))
    if not (U.creatureViewAncestor(model) or earlyRig or U.potentialNPC(model)) then return end
    actorAttributeConnections[model]=model.AttributeChanged:Connect(function(key)
        if hub.active and model.Parent and actorAttrKeys[key] then
            queueCombatModel(model)
            queueWorldModel(model)
            local root=model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
                or model:FindFirstChild("Root") or model:FindFirstChild("Torso")
                or model:FindFirstChildWhichIsA("BasePart",true)
            local origin=U.espObserverPosition()
            if root and origin and (root.Position-origin).Magnitude<200 then
                queueUrgentCombat(model,"metadata")
            end
            if hub.runtime.targetDiscoveryCache then
                hub.runtime.targetDiscoveryCache.expires=0
            end
            hub.streamingGuard.actorAttributeEvents=(hub.streamingGuard.actorAttributeEvents or 0)+1
        end
    end)
end

-- StringValue/BoolValue metadata can change Value without emitting a model
-- AttributeChanged or DescendantAdded event. Subscribe only to named NPC
-- status/species values already inside plausible wildlife containers.
watchActorValue=function(value)
    if not value or not value:IsA("ValueBase") or actorValueConnections[value] then return end
    local name=value.Name
    if not actorAttrKeys[name] and name~="EntityId" and name~="AnimalId"
        and name~="NPCType" and name~="MobType" and name~="State"
        and name~="Status" and name~="LifeState" then return end
    local model=value:FindFirstAncestorOfClass("Model")
    if not model or U.playerCharacterAncestor(model) then return end
    local n=model.Name:lower()
    local plausible=U.creatureViewAncestor(model) or n:find("zombie",1,true)
        or n:find("undead",1,true) or U.potentialNPC(model)
    if not plausible then return end
    actorValueConnections[value]=value:GetPropertyChangedSignal("Value"):Connect(function()
        if not hub.active or not value.Parent then return end
        local parent=value:FindFirstAncestorOfClass("Model")
        for _=1,5 do
            if not parent or parent==Workspace then break end
            if parent:IsA("Model") then
                queueCombatModel(parent)
                queueWorldModel(parent)
                local root=U.getRoot(parent)
                local observer=U.espObserverPosition()
                if root and observer and (root.Position-observer).Magnitude<180 then
                    queueUrgentCombat(parent,"metadata")
                end
            end
            parent=parent.Parent and parent.Parent:FindFirstAncestorOfClass("Model") or nil
        end
        if hub.runtime.targetDiscoveryCache then hub.runtime.targetDiscoveryCache.expires=0 end
        hub.streamingGuard.actorValueEvents=(hub.streamingGuard.actorValueEvents or 0)+1
    end)
end

-- Bounded, perpetual DFS over the CURRENT replicated world. A one-shot join
-- scan cannot detect a model whose metadata changes later without descendants.
-- Nearby rescue above remains fast; this survey gives remote/unusual containers
-- eventual coverage without a giant GetDescendants allocation each cycle.
local globalActorSurvey={stack={},cycle=0,visited=0,models=0,queued=0}
hub.globalActorSurvey=globalActorSurvey
task.spawn(function()
    task.wait(3.5)
    while hub.active do
        if #globalActorSurvey.stack==0 then
            globalActorSurvey.stack=Workspace:GetChildren()
            globalActorSurvey.cycle+=1
        end
        local budget=U.deferBroadWorldScan() and 160 or 330
        for _=1,budget do
            local stack=globalActorSurvey.stack
            if #stack==0 then break end
            local node=stack[#stack]
            stack[#stack]=nil
            if node and node.Parent and node:IsDescendantOf(Workspace) then
                globalActorSurvey.visited+=1
                if node:IsA("Model") then
                    globalActorSurvey.models+=1
                    if U.potentialNPC(node) then
                        watchActorAttributes(node)
                        queueCombatModel(node)
                        queueWorldModel(node)
                        globalActorSurvey.queued+=1
                    elseif U.creatureViewAncestor(node) then
                        watchActorAttributes(node)
                    end
                end
                local children=node:GetChildren()
                for i=#children,1,-1 do stack[#stack+1]=children[i] end
            end
        end
        task.wait(U.deferBroadWorldScan() and 0.68 or 0.56)
    end
end)

-- CLOSE-THREAT SAFETY LANE: the broad 130-stud query often hits
-- MaxParts=260 among buildings and props, so it is NOT a reliable nearest
-- threat query. Query an uncapped small sphere and inspect ALL returned parts.
-- This lane is independent of global DFS and capped rescue scans.
local function plausibleImmediateThreat(model)
    if not model or not model:IsA("Model") or U.playerCharacterAncestor(model)
        or U.ownedCreature(model) then return false end
    local tracked=hub.combatTargets[model] or hub.trackedWorld[model]
    if tracked=="Mob" or tracked=="Elite" or tracked=="Boss" then return true end
    local n=model.Name:lower()
    if n:find("zombie",1,true) or n:find("undead",1,true)
        or U.containsAny(n,CONST.knownZombieTokens) then return true end
    if U.explicitWolfName(n)
        and model:FindFirstChildWhichIsA("BasePart",true) then return true end
    if U.modelSpecies(model)
        and model:FindFirstChildWhichIsA("BasePart",true) then return true end
    if model:GetAttribute("Hostile")==true or model:GetAttribute("NPC")==true
        or model:GetAttribute("Enemy")==true or model:GetAttribute("IsNPC")==true then
        return true
    end
    if model:FindFirstChildOfClass("Humanoid") or U.strongCreatureRig(model) then
        return true
    end
    -- An AnimationController alone makes a moving prop, not a combatant.
    if U.creatureViewAncestor(model) then
        return U.directEntityId(model)~=nil
            or U.hasCreatureRig(model)
            or U.containsAny(n,CONST.wildlifeNameTokens)
    end
    return false
end
-- On-demand coverage proof scans raw replicated physical assemblies, not
-- merely mobs already present in the ESP registry. Bounding-box hits are
-- rechecked against the actor's anchor distance to avoid very large props.
function hub:debugNearbyThreatGaps(radius)
    radius=math.clamp(tonumber(radius) or 75,20,150)
    local own=LocalPlayer.Character
    local root=own and U.getRoot(own)
    local camera=Workspace.CurrentCamera
    local origin=root and root.Position or (camera and camera.CFrame.Position)
    local result={version=VERSION,radius=radius,available=origin~=nil,
        scannedParts=0,plausibleModels=0,identified=0,classified=0,visible=0,
        withoutRoot=0,unclassified=0,missingVisual=0,deadOrDormant=0,
        samples={},limitedToReplicatedInstances=true}
    if not origin then return result end
    local overlap=OverlapParams.new()
    overlap.FilterType=Enum.RaycastFilterType.Exclude
    overlap.FilterDescendantsInstances=own and {own} or {}
    overlap.MaxParts=0
    local ok,parts=pcall(function()
        return Workspace:GetPartBoundsInRadius(origin,radius,overlap)
    end)
    if not ok or type(parts)~="table" then result.queryFailed=true return result end
    result.scannedParts=#parts
    local seen={}
    for _,part in ipairs(parts) do
        local model=part:FindFirstAncestorOfClass("Model")
        for _=1,5 do
            if not model or model==Workspace then break end
            if not seen[model] then
                seen[model]=true
                if plausibleImmediateThreat(model) then
                    local actorRoot=U.getRoot(model)
                    local distance=actorRoot and (actorRoot.Position-origin).Magnitude
                        or (part.Position-origin).Magnitude
                    if distance<=radius+12 then
                        result.plausibleModels+=1
                        local cat=hub.combatTargets[model] or hub.trackedWorld[model]
                        local alive=U.alive(model)
                        local tracked=cat=="Mob" or cat=="Elite" or cat=="Boss"
                        local marked=hub.highlights[model]
                        local backup=hub.emergencyMarkers[model]
                        local outline=marked and marked.Parent and marked.Adornee==model
                            and marked.Enabled and marked.OutlineTransparency<1
                        local ring=backup and backup.Parent and backup.Adornee and backup.Enabled
                        local state=not alive and "DEAD_OR_DORMANT"
                            or not actorRoot and "NO_ROOT"
                            or not tracked and "UNCLASSIFIED"
                            or not (outline or ring) and "NO_VISUAL"
                            or "COVERED"
                        if state=="DEAD_OR_DORMANT" then result.deadOrDormant+=1
                        elseif state=="NO_ROOT" then result.withoutRoot+=1
                        elseif state=="UNCLASSIFIED" then result.unclassified+=1
                        elseif state=="NO_VISUAL" then result.missingVisual+=1
                        else result.visible+=1 end
                        if tracked then result.classified+=1 end
                        if #result.samples<18 and state~="COVERED" then
                            result.samples[#result.samples+1]={
                                name=tostring(model.Name):sub(1,65),
                                stage=state,distance=math.floor(distance+0.5),
                                category=cat or "UNCLASSIFIED",
                                replicated=actorRoot~=nil,outlined=not not outline,
                                backup=not not ring,
                            }
                        end
                    end
                end
            end
            local parent=model.Parent
            model=parent and (parent:IsA("Model") and parent
                or parent:FindFirstAncestorOfClass("Model")) or nil
        end
    end
    return result
end

task.spawn(function()
    local overlap=OverlapParams.new()
    overlap.FilterType=Enum.RaycastFilterType.Exclude
    overlap.MaxParts=0 -- 0 means uncapped; NEVER silently drop a close zombie.
    while hub.active do
        local t0=now()
        if cfg.visuals.hostiles~=false then
            local char=LocalPlayer.Character
            local own=char and U.getRoot(char)
            local camera=Workspace.CurrentCamera
            local origin=own and own.Position or (camera and camera.CFrame.Position)
            if origin then
                local ignore={}
                if char then ignore[#ignore+1]=char end
                if camera then ignore[#ignore+1]=camera end
                overlap.FilterDescendantsInstances=ignore
                local ok,parts=pcall(function()
                    return Workspace:GetPartBoundsInRadius(origin,48,overlap)
                end)
                urgentStats.nearPasses+=1
                if ok and type(parts)=="table" then
                    urgentStats.nearParts=#parts
                    urgentStats.nearMax=math.max(urgentStats.nearMax,#parts)
                    local seen={}
                    local added=0
                    for index,part in ipairs(parts) do
                        -- Yield through dense bases; never cap the safety sphere.
                        if index%220==0 then task.wait() end
                        local model=part:FindFirstAncestorOfClass("Model")
                        for level=1,4 do
                            if not model or model==Workspace then break end
                            if not seen[model] then
                                seen[model]=true
                                if plausibleImmediateThreat(model) then
                                    urgentStats.nearCandidateModels+=1
                                    local covered=hasAnyThreatVisual(model)
                                    if not covered and now()>=(urgentNextAttempt[model] or 0) then
                                        urgentStats.missingMarkers+=1
                                        local cat=hub.combatTargets[model] or hub.trackedWorld[model]
                                        local root=U.getRoot(model)
                                        local failure=not cat and "UNCLASSIFIED"
                                            or not root and "ROOT NOT REPLICATED"
                                            or "VISUAL NOT READY"
                                        if failure=="UNCLASSIFIED" then urgentStats.unclassified+=1 end
                                        if failure=="ROOT NOT REPLICATED" then urgentStats.withoutRoot+=1 end
                                        local last=urgentLastGap[model]
                                        if not last or last.reason~=failure or now()-last.at>=1.3 then
                                            urgentLastGap[model]={reason=failure,at=now()}
                                            local history=hub.urgentGapHistory
                                            history[#history+1]={age=math.floor(now()*10)/10,
                                                name=tostring(model.Name):sub(1,70),
                                                state=failure,category=cat or "UNKNOWN",
                                                distance=root and math.floor((root.Position-origin).Magnitude) or nil}
                                            if #history>24 then table.remove(history,1) end
                                        end
                                        queueUrgentCombat(model,"close")
                                        added+=1
                                    end
                                end
                            end
                            local parent=model.Parent
                            if parent and parent:IsA("Model") then
                                model=parent
                            elseif parent then
                                model=parent:FindFirstAncestorOfClass("Model")
                            else
                                model=nil
                            end
                        end
                    end
                    urgentStats.nearProcessed+=added
                else
                    urgentStats.nearQueryErrors+=1
                end
                urgentStats.lastAt=now()
                urgentStats.coveragePasses+=1
            end
        end
        -- Small-sphere query has no MaxParts starvation. Adapt cadence during
        -- heavy streaming, but keep prompt detection even in busy sections.
        local delay=U.deferBroadWorldScan() and 0.28 or 0.18
        if urgentStats.nearParts>1200 then delay=math.max(delay,0.35) urgentStats.backoffs+=1 end
        U.profileWork("closeThreatLane",t0)
        task.wait(delay)
    end
end)

-- Dedicated ESP recovery. Metadata-only zombies can appear in a view
-- container long before their species name/attributes arrive; an unrelated
-- collision part may also be the first nearby part streamed. Independently
-- revisit verified wildlife containers and nearby physical actor assemblies.
local threatRescueStats={
    passes=0,nearby=0,nearParts=0,outerParts=0,
    nearSaturated=0,outerSaturated=0,views=0,queued=0,lastAt=0
}
hub.threatRescueStats=threatRescueStats
local viewSweepCursor=setmetatable({}, {__mode="k"})
local viewFolderSweepCursor=1 -- never starve later streamed creature containers
-- Each CollectionService tag keeps its own cursor. When many zombies share a
-- tag, repeatedly scanning [1..50] silently starved those later in the list.
local taggedThreatSweepCursor={}
-- Recovery for nested/numbered zombie view containers. Rolling cursors keep
-- later streamed zombies from starving on densely populated sections.
local nestedZombieCursor=setmetatable({}, {__mode="k"})
local function rescueNestedThreat(node,maxCount)
    if not node or not node.Parent then return 0 end
    -- A live zombie may be under multiple numbered folders. Descend up to
    -- six wrappers, advancing independent cursors rather than reading first-N.
    local found,visited=0,0
    local queue={{node=node,depth=0}}
    local cursor=1
    local maxVisits=math.max(8,maxCount*5)
    while cursor<=#queue and found<maxCount and visited<maxVisits do
        local entry=queue[cursor]
        cursor+=1
        local current=entry.node
        if current and current.Parent then
            if current:IsA("Model") and plausibleImmediateThreat(current)
                and U.potentialNPC(current) then
                watchActorAttributes(current)
                queueWorldModel(current)
                queueCombatModel(current)
                found+=1
            end
            if entry.depth<6 and (current:IsA("Model") or current:IsA("Folder")) then
                local children=current:GetChildren()
                local count=#children
                if count>0 then
                    local start=nestedZombieCursor[current] or 1
                    local countRead=math.min(count,7,maxVisits-visited)
                    for j=0,countRead-1 do
                        local candidate=children[((start+j-1)%count)+1]
                        visited+=1
                        if candidate:IsA("Model") or candidate:IsA("Folder") then
                            queue[#queue+1]={node=candidate,depth=entry.depth+1}
                        end
                    end
                    nestedZombieCursor[current]=((start+countRead-1)%count)+1
                end
            end
        end
    end
    return found
end
task.spawn(function()
    local overlap=OverlapParams.new()
    overlap.FilterType=Enum.RaycastFilterType.Exclude
    while hub.active do
        local rescueStartedAt=now()
        if cfg.visuals.hostiles~=false then
            local own=LocalPlayer.Character and U.getRoot(LocalPlayer.Character)
            local camera=Workspace.CurrentCamera
            local origin=own and own.Position or (camera and camera.CFrame.Position)
            local queued=0
            if origin then
                local ignore={}
                if LocalPlayer.Character then ignore[#ignore+1]=LocalPlayer.Character end
                if camera then ignore[#ignore+1]=camera end
                overlap.FilterDescendantsInstances=ignore
                local seen={}
                local inspected=0
                local function scanNearby(radius,partLimit,modelBudget)
                    if radius<=0 or inspected>=modelBudget then return 0 end
                    overlap.MaxParts=partLimit
                    local ok,parts=pcall(function()
                        return Workspace:GetPartBoundsInRadius(origin,radius,overlap)
                    end)
                    if not ok or type(parts)~="table" then return 0 end
                    for _,part in ipairs(parts) do
                        local model=part:FindFirstAncestorOfClass("Model")
                        for _=1,4 do
                            if not model or model==Workspace then break end
                            if not seen[model] then
                                seen[model]=true
                                inspected+=1
                                if plausibleImmediateThreat(model)
                                    and U.potentialNPC(model) then
                                    queueCombatModel(model)
                                    queueWorldModel(model)
                                    queued+=1
                                end
                            end
                            local parent=model.Parent
                            if parent and parent:IsA("Model") then
                                model=parent
                            elseif parent then
                                model=parent:FindFirstAncestorOfClass("Model")
                            else
                                model=nil
                            end
                        end
                        if inspected>=modelBudget then break end
                    end
                    return #parts
                end
                -- Always scan the imminent-threat radius first. A single broad
                -- physics query can be filled with buildings/props, starving a
                -- nearby zombie that is about to enter melee range.
                -- The 48-stud urgent lane is uncapped and independently maintained.
                -- This wider pass is fallback coverage, not a critical attack timer.
                local closeRadius=125
                threatRescueStats.nearParts=scanNearby(closeRadius,185,85)
                if threatRescueStats.nearParts>=185 then
                    threatRescueStats.nearSaturated+=1
                end
                -- The wider pass runs every second cycle to keep long matches
                -- responsive even in large settlements.
                local outerEvery=U.deferBroadWorldScan() and 6
                    or math.max(3,U.outerScanEvery(hub.performance.avgFrameMs))
                if outerEvery>2 then hub.performance.outerScanBackoffs+=1 end
                if threatRescueStats.passes%outerEvery==0 then
                    local outerRadius=480 -- local rescue only; full-map instances arrive via streams/scans
                    threatRescueStats.outerParts=scanNearby(outerRadius,190,125)
                    if threatRescueStats.outerParts>=190 then
                        threatRescueStats.outerSaturated+=1
                    end
                end
                threatRescueStats.nearby=inspected
            end
            -- Round-robin, not first-N forever: cover all streamed numeric
            -- wildlife views even on densely populated maps.
            -- Bounded round-robin over all streamed creature containers.
            -- A fixed first-12 scan misses later sections forever; scanning
            -- every container on each pass can stall dense terrain streaming.
            local views={}
            for _,container in ipairs(Workspace:GetChildren()) do
                local n=container.Name:lower()
                local simple=n:gsub("[%s_%-]","")
                local namedActors=simple=="zombies" or simple=="npcs"
                    or simple=="mobs" or simple=="enemies"
                    or simple=="creatures" or simple=="animals"
                if (container:IsA("Folder") or container:IsA("Model"))
                    and (namedActors or (n:find("view",1,true)
                        and (n:find("wild",1,true) or n:find("animal",1,true)
                            or n:find("zombie",1,true) or n:find("creature",1,true)
                            or n:find("npc",1,true) or n:find("mob",1,true)
                            or n:find("enemy",1,true)))) then
                    views[#views+1]=container
                end
            end
            local seenViews=math.min(U.deferBroadWorldScan() and 4 or 7,#views)
            for offset=0,seenViews-1 do
                local idx=((viewFolderSweepCursor+offset-1)%#views)+1
                local container=views[idx]
                local children=container:GetChildren()
                local count=#children
                if count>0 then
                    local startIndex=viewSweepCursor[container] or 1
                    local budget=math.min(U.deferBroadWorldScan() and 25 or 55,count)
                    for step=0,budget-1 do
                        local index=((startIndex+step-1)%count)+1
                        local model=children[index]
                        if model and (model:IsA("Model") or model:IsA("Folder")) then
                            queued+=rescueNestedThreat(model,3)
                        end
                    end
                    viewSweepCursor[container]=((startIndex+budget-1)%count)+1
                end
            end
            if #views>0 then
                viewFolderSweepCursor=((viewFolderSweepCursor+seenViews-1)%#views)+1
            end
            threatRescueStats.views=seenViews
            -- Roblox server scripts can tag zombies without naming the model.
            -- Sweep the explicit hostile tags at a lower cadence (not per frame).
            if threatRescueStats.passes%5==0 then
                for _,tag in ipairs({"Zombie","Zombies","Mob","NPC","Enemy","Hostile","Creature"}) do
                    local ok,tagged=pcall(function() return CollectionService:GetTagged(tag) end)
                    if ok and type(tagged)=="table" and #tagged>0 then
                        local count=#tagged
                        local start=taggedThreatSweepCursor[tag] or 1
                        local budget=math.min(count,U.deferBroadWorldScan() and 18 or 36)
                        for step=0,budget-1 do
                            local index=((start+step-1)%count)+1
                            local node=tagged[index]
                            if node and node.Parent then
                                local model=node:IsA("Model") and node
                                    or node:FindFirstAncestorOfClass("Model")
                                if model and plausibleImmediateThreat(model)
                                    and U.potentialNPC(model) then
                                    queueCombatModel(model)
                                    queueWorldModel(model)
                                    queued+=1
                                end
                            end
                        end
                        taggedThreatSweepCursor[tag]=((start+budget-1)%count)+1
                    end
                end
            end
            threatRescueStats.passes+=1
            threatRescueStats.queued+=queued
            threatRescueStats.lastAt=now()
        end
        U.profileWork("threatRescue",rescueStartedAt)
        local profile=hub.performance.subsystems.threatRescue
        local busy=U.deferBroadWorldScan()
            or (profile and profile.avgMs and profile.avgMs>8)
        threatRescueStats.adaptiveDelay=busy and 1.50 or 1.05
        task.wait(threatRescueStats.adaptiveDelay)
    end
end)
-- Do not invalidate the entire aim target list for every bullet tracer,
-- particle, decoration part, or short-lived effect added to Workspace.
function U.targetCacheRelevantDescendant(d)
    if d:IsA("Model") or d:IsA("Humanoid") or d:IsA("AnimationController") then
        return true
    end
    if d:IsA("BasePart") then
        local n=d.Name:lower()
        return n=="head" or n=="humanoidrootpart" or n=="rootpart"
            or n=="root" or n=="torso" or n=="uppertorso"
            or n=="lowertorso" or n=="body" or n=="chest"
            or n=="muzzle" or n=="snout" or n=="skull"
            or n=="face" or n=="pelvis" or n=="hips"
            or n=="lower torso"
    end
    if d:IsA("ValueBase") then
        local n=d.Name:lower()
        return n=="species" or n=="animalspecies" or n=="entityspecies"
            or n=="mobspecies" or n=="npcspecies" or n=="animaltype"
            or n=="health" or n=="hp" or n=="hitpoints" or n=="entityid"
            or n=="animalid" or n=="mobtype" or n=="npctype"
            or n=="alive" or n=="isalive" or n=="hostile"
            or n=="dead" or n=="isdead" or n=="state" or n=="status"
    end
    return false
end
connect(Workspace.DescendantAdded,function(d)
    markOutlineAssemblyChanged(d)
    if d:IsA("Model") then
        watchActorAttributes(d)
        local guard=hub.streamingGuard
        guard.recentModelAdds+=1
        guard.modelAddsTotal+=1
    end
    if U.targetCacheRelevantDescendant(d) and hub.runtime.targetDiscoveryCache then
        hub.runtime.targetDiscoveryCache.expires=0
    end
    if d:IsA("BillboardGui") then U.registerPinnedBillboard(d) end
    if d:IsA("ValueBase") then watchActorValue(d) end
    if d:IsA("Model") or (d:IsA("BasePart") and (isSleepingBag(d) or isAirdrop(d))) then
        queueWorldModel(d)
    end
    -- Queue model reclassification once per streaming batch. Late health,
    -- humanoid and species metadata still refresh ancestors up to four levels.
    if U.targetCacheRelevantDescendant(d) then
        local node=d:IsA("Model") and d or d.Parent
        for _=1,4 do
            if not node or node==Workspace then break end
            if node:IsA("Model") then
                queueCombatModel(node)
                -- Humanoid/head/rig stream-in near the player gets an urgent
                -- priority pass instead of waiting behind decorative models.
                if plausibleImmediateThreat(node) then
                    watchActorAttributes(node)
                    local root=node.PrimaryPart or node:FindFirstChild("HumanoidRootPart")
                        or node:FindFirstChild("Root") or node:FindFirstChild("Torso")
                        or node:FindFirstChildWhichIsA("BasePart",true)
                    local origin=U.espObserverPosition()
                    if root and origin and (root.Position-origin).Magnitude<200 then
                        queueUrgentCombat(node,"stream")
                    end
                end
            end
            node=node.Parent
        end
    end
end)
connect(Workspace.DescendantRemoving,function(d)
    markOutlineAssemblyChanged(d)
    if d:IsA("Model") and actorAttributeConnections[d] then
        pcall(function() actorAttributeConnections[d]:Disconnect() end)
        actorAttributeConnections[d]=nil
    end
    if d:IsA("ValueBase") and actorValueConnections[d] then
        pcall(function() actorValueConnections[d]:Disconnect() end)
        actorValueConnections[d]=nil
    end
    if d:IsA("Model") then
        pendingUrgentCombat[d]=nil
        urgentNextAttempt[d]=nil
        urgentFirstSeen[d]=nil
        urgentLastGap[d]=nil
        urgentRetryAttempts[d]=nil
    end
    if U.targetCacheRelevantDescendant(d) and hub.runtime.targetDiscoveryCache then
        hub.runtime.targetDiscoveryCache.expires=0
    end
    if hub.trackedWorld[d] then hub.trackedWorld[d]=nil clearVisual(d) end
    if d:IsA("Model") then
        if Players:GetPlayerFromCharacter(d) then clearVisual(d) end
        U.releaseDeathWatch(d)
        if U.registryForget then U.registryForget(d,"Workspace removal") end
        pendingWorldModels[d]=nil
        pendingCombatModels[d]=nil
        healthObjectCache[d]=nil
        creatureIdCache[d]=nil
        occupiedSeatCache[d]=nil
        displayNames[d]=nil
        displayNameCache[d]=nil
        headAimCache[d]=nil
        if hub.lastTarget==d then hub.lastTarget=nil end
    end
    hub.combatCandidates[d]=nil
    hub.combatTargets[d]=nil
    hub.runtime.candidateClassifyDue[d]=nil
    airdropStateCache[d]=nil
end)

local function setWorldESP(value)
    cfg.visuals.worldESP=value~=false
    if not cfg.visuals.worldESP then
        -- Do not clear live zombie/wolf/animal markers when hiding loot/world
        -- objects. Their dedicated Hostile PvE toggle owns those visuals.
        for obj,cat in pairs(hub.trackedWorld) do
            if not isThreatVisual(cat) then clearVisual(obj) end
        end
    end
end
hub.setWorldESP=setWorldESP

-- On-demand, read-only inspection of streamed character equipment. It never
-- edits transparency, meshes, accessories, clothing, or Roblox avatar settings.
function hub:debugPlayerAppearance(maxDistance)
    maxDistance=math.clamp(tonumber(maxDistance) or 550,60,2000)
    local char=LocalPlayer.Character
    local ownRoot=char and (char:FindFirstChild("HumanoidRootPart") or U.getRoot(char))
    local players={}
    for _,player in ipairs(Players:GetPlayers()) do
        if player~=LocalPlayer and player.Character then
            local model=player.Character
            local root=model:FindFirstChild("HumanoidRootPart")
                or model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")
            local distance=(root and ownRoot) and (root.Position-ownRoot.Position).Magnitude or math.huge
            if distance<=maxDistance then
                local appearance={
                    name=player.Name, distance=math.floor(distance+0.5),
                    nativeHead=model:FindFirstChild("Head")~=nil,
                    nativeRoot=model:FindFirstChild("HumanoidRootPart")~=nil,
                    accessories=0, layeredClothing=0, meshParts=0,
                    visibleParts=0, invisibleParts=0, localHiddenParts=0,
                    suspectedArmourModels=0, clothing=0,
                    outline=hub.highlights[model]~=nil,
                    tag=hub.tags[model]~=nil,
                    tagAnchor=hub.tags[model] and hub.tags[model].Adornee and hub.tags[model].Adornee.Name or nil,
                }
                local descendants=model:GetDescendants()
                appearance.descendants=#descendants
                for i=1,math.min(#descendants,650) do
                    local d=descendants[i]
                    if d:IsA("Accessory") then appearance.accessories+=1 end
                    if d:IsA("WrapLayer") then appearance.layeredClothing+=1 end
                    if d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic") then appearance.clothing+=1 end
                    if d:IsA("Model") then
                        local name=d.Name:lower()
                        if name:find("armor",1,true) or name:find("armour",1,true)
                            or name:find("helmet",1,true) or name:find("vest",1,true) then
                            appearance.suspectedArmourModels+=1
                        end
                    end
                    if d:IsA("BasePart") then
                        if d:IsA("MeshPart") then appearance.meshParts+=1 end
                        if d.Transparency>=0.98 then appearance.invisibleParts+=1
                        else appearance.visibleParts+=1 end
                        if d.LocalTransparencyModifier>=0.98 then appearance.localHiddenParts+=1 end
                    end
                end
                players[#players+1]=appearance
            end
        end
    end
    table.sort(players,function(a,b) return a.distance<b.distance end)
    while #players>12 do table.remove(players) end
    return {version=VERSION,range=maxDistance,count=#players,players=players}
end

-- Zero is the explicit unlimited policy for client-replicated players.
-- Positive ranges remain meaningful to independently limited world objects.
function U.playerEspWithinRange(distance,range)
    return type(distance)=="number" and distance>=0
        and distance<math.huge and type(range)=="number"
        and range>=0 and (range==0 or distance<=range)
end
local function updatePlayerVisual(player,ownRoot)
    local model=player.Character
    if not model then return end
    if not U.alive(model) then clearVisual(model) return end
    if not cfg.visuals.players then clearVisual(model) return end
    local root=U.getRoot(model)
    ownRoot=ownRoot or (LocalPlayer.Character and U.getRoot(LocalPlayer.Character))
    local observer=U.espObserverPosition()
    -- Player ESP is unbounded for available client-side characters.
    -- No client-side technique can invent a server-only character location.
    if not root or not observer then
        -- A stream-in/stream-out frame is not a death event. Preserve an
        -- existing player marker briefly instead of blinking the enemy away.
        local last=hub.runtime.playerEspLastRootAt and hub.runtime.playerEspLastRootAt[model] or 0
        if now()-last>1.1 then clearVisual(model) end
        return
    end
    if not U.playerEspWithinRange((root.Position-observer).Magnitude,cfg.visuals.playerRange) then
        clearVisual(model)
        return
    end
    hub.runtime.playerEspLastRootAt=hub.runtime.playerEspLastRootAt
        or setmetatable({}, {__mode="k"})
    hub.runtime.playerEspLastRootAt[model]=now()
    local category=isFriendly(player) and "FriendlyPlayer" or "EnemyPlayer"
    U.registryUpsert(model,category,player,"player-visual")
    local distance=(root.Position-observer).Magnitude
    local h=addHighlight(model,category,distance)
    if h then h.OutlineColor=colours[category] end
    -- Player safety sentinel is independent of Highlight rendering and
    -- name-tag preferences; even an engine-hidden outline leaves a tiny
    -- always-on-top hollow ring. It never changes the player's rig/armour.
    ensureEmergencyMarker(model,category,distance)
    if cfg.visuals.playerTags then
        local dist=math.floor(distance+0.5)
        local tagRange=cfg.visuals.playerRange
        if tagRange==0 or dist<=tagRange then
            local nameText=dist>1800 and player.Name
                or string.format("%s  •  %d",player.Name,dist)
            addTag(model,category,nameText,tagRange,10)
        else
            removeTag(model)
        end
    else removeTag(model) end
end
connect(Players.PlayerRemoving,function(player)
    if player.Character then clearVisual(player.Character) end
end)

updateWorldVisual=function(obj,category,ownRoot)
    if not obj.Parent or U.playerCharacterAncestor(obj) then
        clearVisual(obj)
        hub.trackedWorld[obj]=nil
        return
    end
    -- Stale world/ESP records can remain after an unlabeled native mount
    -- becomes linked to our rider. Evict them before adding any visual.
    if (category=="Boss" or category=="Elite" or category=="Mob")
        and U.ownedCreature(obj) then
        clearVisual(obj)
        hub.trackedWorld[obj]=nil
        hub.combatTargets[obj]=nil
        hub.combatCandidates[obj]=nil
        if hub.lastTarget==obj then hub.lastTarget=nil end
        if hub.runtime.targetDiscoveryCache then
            hub.runtime.targetDiscoveryCache.expires=0
        end
        return
    end
    if (category=="Boss" or category=="Elite" or category=="Mob")
        and U.corpseEvidence(obj) then
        hub.trackedWorld[obj]="LootBody"
        hub.combatTargets[obj]=nil
        hub.combatCandidates[obj]=nil
        category="LootBody"
    end
    if (category=="Boss" or category=="Elite" or category=="Mob") and not U.alive(obj) then
        clearVisual(obj)
        hub.combatTargets[obj]=nil
        hub.trackedWorld[obj]=nil
        return
    end
    if not U.worldVisualCategoryEnabled(category,cfg.visuals.worldESP,
        cfg.visuals.hostiles) then clearVisual(obj) return end
    local root=tagAnchor(obj)
    local observer=U.espObserverPosition()
    if not observer or not root then
        clearVisual(obj)
        return
    end
    local distFromObserver=(root.Position-observer).Magnitude
    if not U.playerEspWithinRange(distFromObserver,cfg.visuals.maxDistance) then
        clearVisual(obj)
        return
    end
    local enabled = category=="LootBody"
        or (category=="SleepingBag" and cfg.visuals.sleepingBags) or (category=="Airdrop" and cfg.visuals.airdrops)
        or ((category=="Boss" or category=="Elite" or category=="Mob") and cfg.visuals.hostiles)
    if not enabled then clearVisual(obj) return end
    local visualCategory=category
    local dropState=nil
    if category=="Airdrop" then
        dropState=airdropState(obj)
        if dropState=="OPENED" then visualCategory="AirdropOpened" end
    end
    if category=="Boss" or category=="Elite" or category=="Mob" then
        U.registryUpsert(obj,category,nil,"mob-visual")
    end
    local h=addHighlight(obj,visualCategory,distFromObserver)
    if h then h.OutlineColor=colours[visualCategory] or Color3.new(1,1,1) end
    if category=="Boss" or category=="Elite" or category=="Mob" then
        -- Outlines may be denied by the finite Highlight budget, or silently
        -- not render after streamed rig changes. Keep an independent ring.
        ensureEmergencyMarker(obj,visualCategory,distFromObserver)
    else
        removeEmergencyMarker(obj)
    end
    local wantsTag=(category=="SleepingBag" or category=="Airdrop" or category=="LootBody") and cfg.visuals.worldTags
        or ((category=="Boss" or category=="Elite" or category=="Mob") and cfg.visuals.hostileTags)
    if wantsTag then
        local dist=math.floor(distFromObserver+0.5)
        local isAimTarget=hub.lastTarget==obj and (hub.aimState=="LOCK" or hub.aimState=="PULL" or hub.aimState=="HOLD")
        local tagRange,text,textSize
        if category=="LootBody" then
            tagRange=U.visualLabelRange(cfg.visuals.maxDistance,1000)
            local sourceName=tostring(U.creatureDisplayName(obj) or obj.Name)
            if U.corpseName(sourceName) then sourceName="BODY" end
            text="LOOT BODY  •  "..string.upper(sourceName)
            if dist<=300 then text=text.."  •  "..dist end
            textSize=10
        elseif category=="SleepingBag" then
            tagRange=U.visualLabelRange(cfg.visuals.maxDistance,500)
            text=dist<=180 and ("SLEEPING BAG  •  "..dist) or "SLEEPING BAG"
            textSize=10
        elseif category=="Airdrop" then
            tagRange=U.visualLabelRange(cfg.visuals.maxDistance,1400)
            text="AIRDROP  "..tostring(dropState or "UNKNOWN")
            if dist<=350 then text=text.."  •  "..dist end
            textSize=10
        else
            local name=string.upper(U.creatureDisplayName(obj))
            if isAimTarget then
                tagRange=U.visualLabelRange(cfg.visuals.maxDistance,800)
                text="▶  "..name.."  •  "..dist
                textSize=11
            elseif category=="Boss" then
                tagRange=U.visualLabelRange(cfg.visuals.maxDistance,650)
                text=dist<=250 and (name.."  •  "..dist) or name
                textSize=10
            elseif category=="Elite" then
                tagRange=U.visualLabelRange(cfg.visuals.maxDistance,450)
                text=dist<=220 and (name.."  •  "..dist) or name
                textSize=10
            else
                -- Ordinary mobs/animals keep their outline at full ESP range, but
                -- labels only appear nearby. This is the main video-guided clutter fix.
                tagRange=U.visualLabelRange(cfg.visuals.maxDistance,175)
                text=name.."  •  "..dist
                textSize=10
            end
        end
        if tagRange==0 or dist<=tagRange then
            addTag(obj,visualCategory,text,tagRange,textSize)
        else
            removeTag(obj)
        end
    else removeTag(obj) end
end

-- ESP reconciliation is separate from initial discovery and aiming.
-- The registry remains the canonical actor membership source; only a small
-- nearest-first batch of missing outlines is retried each cycle.
function hub:debugEspReliability()
    local observer=U.espObserverPosition()
    local people={eligible=0,outlined=0,backup=0,missingBoth=0,withoutRoot=0,examples={}}
    for _,player in ipairs(Players:GetPlayers()) do
        if player~=LocalPlayer and player.Character then
            local model=player.Character
            if model.Parent and U.alive(model) then
                local root=U.getRoot(model)
                if root and observer then
                    people.eligible+=1
                    local h=hub.highlights[model]
                    local b=hub.emergencyMarkers[model]
                    local outline=h and h.Parent and h.Adornee==model and h.Enabled
                    local backup=b and b.Parent and b.Adornee
                    if outline then people.outlined+=1 end
                    if backup then people.backup+=1 end
                    if not outline and not backup then
                        people.missingBoth+=1
                        if #people.examples<6 then people.examples[#people.examples+1]=player.Name end
                    end
                else
                    people.withoutRoot+=1
                end
            end
        end
    end
    return {version=VERSION,player=people,
        recentGaps=deepCopy(hub.urgentGapHistory),
        closeThreat={
            passes=urgentStats.nearPasses,parts=urgentStats.nearParts,maxParts=urgentStats.nearMax,
            queued=urgentStats.queued,attempted=urgentStats.attempted,
            classified=urgentStats.classified,visuals=urgentStats.visuals,
            skipped=urgentStats.skipped,queryErrors=urgentStats.nearQueryErrors,
            candidates=urgentStats.nearCandidateModels,backoffs=urgentStats.backoffs,
            noMarker=urgentStats.missingMarkers,unclassified=urgentStats.unclassified,
            withoutRoot=urgentStats.withoutRoot,repairFailed=urgentStats.repairFailed,
            maxQueue=urgentStats.maxQueue,avgVisibleMs=urgentStats.avgVisibleMs,
            retried=urgentStats.retried,
            retryExhausted=urgentStats.retryExhausted,
            classificationRetries=urgentStats.classificationRetries,
            markerRetries=urgentStats.markerRetries},
        highlightBudget=MAX_HUB_OUTLINES,
        geometryRefreshes=hub.highlightStats.geometryRefreshes or 0,
        surveyCycles=globalActorSurvey.cycle,
        surveyVisited=globalActorSurvey.visited,
        surveyQueued=globalActorSurvey.queued,
        actorAttributeEvents=hub.streamingGuard.actorAttributeEvents or 0,
        viewScanDepth=6}
end

local espNextRepair=setmetatable({}, {__mode="k"})
function U.espRepairPriority(record,distance)
    if record and record.userId then return 3 end
    if distance<180 then return 2 end
    return 1
end
task.spawn(function()
    while hub.active do
        local stats=hub.espReconcile
        local t=now()
        stats.passes+=1
        local own=LocalPlayer.Character and U.getRoot(LocalPlayer.Character)
        local observer=U.espObserverPosition()
        local candidates={}
        local scanned,missing=0,0
        if observer then
            for model,record in pairs(hub.entityRegistry.records) do
                scanned+=1
                if record and record.state=="alive" and model and model.Parent
                    and (record.userId or not U.ownedCreature(model))
                    and (record.userId and cfg.visuals.players
                        or (not record.userId and U.worldVisualCategoryEnabled(record.category,
                            cfg.visuals.worldESP,cfg.visuals.hostiles)))
                    and not hasAnyThreatVisual(model)
                    and t>=(espNextRepair[model] or 0) then
                    local root=U.getRoot(model)
                    if root then
                        local distance=(root.Position-observer).Magnitude
                        local coverage=record.userId and cfg.visuals.playerRange
                            or cfg.visuals.maxDistance
                        if U.playerEspWithinRange(distance,coverage) then
                            missing+=1
                            candidates[#candidates+1]={
                                model=model,record=record,distance=distance,
                                priority=U.espRepairPriority(record,distance)
                            }
                        end
                    end
                end
            end
            table.sort(candidates,function(a,b)
                if a.priority~=b.priority then return a.priority>b.priority end
                return a.distance<b.distance
            end)
            local batch=math.min(#candidates,U.deferBroadWorldScan() and 12 or 40)
            if batch<#candidates then hub.streamingGuard.reconcileBackoffs+=1 end
            for i=1,batch do
                local item=candidates[i]
                local model=item.model
                espNextRepair[model]=t+0.75
                local aliveOk,isAlive=U.safeSubsystemCall("reconcileAlive",U.alive,model)
                if aliveOk and isAlive and model.Parent then
                    stats.attempts+=1
                    if item.record.userId then
                        local player=Players:GetPlayerByUserId(item.record.userId)
                        if player and player.Character==model then
                            U.safeSubsystemCall("reconcilePlayer",updatePlayerVisual,player,own)
                        end
                    else
                        hub.trackedWorld[model]=item.record.category
                        U.safeSubsystemCall("reconcileWorld",updateWorldVisual,
                            model,item.record.category,own)
                    end
                    if hasAnyThreatVisual(model) then stats.repaired+=1 end
                end
            end
            stats.skipped+=math.max(0,#candidates-batch)
        end
        stats.scanned=scanned
        stats.missing=missing
        task.wait(0.60)
    end
end)
-- Plan a bounded visual frame without sorting every distant/decorative
-- object. Reserve a fifth of each busy frame for far progress so nearby
-- hostiles cannot indefinitely starve full-sector ESP.
function U.planWorldVisualJobs(due,budget,cursor)
    budget=math.max(0,math.floor(tonumber(budget) or 0))
    local close,ordinary={},{}
    for _,job in ipairs(due or {}) do
        if job.hostile and job.distance<240 then
            close[#close+1]=job
        else
            ordinary[#ordinary+1]=job
        end
    end
    table.sort(close,function(a,b) return a.distance<b.distance end)
    local selected={}
    local keepOrdinary=(#ordinary>0 and #close>0)
        and math.max(1,math.floor(budget*0.20)) or 0
    local priorityCount=math.min(#close,math.max(0,budget-keepOrdinary))
    for i=1,priorityCount do selected[#selected+1]=close[i] end
    local newCursor=1
    if #ordinary>0 then
        local index=(math.floor(tonumber(cursor) or 1)-1)%#ordinary+1
        local take=math.min(#ordinary,math.max(0,budget-#selected))
        for _=1,take do
            selected[#selected+1]=ordinary[index]
            index=(index%#ordinary)+1
        end
        newCursor=index
    end
    -- If the frame had fewer distant items, use remaining slots for other
    -- close threats rather than wasting the time budget.
    for i=priorityCount+1,#close do
        if #selected>=budget then break end
        selected[#selected+1]=close[i]
    end
    return selected,newCursor,#close,#ordinary
end

local visualNextUpdate=setmetatable({}, {__mode="k"})
local combatRefreshDue=setmetatable({}, {__mode="k"})
local combatVisualRetryDue=setmetatable({}, {__mode="k"})
task.spawn(function()
    local nextPlayerRefresh=0
    local nextCombatRefresh=0
    local nextNameRefresh=0
    while hub.active do
        local visualStartedAt=now()
        local t=now()
        local char=LocalPlayer.Character
        local ownRoot=char and U.getRoot(char)
        local sharedObserver=U.espObserverPosition()
        if t>=nextPlayerRefresh then
            nextPlayerRefresh=t+0.18
            for _,p in ipairs(Players:GetPlayers()) do
                if p~=LocalPlayer then
                    U.safeSubsystemCall("playerVisual",updatePlayerVisual,p,ownRoot)
                end
            end
        end
        -- In the previous loop, every due world model could request a
        -- Highlight/label refresh in one tick. Prioritise near threats, cap
        -- expensive work, and leave deferred entries eligible next tick.
        local due={}
        for obj,cat in pairs(hub.trackedWorld) do
            if obj and obj.Parent and t>=(visualNextUpdate[obj] or 0) then
                local hostile=cat=="Boss" or cat=="Elite" or cat=="Mob"
                local root=tagAnchor(obj)
                local distance=(root and sharedObserver)
                    and (root.Position-sharedObserver).Magnitude or math.huge
                due[#due+1]={obj=obj,cat=cat,hostile=hostile,distance=distance}
            end
        end
        local budget=U.worldVisualBatchBudget(hub.performance.avgFrameMs)
        local planned,nextCursor,nearCount,otherCount=U.planWorldVisualJobs(
            due,budget,hub.runtime.worldVisualCursor or 1)
        hub.runtime.worldVisualCursor=nextCursor
        hub.runtime.worldVisualScheduler=hub.runtime.worldVisualScheduler
            or {processed=0,deferred=0,failures=0,combatRefresh=0}
        local scheduler=hub.runtime.worldVisualScheduler
        scheduler.due=#due
        scheduler.nearDue=nearCount
        scheduler.distantDue=otherCount
        scheduler.lastSelected=#planned
        scheduler.deferred+=math.max(0,#due-#planned)
        for _,job in ipairs(planned) do
            local obj,cat,dist=job.obj,job.cat,job.distance
            local alive=true
            if job.hostile then
                local ok,result=U.safeSubsystemCall("hostileAlive",U.alive,obj)
                alive=ok and result==true
            end
            if job.hostile and not alive then
                U.safeSubsystemCall("worldTargetDeath",hub.onTargetDeath,
                    obj,"visual refresh dead")
                visualNextUpdate[obj]=nil
            else
                local ok=U.safeSubsystemCall("worldVisual",updateWorldVisual,obj,cat,ownRoot)
                if not ok then scheduler.failures+=1 end
                local delay=not ok and 0.8
                    or (job.hostile and dist<190 and 0.14
                        or (dist>1800 and 0.72 or dist>900 and 0.44 or 0.26))
                visualNextUpdate[obj]=t+delay
            end
            scheduler.processed+=1
        end
        if t>=nextCombatRefresh then
            nextCombatRefresh=t+0.75
            local dueCombat={}
            for model,_ in pairs(hub.combatCandidates) do
                if model and model.Parent and t>=(combatRefreshDue[model] or 0) then
                    local root=U.getRoot(model)
                    local distance=(root and sharedObserver)
                        and (root.Position-sharedObserver).Magnitude or math.huge
                    dueCombat[#dueCombat+1]={model=model,distance=distance}
                end
            end
            table.sort(dueCombat,function(a,b) return a.distance<b.distance end)
            local combatBudget=U.combatRefreshBatchBudget(hub.performance.avgFrameMs)
            local scheduler=hub.runtime.worldVisualScheduler
            scheduler.combatDeferred=(scheduler.combatDeferred or 0)
                +math.max(0,#dueCombat-combatBudget)
            for i=1,math.min(#dueCombat,combatBudget) do
                local model=dueCombat[i].model
                -- A completed batch becomes temporarily ineligible so the
                -- next refresh reaches later streamed actors (no first-N starvation).
                combatRefreshDue[model]=t+2.35
                U.safeSubsystemCall("combatRefresh",U.refreshCombatModel,model)
                scheduler.combatRefresh+=1
            end

            -- A distant rig whose outline can never allocate must not take
            -- all twenty-four zombie repair slots ahead of a close attacker.
            local missing={}
            for model,category in pairs(hub.combatTargets) do
                if model and model.Parent and (category=="Mob" or category=="Elite"
                    or category=="Boss") and t>=(combatVisualRetryDue[model] or 0)
                    and not (hub.highlights[model] and hub.highlights[model].Parent) then
                    local root=U.getRoot(model)
                    local distance=(root and sharedObserver)
                        and (root.Position-sharedObserver).Magnitude or math.huge
                    missing[#missing+1]={model=model,category=category,distance=distance}
                end
            end
            table.sort(missing,function(a,b) return a.distance<b.distance end)
            local retries=0
            for i=1,math.min(24,#missing) do
                local item=missing[i]
                local model=item.model
                combatVisualRetryDue[model]=t+2.1
                local ok,alive=U.safeSubsystemCall("retryAlive",U.alive,model)
                if ok and alive and model.Parent then
                    hub.trackedWorld[model]=item.category
                    U.safeSubsystemCall("hostileVisualRetry",updateWorldVisual,
                        model,item.category,ownRoot)
                    retries+=1
                end
            end
            hub.streamingGuard.zombieVisualRetryCount=
                (hub.streamingGuard.zombieVisualRetryCount or 0)+retries
        end
        if t>=nextNameRefresh then
            nextNameRefresh=t+2.5
            U.safeSubsystemCall("pinnedNames",U.refreshPinnedDisplayNames)
        end
        U.profileWork("worldVisual",visualStartedAt)
        task.wait(0.12)
    end
end)
-- Public adapters for ore visuals, UI and cleanup after the ESP scope ends.
U.colours=colours
U.visualContainer=visualContainer
U.MAX_HUB_OUTLINES=MAX_HUB_OUTLINES
U.MAX_WORLD_OUTLINES=MAX_WORLD_OUTLINES
U.MAX_ORE_OUTLINES=MAX_ORE_OUTLINES
U.addHighlight=addHighlight
U.tagAnchor=tagAnchor
U.removeEmergencyMarker=removeEmergencyMarker
U.addTag=addTag
U.removeTag=removeTag
U.clearVisual=clearVisual
U.pendingWorldModels=pendingWorldModels
U.pendingCombatModels=pendingCombatModels
U.actorAttributeConnections=actorAttributeConnections
U.actorValueConnections=actorValueConnections
U.threatRescueStats=threatRescueStats
U.setWorldESP=setWorldESP
U.updateWorldVisual=updateWorldVisual
end -- ESP scope

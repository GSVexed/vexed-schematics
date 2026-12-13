-- ---------- Opt-in ore and drill-deposit finder ----------
-- Purely local visuals; no mining, placement, remotes or terrain mutation.
-- Initial discovery runs only when enabled so join-time terrain streaming
-- retains priority over a potentially large map-wide resource traversal.
local oreFinder={
    records=setmetatable({}, {__mode="k"}),
    pending=setmetatable({}, {__mode="k"}),
    nextVisual=setmetatable({}, {__mode="k"}),
    generation=0,
    activeScan=false,
    recordCount=0,
    stats={scanned=0,confirmed=0,deposits=0,nodes=0,shown=0,scanCompleted=false,
        lastScanAt=0,unknown=0},
}
hub.oreFinder=oreFinder

local ORE_KINDS={
    {"bogiron","Bog Iron"},{"froststone","Frost Stone"},
    {"sunstone","Sunstone"},{"amberite","Amberite"},
    {"titanium","Titanium"},{"sulfur","Sulfur"},
    {"copper","Copper"},{"silver","Silver"},{"gold","Gold"},
    {"coal","Coal"},{"iron","Iron"},{"frost","Frost"}
}
local ORE_MARKERS={"ore","mineral","deposit","seam","vein","mining","mineable","drillspot","drillsite"}
local ORE_ATTRIBUTE_NAMES={"OreType","MineralType","ResourceType","DepositType","NodeType","MaterialType",
    "Drillable","IsDrillable","Mineable","IsMineable"}
local function oreCompact(v)
    return tostring(v or ""):lower():gsub("[^%w]","")
end
local function oreContainsAny(s,tokens)
    for _,token in ipairs(tokens) do
        if s:find(token,1,true) then return true end
    end
    return false
end

-- This predicate intentionally uses only strings. The same production
-- function is executed in CI with deposit, node and false-positive fixtures.
function U.oreClassifySignals(name,tags,attributes,parentName)
    local n=oreCompact(name)
    local tag=oreCompact(tags)
    local attr=oreCompact(attributes)
    local parent=oreCompact(parentName)
    if n=="" or n=="ores" or n=="orenodes" or n=="oredeposits"
        or n=="resources" or n=="mineraldeposits" or n=="minerals"
        or n=="deposits" or n=="miningnodes" then return nil,nil end
    -- A placed drill or bore rig is NOT a deposit; only an explicit drill
    -- spot/deposit/seam qualifies.
    if (n:find("drill",1,true) or n:find("borerig",1,true))
        and not oreContainsAny(n,{"deposit","spot","site","seam","vein"}) then
        return nil,nil
    end
    local signal=n..tag..attr
    local subtype=nil
    for _,entry in ipairs(ORE_KINDS) do
        if signal:find(entry[1],1,true) then subtype=entry[2] break end
    end
    local namedOre=n:find("ore",1,true) or n:find("mineral",1,true)
        or n:find("seam",1,true) or n:find("vein",1,true)
    local taggedOre=oreContainsAny(tag,{"ore","mineral","mining","mineable","resource","drillable"})
    local typedOre=oreContainsAny(attr,{"oretype","mineraltype","resourcetype","deposittype","nodetype"})
    local containerOre=oreContainsAny(parent,{"orenodes","oredeposits","mineralnodes",
        "mineraldeposits","resourcedeposits","resources","miningnodes","oreveins","oreseams"})
    local explicitDrill=oreContainsAny(attr,{"isdrillabletrue","drillabletrue"})
    local explicitSite=oreContainsAny(n,{"drillspot","drillsite","drilldeposit",
        "oredeposit","mineraldeposit","oreseam","orevein"})
    local deposit=oreContainsAny(n,{"deposit","seam","vein","drillsite","drillspot"})
        or oreContainsAny(tag,{"drilldeposit","oredeposit","mineraldeposit",
            "drillabledeposit","oreseam","orevein"})
        or explicitDrill or (containerOre and subtype~=nil
            and oreContainsAny(parent,{"deposits","seams","veins"}))
    if deposit and (namedOre or taggedOre or typedOre or subtype or explicitDrill or explicitSite) then
        return "DrillDeposit",subtype or "Ore"
    end
    local node=oreContainsAny(n,{"orenode","orerock","orechunk","mineralnode",
        "mineralrock","mineralseam","mineablerock"})
        or oreContainsAny(tag,{"orenode","orevein","minerals","mineable","miningnode"})
        or (typedOre and (taggedOre or subtype~=nil or namedOre))
        or (containerOre and subtype~=nil)
        or (namedOre and subtype~=nil)
    if node then return "OreNode",subtype or "Ore" end
    return nil,nil
end

local function oreCandidateFast(obj)
    if not obj or not obj.Parent or not (obj:IsA("Model") or obj:IsA("BasePart")) then return false end
    local n=oreCompact(obj.Name)
    if oreContainsAny(n,ORE_MARKERS) then return true end
    -- An unnamed rock can still carry a typed ore/deposit attribute.
    for _,key in ipairs({"OreType","ResourceType","MineralType","DepositType","IsDrillable"}) do
        if obj:GetAttribute(key)~=nil then return true end
    end
    if obj:IsA("Model") then
        local parent=obj.Parent
        if parent and oreContainsAny(oreCompact(parent.Name),
            {"orenodes","oredeposits","mineralnodes","mineraldeposits","miningnodes"}) then
            return true
        end
    end
    -- Explicitly tagged anonymous parts are valid. Avoid tag enumeration on
    -- every decorative part; HasTag is a bounded direct membership query.
    return CollectionService:HasTag(obj,"OreDeposit")
        or CollectionService:HasTag(obj,"OreNode")
        or CollectionService:HasTag(obj,"DrillDeposit")
        or CollectionService:HasTag(obj,"MiningNode")
end

local function oreSnapshot(obj)
    if not obj or not obj.Parent then return nil end
    local camera=Workspace.CurrentCamera
    if camera and obj:IsDescendantOf(camera) then return nil end
    if obj:FindFirstAncestorOfClass("Tool") or obj:FindFirstAncestorOfClass("Accessory")
        or U.playerCharacterAncestor(obj) then return nil end
    local tagText=""
    pcall(function() tagText=table.concat(CollectionService:GetTags(obj),",") end)
    local attributes={}
    for _,key in ipairs(ORE_ATTRIBUTE_NAMES) do
        local value=obj:GetAttribute(key)
        if value~=nil then attributes[#attributes+1]=key.."="..tostring(value) end
    end
    local parent=obj.Parent
    local parentName=parent and parent.Name or ""
    local category,kind=U.oreClassifySignals(obj.Name,tagText,
        table.concat(attributes,","),parentName)
    if not category then return nil end
    local canonical=obj
    if obj:IsA("BasePart") and parent and parent:IsA("Model") then
        local parentTags=""
        pcall(function() parentTags=table.concat(CollectionService:GetTags(parent),",") end)
        local parentCat,parentKind=U.oreClassifySignals(parent.Name,
            parentTags,"",parent.Parent and parent.Parent.Name)
        if parentCat==category then
            canonical=parent
            kind=parentKind~="Ore" and parentKind or kind
        end
    end
    if canonical:IsA("Model") and not canonical:FindFirstChildWhichIsA("BasePart",true) then
        return nil
    end
    return canonical,category,kind
end

local function enqueueOre(obj)
    if cfg.visuals.ores and oreCandidateFast(obj) then
        oreFinder.pending[obj]=true
    end
end

local function registerOre(obj)
    if not cfg.visuals.ores or not obj or not obj.Parent then return end
    local target,category,kind=oreSnapshot(obj)
    if not target then return end
    local entry=oreFinder.records[target]
    if not entry and oreFinder.recordCount>=1400 then return end
    if not entry then
        oreFinder.recordCount+=1
        oreFinder.stats.confirmed+=1
    end
    oreFinder.records[target]={category=category,kind=kind,
        nextAt=0, lastObserved=now()}
end

local function oreVisible(entry)
    return cfg.visuals.ores and
        ((entry.category=="DrillDeposit" and cfg.visuals.oreDeposits)
            or (entry.category=="OreNode" and cfg.visuals.oreNodes))
end

local function updateOreVisual(obj,entry)
    if not obj or not obj.Parent or not oreVisible(entry) then
        clearVisual(obj)
        return false
    end
    local root=tagAnchor(obj)
    local observer=U.espObserverPosition()
    if not root or not root.Parent or not observer then
        clearVisual(obj)
        return false
    end
    local distance=(root.Position-observer).Magnitude
    if distance>cfg.visuals.oreRange then
        clearVisual(obj)
        return false
    end
    local color=entry.category
    local h=addHighlight(obj,color,distance)
    if h then h.OutlineColor=colours[color] end
    if cfg.visuals.oreLabels then
        local isDeposit=entry.category=="DrillDeposit"
        local labelDistance=isDeposit and cfg.visuals.oreRange
            or math.min(cfg.visuals.oreRange,6000)
        if distance<=labelDistance then
            local dist=math.floor(distance+0.5)
            local label=(isDeposit and "DRILL DEPOSIT" or "ORE NODE")
                .." / "..string.upper(entry.kind or "ORE")
                ..(dist<=3000 and ("  •  "..tostring(dist)) or "")
            addTag(obj,color,label,labelDistance,10)
        else
            removeTag(obj)
        end
    else
        removeTag(obj)
    end
    return h~=nil or hub.tags[obj]~=nil
end

local function waitForInitialStreaming(generation)
    local started=now()
    while hub.active and cfg.visuals.ores and generation==oreFinder.generation
        and not hub.streamingGuard.fullScanCompleted
        and now()-started<16 do
        task.wait(0.35)
    end
    return hub.active and cfg.visuals.ores and generation==oreFinder.generation
end

local function scanOreWorld(generation)
    if oreFinder.activeScan then return end
    oreFinder.activeScan=true
    oreFinder.stats.scanCompleted=false
    local stack=Workspace:GetChildren()
    local visited=0
    while hub.active and cfg.visuals.ores and generation==oreFinder.generation and #stack>0 do
        local node=stack[#stack]
        stack[#stack]=nil
        if node and node.Parent then
            if oreCandidateFast(node) then enqueueOre(node) end
            local children=node:GetChildren()
            for i=#children,1,-1 do stack[#stack+1]=children[i] end
        end
        visited+=1
        if visited%115==0 then
            task.wait(U.deferBroadWorldScan() and 0.055 or 0.012)
        end
    end
    oreFinder.stats.scanned+=visited
    oreFinder.stats.scanCompleted=hub.active and cfg.visuals.ores
        and generation==oreFinder.generation and #stack==0
    oreFinder.stats.lastScanAt=now()
    oreFinder.activeScan=false
end

function hub:setOreFinder(enabled)
    enabled=enabled==true
    if cfg.visuals.ores==enabled then return end
    cfg.visuals.ores=enabled
    oreFinder.generation+=1
    local generation=oreFinder.generation
    if enabled then
        task.spawn(function()
            -- Wait for the join-time world scan before starting a second
            -- broad traversal. A rapid toggle also waits for the old worker to exit.
            if not waitForInitialStreaming(generation) then return end
            while oreFinder.activeScan and hub.active and cfg.visuals.ores
                and generation==oreFinder.generation do task.wait(0.08) end
            if hub.active and cfg.visuals.ores and generation==oreFinder.generation then
                scanOreWorld(generation)
            end
        end)
    else
        table.clear(oreFinder.pending)
        task.spawn(function()
            local visited=0
            for obj,_ in pairs(oreFinder.records) do
                if not hub.active or cfg.visuals.ores or generation~=oreFinder.generation then return end
                clearVisual(obj)
                visited+=1
                if visited%65==0 then task.wait() end
            end
        end)
    end
end

function hub:refreshOreFinder()
    for _,entry in pairs(oreFinder.records) do entry.nextAt=0 end
end

function hub:debugOreFinder()
    local nodes,deposits,outlined,tagged,tracked=0,0,0,0,0
    for obj,entry in pairs(oreFinder.records) do
        if obj and obj.Parent then
            tracked+=1
            if entry.category=="DrillDeposit" then deposits+=1 else nodes+=1 end
            if hub.highlights[obj] and hub.highlights[obj].Parent then outlined+=1 end
            if hub.tags[obj] and hub.tags[obj].Parent then tagged+=1 end
        end
    end
    return {enabled=cfg.visuals.ores,range=cfg.visuals.oreRange,
        deposits=deposits,nodes=nodes,tracked=tracked,outlined=outlined,tagged=tagged,
        scanned=oreFinder.stats.scanned,scanCompleted=oreFinder.stats.scanCompleted,
        pending=oreFinder.stats.pending or 0}
end

-- Saved enabled setting must still perform the initial scan on first load.
if cfg.visuals.ores then
    task.spawn(function()
        local generation=oreFinder.generation
        if waitForInitialStreaming(generation) then scanOreWorld(generation) end
    end)
end
connect(Workspace.DescendantAdded,enqueueOre)
connect(Workspace.DescendantRemoving,function(obj)
    if oreFinder.records[obj] then
        oreFinder.records[obj]=nil
        oreFinder.recordCount=math.max(oreFinder.recordCount-1,0)
        clearVisual(obj)
    end
    oreFinder.pending[obj]=nil
end)
task.spawn(function()
    while hub.active do
        if cfg.visuals.ores then
            local processed=0
            for obj,_ in pairs(oreFinder.pending) do
                oreFinder.pending[obj]=nil
                if obj and obj.Parent then registerOre(obj) end
                processed+=1
                if processed>=65 then break end
            end
            local t=now()
            local viewed=0
            for obj,entry in pairs(oreFinder.records) do
                if not obj or not obj.Parent then
                    oreFinder.records[obj]=nil
                    oreFinder.recordCount=math.max(oreFinder.recordCount-1,0)
                elseif t>=(entry.nextAt or 0) then
                    entry.nextAt=t+0.65
                    updateOreVisual(obj,entry)
                    viewed+=1
                    if viewed>=65 then break end
                end
            end
            oreFinder.stats.pending=processed
            task.wait(U.deferBroadWorldScan() and 0.32 or 0.12)
        else
            task.wait(0.50)
        end
    end
end)

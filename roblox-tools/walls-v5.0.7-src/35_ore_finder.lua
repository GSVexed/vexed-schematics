-- Limit the top-level Luau register footprint. Ore functions exported via
-- hub and U remain available after this block; 20+ private locals do not.
do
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
local ORE_MARKERS={"ore","mineral","deposit","seam","vein","mining","mineable",
    "drillspot","drillsite","rocknode","rockore","resource","harvest","boulder"}
local ORE_ATTRIBUTE_NAMES={"OreType","OreName","MineralType","MineralName","ResourceType",
    "ResourceName","DepositType","DepositName","NodeType","MaterialType","RockType",
    "Drillable","IsDrillable","Mineable","IsMineable","Harvestable","IsHarvestable"}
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
        "mineraldeposits","resourcedeposits","resources","miningnodes","rocknodes",
        "miningrocks","mineables","harvestables","oreveins","oreseams"})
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
    local materialRock=false
    if subtype then
        for _,entry in ipairs(ORE_KINDS) do
            local token=entry[1]
            if n==token or n==token.."rock" or n==token.."node" or n==token.."ore"
                or n==token.."boulder" or n==token.."stone"
                or n==token.."cluster" or n==token.."orechunk" then
                materialRock=true break
            end
        end
    end
    local node=oreContainsAny(n,{"orenode","orerock","orechunk","mineralnode",
        "mineralrock","mineralseam","mineablerock","rocknode","resourcenode"})
        or oreContainsAny(tag,{"orenode","orevein","minerals","mineable","miningnode",
            "harvestable","miningrock"})
        or (typedOre and (taggedOre or subtype~=nil or namedOre))
        or (containerOre and subtype~=nil)
        or (namedOre and subtype~=nil)
        or (materialRock and (containerOre or n~="iron"))
    if node then return "OreNode",subtype or "Ore" end
    return nil,nil
end

-- Only names/tags/evidence observed on the client are presented.
-- Never infer a high-value material from the biome or a visual colour.
function U.oreDisplayName(instanceName,kind,category,promptText)
    local function good(v)
        local s=tostring(v or ""):gsub("(%l)(%u)","%1 %2")
            :gsub("(%a)(%d)","%1 %2"):gsub("_"," "):gsub("%s+"," ")
            :gsub("^%s+",""):gsub("%s+$","")
        local k=oreCompact(s)
        if k=="" or k=="model" or k=="meshpart" or k=="part"
            or k=="ore" or k=="deposit" or k=="oredeposit"
            or k=="drilldeposit" or k=="drillspot" or k=="drillsite"
            or k=="node" or k=="orenode" or k=="resource"
            or k=="mine" or k=="rock" or k=="mining"
            or k=="mineore" or k=="rockdeposit"
            or k=="minedeposit" or k=="mineables" then return nil end
        if #s>45 then s=s:sub(1,45) end
        return s
    end
    local identified=kind and kind~="Ore" and kind or nil
    local prompt=good(promptText)
    if prompt then return prompt end
    local own=good(instanceName)
    if identified then
        -- A generic numbered deposit model should display the actual material
        -- from OreType/ResourceType instead of its internal instance ID.
        if not own or oreCompact(own):match("^deposit%d+$")
            or oreCompact(own):match("^orenode%d+$") then
            own=identified..(category=="DrillDeposit" and " Deposit" or " Ore")
        end
    end
    return own or (identified and
        (identified..(category=="DrillDeposit" and " Deposit" or " Ore")))
        or (category=="DrillDeposit" and "Ore Deposit" or "Ore Node")
end

local function parentOreContext(obj)
    local parent=obj and obj.Parent
    local n=oreCompact(parent and parent.Name or "")
    return oreContainsAny(n,{"orenodes","oredeposits","mineralnodes","mineraldeposits",
        "rocknodes","resources","mineables","miningrocks","harvestables",
        "drillsite","drillspot","oreseams"})
end
local function exactMaterialRock(n)
    for _,entry in ipairs(ORE_KINDS) do
        local key=entry[1]
        if n==key or n==key.."rock" or n==key.."node" or n==key.."ore"
            or n==key.."boulder" or n==key.."stone"
            or n==key.."cluster" or n==key.."orechunk" then return true end
    end
    return false
end
local function promptIndicatesOre(obj)
    if not obj or not obj:IsA("ProximityPrompt") then return false end
    local text=oreCompact(tostring(obj.ActionText or "").." "..
        tostring(obj.ObjectText or ""))
    return oreContainsAny(text,{"mine","ore","mineral","extract","harvest","drill"})
end

local function oreCandidateFast(obj)
    if not obj or not obj.Parent then return false end
    if obj:IsA("ProximityPrompt") then return promptIndicatesOre(obj) end
    if not (obj:IsA("Model") or obj:IsA("BasePart")) then return false end
    local n=oreCompact(obj.Name)
    if oreContainsAny(n,ORE_MARKERS) then return true end
    -- Resource nodes may be named "Iron", "GoldRock" or "Copper"
    -- rather than "OreNode". Exact matching avoids buildings such as IronWall.
    if exactMaterialRock(n) then return true end
    if parentOreContext(obj) then return true end
    for _,key in ipairs(ORE_ATTRIBUTE_NAMES) do
        if obj:GetAttribute(key)~=nil then return true end
    end
    return CollectionService:HasTag(obj,"OreDeposit")
        or CollectionService:HasTag(obj,"OreNode")
        or CollectionService:HasTag(obj,"DrillDeposit")
        or CollectionService:HasTag(obj,"MiningNode")
        or CollectionService:HasTag(obj,"Mineable")
end

local function oreSignals(obj,inspectPrompts)
    local tags={}
    pcall(function() tags=CollectionService:GetTags(obj) end)
    local attrs={}
    local explicitKind=nil
    for _,key in ipairs(ORE_ATTRIBUTE_NAMES) do
        local value=obj:GetAttribute(key)
        if value~=nil then
            attrs[#attrs+1]=key.."="..tostring(value)
            if key=="OreType" or key=="MineralType" or key=="ResourceType"
                or key=="DepositType" or key=="NodeType" or key=="ResourceName"
                or key=="OreName" then
                local candidate=oreCompact(value)
                if candidate~="" and candidate~="ore" and candidate~="deposit" then
                    explicitKind=tostring(value)
                end
            end
        end
    end
    local promptName=nil
    if inspectPrompts then
        local visit={obj}
        local count=0
        while #visit>0 and count<90 do
            local cur=visit[#visit]
            visit[#visit]=nil
            count+=1
            if cur:IsA("ProximityPrompt") then
                if promptIndicatesOre(cur) then
                    tags[#tags+1]="Mineable"
                    local label=tostring(cur.ObjectText or "")
                    if label~="" then promptName=label end
                end
            elseif cur:IsA("StringValue") and
                oreContainsAny(oreCompact(cur.Name),{"oretype","resourcetype",
                    "mineraltype","depositname","orekind","resourcename"}) then
                local v=tostring(cur.Value or "")
                if v~="" and v~="Ore" then attrs[#attrs+1]=cur.Name.."="..v end
            end
            if cur==obj or cur:IsA("Model") or cur:IsA("Folder") then
                local children=cur:GetChildren()
                for i=#children,1,-1 do visit[#visit+1]=children[i] end
            end
        end
    end
    return table.concat(tags,","),table.concat(attrs,","),promptName,explicitKind
end

local function isOreCollectionName(n)
    return n=="ores" or n=="orenodes" or n=="oredeposits"
        or n=="minerals" or n=="resources" or n=="deposits"
        or n=="mineables" or n=="miningnodes" or n=="rocknodes"
        or n=="mine" or n=="mines" or n=="map" or n=="world"
        or n=="terrain" or n=="decorations" or n=="rocks"
end

-- Find the entire model containing all visible meshes of a deposit. The
-- candidate child is not assigned an independent outline if it belongs to a
-- semantic ore ancestor. Never merge an entire ore collection or biome.
local function oreOwner(obj,category)
    local candidate=obj
    local node=obj
    local best=nil
    local depth=0
    while node and node~=Workspace and depth<7 do
        if node:IsA("Model") or node:IsA("Folder") then
            local n=oreCompact(node.Name)
            if isOreCollectionName(n) then break end
            local parent=node.Parent
            local t,a=oreSignals(node,false)
            local cat=U.oreClassifySignals(node.Name,t,a,
                parent and parent.Name or "")
            if cat and (cat==category or (category=="OreNode" and cat=="DrillDeposit"))
                and (node:IsA("Model") or n:find("deposit",1,true)
                    or n:find("vein",1,true) or n:find("seam",1,true)
                    or n:find("node",1,true)) then
                best=node
            elseif not best and node:IsA("Model") and (n=="model"
                or n=="orecluster" or n=="rockcluster" or n=="parts") then
                -- Generic wrapper, but only if the immediate candidate is
                -- actually inside it; never hoist to a whole-map model.
                best=node
            end
        end
        node=node.Parent
        depth+=1
    end
    return best or candidate
end

local function oreSnapshot(obj)
    if not obj or not obj.Parent then return nil end
    if obj:IsA("ProximityPrompt") then obj=obj.Parent end
    if not obj or not (obj:IsA("Model") or obj:IsA("BasePart")) then return nil end
    local camera=Workspace.CurrentCamera
    if camera and obj:IsDescendantOf(camera) then return nil end
    if obj:FindFirstAncestorOfClass("Tool") or obj:FindFirstAncestorOfClass("Accessory")
        or U.playerCharacterAncestor(obj) then return nil end
    local tags,attributes,promptName,kindAttr=oreSignals(obj,true)
    local parentName=obj.Parent and obj.Parent.Name or ""
    local category,kind=U.oreClassifySignals(obj.Name,tags,attributes,parentName)
    if not category then return nil end
    local canonical=oreOwner(obj,category)
    local visual=canonical
    if canonical:IsA("Folder") then
        visual=canonical:FindFirstChildWhichIsA("BasePart",true)
        if not visual then return nil end
    end
    if visual:IsA("Model") and not visual:FindFirstChildWhichIsA("BasePart",true) then
        return nil
    end
    -- Prefer ancestor material identity to a generic child name like Rock.
    local ownerTags,ownerAttrs,ownerPrompt,ownerKind=oreSignals(canonical,true)
    local ownerCat,ownerMaterial=U.oreClassifySignals(canonical.Name,ownerTags,
        ownerAttrs,canonical.Parent and canonical.Parent.Name or "")
    -- A generic model inside an explicitly named deposit collection is a
    -- single drill site, not a loose node, even if child rocks are mineable.
    local parentKey=oreCompact(canonical.Parent and canonical.Parent.Name or "")
    if ownerCat=="DrillDeposit" or parentKey=="oredeposits"
        or parentKey=="mineraldeposits" or parentKey=="drilldeposits" then
        category="DrillDeposit"
    end
    if ownerMaterial and ownerMaterial~="Ore" then kind=ownerMaterial end
    if kindAttr and kind=="Ore" then kind=kindAttr end
    if ownerKind and kind=="Ore" then kind=ownerKind end
    local displayName=U.oreDisplayName(canonical.Name,kind,category,ownerPrompt or promptName)
    return canonical,category,kind,displayName,visual
end

local function enqueueOre(obj)
    if cfg.visuals.ores and oreCandidateFast(obj) then
        oreFinder.pending[obj]=true
    end
end

local function registerOre(obj)
    if not cfg.visuals.ores or not obj or not obj.Parent then return end
    local target,category,kind,displayName,visual=oreSnapshot(obj)
    if not target or not visual then return end
    local entry=oreFinder.records[target]
    if not entry and oreFinder.recordCount>=1400 then return end
    if not entry then
        oreFinder.recordCount+=1
        oreFinder.stats.confirmed+=1
    elseif entry.visual and entry.visual~=visual then
        clearVisual(entry.visual)
    end
    -- A drillable seam may expose "mineable" child parts. The deposit class
    -- takes priority so one logical seam never appears in both filters.
    if entry and entry.category=="DrillDeposit" then category="DrillDeposit" end
    if entry and entry.kind and entry.kind~="Ore" and kind=="Ore" then
        kind=entry.kind
    end
    local name=U.oreDisplayName(target.Name,kind,category,displayName)
    oreFinder.records[target]={category=category,kind=kind,name=name,
        visual=visual,nextAt=0,lastObserved=now()}
end

local function oreVisible(entry)
    return cfg.visuals.ores and
        ((entry.category=="DrillDeposit" and cfg.visuals.oreDeposits)
            or (entry.category=="OreNode" and cfg.visuals.oreNodes))
end

local function updateOreVisual(obj,entry)
    local visual=entry and entry.visual or obj
    if not obj or not obj.Parent or not visual or not visual.Parent
        or not oreVisible(entry) then
        clearVisual(visual)
        return false
    end
    local root=tagAnchor(visual)
    local observer=U.espObserverPosition()
    if not root or not root.Parent or not observer then
        clearVisual(visual)
        return false
    end
    local distance=(root.Position-observer).Magnitude
    if not U.playerEspWithinRange(distance,cfg.visuals.oreRange) then
        clearVisual(visual)
        return false
    end
    local category=entry.category
    local h=addHighlight(visual,category,distance)
    if h then h.OutlineColor=colours[category] end
    if cfg.visuals.oreLabels then
        local isDeposit=category=="DrillDeposit"
        local labelDistance=isDeposit and cfg.visuals.oreRange
            or math.min(cfg.visuals.oreRange,6000)
        if labelDistance==0 or distance<=labelDistance then
            local dist=math.floor(distance+0.5)
            local label=string.upper(tostring(entry.name or
                U.oreDisplayName(obj.Name,entry.kind,category,nil)))
                ..(dist<=3000 and ("  •  "..tostring(dist)) or "")
            addTag(visual,category,label,labelDistance,10)
        else
            removeTag(visual)
        end
    else
        removeTag(visual)
    end
    return h~=nil or hub.tags[visual]~=nil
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
            for obj,entry in pairs(oreFinder.records) do
                if not hub.active or cfg.visuals.ores or generation~=oreFinder.generation then return end
                clearVisual(entry.visual or obj)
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
            local visual=entry.visual or obj
            if hub.highlights[visual] and hub.highlights[visual].Parent then outlined+=1 end
            if hub.tags[visual] and hub.tags[visual].Parent then tagged+=1 end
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
        local entry=oreFinder.records[obj]
        oreFinder.records[obj]=nil
        oreFinder.recordCount=math.max(oreFinder.recordCount-1,0)
        clearVisual(entry.visual or obj)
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
                    clearVisual(entry.visual or obj)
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
end -- isolated ore-finder module locals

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
    pendingDeposits=setmetatable({}, {__mode="k"}),
    materialCache=setmetatable({}, {__mode="k"}),
    sourceOwners=setmetatable({}, {__mode="k"}),
    visualOwners=setmetatable({}, {__mode="k"}),
    anchorCache=setmetatable({}, {__mode="k"}),
    validationRemaining=0,
    lastSectorJump=-1e9,
    lastSectorSweep=-1e9,
    lastTaggedScanAt=0,
    tagScanActive=false,
    nextVisual=setmetatable({}, {__mode="k"}),
    generation=0,
    activeScan=false,
    recordCount=0,
    stats={scanned=0,confirmed=0,deposits=0,nodes=0,shown=0,scanCompleted=false,
        lastScanAt=0,unknown=0,filterRefreshes=0,broadRefreshes=0,
        suppressedBroadScans=0,hiddenVisualUpdates=0},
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
    "drillspot","drillsite","rocknode","rockore"}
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
    -- A material-looking decorative rock, generic "ResourceNode", generic
    -- "Mineable"/"Harvestable" tag or vague Resources folder is NOT proof
    -- that a physical, mineable ore node exists. RC43 promoted all of those.
    local explicitOreName=oreContainsAny(n,{"orenode","orerock","orechunk",
        "mineralnode","mineralrock","mineablerock","rocknode"})
    local explicitOreTag=oreContainsAny(tag,{"orenode","orevein","oreseam",
        "mineralnode","mineralore","miningnode","miningrock","oreprompt"})
    local mineableTagged=oreContainsAny(tag,{"mineable","harvestable","mining"})
    local oreSpecificContainer=oreContainsAny(parent,{"orenodes","mineralnodes",
        "oreveins","oreseams","rocknodes","miningrocks","mineralrocks",
        "miningnodes"})
    local typedMaterial=typedOre and (subtype~=nil or namedOre)
    local node=explicitOreName or explicitOreTag
        or typedMaterial
        or (oreSpecificContainer and (subtype~=nil or namedOre))
        or (materialRock and (mineableTagged or oreSpecificContainer))
        or (namedOre and subtype~=nil)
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
            or k=="minedeposit" or k=="mineables" or k=="vein" or k=="orevein"
            or k=="mineralvein" or k=="seam" or k=="oreseam"
            or k=="rockvein" or k=="mineraldeposit" then return nil end
        if #s>45 then s=s:sub(1,45) end
        return s
    end
    local identified=kind and kind~="Ore" and kind or nil
    local prompt=good(promptText)
    -- Preserve a valid explicit material-bearing model name. Earlier builds
    -- simplified IronOreDeposit to Iron Deposit even when the full, correctly
    -- spelled "Iron Ore Deposit" was available from the actual model.
    local ownName=good(instanceName)
    if identified and not prompt and ownName then
        local normalized=oreCompact(ownName)
        local material=oreCompact(identified)
        local appropriate=(category=="DrillDeposit"
            and normalized:find("deposit",1,true))
            or (category=="OreNode" and normalized:find("ore",1,true))
        if appropriate and normalized:find(material,1,true) then
            return ownName
        end
    end
    -- Action labels describe how to interact, not the resource identity.
    -- Prefer the explicit OreType/ResourceType whenever the prompt is generic.
    if prompt and oreContainsAny(oreCompact(prompt),{"drilldeposit","drillore","startdrilling","interact","mineore","minedeposit","pressetomine","pressetodrill"}) then
        prompt=nil
    end
    if identified and (not prompt or oreCompact(prompt)=="rock"
        or oreCompact(prompt)=="oredeposit") then
        return tostring(identified)..(category=="DrillDeposit" and " Deposit" or " Ore")
    end
    if prompt then return prompt end
    local own=good(instanceName)
    -- "Deposit_d3", "Deposit 12", etc. are opaque engine instance IDs,
    -- never genuine mineral names. Hide them if metadata is unavailable.
    if own and (oreCompact(own):match("^deposit[a-z]?%d+$")
        or oreCompact(own):match("^oredeposit[a-z]?%d+$")
        or oreCompact(own):match("^drilldeposit[a-z]?%d+$")) then
        own=nil
    end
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
    if not obj or not obj:IsA("ProximityPrompt") or not obj.Enabled then return false end
    local phrase=tostring(obj.ActionText or "").." "..tostring(obj.ObjectText or "")
    local words=phrase:lower()
    local compact=oreCompact(phrase)
    -- "Store", "Explore" and similar ordinary UI prompts must not pass
    -- because their names contain the substring "ore".
    local wordOre=words:find("%f[%a]ore%f[%A]")~=nil
    local materialOre=false
    for _,material in ipairs(ORE_KINDS) do
        if compact:find(material[1].."ore",1,true) then
            materialOre=true break
        end
    end
    -- "Harvest" alone also describes trees, crops, loot props and furniture.
    return wordOre or materialOre or oreContainsAny(compact,
        {"mineral","extract","drill","mine","mining"})
        or (compact:find("harvest",1,true) and
            oreContainsAny(compact,{"copper","gold","silver","coal","iron",
                "sulfur","titanium","froststone","sunstone","amberite"}))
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
    -- Merely living under a generic "Resources" or "Harvestables" folder
    -- is insufficient; those folders include non-ore world props.
    if parentOreContext(obj) and oreContainsAny(n,{"ore","mineral",
        "deposit","seam","vein","node"}) then return true end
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
                or key=="DepositType" or key=="DepositName" or key=="NodeType"
                or key=="ResourceName" or key=="MineralName" or key=="OreName"
                or key=="MaterialType" or key=="RockType" then
                local candidate=oreCompact(value)
                if candidate~="" and candidate~="ore" and candidate~="deposit"
                    and candidate~="vein" and candidate~="seam"
                    and candidate~="rock" and candidate~="node" then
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
                    -- The mining prompt is verified evidence, not the broad
                    -- CollectionService Mineable tag shared by other props.
                    tags[#tags+1]="OrePrompt"
                    local label=tostring(cur.ObjectText or "")
                    if label~="" then promptName=label end
                end
            elseif cur:IsA("StringValue") and
                oreContainsAny(oreCompact(cur.Name),{"oretype","resourcetype",
                    "mineraltype","depositname","orekind","resourcename"}) then
                local v=tostring(cur.Value or "")
                if v~="" and v~="Ore" then
                    attrs[#attrs+1]=cur.Name.."="..v
                    local compact=oreCompact(v)
                    if not explicitKind and compact~="vein" and compact~="deposit"
                        and compact~="ore" and compact~="seam" then
                        explicitKind=v
                    end
                end
            end
            if cur==obj or cur:IsA("Model") or cur:IsA("Folder") then
                local children=cur:GetChildren()
                for i=#children,1,-1 do visit[#visit+1]=children[i] end
            end
        end
    end
    return table.concat(tags,","),table.concat(attrs,","),promptName,explicitKind
end

-- Depletion signals must be explicit. In particular, ordinary Humanoid.Health
-- or generic inventory Amount=0 do not prove an ore node has been mined.
local oreSpentFlags={"Depleted","IsDepleted","Mined","IsMined","Exhausted",
    "IsExhausted","Harvested","IsHarvested","Collected","IsCollected",
    "Destroyed","IsDestroyed","Broken","IsBroken","OreEmpty","ResourceEmpty",
    "IsEmpty"}
local oreAvailabilityFlags={"IsMineable","Mineable","IsAvailable","Available",
    "OreAvailable","ResourceAvailable"}
local oreYieldFlags={"OreRemaining","RemainingOre","RemainingOreAmount",
    "ResourceRemaining","RemainingYield","OreAmountRemaining",
    "RemainingOreCount"}
local oreStateNames={"OreState","ResourceState","NodeState","State","Status"}
local oreExhaustedStates={
    mined=true,depleted=true,empty=true,spent=true,harvested=true,
    exhausted=true,collected=true,destroyed=true,broken=true,removed=true
}
function U.oreNodeStateAllows(signals)
    if type(signals)~="table" then return true end
    for _,key in ipairs(oreSpentFlags) do
        local value=signals[key]
        if value==true or value==1 or value=="true" then return false end
    end
    for _,key in ipairs(oreAvailabilityFlags) do
        local value=signals[key]
        if value==false or value==0 or value=="false" then return false end
    end
    for _,key in ipairs(oreYieldFlags) do
        local n=tonumber(signals[key])
        if n and n<=0 then return false end
    end
    for _,key in ipairs(oreStateNames) do
        local value=signals[key]
        if value~=nil then
            local compact=oreCompact(value)
            if oreExhaustedStates[compact] then return false end
        end
    end
    return true
end
local oreStateSignalNames={}
for _,key in ipairs(oreSpentFlags) do oreStateSignalNames[key]=true end
for _,key in ipairs(oreAvailabilityFlags) do oreStateSignalNames[key]=true end
for _,key in ipairs(oreYieldFlags) do oreStateSignalNames[key]=true end
for _,key in ipairs(oreStateNames) do oreStateSignalNames[key]=true end
local function oreNodeStateAllows(obj)
    if not obj or not obj.Parent then return false end
    local signals=obj:GetAttributes()
    for _,child in ipairs(obj:GetChildren()) do
        if oreStateSignalNames[child.Name] and (child:IsA("BoolValue")
            or child:IsA("NumberValue") or child:IsA("IntValue")
            or child:IsA("StringValue")) then
            signals[child.Name]=child.Value
        end
    end
    return U.oreNodeStateAllows(signals)
end
-- A marker is only a resource indicator when there is still physical,
-- rendered ore geometry. Hidden placeholder parts and empty wrappers are not.
local function usableOrePart(part)
    return part and part.Parent and part:IsA("BasePart")
        and (tonumber(part.Transparency) or 1)<0.97
        and (tonumber(part.LocalTransparencyModifier) or 0)<0.97
        and part.Size.Magnitude>0.13
end
function U.oreVisiblePartAnchor(root)
    if not root or not root.Parent then return nil end
    local t=now()
    local memo=oreFinder.anchorCache[root]
    if memo and memo.expires>t and usableOrePart(memo.part)
        and (memo.part==root or memo.part:IsDescendantOf(root)) then
        return memo.part
    end
    local best,bestScore=nil,-math.huge
    local queue={root}
    local cursor,inspected=1,0
    while cursor<=#queue and inspected<180 do
        local node=queue[cursor]
        cursor+=1
        inspected+=1
        if usableOrePart(node) then
            local n=oreCompact(node.Name)
            local namedMaterial=oreContainsAny(n,{"ore","rock","vein",
                "mineral","crystal","copper","gold","silver","iron",
                "coal","sulfur","titanium","stone"})
            local score=(namedMaterial and 70 or 0)
                +math.min(node.Size.Magnitude,28)
            if score>bestScore then best,bestScore=node,score end
        end
        if node:IsA("Model") or node:IsA("Folder")
            or node:IsA("BasePart") then
            for _,child in ipairs(node:GetChildren()) do
                if child:IsA("Model") or child:IsA("Folder")
                    or child:IsA("BasePart") then
                    queue[#queue+1]=child
                end
            end
        end
    end
    if best then
        oreFinder.anchorCache[root]={part=best,expires=t+1.5}
    else
        oreFinder.anchorCache[root]=nil
    end
    return best
end
function U.oreHasVisibleGeometry(root)
    return U.oreVisiblePartAnchor(root)~=nil
end

-- A drill deposit such as Deposit_d3 is an opaque model ID, not a
-- resource type. Check the deposit's own attributes, values and contained
-- ore meshes before assigning a material. Never assume D3 means Copper.
function U.oreMaterialFromText(value)
    if type(value)~="string" then return nil end
    local n=oreCompact(value)
    if n=="" or #n>55 then return nil end
    for _,entry in ipairs(ORE_KINDS) do
        local key=entry[1]
        if n==key or n==key.."ore" or n==key.."deposit"
            or n==key.."vein" or n==key.."seam"
            or n==key.."rock" or n==key.."node"
            or n==key.."mineral" or n==key.."stone"
            or n=="ore"..key or n=="deposit"..key
            or n=="resource"..key or n=="mineral"..key then
            return entry[2]
        end
    end
    return nil
end
function U.oreMaterialFromOwner(owner)
    if not owner or not owner.Parent then return nil end
    local t=now()
    local memo=oreFinder.materialCache[owner]
    if memo and t<memo.expires then return memo.kind end
    local kind,score=nil,0
    local function consider(value,priority)
        local material=U.oreMaterialFromText(value)
        if material and priority>score then kind=material score=priority end
    end
    local stack={owner}
    local inspected=0
    while #stack>0 and inspected<180 do
        local obj=stack[#stack]
        stack[#stack]=nil
        inspected+=1
        if obj and (obj==owner or obj.Parent) then
            for key,value in pairs(obj:GetAttributes()) do
                if type(value)=="string" then
                    local attr=oreCompact(key)
                    if oreContainsAny(attr,{"oretype","orename","resourcetype",
                        "resourcename","mineraltype","mineralname","deposittype",
                        "depositname","materialtype","orekind","resourcekind",
                        "material","yieldtype","contentstype"}) then
                        consider(value,100)
                    end
                end
            end
            if obj:IsA("StringValue") then
                local key=oreCompact(obj.Name)
                if oreContainsAny(key,{"ore","resource","mineral","deposit",
                    "material","content","yield","kind","type"}) then
                    consider(obj.Value,95)
                end
            elseif obj:IsA("ObjectValue") and obj.Value then
                local key=oreCompact(obj.Name)
                if oreContainsAny(key,{"ore","resource","mineral","material"}) then
                    consider(obj.Value.Name,90)
                end
            elseif obj:IsA("ProximityPrompt") then
                consider(obj.ObjectText,85)
            elseif obj:IsA("TextLabel") then
                consider(obj.Text,80)
            elseif obj~=owner and (obj:IsA("Model") or obj:IsA("BasePart")) then
                consider(obj.Name,obj:IsA("Model") and 70 or 55)
            end
            if score>=100 then break end
            if obj:IsA("Model") or obj:IsA("Folder") or obj:IsA("BasePart")
                or obj:IsA("BillboardGui") then
                local children=obj:GetChildren()
                for i=#children,1,-1 do
                    local child=children[i]
                    if child:IsA("Model") or child:IsA("Folder")
                        or child:IsA("BasePart") or child:IsA("StringValue")
                        or child:IsA("ObjectValue") or child:IsA("ProximityPrompt")
                        or child:IsA("BillboardGui") or child:IsA("TextLabel") then
                        stack[#stack+1]=child
                    end
                end
            end
        end
    end
    oreFinder.materialCache[owner]={kind=kind,expires=t+(kind and 8 or 1.4)}
    return kind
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
            local semanticDeposit=oreContainsAny(n,{"vein","deposit","seam"})
            if (cat and (cat==category or (category=="OreNode" and cat=="DrillDeposit"))
                or (category=="DrillDeposit" and semanticDeposit))
                and (node:IsA("Model") or semanticDeposit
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
    if not obj or not obj:IsDescendantOf(Workspace) then return nil end
    if obj:IsA("ProximityPrompt") then obj=obj.Parent end
    if not obj or not obj:IsDescendantOf(Workspace)
        or not (obj:IsA("Model") or obj:IsA("BasePart")) then return nil end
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
        -- Folder instances cannot host Highlight adornee geometry. Prefer
        -- the single nested assembly Model, otherwise one stable anchor.
        visual=canonical:FindFirstChildWhichIsA("Model")
        if not visual or not visual:FindFirstChildWhichIsA("BasePart",true) then
            visual=canonical:FindFirstChildWhichIsA("BasePart",true)
        end
        if not visual then return nil end
    end
    if not canonical:IsDescendantOf(Workspace)
        or not visual:IsDescendantOf(Workspace) then return nil end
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
        or parentKey=="mineraldeposits" or parentKey=="drilldeposits"
        or (parentKey=="deposits" and
            oreCompact(canonical.Name):match("^deposit[a-z]?%d+$")) then
        category="DrillDeposit"
    end
    if category=="OreNode" and (
        not oreNodeStateAllows(canonical)
        or not oreNodeStateAllows(obj)
        or not U.oreHasVisibleGeometry(visual)) then
        return nil
    end
    if ownerMaterial and ownerMaterial~="Ore" then kind=ownerMaterial end
    if kindAttr and kind=="Ore" then kind=kindAttr end
    if ownerKind and kind=="Ore" then kind=ownerKind end
    -- A generic Deposit_d3 may have its real mineral in a nested ore part,
    -- prompt, or late-replicated StringValue/attribute.
    if kind=="Ore" then kind=U.oreMaterialFromOwner(canonical) or kind end
    -- Child material data can live beneath a generic Vein wrapper.
    if kind=="Ore" or oreCompact(kind)=="vein" then
        local stack={canonical}
        local inspected=0
        while #stack>0 and inspected<100 do
            local current=stack[#stack]
            stack[#stack]=nil
            inspected+=1
            if current:IsA("Model") or current:IsA("BasePart") then
                local _,_,_,childKind=oreSignals(current,false)
                if childKind then kind=childKind break end
            end
            if current:IsA("Model") or current:IsA("Folder") then
                for _,child in ipairs(current:GetChildren()) do
                    if child:IsA("Model") or child:IsA("Folder") or child:IsA("BasePart") then
                        stack[#stack+1]=child
                    end
                end
            end
        end
    end
    local displayName=U.oreDisplayName(canonical.Name,kind,category,ownerPrompt or promptName)
    return canonical,category,kind,displayName,visual
end

-- Prioritise section deposits above loose ore nodes. This is an indexing
-- policy, not a distance threshold; only replicated Instances are registered.
function U.oreLikelyDeposit(obj)
    if not obj then return false end
    local n=oreCompact(obj.Name)
    local parent=oreCompact(obj.Parent and obj.Parent.Name or "")
    if oreContainsAny(n,{"deposit","vein","seam","drillspot","drillsite"})
        or oreContainsAny(parent,{"oredeposits","mineraldeposits","drilldeposits",
            "oreveins","oreseams"}) then return true end
    return CollectionService:HasTag(obj,"DrillDeposit")
        or CollectionService:HasTag(obj,"OreDeposit")
        or CollectionService:HasTag(obj,"OreVein")
end
local function enqueueOre(obj)
    if cfg.visuals.ores and oreCandidateFast(obj) then
        if U.oreLikelyDeposit(obj) then
            oreFinder.pendingDeposits[obj]=true
            oreFinder.pending[obj]=nil
        elseif not oreFinder.pendingDeposits[obj] then
            oreFinder.pending[obj]=true
        end
    end
end
-- Collection tags reveal deposits already replicated to the client without
-- traversing all decorative models. No server requests or fabricated sites.
local function scanTaggedOre(generation)
    if not hub.active or not cfg.visuals.ores
        or generation~=oreFinder.generation or oreFinder.tagScanActive then return end
    oreFinder.tagScanActive=true
    local safe=U.safeSubsystemCall("oreTaggedScan",function()
    for _,tag in ipairs({"DrillDeposit","OreDeposit","OreVein","MineralDeposit",
        "DrillableDeposit","OreNode","MiningNode","Mineable"}) do
        local ok,items=pcall(function() return CollectionService:GetTagged(tag) end)
        if ok and type(items)=="table" then
            local inspected=0
            for _,obj in ipairs(items) do
                inspected+=1
                if inspected>2800 then break end
                if inspected%160==0 then task.wait() end
                if not hub.active or generation~=oreFinder.generation then
                    oreFinder.tagScanActive=false
                    return
                end
                if obj and obj:IsDescendantOf(Workspace) then
                    if obj:IsA("Model") or obj:IsA("BasePart")
                        or obj:IsA("ProximityPrompt") then
                        enqueueOre(obj)
                    elseif obj.Parent then
                        enqueueOre(obj.Parent)
                    end
                end
            end
        end
    end
    oreFinder.lastTaggedScanAt=now()
    end)
    -- A single malformed streamed instance must not permanently lock the
    -- tag-scanner and prevent later mineable-resource discovery.
    oreFinder.tagScanActive=false
    if not safe then
        oreFinder.stats.tagScanFailures=(oreFinder.stats.tagScanFailures or 0)+1
    end
end

local function registerOre(obj)
    if not cfg.visuals.ores or not obj or not obj:IsDescendantOf(Workspace) then return end
    local target,category,kind,displayName,visual=oreSnapshot(obj)
    if not target or not visual then return end
    local entry=oreFinder.records[target]
    -- Reconcile child records only when first establishing an owner. Doing a
    -- full records scan for every mesh of the same deposit caused quadratic
    -- work and sporadic frame spikes in dense sections.
    if category=="DrillDeposit" and not entry then
        for old,oldEntry in pairs(oreFinder.records) do
            if old~=target and old:IsDescendantOf(target) then
                U.clearVisual(oldEntry.visual or old)
                oreFinder.records[old]=nil
                oreFinder.recordCount=math.max(0,oreFinder.recordCount-1)
            end
        end
    end
    if not entry and oreFinder.recordCount>=1400 then return end
    if not entry then
        oreFinder.recordCount+=1
        oreFinder.stats.confirmed+=1
    elseif entry.visual and entry.visual~=visual then
        U.clearVisual(entry.visual)
    end
    -- A drillable seam may expose mineable child parts. Preserve the most
    -- specific classification across subsequent discoveries of that seam.
    if entry and (entry.category=="DrillDeposit" or category=="DrillDeposit") then
        category="DrillDeposit"
    end
    if entry and entry.kind and entry.kind~="Ore" and kind=="Ore" then
        kind=entry.kind
    end
    local name=U.oreDisplayName(target.Name,kind,category,displayName)
    if entry and entry.name and (not displayName or oreCompact(displayName)=="ore")
        and oreCompact(entry.name)~="oredeposit" then name=entry.name end
    if entry then
        if entry.source and oreFinder.sourceOwners[entry.source]==target then
            oreFinder.sourceOwners[entry.source]=nil
        end
        if entry.visual and oreFinder.visualOwners[entry.visual]==target then
            oreFinder.visualOwners[entry.visual]=nil
        end
    end
    local evidence=(obj:IsA("ProximityPrompt") and obj.Parent or obj)
    oreFinder.records[target]={category=category,kind=kind,name=name,
        source=evidence,visual=visual,nextAt=0,lastObserved=now(),
        nextVerifyAt=0,verifiedAt=0}
    oreFinder.sourceOwners[evidence]=target
    oreFinder.visualOwners[visual]=target
end

local function clearOreRecord(owner,reason)
    local entry=oreFinder.records[owner]
    if not entry then return false end
    oreFinder.records[owner]=nil
    oreFinder.recordCount=math.max(0,oreFinder.recordCount-1)
    if entry.source and oreFinder.sourceOwners[entry.source]==owner then
        oreFinder.sourceOwners[entry.source]=nil
    end
    if entry.visual and oreFinder.visualOwners[entry.visual]==owner then
        oreFinder.visualOwners[entry.visual]=nil
    end
    local visual=entry.visual or owner
    local shared=false
    for other,otherEntry in pairs(oreFinder.records) do
        if other~=owner and (otherEntry.visual or other)==visual then
            shared=true break
        end
    end
    if not shared then U.clearVisual(visual) end
    local key=tostring(reason or "unknown"):sub(1,32)
    oreFinder.stats.invalidated=(oreFinder.stats.invalidated or 0)+1
    oreFinder.stats.invalidatedByReason=oreFinder.stats.invalidatedByReason or {}
    oreFinder.stats.invalidatedByReason[key]=
        (oreFinder.stats.invalidatedByReason[key] or 0)+1
    return true
end

local function restoreOreSource(owner,existingSource)
    local candidate=existingSource
    if candidate and candidate:IsDescendantOf(Workspace) then
        local target,category,kind,name,visual=oreSnapshot(candidate)
        if target==owner and visual and category then
            return candidate,category,kind,name,visual
        end
    end
    local target,category,kind,name,visual=oreSnapshot(owner)
    if target==owner and visual and category then
        return owner,category,kind,name,visual
    end
    -- A canonical cluster may still contain another valid ore piece after
    -- the original mined sub-part is removed. Try only a bounded subset.
    local queue={owner}
    local index,inspected=1,0
    while index<=#queue and inspected<70 do
        local current=queue[index]
        index+=1
        inspected+=1
        if current~=owner and oreCandidateFast(current) then
            local key,cat,material,label,drawable=oreSnapshot(current)
            if key==owner and cat and drawable then
                return current,cat,material,label,drawable
            end
        end
        if current:IsA("Model") or current:IsA("Folder") then
            for _,child in ipairs(current:GetChildren()) do
                if child:IsA("Model") or child:IsA("Folder")
                    or child:IsA("BasePart") then
                    queue[#queue+1]=child
                end
            end
        end
    end
    return nil
end

local function oreVisible(entry)
    return cfg.visuals.ores and
        ((entry.category=="DrillDeposit" and cfg.visuals.oreDeposits)
            or (entry.category=="OreNode" and cfg.visuals.oreNodes))
end

local function updateOreVisual(obj,entry)
    local visual=entry and entry.visual or obj
    if not obj or not obj:IsDescendantOf(Workspace) or not visual
        or not visual:IsDescendantOf(Workspace) then
        clearOreRecord(obj,"left-world")
        return false
    end
    if not oreVisible(entry) then
        U.clearVisual(visual)
        return false
    end
    -- OreNode records are not permanent declarations. Mining can exhaust a
    -- node without unparenting its meshes; the rendered anchor might remain
    -- and a stale OreNode tag can outlive its interaction prompt.
    if entry.category=="OreNode" then
        local source=entry.source
        if not oreNodeStateAllows(obj)
            or (source and source:IsDescendantOf(Workspace)
                and not oreNodeStateAllows(source)) then
            -- Some servers temporarily disable mining during cooldown. Hide,
            -- but retain this owner so a later reactivation is discovered
            -- without requiring a new spawn event or full broad-world scan.
            if not entry.stateSuppressed then
                oreFinder.stats.stateSuppressed=(oreFinder.stats.stateSuppressed or 0)+1
            end
            entry.stateSuppressed=true
            entry.nextVerifyAt=0
            U.clearVisual(visual)
            return false
        end
        entry.stateSuppressed=false
        local t=now()
        if t>=(entry.nextVerifyAt or 0)
            and (oreFinder.validationRemaining or 0)>0 then
            oreFinder.validationRemaining-=1
            local found,cat,kind,name,newVisual=restoreOreSource(obj,source)
            oreFinder.stats.revalidated=(oreFinder.stats.revalidated or 0)+1
            if not found or not newVisual
                or not newVisual:IsDescendantOf(Workspace)
                or not U.oreHasVisibleGeometry(newVisual) then
                clearOreRecord(obj,"unverified-node")
                return false
            end
            -- A streamed node may resolve to a canonical drill deposit.
            -- Promote instead of leaving a stale node outline/tag.
            if cat=="DrillDeposit" then
                entry.category="DrillDeposit"
                entry.kind=kind
                entry.name=name
            elseif cat~="OreNode" then
                clearOreRecord(obj,"lost-ore-evidence")
                return false
            end
            if newVisual~=visual then
                if oreFinder.visualOwners[visual]==obj then
                    oreFinder.visualOwners[visual]=nil
                end
                U.clearVisual(visual)
                entry.visual=newVisual
                oreFinder.visualOwners[newVisual]=obj
                visual=newVisual
            end
            if entry.source and oreFinder.sourceOwners[entry.source]==obj then
                oreFinder.sourceOwners[entry.source]=nil
            end
            entry.source=found
            oreFinder.sourceOwners[found]=obj
            entry.verifiedAt=t
            entry.nextVerifyAt=t+((entry.distance or math.huge)<500 and 1.8 or 3.8)
            if not oreVisible(entry) then
                U.clearVisual(visual)
                return false
            end
        end
    end
    local category=entry.category
    local root=category=="OreNode" and U.oreVisiblePartAnchor(visual)
        or U.tagAnchor(visual)
    local observer=U.espObserverPosition()
    if not root or not root.Parent or not observer then
        U.clearVisual(visual)
        return false
    end
    local distance=(root.Position-observer).Magnitude
    entry.distance=distance
    if not U.playerEspWithinRange(distance,cfg.visuals.oreRange) then
        U.clearVisual(visual)
        return false
    end
    if category=="DrillDeposit" and (not entry.kind or entry.kind=="Ore")
        and now()>=(entry.nextMaterialAt or 0) then
        entry.nextMaterialAt=now()+1.7
        local material=U.oreMaterialFromOwner(obj)
        if material then
            entry.kind=material
            entry.name=U.oreDisplayName(obj.Name,material,category,nil)
        end
    end
    local h=U.addHighlight(visual,category,distance)
    if h then h.OutlineColor=U.colours[category] end
    if cfg.visuals.oreLabels then
        local isDeposit=category=="DrillDeposit"
        local labelDistance=isDeposit and cfg.visuals.oreRange
            or U.visualLabelRange(cfg.visuals.oreRange,6000)
        if labelDistance==0 or distance<=labelDistance then
            local dist=math.floor(distance+0.5)
            local label=string.upper(tostring(entry.name or
                U.oreDisplayName(obj.Name,entry.kind,category,nil)))
                ..(dist<=3000 and ("  •  "..tostring(dist)) or "")
            U.addTag(visual,category,label,labelDistance,10,
                category=="OreNode" and root or nil)
        else
            U.removeTag(visual)
        end
    else
        U.removeTag(visual)
    end
    return h~=nil or hub.tags[visual]~=nil
end

local function waitForInitialStreaming(generation)
    local started=now()
    while hub.active and cfg.visuals.ores and generation==oreFinder.generation
        and not hub.streamingGuard.fullScanCompleted
        and now()-started<1.35 do
        task.wait(0.15)
    end
    return hub.active and cfg.visuals.ores and generation==oreFinder.generation
end

local function scanOreWorld(generation)
    if oreFinder.activeScan then return end
    oreFinder.activeScan=true
    local ok=U.safeSubsystemCall("oreBroadScan",function()
    oreFinder.stats.scanCompleted=false
    scanTaggedOre(generation)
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
        if visited%220==0 then
            task.wait(U.deferBroadWorldScan() and 0.028 or 0.008)
        end
    end
    oreFinder.stats.scanned+=visited
    oreFinder.stats.scanCompleted=hub.active and cfg.visuals.ores
        and generation==oreFinder.generation and #stack==0
    oreFinder.stats.lastScanAt=now()
    end)
    if not ok then
        oreFinder.stats.scanCompleted=false
        oreFinder.stats.scanFailures=(oreFinder.stats.scanFailures or 0)+1
    end
    -- A failed scan must never leave an active flag blocking later retries.
    oreFinder.activeScan=false
end

function hub:setOreFinder(enabled)
    enabled=enabled==true
    if cfg.visuals.ores==enabled then return end
    cfg.visuals.ores=enabled
    oreFinder.generation+=1
    local generation=oreFinder.generation
    if enabled then
        task.spawn(function() scanTaggedOre(generation) end)
        task.spawn(function()
            -- Briefly defer only the broad scan, not tagged deposit discovery.
            if not waitForInitialStreaming(generation) then return end
            while oreFinder.activeScan and hub.active and cfg.visuals.ores
                and generation==oreFinder.generation do task.wait(0.08) end
            if hub.active and cfg.visuals.ores and generation==oreFinder.generation then
                scanOreWorld(generation)
            end
        end)
    else
        table.clear(oreFinder.pending)
        table.clear(oreFinder.pendingDeposits)
        task.spawn(function()
            local visited=0
            for obj,entry in pairs(oreFinder.records) do
                if not hub.active or cfg.visuals.ores or generation~=oreFinder.generation then return end
                U.clearVisual(entry.visual or obj)
                visited+=1
                if visited%65==0 then task.wait() end
            end
        end)
    end
end

function hub:refreshOreFinder(filterOnly)
    -- Filter OFF means clear old markers promptly rather than waiting for
    -- every stale mineable node to reach the round-robin visual budget.
    for _,entry in pairs(oreFinder.records) do entry.nextAt=0 end
    if not cfg.visuals.ores then return end
    oreFinder.stats.filterRefreshes+=1
    if filterOnly==true then
        oreFinder.stats.suppressedBroadScans+=1
        local generation=oreFinder.generation
        if not cfg.visuals.oreNodes or not cfg.visuals.oreDeposits then
            task.spawn(function()
                local visited=0
                for owner,entry in pairs(oreFinder.records) do
                    if generation~=oreFinder.generation or not hub.active
                        or not cfg.visuals.ores then return end
                    if not oreVisible(entry) then
                        U.clearVisual(entry.visual or owner)
                        visited+=1
                        if visited%90==0 then task.wait() end
                    end
                end
            end)
        end
        if now()-oreFinder.lastTaggedScanAt>=1.6 then
            task.spawn(function() scanTaggedOre(generation) end)
        end
        return
    end
    task.spawn(function() scanTaggedOre(oreFinder.generation) end)
    if not oreFinder.activeScan then
        oreFinder.stats.broadRefreshes+=1
        local generation=oreFinder.generation
        task.spawn(function()
            if hub.active and cfg.visuals.ores and generation==oreFinder.generation then
                scanOreWorld(generation)
            end
        end)
    end
end

function hub:debugOreFinder()
    local nodes,deposits,outlined,tagged,tracked=0,0,0,0,0
    local suppressed,orphaned,unverified=0,0,0
    for obj,entry in pairs(oreFinder.records) do
        if obj and obj.Parent then
            tracked+=1
            if entry.category=="DrillDeposit" then deposits+=1 else nodes+=1 end
            if entry.stateSuppressed then suppressed+=1 end
            if entry.category=="OreNode" and (entry.verifiedAt or 0)<=0 then unverified+=1 end
            local visual=entry.visual or obj
            if not obj:IsDescendantOf(Workspace) or not visual
                or not visual:IsDescendantOf(Workspace) then orphaned+=1 end
            if hub.highlights[visual] and hub.highlights[visual].Parent then outlined+=1 end
            if hub.tags[visual] and hub.tags[visual].Parent then tagged+=1 end
        end
    end
    return {enabled=cfg.visuals.ores,range=cfg.visuals.oreRange,
        deposits=deposits,nodes=nodes,tracked=tracked,outlined=outlined,tagged=tagged,
        suppressedNow=suppressed,orphaned=orphaned,unverified=unverified,
        scanned=oreFinder.stats.scanned,scanCompleted=oreFinder.stats.scanCompleted,
        pending=oreFinder.stats.pending or 0,
        filterRefreshes=oreFinder.stats.filterRefreshes,
        broadRefreshes=oreFinder.stats.broadRefreshes,
        suppressedBroadScans=oreFinder.stats.suppressedBroadScans,
        hiddenVisualUpdates=oreFinder.stats.hiddenVisualUpdates,
        lastTaggedScanAt=oreFinder.lastTaggedScanAt,
        streamingEnabled=hub.streamingGuard.streamingEnabled,
        revalidated=oreFinder.stats.revalidated or 0,
        invalidated=oreFinder.stats.invalidated or 0,
        stateSuppressed=oreFinder.stats.stateSuppressed or 0,
        invalidatedByReason=deepCopy(oreFinder.stats.invalidatedByReason or {}),
        validationRemaining=oreFinder.validationRemaining or 0,
        scanFailures=oreFinder.stats.scanFailures or 0,
        tagScanFailures=oreFinder.stats.tagScanFailures or 0,
        activeScan=oreFinder.activeScan==true,
        tagScanActive=oreFinder.tagScanActive==true}
end

-- Saved enabled setting must still perform the initial scan on first load.
if cfg.visuals.ores then
    task.spawn(function() scanTaggedOre(oreFinder.generation) end)
    task.spawn(function()
        local generation=oreFinder.generation
        if waitForInitialStreaming(generation) then scanOreWorld(generation) end
    end)
end
connect(Workspace.DescendantAdded,enqueueOre)
for _,tag in ipairs({"DrillDeposit","OreDeposit","OreVein","MineralDeposit",
    "DrillableDeposit","OreNode","MiningNode","Mineable"}) do
    connect(CollectionService:GetInstanceAddedSignal(tag),enqueueOre)
end
connect(Workspace.DescendantRemoving,function(obj)
    -- Events can describe a removed mesh/prompt rather than its canonical
    -- owner. Invalidate that owner's evidence without scanning all records
    -- on every DescendantRemoving event.
    local dependent=oreFinder.sourceOwners[obj] or oreFinder.visualOwners[obj]
    if oreFinder.records[obj] then clearOreRecord(obj,"removed") end
    if dependent and oreFinder.records[dependent] then
        oreFinder.records[dependent].nextVerifyAt=0
        oreFinder.records[dependent].nextAt=0
    end
    oreFinder.pending[obj]=nil
    oreFinder.pendingDeposits[obj]=nil
end)
task.spawn(function()
    while hub.active do
        if cfg.visuals.ores then
            local oreStartedAt=now()
            local processed=0
            for obj,_ in pairs(oreFinder.pendingDeposits) do
                oreFinder.pendingDeposits[obj]=nil
                if obj and obj.Parent then U.safeSubsystemCall("oreRegister",registerOre,obj) end
                processed+=1
                if processed>=90 then break end
            end
            if processed<90 then
                for obj,_ in pairs(oreFinder.pending) do
                    oreFinder.pending[obj]=nil
                    if obj and obj.Parent then U.safeSubsystemCall("oreRegister",registerOre,obj) end
                    processed+=1
                    if processed>=90 then break end
                end
            end
            local t=now()
            -- Bound expensive source reconstruction. Cheap presence/depletion
            -- checks still happen on each displayed node refresh.
            oreFinder.validationRemaining=16
            local jumpAt=hub.streamingGuard.lastJumpAt or -1e9
            if jumpAt>oreFinder.lastSectorJump and t-jumpAt>=0.70 then
                oreFinder.lastSectorJump=jumpAt
                if t-oreFinder.lastSectorSweep>=7 then
                    oreFinder.lastSectorSweep=t
                    hub:refreshOreFinder()
                end
            end
            local viewed=0
            for obj,entry in pairs(oreFinder.records) do
                if not obj or not obj:IsDescendantOf(Workspace)
                    or not entry.visual or not entry.visual:IsDescendantOf(Workspace) then
                    clearOreRecord(obj,"unparented")
                elseif t>=(entry.nextAt or 0) then
                    local showing=oreVisible(entry)
                    entry.nextAt=t+(showing and 0.65 or 2.4)
                    if not showing then
                        oreFinder.stats.hiddenVisualUpdates+=1
                    end
                    U.safeSubsystemCall("oreVisual",updateOreVisual,obj,entry)
                    viewed+=1
                    if viewed>=65 then break end
                end
            end
            oreFinder.stats.pending=processed
            U.profileWork("oreVisual",oreStartedAt)
            task.wait(U.deferBroadWorldScan() and 0.22 or 0.10)
        else
            task.wait(0.50)
        end
    end
end)
end -- isolated ore-finder module locals

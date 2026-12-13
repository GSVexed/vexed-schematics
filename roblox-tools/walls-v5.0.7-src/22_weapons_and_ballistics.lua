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
local function smoothedVelocity(part)
    if not part or not part:IsA("BasePart") then return Vector3.zero,Vector3.zero end
    local t=now()
    local position=part.Position
    local assembly=part.AssemblyLinearVelocity
    if assembly.Magnitude>220 then assembly=assembly.Unit*220 end
    local state=motionCache[part]
    if not state or t-state.t>0.35 then
        state={v=assembly,a=Vector3.zero,p=position,t=t}
    else
        local dt=math.max(t-state.t,1/240)
        local positional=(position-state.p)/dt
        if positional.Magnitude>220 then positional=positional.Unit*220 end
        local raw
        if positional.Magnitude>3 and assembly.Magnitude<1 then
            raw=positional
        elseif positional.Magnitude>1 and assembly.Magnitude>1 then
            local alignment=positional.Unit:Dot(assembly.Unit)
            local positionalWeight=alignment>0.75 and 0.42 or (alignment>0.25 and 0.18 or 0)
            raw=assembly:Lerp(positional,positionalWeight)
        elseif positional.Magnitude>1 then
            raw=positional
        else
            raw=assembly
        end
        if raw.Magnitude>110 then raw=raw.Unit*110 end
        local measuredA=(raw-state.v)/dt
        if measuredA.Magnitude>90 then measuredA=measuredA.Unit*90 end
        local blend=math.clamp(dt*8,0.16,0.56)
        state.a=state.a:Lerp(measuredA,math.clamp(dt*3.2,0.08,0.28))
        state.v=state.v:Lerp(raw,blend)
        state.p=position
        state.t=t
    end
    local horizontal=Vector3.new(state.v.X,0,state.v.Z)
    if horizontal.Magnitude>110 then horizontal=horizontal.Unit*110 end
    state.v=Vector3.new(horizontal.X,math.clamp(state.v.Y,-48,48),horizontal.Z)
    motionCache[part]=state
    return state.v,state.a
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
    local velocity,acceleration=smoothedVelocity(motionPart)
    local scale=1.0
    local maxTime=math.max(tonumber(profile.maxTime) or 1.5,0.08)
    -- Acceleration is too noisy to extrapolate with t^2, but it is useful as a
    -- confidence signal. Rapid replication/animation changes gently reduce lead
    -- rather than throwing the intercept point around.
    local stability=math.clamp(1-(acceleration.Magnitude/320),0.72,1)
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

local aimRuntime={lockedModel=nil,lockedCategory=nil,lockedPlayer=nil,lastVisibleAt=0,lockStartedAt=0,lastPoint=nil,lastPredictionOffset=nil,lastAppliedLook=nil}
hub.aimDiagnostics={
    reason="IDLE",weapon="UNKNOWN",candidates=0,visible=0,blocked=0,range=0,fov=0,arc=0,
    invalid=0,dead=0,gone=0,behind=0,screen=0,selfOcclusionAccepted=0
}

-- Violence District Hub 2.0.0-rc.50
-- Generated from violence-district-hub/src; helpers included.

local Config = (function()
local Config = {}
Config.file = "VEXED_VD_HUB_CONFIG_v1.json"
Config.categories = {"killer", "survivors", "generators", "pallets", "windows", "hooks", "exits", "traps", "zombies"}
local function clone(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for k, v in pairs(value) do result[k] = clone(v) end
    return result
end
local defaults = {
    schema = 6, page = "Overview", menuVisible = true, menuKey = "RightShift", position = {x = .5, y = .5}, size = {w = 650, h = 485},
    modes = {killer = 2, survivors = 2, generators = 2, pallets = 1, windows = 1, hooks = 1, exits = 2, traps = 1, zombies = 2},
    colours = {killer = "FF687D", survivors = "70BDFF", generators = "F4CD69", pallets = "E9C95E", windows = "B69B46",
        hooks = "EEA56D", exits = "83E9C1", traps = "FF9369", zombies = "B3D378", carrying = "FFBD55"},
    style = {strength = .24, tagSize = 13, distance = 800, playerDistance = 3000, states = true, carryCue = true, health = false},
    assist = {gun = false, flashlight = false, skillCheck = false, pallet = false, parry = false,
        fastVault = false, noFall = false, haste = false, shieldSteer = true, shieldGuide = true,
        shieldCharge = false, shieldChargeSeconds = 1.5, shieldMotion = false,
        shieldFastRamp = true, shieldRampSeconds = 2, shieldBoostAfterRamp = true,
        shieldHoming = true, shieldHomingRange = 160, shieldHomingTurnRate = 160,
        abyssCrouch = true, radius = 240},
    camera = {zoom = false, zoomDistance = 100000, fov = false, fovValue = 80, preserveAim = true},
}
function Config.defaults() return clone(defaults) end
local function finite(value, fallback, low, high)
    if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then return fallback end
    return math.clamp(value, low, high)
end
function Config.sanitize(raw)
    local result = Config.defaults()
    if type(raw) ~= "table" then return result end
    for _, category in ipairs(Config.categories) do
        result.modes[category] = math.floor(finite(type(raw.modes) == "table" and raw.modes[category], result.modes[category], 0, 2))
    end
    if raw.page == "Assistance" then result.page = "Combat"
    elseif raw.page == "Overview" or raw.page == "Visuals" or raw.page == "Combat"
        or raw.page == "Movement" or raw.page == "Shield" or raw.page == "Camera"
        or raw.page == "Theme" then result.page = raw.page end
    if type(raw.menuVisible) == "boolean" then result.menuVisible = raw.menuVisible end
    if type(raw.menuKey) == "string" and raw.menuKey ~= "LeftControl" and raw.menuKey ~= "LeftAlt" and #raw.menuKey <= 24 and raw.menuKey:match("^[%a%d]+$") then result.menuKey = raw.menuKey end
    if type(raw.position) == "table" then
        result.position.x = finite(raw.position.x, .5, .05, .95)
        result.position.y = finite(raw.position.y, .5, .05, .95)
    end
    if type(raw.size) == "table" then
        local w,h=raw.size.w,raw.size.h
        if type(raw.schema)=="number" and raw.schema<5 and type(w)=="number" and type(h)=="number" then
            -- One-time compact-window migration. The exact previous default
            -- becomes the new stock footprint; resized windows keep their
            -- custom relative proportions, simply at a smaller scale.
            if w==830 and h==650 or (w==560 and h==500 and raw.schema~=4) then
                w,h=650,485
            else
                w,h=w*.82,h*.78
            end
        end
        result.size.w = finite(w, 650, 610, 980)
        result.size.h = finite(h, 485, 465, 740)
    end
    for group, template in pairs({style = defaults.style, assist = defaults.assist, camera = defaults.camera}) do
        local supplied = type(raw[group]) == "table" and raw[group] or {}
        for key, default in pairs(template) do
            if type(default) == "boolean" and type(supplied[key]) == "boolean" then result[group][key] = supplied[key] end
        end
    end
    -- Remove the failed Q feature and reset only the two unverified timer
    -- requests on the first rc30 migration; preserve manual shield steering.
    if type(raw.schema)=="number" and raw.schema<6 then
        result.assist.shieldCharge=false
        result.assist.shieldMotion=false
    end
    local s, a, c = type(raw.style) == "table" and raw.style or {}, type(raw.assist) == "table" and raw.assist or {}, type(raw.camera) == "table" and raw.camera or {}
    result.style.strength = finite(s.strength, result.style.strength, .05, 1)
    result.style.tagSize = math.floor(finite(s.tagSize, result.style.tagSize, 10, 24))
    result.style.distance = finite(s.distance, result.style.distance, 50, 1000000)
    result.style.playerDistance = finite(s.playerDistance, finite(s.distance, result.style.playerDistance, 50, 1000000), 50, 1000000)
    if type(a.skillCheck) ~= "boolean" then
        result.assist.skillCheck = a.generator == true or a.healing == true or a.special == true
    end
    result.assist.radius = finite(a.radius, result.assist.radius, 30, 2000)
    result.assist.shieldChargeSeconds = math.floor(finite(a.shieldChargeSeconds, 1.5, 1, 3)*10+.5)/10
    result.assist.shieldRampSeconds = math.floor(finite(a.shieldRampSeconds, 2, 1.5, 4)*10+.5)/10
    result.assist.shieldHomingRange = math.floor(finite(a.shieldHomingRange,160,40,300)+.5)
    result.assist.shieldHomingTurnRate = math.floor(finite(a.shieldHomingTurnRate,160,80,240)/5+.5)*5
    result.camera.zoomDistance = finite(c.zoomDistance, result.camera.zoomDistance, 8, 1000000)
    result.camera.fovValue = finite(c.fovValue, result.camera.fovValue, 40, 120)
    if type(raw.colours) == "table" then
        for key in pairs(result.colours) do
            local value = raw.colours[key]
            if type(value) == "string" then
                value = value:gsub("^#", ""):upper()
                if #value == 6 and value:match("^%x+$") then result.colours[key] = value end
            end
        end
    end
    if raw.schema ~= 3 and raw.schema ~= 4 and raw.schema ~= 5 and raw.schema ~= 6 then
        -- Only migrate old stock values. Explicit OFFs and custom colours survive.
        if result.colours.pallets == "78DDB8" then result.colours.pallets = defaults.colours.pallets end
        if result.colours.windows == "AFA4FF" then result.colours.windows = defaults.colours.windows end
        if s.strength == .6 then result.style.strength = defaults.style.strength end
        if s.distance == 3000 then result.style.distance = defaults.style.distance end
    end
    return result
end
function Config.load(io)
    if type(io.read) == "function" and type(io.decode) == "function" then
        for _, path in ipairs({Config.file, Config.file .. ".backup"}) do
            local ok, text = pcall(io.read, path)
            if ok and type(text) == "string" and #text <= 131072 then
                local decoded, value = pcall(io.decode, text)
                if decoded and type(value) == "table" and (value.schema == 1 or value.schema == 2 or value.schema == 3 or value.schema == 4 or value.schema == 5 or value.schema == 6) then return Config.sanitize(value), path end
            end
        end
    end
    return Config.defaults(), "defaults"
end
-- Keep the prior valid configuration until the replacement has been staged and
-- read back. Executor file APIs do not promise atomic rename; a verified backup
-- therefore remains the recovery point if the final write is interrupted.
function Config.save(io, value)
    if type(io.write) ~= "function" or type(io.encode) ~= "function" then
        return false, "File saving is unavailable"
    end
    local ok, result = pcall(function()
        local encoded = io.encode(Config.sanitize(value))
        assert(type(encoded) == "string" and #encoded <= 131072, "Invalid settings payload")
        local previous
        if type(io.read) == "function" and type(io.decode) == "function" then
            local readOk, old = pcall(io.read, Config.file)
            if readOk and type(old) == "string" and #old <= 131072 then
                local decoded, raw = pcall(io.decode, old)
                if decoded and type(raw) == "table" and type(raw.schema) == "number"
                    and raw.schema >= 1 and raw.schema <= 6 then previous = old end
            end
        end
        io.write(Config.file .. ".pending", encoded)
        if type(io.read) == "function" then
            assert(io.read(Config.file .. ".pending") == encoded, "Settings staging verification failed")
        end
        if previous then
            io.write(Config.file .. ".backup", previous)
        else
            -- First save or damaged primary: keep an existing valid backup.
            local keepBackup = false
            if type(io.read) == "function" and type(io.decode) == "function" then
                local readOk, old = pcall(io.read, Config.file .. ".backup")
                if readOk and type(old) == "string" and #old <= 131072 then
                    local decoded, raw = pcall(io.decode, old)
                    keepBackup = decoded and type(raw) == "table" and type(raw.schema) == "number"
                        and raw.schema >= 1 and raw.schema <= 6
                end
            end
            if not keepBackup then io.write(Config.file .. ".backup", encoded) end
        end
        io.write(Config.file, encoded)
        if type(io.read) == "function" then
            assert(io.read(Config.file) == encoded, "Settings write verification failed")
        end
    end)
    return ok, result
end
return Config

end)()

local Scope = (function()
local Scope = {}
Scope.__index = Scope
function Scope.new() return setmetatable({alive = true, tasks = {}, children = {}}, Scope) end
function Scope:add(dispose)
    if not self.alive then pcall(dispose) return dispose end
    self.tasks[#self.tasks + 1] = dispose
    return dispose
end
function Scope:connect(signal, callback)
    local connection = signal:Connect(function(...)
        if self.alive then callback(...) end
    end)
    self:add(function() connection:Disconnect() end)
    return connection
end
function Scope:child()
    local child = Scope.new()
    if not self.alive then child:destroy() return child end
    self.children[child] = true
    child.parent = self
    return child
end
function Scope:patch(target, key, wrapper)
    if not self.alive then return nil end
    local original = target[key]
    target[key] = wrapper
    self:add(function() if target[key] == wrapper then target[key] = original end end)
    return original
end
function Scope:destroy()
    if not self.alive then return end
    self.alive = false
    local children = {}
    for child in pairs(self.children) do children[#children + 1] = child end
    for _, child in ipairs(children) do child:destroy() end
    if self.parent then self.parent.children[self] = nil self.parent = nil end
    for i = #self.tasks, 1, -1 do pcall(self.tasks[i]) end
    table.clear(self.tasks)
    table.clear(self.children)
end
return Scope

end)()

local Rules = (function()
local Rules = {}
function Rules.mode(current, selected) return current == selected and 0 or selected end
function Rules.role(player)
    local ranked = player:GetAttribute("RankedRole")
    local team = player.Team and player.Team.Name
    if team == "Killer" then return "killer" end
    if team == "Survivors" or team == "Survivor" then return "survivors" end
    if team then return nil end
    if ranked == "Killer" then return "killer" end
    if ranked == "Survivor" or ranked == "Survivors" then return "survivors" end
end
function Rules.completedGenerator(object)
    local progress = object:GetAttribute("RepairProgress")
    return object:GetAttribute("Completed") == true
        or (type(progress) == "number" and progress == progress and progress >= 100 and progress < math.huge)
end
function Rules.percent(value)
    if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then return nil end
    return tostring(math.floor(math.clamp(value, 0, 100) + .5)) .. "%"
end
-- Zombie waves may use generic names and may not carry a Zombie tag.
-- Generic NPC fallback is round-scoped and excludes real player characters.
function Rules.zombie(model, isPlayer, allowGeneric)
    if isPlayer or not model:IsA("Model") then return false end
    local ancestor = model.Parent
    while ancestor do
        if ancestor:IsA("WorldModel") or ancestor:IsA("ViewportFrame") then return false end
        ancestor = ancestor.Parent
    end
    local humanoid = model:FindFirstChildOfClass("Humanoid")
    local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
        or model:FindFirstChild("RootPart") or model:FindFirstChild("Root")
    if not humanoid and not root then return false end
    local name = string.lower(model.Name)
    local kind = string.lower(tostring(model:GetAttribute("NPCType") or model:GetAttribute("CreatureType")
        or model:GetAttribute("EnemyType") or model:GetAttribute("EntityType") or ""))
    local explicit = name:find("zombie", 1, true) ~= nil or name:find("undead", 1, true) ~= nil
        or name:find("infected", 1, true) ~= nil or kind:find("zombie", 1, true) ~= nil
        or kind:find("undead", 1, true) ~= nil or kind:find("infected", 1, true) ~= nil
        or model:GetAttribute("IsZombie") == true or model:GetAttribute("Zombie") == true or model:HasTag("Zombie")
    if explicit then return true end
    return allowGeneric == true and humanoid ~= nil and humanoid.Health > 0 and root ~= nil
end
function Rules.skill(offset, previous, delta, speed)
    if type(offset) ~= "number" or offset ~= offset then return false end
    if offset >= 102 and offset <= 116 then return true end
    if offset >= 96 and offset < 102 then
        local advance = math.clamp(delta or 1 / 60, 0, .05) * (speed or 360 / 1.3)
        return offset + advance >= 102
    end
    return previous ~= nil and previous < 102 and offset > 116 and offset < 145
end
-- Killer identity is replicated on the *character* model. Confirmed in
-- VD match capture 11007: Workspace.<killer>.MorphedKiller = "Abysswalker".
-- Never infer identity from a username, skin color or guessed roster.
function Rules.text(category, object, player)
    if player then
        if category == "killer" and typeof(object) == "Instance" then
            local raw = object:GetAttribute("MorphedKiller")
            if type(raw) == "string" then
                local chosen = raw:match("^%s*(.-)%s*$")
                if chosen and #chosen > 0 and #chosen <= 36
                    and chosen ~= "None" and chosen ~= "nil" and chosen ~= "Unknown" then
                    return player.Name .. " [" .. chosen .. "]"
                end
            end
        end
        return player.Name
    end
    if category == "generators" then return Rules.percent(object:GetAttribute("RepairProgress")) or "GEN" end
    return ({pallets = "PALLET", windows = "WINDOW", hooks = "HOOK", exits = "EXIT", traps = "TRAP", zombies = "zombie"})[category] or ""
end
return Rules

end)()

local Bootstrap = (function()
local Bootstrap={}
Bootstrap.template=[====[
-- Vexed Violence District bootstrap v2 (owned autoexec file).
-- rc.50: immutable source, SHA-256 checked before execution, VD universe only.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 6739698191 then return end
local env=type(getgenv)=="function" and getgenv() or _G
local release={ref="@COMMIT@",sha256="@HASH@",version="2.0.0-rc.50"}
local old=env.VEXED_VD_BOOT
local initialJob=game.JobId
local known={
    ["2.0.0-rc.44"]={ref="1748f8cb3fc931e7e05ee5c192d5041a965ce93d",sha256="51c14f1be49be1149a04ee88ebfb66eee93eb6a91f541a539de463f28943b3b1",bytes=516277},
    ["2.0.0-rc.45"]={ref="07cf3359d142f665b491bfcc474950ce8834464d",sha256="076c7e4ecd5489fda98bf43b2fb1ecc7373f17cb1cc79d77bf5bb89f785188ea",bytes=535110},
    ["2.0.0-rc.46"]={ref="3e65a3a49d63b450aea04b08019974176812efca",sha256="7547e0fa034a0943beb7eae33058efc9fade584d35cad910c73827e8ba92330c",bytes=546852},
    ["2.0.0-rc.47"]={ref="216290c97f7fc05213be21ae8d4dcb065281c96d",sha256="9dcea2a4b314efd358ee1330addc741bfa4826586026014a29885c8e9b04adb0",bytes=557754},
    ["2.0.0-rc.48"]={ref="aae2e1c5359bd4d16585feb4b913aff7cef9f7c4",sha256="714a026b8fa863c8e515c8576fd0b64d57c346ece83ab73def977ee5b8b45060",bytes=559939},
    ["2.0.0-rc.49"]={ref="85f2212fc9e7cfcbe7867c94931ace6939a90a09",sha256="9ad575641c33415e4e84f8fb01db8e417ccb8321ff99533ca0aaf9f580c3d989",bytes=571331}
}
if type(old)=="table" and old.job==initialJob and old.unloaded then return end
if type(old)=="table" and old.job==initialJob and old.loading then
    local deadline=os.clock()+10
    repeat
        task.wait(.1) old=env.VEXED_VD_BOOT
    until type(old)~="table" or old.job~=initialJob or not old.loading or os.clock()>=deadline
    if type(old)=="table" and old.job==initialJob and (old.loading or old.unloaded) then return end
end
local previous,previousMeta,previousPin
if type(old)=="table" and old.job==initialJob and old.hub and old.hub.active then
    local candidate=old.hub
    local pin=known[candidate.version]
    if not pin then return end -- Same/newer/unknown active hubs are never replaced.
    local meta=env.VEXED_VD_RELEASE
    if type(meta)~="table" or meta.version~=candidate.version or meta.ref~=pin.ref or meta.sha256~=pin.sha256 then return end
    previous,previousMeta,previousPin=candidate,meta,pin
end
local state={job=initialJob,loading=true,unloaded=false,hub=previous}
env.VEXED_VD_BOOT=state
local sha256=(function()
-- SHA-256, FIPS 180-4. Used once before executing a pinned download.
local function sha256(message)
    local b=bit32
    local band,bxor,bnot,rrotate,rshift=b.band,b.bxor,b.bnot,b.rrotate,b.rshift
    local K={
        0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
        0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
        0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
        0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
        0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
        0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
        0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
        0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2}
    local h={0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19}
    local function word(n)
        return string.char(band(rshift(n,24),255),band(rshift(n,16),255),band(rshift(n,8),255),band(n,255))
    end
    local length=#message
    local padded=message..string.char(128)..string.rep(string.char(0),(55-length)%64)
        ..word(math.floor(length/536870912))..word((length*8)%4294967296)
    local w=table.create(64,0)
    for offset=1,#padded,64 do
        if offset%16384==1 then task.wait() end
        for i=1,16 do
            local p=offset+(i-1)*4
            local a,c,d,e=string.byte(padded,p,p+3)
            w[i]=a*16777216+c*65536+d*256+e
        end
        for i=17,64 do
            local x,y=w[i-15],w[i-2]
            local s0=bxor(rrotate(x,7),rrotate(x,18),rshift(x,3))
            local s1=bxor(rrotate(y,17),rrotate(y,19),rshift(y,10))
            w[i]=(w[i-16]+s0+w[i-7]+s1)%4294967296
        end
        local a,c,d,e,f,g,j,k=h[1],h[2],h[3],h[4],h[5],h[6],h[7],h[8]
        for i=1,64 do
            local s1=bxor(rrotate(f,6),rrotate(f,11),rrotate(f,25))
            local choice=bxor(band(f,g),band(bnot(f),j))
            local t1=(k+s1+choice+K[i]+w[i])%4294967296
            local s0=bxor(rrotate(a,2),rrotate(a,13),rrotate(a,22))
            local majority=bxor(band(a,c),band(a,d),band(c,d))
            local t2=(s0+majority)%4294967296
            k,j,g,f,e,d,c,a=j,g,f,(e+t1)%4294967296,d,c,a,(t1+t2)%4294967296
        end
        local v={a,c,d,e,f,g,j,k}
        for i=1,8 do h[i]=(h[i]+v[i])%4294967296 end
    end
    local out=table.create(8)
    for i=1,8 do out[i]=string.format("%08x",h[i]) end
    return table.concat(out)
end
return sha256

end)()
local UpgradeGuard=(function()
local Guard={}
function Guard.ready(hub,player,now)
    if type(hub)~="table" or not hub.active or not player then return false,"HUB_CHANGED" end
    if hub.cfg and hub.cfg.menuVisible then return false,"MENU_OPEN" end
    if hub.inputBlocked then return false,"INPUT_BLOCKED" end
    if hub.actionOwner and hub.actionOwner.untilAt>now then return false,"OWNED_ACTION" end
    if hub.inputs and next(hub.inputs.slots or {}) then return false,"GENERATED_INPUT" end
    local rush=hub.shieldCharge and hub.shieldCharge.rush
    if rush and not rush.ended then return false,"SHIELD_RUSH" end
    local pending=hub.shieldCharge and hub.shieldCharge.pending
    if pending and not pending.ended then return false,"SHIELD_PENDING" end
    -- A confirmed lobby has no match action to interrupt. It is safe to replace
    -- the hub there while Roblox is unfocused or the next character is absent.
    local round=true
    if type(hub.roundActive)=="function" then
        local ok,value=pcall(hub.roundActive,hub)
        if not ok or type(value)~="boolean" then return false,"ROUND_UNKNOWN" end
        round=value
    end
    if not round then return true,"IDLE_LOBBY" end
    if type(hub.isFocused)=="function" and not hub:isFocused() then return false,"FOCUS_LOST" end
    local character=player.Character
    local humanoid=character and character:FindFirstChildOfClass("Humanoid")
    local root=character and character:FindFirstChild("HumanoidRootPart")
    if not character or not humanoid or humanoid.Health<=0 or not root or root.Anchored then return false,"CHARACTER_BUSY" end
    if player:GetAttribute("IsDead") or player:GetAttribute("HasEscaped") then return false,"CHARACTER_ENDED" end
    for _,name in ipairs({"IsCarried","IsHooked","IsDowned","Dying","Trapped","Rooted","IsStunned","overridelookscript"}) do
        if character:GetAttribute(name)==true then return false,"NATIVE_ACTION" end
    end
    if character:HasTag("doing action") or player:GetAttribute("TofAimZoom")==true then return false,"NATIVE_ACTION" end
    if root:FindFirstChild("RushVelocity") then return false,"SHIELD_RUSH" end
    local controller=hub.assist and hub.assist.controller
    if controller then
        for _,key in ipairs({"isVaulting","isSlideingPallet","isDroppingPallet","isHitAnimating","isKnocked","isHealingActive"}) do
            if controller[key]==true then return false,"NATIVE_CONTROLLER_BUSY" end
        end
    end
    local challenge=hub.assist and hub.assist.challenge
    if challenge and type(challenge.at)=="number" and now-challenge.at<15 then return false,"SKILL_CHECK" end
    if hub.assist and hub.assist.flashPart then return false,"ITEM_IN_USE" end
    local context=character:FindFirstChild("CheckInterractable")
    if context then
        for _,name in ipairs({"isVaulting","isSliding","isDroppingPallet","isRepairing","isHealing","isUnhooking","isExiting"}) do
            if context:GetAttribute(name)==true then return false,"NATIVE_CONTEXT_BUSY" end
        end
    end
    local pg=player:FindFirstChildOfClass("PlayerGui")
    local prompt=pg and pg:FindFirstChild("SkillCheckPromptGui")
    local check=prompt and prompt:FindFirstChild("Check")
    if check and check.Visible then return false,"SKILL_CHECK" end
    return true,"IDLE_MATCH"
end
return Guard
end)()
for attempt=1,3 do
    if state.unloaded then break end
    local ok,body=pcall(function()
        return game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/"..release.ref.."/roblox-tools/violence-district-hub-v2.0.0-rc.50.lua")
    end)
    if ok and type(body)=="string" and #body<=1048576 then
        if sha256(body)~=release.sha256 then
            warn("[VD HUB] Integrity check failed; downloaded code was not executed.") break
        end
        if not body:sub(1,64):find("Violence District Hub 2.0.0-rc.50",1,true) then
            warn("[VD HUB] Unexpected release identity; code was not executed.") break
        end
        local chunk,err=loadstring(body,"VexedVD-rc50")
        if not chunk then warn("[VD HUB] Release did not compile: "..tostring(err)) break end
        local rollback
        if previous then
            local read,prior=pcall(function()
                return game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/"..previousMeta.ref.."/roblox-tools/violence-district-hub-v"..previousMeta.version..".lua")
            end)
            if not read or type(prior)~="string" or #prior~=previousPin.bytes or sha256(prior)~=previousMeta.sha256 then
                warn("[VD HUB] Previous release could not be verified; the running hub was retained.") break
            end
            rollback=loadstring(prior,"VexedVD-prior-verified")
            if not rollback then break end
            local deadline=os.clock()+90
            repeat
                if game.JobId~=initialJob or env.VEXED_VD_HUB~=previous or not previous.active or old.unloaded then break end
                if UpgradeGuard.ready(previous,game:GetService("Players").LocalPlayer,os.clock()) then break end
                task.wait(.15)
            until os.clock()>=deadline
            if game.JobId~=initialJob or env.VEXED_VD_HUB~=previous or not previous.active or old.unloaded
                or not UpgradeGuard.ready(previous,game:GetService("Players").LocalPlayer,os.clock()) then
                if old.unloaded then state.unloaded=true end
                warn("[VD HUB] New release waits for an idle join; the current hub was retained.") break
            end
            local saved,result=pcall(previous.save,previous)
            if not saved or result~=true then break end
            if not UpgradeGuard.ready(previous,game:GetService("Players").LocalPlayer,os.clock()) then break end
        end
        env.VEXED_VD_RELEASE=release
        local ran,result=pcall(chunk)
        if ran and type(result)=="table" and result.active and result.version==release.version then state.hub=result
        elseif previous and rollback then
            local partial=env.VEXED_VD_HUB
            if type(partial)=="table" and partial~=previous and type(partial.Destroy)=="function" then pcall(partial.Destroy,partial,"reexecute") end
            env.VEXED_VD_RELEASE=previousMeta
            local restored,prior=pcall(rollback)
            if restored and type(prior)=="table" and prior.active and prior.version==previousMeta.version then state.hub=prior
            else warn("[VD HUB] Upgrade and prior-release recovery were unconfirmed.") end
        else warn("[VD HUB] Startup failed; a verified prior release remains available.") end
        break
    end
    if attempt<3 then task.wait(attempt) end
end
state.loading=false
]====]
function Bootstrap.make(release)
    if type(release)~="table" or type(release.ref)~="string" or #release.ref~=40
        or not release.ref:match("^[0-9a-f]+$") or type(release.sha256)~="string"
        or #release.sha256~=64 or not release.sha256:match("^[0-9a-f]+$")
        or release.version~="2.0.0-rc.50" then return nil end
    return (Bootstrap.template:gsub("@COMMIT@",release.ref):gsub("@HASH@",release.sha256))
end
return Bootstrap

end)()

local Recorder = (function()
local Recorder = {}
Recorder.schema = "VD_HUB_DIAG_MANIFEST_V1"
local function finite(value) return type(value) == "number" and value == value and math.abs(value) < math.huge end
local privateKeys={token=true,password=true,secret=true,authorization=true,cookie=true,
    script_key=true,api_key=true,apikey=true,access_token=true,refresh_token=true}
local function boundedString(value,limit)
    local text = value:sub(1,limit)
    local ok,length = pcall(utf8.len,text)
    if not ok or not length then
        -- A truncated UTF-8 sequence (or executor error bytes) must never poison JSON.
        text = text:gsub("[\128-\255]",function(c) return string.format("\\x%02x",string.byte(c)) end)
    end
    return text
end
function Recorder.clean(value, depth, seen)
    depth,seen = depth or 0,seen or {}
    local kind = typeof(value)
    if kind == "nil" or kind == "boolean" then return value end
    if kind == "number" then return finite(value) and value or tostring(value) end
    if kind == "string" then return boundedString(value,512) end
    if kind == "Vector3" then return {x = Recorder.clean(value.X),y = Recorder.clean(value.Y),z = Recorder.clean(value.Z)} end
    if kind == "Instance" then
        local ok,name=pcall(function() return value.ClassName end)
        return boundedString(ok and ("<instance:"..name..">") or "<inaccessible-instance>",80)
    end
    if kind ~= "table" then return boundedString(tostring(value),120) end
    if depth >= 5 or seen[value] then return "<bounded>" end
    seen[value] = true
    local out,count = {},0
    -- String keys avoid Roblox JSON's ambiguous sparse/mixed numeric tables.
    for key,v in pairs(value) do
        count += 1 if count > 64 then out._omitted = true break end
        if type(key) == "string" or type(key) == "number" then
            local name=boundedString(tostring(key),64)
            if privateKeys[name:lower()] then out[name]="<redacted>"
            else out[name]=Recorder.clean(v,depth+1,seen) end
        end
    end
    seen[value] = nil return out
end
function Recorder.adler(text)
    local a,b = 1,0
    for i=1,#text do a = (a+string.byte(text,i))%65521 b = (b+a)%65521 end
    return string.format("%08x",b*65536+a)
end
function Recorder.mount(hub)
    local S,scope = hub.S,hub.scope:child()
    local self = {queue = {},ring = {},parts = {},bytes = 0,events = 0,dropped = 0,coalesced = 0,failures = 0,
        start = os.clock(),nextSample = 0,nextFlush = 0,burstUntil = 0,nextBurst = 0,backoff = 1,cpu = 0,maxCpu = 0,totalFailures=0,
        maxQueue = 0,recordCpu = 0,flushSeconds = 0,maxFlushSeconds = 0,busy = false,closed = false,storage = true,throttled = false,seq = 0}
    local write,read,list,delete = hub:api("writefile"),hub:api("readfile"),hub:api("listfiles"),hub:api("delfile")
    local encode = function(value) return S.Http:JSONEncode(value) end
    local guid = S.Http:GenerateGUID(false):gsub("[^%x]",""):sub(1,12)
    self.prefix = "VD_HUB_DIAG_v1_"..os.date("!%Y%m%d_%H%M%S").."_"..guid
    self.manifest = self.prefix.."_manifest.json"
    local maxBytes,maxParts = 16*1024*1024,2048
    self.storage = write ~= nil
    -- Retain the four most recent completed/session checkpoints in this namespace.
    -- Only basenames from validated owned manifests are eligible for removal.
    if list and read and delete then
        task.spawn(function()
            local ok,files = pcall(list,"") if not ok or type(files) ~= "table" then return end
            local manifests = {}
            for _,file in ipairs(files) do
                local name = tostring(file):match("([^/\\]+)$")
                if name and name:match("^VD_HUB_DIAG_v1_%d%d%d%d%d%d%d%d_%d%d%d%d%d%d_%x+_manifest%.json$") then manifests[#manifests+1] = name end
            end
            table.sort(manifests)
            for i=1,math.max(0,#manifests-3) do
                if not scope.alive then return end
                local name = manifests[i]
                pcall(function()
                    local text = read(name) if #text > 1024*1024 then return end
                    local m = S.Http:JSONDecode(text)
                    local prefix = name:gsub("_manifest%.json$","")
                    if m.schema ~= Recorder.schema or m.universe ~= 6739698191 or m.prefix ~= prefix or type(m.parts) ~= "table" or #m.parts > maxParts then return end
                    for _,part in ipairs(m.parts) do
                        if type(part.name) ~= "string" or not part.name:match("^"..prefix.."_%d%d%d%d%.jsonl$") then return end
                    end
                    for _,part in ipairs(m.parts) do pcall(delete,part.name) end
                    pcall(delete,name..".backup") pcall(delete,name)
                end)
            end
        end)
    end
    function self:record(kind,data,important)
        if self.closed then return end
        if self.bytes > maxBytes-65536 and not important then self.dropped += 1 return end
        local now = os.clock()
        if important and now >= self.nextBurst then
            self.nextBurst,self.burstUntil = now+1,now+2
            for _,sample in ipairs(self.ring) do
                if not sample.emitted and #self.queue < 360 then
                    self.queue[#self.queue+1]={t=sample.t,kind=sample.kind,data=sample.data}
                    sample.emitted=true
                end
            end
            table.clear(self.ring)
        end
        if #self.queue >= 384 then
            if important then
                local at
                for i,event in ipairs(self.queue) do if not event.important then at = i break end end
                if at then table.remove(self.queue,at) else self.dropped += 1 return end
            else self.dropped += 1 return end
            self.dropped += 1
        end
        self.seq += 1
        self.queue[#self.queue+1] = {seq = self.seq,t = now-self.start,kind = kind,data = Recorder.clean(data),important = important == true}
        self.maxQueue = math.max(self.maxQueue,#self.queue)
        self.recordCpu += os.clock()-now
    end
    local function metadata(state)
        return {schema = Recorder.schema,recordSchema = "VD_HUB_DIAG_EVENT_V1",prefix = self.prefix,universe = game.GameId,
            place = game.PlaceId,placeVersion = game.PlaceVersion,version = hub.version,build=hub.build,job = game.JobId,
            parts = self.parts,bytes = self.bytes,events = self.events,state = state or "checkpoint",duration = os.clock()-self.start,
            dropped = self.dropped,coalesced = self.coalesced,failures = self.failures,totalFailures=self.totalFailures,backoff = self.backoff,
            cpuSeconds = self.cpu,recordCpuSeconds = self.recordCpu,flushSeconds = self.flushSeconds,maxFlushSeconds = self.maxFlushSeconds,maxStepSeconds = self.maxCpu,maxQueue = self.maxQueue,
            coverage=hub.coverage,processingErrors=hub.errors,sampleErrors=self.sampleErrors,limits = {bytes = maxBytes,parts = maxParts,queue = 384,sessions = 4},
            retentionAvailable = list ~= nil and delete ~= nil,noDecompile = true}
    end
    function self:flush(state)
        if self.closed and self.finalState then state=self.finalState end
        if state then self.pendingState = state end
        if self.busy or not self.storage then return end
        self.busy = true
        task.spawn(function()
            local started = os.clock()
            local batch,lines,size,count = {},{},0,0
            -- Encode and detach before any executor file API can yield. Newly
            -- arriving records then belong solely to the live bounded queue.
            for _,event in ipairs(self.queue) do
                local good,line = pcall(encode,event)
                if good and #line <= 16384 then
                    if size+#line+1 > 65536 then break end
                    batch[#batch+1],lines[#lines+1] = event,line
                    size += #line+1
                else self.dropped += 1 end
                count += 1
            end
            local remaining = {}
            for i=count+1,#self.queue do remaining[#remaining+1] = self.queue[i] end
            self.queue = remaining
            local partCommitted = false
            local ok,err = pcall(function()
                if #lines > 0 and self.bytes+size <= maxBytes and #self.parts < maxParts then
                    local body = table.concat(lines,"\n").."\n"
                    local index = #self.parts+1
                    local name = self.prefix.."_"..string.format("%04d",index)..".jsonl"
                    write(name,body)
                    local hash = Recorder.adler(body)
                    if read then local check = read(name) assert(#check == #body and Recorder.adler(check) == hash,"Checkpoint readback mismatch") end
                    self.parts[index] = {name = name,bytes = #body,adler32 = hash,events = #lines}
                    self.bytes,self.events = self.bytes+#body,self.events+#lines
                    partCommitted = true
                elseif #lines > 0 then
                    self.dropped += #batch self.throttled = true partCommitted = true
                end
                local stateNow = self.pendingState
                local body = encode(metadata(#self.queue == 0 and stateNow or "draining"))
                write(self.manifest..".backup",body) write(self.manifest,body)
                if #self.queue == 0 then self.pendingState = nil end
                self.failures = 0
            end)
            if not ok then
                if not partCommitted then
                    -- Requeue failed records within the same fixed capacity. Existing
                    -- live important events are retained; omissions are counted.
                    for _,event in ipairs(batch) do
                        if #self.queue < 384 then self.queue[#self.queue+1] = event
                        else self.dropped += 1 end
                    end
                end
                self.failures += 1 self.totalFailures+=1
                if self.failures <= 2 then hub:report("diagnostic-storage",tostring(err)) end
                self.backoff = math.min(8,math.max(self.backoff,self.failures))
                if self.failures >= 4 then self.storage = false end
            end
            local elapsed = os.clock()-started
            self.flushSeconds += elapsed self.maxFlushSeconds = math.max(self.maxFlushSeconds,elapsed)
            self.busy = false self.nextFlush = os.clock()+8*self.backoff
            if (self.pendingState or (self.closed and #self.queue > 0)) and self.storage then
                -- Yield between continuation batches, including bounded failure retries.
                task.delay(ok and 0 or math.min(8,self.failures),function() self:flush() end)
            end
        end)
    end
    function self:sample(now)
        self.sampleId=(self.sampleId or 0)+1
        local data={sampleId=self.sampleId,movement=hub.evidence and hub.evidence.snapshot,
            menu=hub.cfg.menuVisible,highlights=hub.visuals and hub.visuals.highlightCount,frame=self.frameDelta}
        local function group(name,read)
            local ok,value=pcall(read)
            if ok then for key,v in pairs(value) do data[key]=v end
            else
                self.sampleErrors=self.sampleErrors or {}
                self.sampleErrors[name]=(self.sampleErrors[name] or 0)+1
                hub:report("sample:"..name,value)
                data[name.."Unavailable"]=true
            end
        end
        group("character",function()
            local character=hub.player.Character local root=character and character:FindFirstChild("HumanoidRootPart")
            local humanoid=character and character:FindFirstChildOfClass("Humanoid")
            return {position=root and root.Position,velocity=root and root.AssemblyLinearVelocity,
                health=humanoid and humanoid.Health,walkSpeed=humanoid and humanoid.WalkSpeed,
                speedBoost=character and character:GetAttribute("speedboost"),aiming=hub.player:GetAttribute("TofAimZoom")}
        end)
        group("camera",function()
            local camera=S.Workspace.CurrentCamera
            return {cameraType=camera and tostring(camera.CameraType),cameraPosition=camera and camera.CFrame.Position,
                cameraSubject=camera and camera.CameraSubject,cameraFocus=camera and camera.Focus and camera.Focus.Position,
                zoomMin=hub.player.CameraMinZoomDistance,zoomMax=hub.player.CameraMaxZoomDistance,fov=camera and camera.FieldOfView}
        end)
        group("input",function() return {mouse=tostring(S.Input.MouseBehavior),icon=S.Input.MouseIconEnabled} end)
        local sample={t=now-self.start,kind="sample",data=Recorder.clean(data)}
        self.ring[#self.ring+1]=sample if #self.ring>24 then table.remove(self.ring,1) end
        if now<self.burstUntil or now>=(self.nextIdle or 0) then
            sample.emitted=true self:record("sample",sample.data,false) self.nextIdle=now+3*self.backoff
        end
    end
    function self:step(now,delta)
        local began = os.clock() self.frameDelta = delta
        if self.closed then return end
        if delta and delta>.1 and now>=(self.nextGap or 0) then
            self.nextGap=now+3
            self:record("performance.frame-gap",{seconds=delta,movement=hub.evidence and hub.evidence.snapshot,
                recorderBusy=self.busy,queued=#self.queue,backoff=self.backoff},true)
        end
        if now >= self.nextSample then self.nextSample = now+.2*self.backoff self:sample(now) end
        if now >= self.nextFlush or #self.queue >= 300 then self:flush() end
        local elapsed = os.clock()-began self.cpu += elapsed self.maxCpu = math.max(self.maxCpu,elapsed)
        if elapsed > .003 or (delta and delta > .08) then self.backoff = math.min(8,self.backoff+1)
        elseif now >= (self.nextRecovery or 0) then self.nextRecovery = now+15 self.backoff = math.max(1,self.backoff-1) end
    end
    function self:finish(reason)
        if self.closed then return end
        self:record("coverage.final",{coverage=hub.coverage,errors=hub.errors},true)
        self:record("session.end",{reason = reason},true) self.finalState=reason self.closed = true self:flush(reason)
    end
    scope:connect(hub.player.AttributeChanged,function(name)
        if name == "HasEscaped" or name == "IsDead" or name == "RankedFinishOrder" then
            self:record("round.flag",{name = name,value = hub.player:GetAttribute(name)},true)
            self:flush("checkpoint") -- Cleanup death flags alone never stop recording.
            if name~="IsDead" and hub.player:GetAttribute(name) then
                task.delay(2,function()
                    if not self.closed then self:record("coverage.match-tail",{coverage=hub.coverage,errors=hub.errors},true) self:flush("match-tail") end
                end)
            end
        end
    end)
    scope:connect(hub.player.CharacterAdded,function(character) self:record("character.added",{character = character},true) end)
    self:record("session.start",{version=hub.version,build=hub.build,settings = hub.cfg,source = hub.configSource},true)
    self:flush()
    return self
end
return Recorder

end)()

local Inputs = (function()
-- A generation token pairs each synthetic down with its own backend/up.
-- Native held inputs are never acquired; delayed releases cannot lift a newer press.
local Inputs = {}
function Inputs.keyName(key)
    if type(key)=="string" then return key end
    local ok,name=pcall(function() return key.Name end)
    return ok and type(name)=="string" and name or nil
end
function Inputs.new(adapter)
    local self={slots={},serial=0,closed=false,stats={pressed=0,released=0,blocked=0,failed=0}}
    local clock=adapter.clock or os.clock
    local retryInterval,maxReleaseAttempts=.05,4
    local function tryRelease(name,slot,now,force,final)
        if self.slots[name]~=slot or slot.releasing or not slot.release then return false end
        if final then
            if slot.finalRelease then return false end
            slot.finalRelease=true
        elseif (slot.releaseAttempts or 0)>=maxReleaseAttempts
            or (not force and now<(slot.nextReleaseAt or 0)) then return false end
        slot.releasing=true
        slot.releaseAttempts=(slot.releaseAttempts or 0)+1
        local ok,result=pcall(slot.release)
        slot.releasing=false
        -- A nil return is normal for executor/VIM APIs. Only an exception or
        -- explicit false reports failure; preserve that paired backend for retry.
        if ok and result~=false then
            if self.slots[name]==slot then self.slots[name]=nil end
            self.stats.released+=1
            return true
        end
        slot.nextReleaseAt=clock()+retryInterval
        self.stats.failed+=1
        return false
    end
    function self:isOwned(key)
        return self.slots[Inputs.keyName(key)]~=nil
    end
    function self:isHeld(key)
        local name=Inputs.keyName(key)
        if not name then return false end
        local ok,value=pcall(adapter.held,name)
        return not ok or value==true
    end
    function self:acquire(owner,key)
        local name=Inputs.keyName(key)
        if self.closed or type(owner)~="string" or not name or self.slots[name]
            or not adapter.allowed(owner) or self:isHeld(name) then
            self.stats.blocked+=1 return nil
        end
        self.serial+=1
        local token=self.serial
        local slot={owner=owner,token=token}
        self.slots[name]=slot
        local ok,release,accepted=pcall(adapter.press,name)
        if not ok or type(release)~="function" then
            if self.slots[name]==slot then self.slots[name]=nil end
            self.stats.failed+=1 return nil
        end
        slot.release=release
        if accepted~=false then self.stats.pressed+=1 end
        -- A focus/character event can revoke a pending acquisition before its
        -- backend returns the paired up. Keep the slot until that up succeeds.
        if self.closed or slot.releaseRequested or accepted==false then
            slot.releaseRequested=true
            tryRelease(name,slot,clock(),true,self.closed)
            return nil
        end
        return token
    end
    function self:release(owner,key,token)
        local name=Inputs.keyName(key)
        local slot=name and self.slots[name]
        if not slot or slot.owner~=owner or (token and slot.token~=token) then return false end
        slot.releaseRequested=true
        return tryRelease(name,slot,clock(),false,false)
    end
    function self:releaseOwner(owner)
        local keys={}
        for key,slot in pairs(self.slots) do if slot.owner==owner then keys[#keys+1]=key end end
        for _,key in ipairs(keys) do self:release(owner,key) end
    end
    function self:releaseAll(reason,force)
        local keys={}
        for key in pairs(self.slots) do keys[#keys+1]=key end
        for _,key in ipairs(keys) do
            local slot=self.slots[key]
            if slot then
                slot.releaseRequested=true
                tryRelease(key,slot,clock(),force~=false,false)
            end
        end
        self.lastReleaseReason=reason
    end
    function self:retryPending(now)
        if self.closed then return end
        now=now or clock()
        for key,slot in pairs(self.slots) do
            if slot.releaseRequested then tryRelease(key,slot,now,false,false) end
        end
    end
    function self:destroy()
        if self.closed then return end
        self.closed=true
        self.lastReleaseReason="unload"
        -- Reserve one final paired up even after the automatic retry budget is
        -- exhausted. A permanently failing backend remains owned, not reported
        -- as released, and never starts an unbounded background retry loop.
        for key,slot in pairs(self.slots) do
            slot.releaseRequested=true
            tryRelease(key,slot,clock(),true,true)
        end
    end
    return self
end
function Inputs.mount(hub)
    local S=hub.S
    local vk={Space=32,Return=13,Tab=9,Escape=27,Backspace=8,
        LeftControl=162,RightControl=163,LeftShift=160,RightShift=161,
        LeftAlt=164,RightAlt=165,Up=38,Down=40,Left=37,Right=39,
        Zero=48,One=49,Two=50,Three=51,Four=52,Five=53,Six=54,Seven=55,Eight=56,Nine=57,
        Semicolon=186,Equals=187,Comma=188,Minus=189,Period=190,Slash=191,
        Backquote=192,LeftBracket=219,BackSlash=220,RightBracket=221,Quote=222,
        Insert=45,Delete=46,Home=36,End=35,PageUp=33,PageDown=34,CapsLock=20}
    for i=1,12 do vk["F"..i]=111+i end
    local function mouse(key) return key=="MouseButton1" and 0 or key=="MouseButton2" and 1 or nil end
    local function held(key)
        local button=mouse(key)
        if button~=nil then return S.Input:IsMouseButtonPressed(Enum.UserInputType[key]) end
        local code=Enum.KeyCode[key]
        return not code or code==Enum.KeyCode.Unknown or S.Input:IsKeyDown(code)
    end
    local function press(key)
        local button=mouse(key)
        local down,up
        if button~=nil then
            down,up=hub:api(button==0 and "mouse1press" or "mouse2press"),hub:api(button==0 and "mouse1release" or "mouse2release")
        else
            local code=vk[key] or (#key==1 and key:match("^[%a%d]$") and string.byte(key:upper()))
            local kp,kr=hub:api("keypress"),hub:api("keyrelease")
            if code and kp and kr then down=function() return kp(code) end up=function() return kr(code) end end
        end
        if down and up then
            local ok,result=pcall(down)
            if ok and result~=false then return up end
            -- A failing backend may have pressed before throwing; pair its release.
            local cleared,released=pcall(up)
            if not cleared or released==false then return up,false end
        end
        if not S.VirtualInput then return nil end
        if button~=nil then
            local at=S.Input:GetMouseLocation()
            local release=function() return S.VirtualInput:SendMouseButtonEvent(at.X,at.Y,button,false,game,0) end
            local ok,result=pcall(S.VirtualInput.SendMouseButtonEvent,S.VirtualInput,at.X,at.Y,button,true,game,0)
            if not ok or result==false then return release,false end
            return release
        end
        local code=Enum.KeyCode[key]
        if not code or code==Enum.KeyCode.Unknown then return nil end
        local release=function() return S.VirtualInput:SendKeyEvent(false,code,false,game) end
        local ok,result=pcall(S.VirtualInput.SendKeyEvent,S.VirtualInput,true,code,false,game)
        if not ok or result==false then return release,false end
        return release
    end
    local self=Inputs.new({held=held,press=press,allowed=function(owner)
        if hub.actionOwner and hub.actionOwner.untilAt>os.clock() and hub.actionOwner.kind~=owner then return false end
        return hub.active and hub:roundActive() and hub:isFocused() and not hub.cfg.menuVisible
            and not hub.inputBlocked and not S.Input:GetFocusedTextBox()
    end})
    local scope=hub.scope:child()
    scope:connect(S.Input.WindowFocusReleased,function() self:releaseAll("focus-lost") end)
    scope:connect(hub.player.CharacterRemoving,function() self:releaseAll("character-removing") end)
    scope:connect(hub.player.CharacterAdded,function() self:releaseAll("character-added") end)
    scope:add(function() self:destroy() end)
    return self
end
return Inputs

end)()

local Metrics = (function()
-- Fixed-size timing samples. No world scans or per-frame sorting.
local Metrics={}
local limits={.000025,.00005,.0001,.00025,.0005,.001,.002,.004,.008,.016,.033,.05,.1,.25,1}
function Metrics.new()
    local self={frames=table.create(240),frameAt=0,frameCount=0,modules={},calls=0,maxFrame=0}
    function self:frame(delta)
        if type(delta)~="number" or delta~=delta or delta<=0 or delta==math.huge then return end
        self.frameAt=self.frameAt%240+1 self.frames[self.frameAt]=delta
        self.frameCount=math.min(240,self.frameCount+1) self.maxFrame=math.max(self.maxFrame,delta)
    end
    function self:observe(name,elapsed)
        if type(elapsed)~="number" or elapsed~=elapsed or elapsed<0 or elapsed==math.huge then return end
        local entry=self.modules[name]
        if not entry then
            -- Only the finite module names supplied by runtime use this registry.
            entry={count=0,total=0,max=0,bins=table.create(#limits+1,0)} self.modules[name]=entry
        end
        entry.count+=1 entry.total+=elapsed entry.max=math.max(entry.max,elapsed)
        local bucket=#limits+1
        for i,limit in ipairs(limits) do if elapsed<=limit then bucket=i break end end
        entry.bins[bucket]+=1 self.calls+=1
    end
    local function percentile(entry,q)
        local need=math.ceil(entry.count*q) local n=0
        for i,count in ipairs(entry.bins) do n+=count if n>=need then return limits[i] or entry.max end end
        return 0
    end
    function self:snapshot()
        local frames=table.create(self.frameCount)
        for i=1,self.frameCount do frames[i]=self.frames[i] end
        table.sort(frames)
        local output={frameSamples=self.frameCount,frameWindow=240,frameMax=self.maxFrame,modules={}}
        if #frames>0 then output.frameP50=frames[math.ceil(#frames*.5)] output.frameP95=frames[math.ceil(#frames*.95)] end
        for name,entry in pairs(self.modules) do
            output.modules[name]={calls=entry.count,total=entry.total,max=entry.max,
                p50Upper=percentile(entry,.5),p95Upper=percentile(entry,.95)}
        end
        if type(gcinfo)=="function" then local ok,kb=pcall(gcinfo) if ok then output.luaMemoryKB=kb end end
        return output
    end
    return self
end
return Metrics

end)()

local Cursor = (function()
-- Mouse ownership is independent of GuiButton.Modal (which changes native mouse behaviour).
local Cursor = {}
function Cursor.mount(hub)
    local S, scope = hub.S, hub.scope:child()
    local self = {open = false, held = false, nativeEmote = false, nextScan = 0, nativeModal = false}
    local input = S.Input
    self.baseBehavior,self.baseIcon=input.MouseBehavior,input.MouseIconEnabled
    local function gameplay()
        local camera=S.Workspace.CurrentCamera
        return hub:roundActive() and (not camera or camera.CameraType ~= Enum.CameraType.Scriptable)
    end
    self.gameplay = gameplay
    local function nativeMenu(ignoreHubText)
        if S.Gui and S.Gui.MenuIsOpen then return true end
        local focused = input:GetFocusedTextBox()
        if focused and not (ignoreHubText and hub.ui and focused:IsDescendantOf(hub.ui.gui)) then return true end
        if self.nativeEmote then return true end
        -- Only the small set of actual native modal controls is retained.
        for button in pairs(self.modals) do
            if not button.Parent then self.modals[button] = nil
            elseif button.Modal then
                local node, visible = button, true
                while node and node ~= hub.player do
                    if node:IsA("GuiObject") and not node.Visible then visible = false break end
                    if node:IsA("LayerCollector") and not node.Enabled then visible = false break end
                    node = node.Parent
                end
                if visible then return true end
            end
        end
        return false
    end
    self.nativeMenu = nativeMenu
    self.modals = setmetatable({}, {__mode = "k"})
    local pg = hub.player:FindFirstChildOfClass("PlayerGui")
    local function inspect(object)
        if object:IsA("GuiButton") and object.Modal and not (hub.ui and object:IsDescendantOf(hub.ui.gui)) then self.modals[object] = true end
    end
    if pg then
        for _, object in ipairs(pg:GetDescendants()) do inspect(object) end
        scope:connect(pg.DescendantAdded, inspect)
    end
    -- Refresh GUI modal membership infrequently; no world scan or per-frame descendants walk.
    local function refreshModals(now)
        if now < self.nextScan then return end
        self.nextScan = now + 2
        if pg then for _, object in ipairs(pg:GetDescendants()) do inspect(object) end end
    end
    local function write(behavior, icon)
        if input.MouseBehavior ~= behavior then input.MouseBehavior = behavior end
        if input.MouseIconEnabled ~= icon then input.MouseIconEnabled = icon end
        self.lastBehavior, self.lastIcon = behavior, icon
    end
    function self:release(restoreOnly)
        if restoreOnly then
            self.held=false
            local native=nativeMenu()
            if self.lastBehavior and input.MouseBehavior==self.lastBehavior then
                input.MouseBehavior=native and Enum.MouseBehavior.Default or self.baseBehavior
            end
            if self.lastIcon~=nil and input.MouseIconEnabled==self.lastIcon then
                if native then input.MouseIconEnabled=true else input.MouseIconEnabled=self.baseIcon end
            end
            self.lastBehavior,self.lastIcon=nil,nil
            return
        end
        if not self.held then return end
        self.held = false
        if nativeMenu() then
            -- Native UI owns the pointer now. Never restore a game lock over it.
            if input.MouseBehavior == self.lastBehavior then input.MouseBehavior = Enum.MouseBehavior.Default end
            if input.MouseIconEnabled == self.lastIcon then input.MouseIconEnabled = true end
        elseif not restoreOnly and hub.active and hub:isFocused() and gameplay() then
            write(Enum.MouseBehavior.LockCenter, false)
        else
            if input.MouseBehavior == self.lastBehavior then input.MouseBehavior = self.originalBehavior end
            if input.MouseIconEnabled == self.lastIcon then input.MouseIconEnabled = self.originalIcon end
        end
    end
    function self:cameraHold()
        local camera = S.Workspace.CurrentCamera
        return hub.active and hub.ui and hub.ui.window.Visible and hub:isFocused()
            and camera and camera.CameraType ~= Enum.CameraType.Scriptable and not nativeMenu()
            and input:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
    end
    function self:step()
        refreshModals(os.clock())
        local open = hub.active and hub.ui and hub.ui.window.Visible
        if not hub:isFocused() then
            if hub.ui and hub.ui.setCameraLooking then hub.ui:setCameraLooking(false) end
            self:release(true) return
        end
        if open then
            if not self.held then
                self.originalBehavior, self.originalIcon = input.MouseBehavior, input.MouseIconEnabled
                self.held = true
            end
            local looking = self:cameraHold() == true
            if hub.ui.setCameraLooking then hub.ui:setCameraLooking(looking) end
            if looking then write(gameplay() and Enum.MouseBehavior.LockCenter or Enum.MouseBehavior.LockCurrentPosition,false)
            else write(Enum.MouseBehavior.Default,true) end
        else
            if hub.ui and hub.ui.setCameraLooking then hub.ui:setCameraLooking(false) end
            self:release()
            -- The game's camera utility can cache a temporary unlocked state. Reassert
            -- its documented round lock while playing, but yield to native UI/focus.
            if hub.active and hub:isFocused() and not nativeMenu() and gameplay() then
                write(Enum.MouseBehavior.LockCenter, false)
            end
        end
        if open ~= self.open then
            self.open = open
            hub:record("cursor.transition", {open = open, gameplay = gameplay(), nativeMenu = nativeMenu(),
                behavior = tostring(input.MouseBehavior), icon = input.MouseIconEnabled}, true)
        end
    end
    local function emote(inputObject, down)
        local keys = hub.assist and hub.assist.modules.keybinds
        if keys and type(keys.matches) == "function" then
            local ok, matched = pcall(keys.matches, "emote", inputObject)
            if ok and matched then self.nativeEmote = down end
        end
    end
    scope:connect(input.InputBegan, function(object, processed)
        if not processed then emote(object,true) end
        if object.UserInputType == Enum.UserInputType.MouseButton2 then self:step() end
    end)
    scope:connect(input.InputEnded, function(object)
        emote(object,false)
        if object.UserInputType == Enum.UserInputType.MouseButton2 then self:step() end
    end)
    scope:connect(input.WindowFocusReleased, function() self.nativeEmote = false self:release(true) end)
    scope:add(function() self:release(true) end)
    return self
end
return Cursor

end)()

local Camera = (function()
-- Native camera callbacks may run in a different script/security context.
-- Their wrappers read plain cached values only; all hub/UI/engine inspection
-- happens in our isolated pre-camera step, never inside the native update.
local Camera = {}
function Camera.mount(hub)
    local S,scope = hub.S,hub.scope:child()
    local self={scope=scope,wheel=0,ready=false,state={hold=false,zoom=false},stableSince=nil,lastCamera=nil}
    local function calculate()
        local camera=S.Workspace.CurrentCamera
        local character=hub.player.Character
        local root=character and character:FindFirstChild("HumanoidRootPart")
        local custom=camera and camera.CameraType~=Enum.CameraType.Scriptable
        local subject=camera and camera.CameraSubject
        if not hub.active or not hub:roundActive() or not custom or not subject or not subject.Parent or not root then
            self.stableSince=nil self.wheel=0 self.state.hold,self.state.zoom=false,false return
        end
        if self.lastCamera~=camera or self.lastCharacter~=character then
            self.lastCamera,self.lastCharacter,self.stableSince=camera,character,nil
        end
        self.stableSince=self.stableSince or os.clock()
        local focused=hub:isFocused()
        local menu=S.Gui and S.Gui.MenuIsOpen
        local typing=S.Input:GetFocusedTextBox()~=nil
        local aiming=hub.cfg.camera.preserveAim and hub.player:GetAttribute("TofAimZoom")==true
        self.state.hold=not menu and focused and hub.cursor and hub.cursor:cameraHold()==true or false
        self.state.zoom=hub.cfg.camera.zoom==true and Rules.role(hub.player)=="survivors" and focused
            and not menu and not typing and not aiming and (not hub.cfg.menuVisible or self.state.hold)
        if not self.state.zoom then self.wheel=0 end
    end
    function self:update()
        local ok,err=pcall(calculate)
        if not ok then
            self.state.hold,self.state.zoom=false,false self.stableSince=nil self.wheel=0
            hub:report("camera-state",err)
        end
    end
    function self:canApply()
        return self.stableSince~=nil and os.clock()-self.stableSince>=1
    end
    scope:connect(S.Input.InputChanged,function(input,processed)
        if input.UserInputType~=Enum.UserInputType.MouseWheel or processed then return end
        self:update()
        if not self.state.zoom then return end
        local z=input.Position.Z
        if type(z)=="number" and z==z and math.abs(z)<100 then self.wheel=math.clamp(self.wheel-z,-12,12) end
    end)
    scope:connect(S.Input.WindowFocusReleased,function()
        self.wheel=0 self.state.hold,self.state.zoom=false,false
    end)
    local renderName="VexedVD_CameraState"
    S.Run:BindToRenderStep(renderName,Enum.RenderPriority.Camera.Value-2,function() self:update() end)
    scope:add(function()
        self.state.hold,self.state.zoom=false,false self.wheel=0
        S.Run:UnbindFromRenderStep(renderName)
    end)
    function self:mountModule()
        if not scope.alive or not self:canApply() then return end
        local scripts=hub.player:FindFirstChild("PlayerScripts")
        local module=scripts and hub:module("PlayerModule.CameraModule.CameraInput",scripts)
        if not scope.alive then return end
        if not module or type(module.getZoomDelta)~="function" or type(module.getRotationActivated)~="function"
            or type(module.resetInputForFrameEnd)~="function" then return end
        if self.module==module then return end
        if self.patchScope then self.patchScope:destroy() end
        local own=scope:child() self.patchScope,self.module=own,module
        local zoom,rotation,reset,panning=module.getZoomDelta,module.getRotationActivated,module.resetInputForFrameEnd,module.getPanning
        own:patch(module,"getZoomDelta",function(...)
            local amount=zoom(...)
            if self.state.zoom and amount==0 then return self.wheel end
            return amount
        end)
        own:patch(module,"getRotationActivated",function(...)
            if self.state.hold then return true end
            return rotation(...)
        end)
        if type(panning)=="function" then
            own:patch(module,"getPanning",function(...)
                if self.state.hold then return true end
                return panning(...)
            end)
        end
        own:patch(module,"resetInputForFrameEnd",function(...)
            self.wheel=0 return reset(...)
        end)
        self.ready=true
        hub:record("camera.native-input-attached",{cachedState=true,zoom=true,rightMouse=true},true)
    end
    return self
end
return Camera

end)()

local Visuals = (function()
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
                -- The live wave rigs can be anchored and driven by replicated
                -- CFrame changes with no explicit Zombie flag. Accept sustained,
                -- directional displacement even for anchored generic NPCs; the
                -- net-travel ratio below still rejects in-place bobbing.
                local replicated=plausible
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

end)()

local Assist = (function()
local Assist = {}
local function path(root, names)
    local object = root
    for name in names:gmatch("[^.]+") do object = object and object:FindFirstChild(name) end
    return object
end
local function down(input, key)
    local ok, value = pcall(function()
        if key == "MouseButton1" then return input:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) end
        if key == "MouseButton2" then return input:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) end
        if key == "MouseButton3" then return input:IsMouseButtonPressed(Enum.UserInputType.MouseButton3) end
        return input:IsKeyDown(Enum.KeyCode[key])
    end)
    return ok and value == true
end
local function finite(value)
    return type(value) == "number" and value == value and math.abs(value) < math.huge
end
-- Keep automatic beams on the visible front/side of a real facing vector.
-- A small frontal margin avoids accepting a jittering exact 90-degree edge.
function Assist.flashAngle(origin,position,facing)
    if not origin or not position or not facing then return false end
    for _,v in ipairs({origin,position,facing}) do
        if not v or not finite(v.X) or not finite(v.Y) or not finite(v.Z) then return false end
    end
    local toward=Vector3.new(origin.X-position.X,0,origin.Z-position.Z)
    local forward=Vector3.new(facing.X,0,facing.Z)
    if toward.Magnitude<.05 or forward.Magnitude<.05 then return false end
    local dot=forward.Unit:Dot(toward.Unit)
    return dot>=.05,dot
end
-- No shot IDs are echoed by these native receipts. Only a single outstanding
-- shot for the same physical item/character may receive a temporal correlation.
function Assist.matchShot(shots, item, character, now, window, flag)
    local found, count = nil, 0
    for _, shot in ipairs(shots) do
        local age = now-shot.at
        if shot.item == item and shot.character == character and age >= 0 and age <= window
            and not shot[flag] and not shot.outcomeLogged then
            found, count = shot, count+1
        end
    end
    return count == 1 and found or nil, count
end
function Assist.skillKind(challenge, character, repairing, healing, now)
    if not challenge or challenge.character ~= character or not finite(challenge.at)
        or now-challenge.at < 0 or now-challenge.at > 15 then return nil end
    if challenge.kind == "healing" and healing == true then return "healing" end
    if challenge.kind == "generator" and repairing == true then return "generator" end
    if challenge.kind == "special" and repairing == true then return "special" end
    return nil
end
function Assist.vaultEligible(snapshot, shiftHeld)
    if type(snapshot) ~= "table" or not shiftHeld or snapshot.sprinting ~= true or snapshot.blocked
        or not finite(snapshot.allowedSpeed) or snapshot.allowedSpeed < 15.3 then return false end
    if typeof(snapshot.axis) ~= "Vector3" or typeof(snapshot.intent) ~= "Vector3"
        or typeof(snapshot.facing) ~= "Vector3" then return false end
    local axis, intent, facing = snapshot.axis*Vector3.new(1,0,1), snapshot.intent*Vector3.new(1,0,1), snapshot.facing*Vector3.new(1,0,1)
    return axis.Magnitude > .001 and intent.Magnitude >= .05 and facing.Magnitude > .001
        and intent.Unit:Dot(axis.Unit) >= .2
        and facing.Unit:Dot(axis.Unit) >= .3420201433256687 -- 70-degree approach
end
function Assist.mount(hub)
    local S, scope = hub.S, hub.scope:child()
    local self = {scope = scope, remotes = {}, bound = {}, modules = {}, capabilities = {},
        flashPart = nil, challenge = nil, lastGui = nil, lastGoal = nil, previousOffset = nil,
        attempted = false, lastPulse = -10, pressed = {}, native = {}, patches = {}, targetCache = {},
        controllers=setmetatable({},{__mode="k"}),watched=setmetatable({},{__mode="k"}),
        stats = {gun = 0, flashlight = 0, skill = 0, falls = 0}}
    local function enabled(name) return hub.active and hub:roundActive() and hub.cfg.assist[name] == true end
    local function validCharacter()
        local character = hub.player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        -- A wounded 20-HP survivor is still playable; health <= 50 is not a downed-state check.
        if not character or not character.Parent or not humanoid or humanoid.Health <= 0 then return nil end
        if Rules.role(hub.player) ~= "survivors" or hub.player:GetAttribute("IsDead") or hub.player:GetAttribute("HasEscaped") then return nil end
        if character:GetAttribute("IsCarried") or character:GetAttribute("IsHooked") or character:GetAttribute("Trapped")
            or character:GetAttribute("Rooted") or character:GetAttribute("Dying") or character:GetAttribute("IsDowned") then return nil end
        return character
    end
    self.validCharacter = validCharacter
    function self:activeFlashlight()
        local character=validCharacter()
        local part=self.flashPart
        if not enabled("flashlight") or not character or hub.cfg.menuVisible or hub.inputBlocked
            or not hub:isFocused() or S.Input:GetFocusedTextBox()
            or typeof(part)~="Instance" or not part:IsA("BasePart")
            or not part:IsDescendantOf(character) then return nil end
        local remaining=part:GetAttribute("remaining")
        if not finite(remaining) or remaining<=0 then return nil end
        return part,character
    end
    self.gunShots = {}
    function self:watchGun(item)
        if item == self.trackedGun then return end
        if self.gunWatchScope then self.gunWatchScope:destroy() self.gunWatchScope = nil end
        self.trackedGun = nil
        if typeof(item) ~= "Instance" then return end
        local watch = scope:child()
        self.gunWatchScope, self.trackedGun = watch, item
        local prior = item:GetAttribute("tofHitAt")
        watch:connect(item.AttributeChanged, function(name)
            if name ~= "tofHitAt" then return end
            local value = item:GetAttribute("tofHitAt")
            if value == prior then return end
            prior = value
            local found, candidates = Assist.matchShot(self.gunShots,item,hub.player.Character,os.clock(),5,"hitReceipt")
            local elapsed = found and os.clock()-found.at or nil
            if found then found.hitReceipt = true end
            hub:record("aim.gun-hit-receipt",{attribute = "tofHitAt",value = value,
                shotId = found and found.id or nil, candidates = candidates,
                attribution = found and "unique-item-time-correlation" or "unassigned",
                correlated = found ~= nil, elapsed = elapsed,
                target = found and found.details.target or nil,
                charge = found and found.details.charge or nil},true)
        end)
    end
    function self:newGunShot(item, charge)
        self:watchGun(item)
        self.shotSequence = (self.shotSequence or 0)+1
        local shot = {id=self.shotSequence,item = item,character=hub.player.Character,at = os.clock(), details = {charge = charge,
            route = "native-unassisted"}, hitReceipt = false,
            fireAcknowledged = false, bulletVisualized = false}
        self.lastGunShot = shot
        self.gunShots[#self.gunShots + 1] = shot
        if #self.gunShots > 16 then table.remove(self.gunShots, 1) end
        return shot
    end
    function self:observeController(controller)
        if type(controller)~="table" or controller.character~=hub.player.Character then return end
        self.controller=controller
        if self.controllers[controller] then return end
        self.controllers[controller]=true
        -- This field is used only by the captured native fall-report callback.
        -- A scoped proxy covers colon calls without relying on executor dispatch.
        local fall=controller.fall
        if typeof(fall)=="Instance" and fall==self.remotes.fall then
            local proxy={FireServer=function(_,distance,...)
                if scope.alive and enabled("noFall") and controller.character==validCharacter() then
                    self.stats.falls+=1
                    hub:record("fall.report-filtered",{distance=distance,route="native-controller"},true)
                    hub:cover("noFall","report-filtered",{distance=distance,route="native-controller"})
                    return
                end
                return fall:FireServer(distance,...)
            end}
            scope:patch(controller,"fall",proxy)
            hub:cover("noFall","available",{route="native-controller"})
        end
    end
    -- Captured TwistoffateEffects.safeOrigin/piercingBlockcast use a 0.5-stud
    -- cube, not a point ray. Matching that hull catches near-wall ghost paths.
    function self:gunOrigin(character, root)
        local shoulder = root.Position+Vector3.new(0,1.373,0)
        local muzzle = (root.CFrame*CFrame.new(.7,1.373,-2.5)).Position
        local delta = muzzle-shoulder
        self.originParams = self.originParams or RaycastParams.new()
        local params = self.originParams
        params.FilterType,params.IgnoreWater = Enum.RaycastFilterType.Exclude,true
        params.FilterDescendantsInstances = {character}
        local hit = S.Workspace:Blockcast(CFrame.new(shoulder,muzzle),Vector3.new(.5,.5,.5),delta,params)
        return hit and hit.Position-delta.Unit*.5 or muzzle
    end
    function self:gunCast(origin, delta, character)
        if delta.Magnitude <= .001 then return nil end
        self.gunParams = self.gunParams or RaycastParams.new()
        local params = self.gunParams
        params.FilterType,params.IgnoreWater = Enum.RaycastFilterType.Exclude,true
        local ignore, start, remaining = {character}, origin, delta
        for _ = 1,10 do
            params.FilterDescendantsInstances = ignore
            local hit = S.Workspace:Blockcast(CFrame.new(start,start+remaining),Vector3.new(.5,.5,.5),remaining,params)
            if not hit then return nil end
            local object, skipped = hit.Instance, nil
            local model = object:FindFirstAncestorOfClass("Model")
            while model do
                local owner = S.Players:GetPlayerFromCharacter(model)
                if model:HasTag("Survivor") or model:HasTag("SurvivorBot") or (owner and Rules.role(owner)=="survivors") then
                    skipped = model break
                end
                model = model:FindFirstAncestorOfClass("Model")
            end
            skipped = skipped or object:FindFirstAncestorWhichIsA("Accessory")
            if not skipped and (object.Transparency <= .01 or object.Name=="HumanoidRootPart") then return hit end
            ignore[#ignore+1] = skipped or object
            local left = remaining.Magnitude-hit.Distance-.01
            if left <= 0 then return nil end
            start,remaining = hit.Position+remaining.Unit*.01,remaining.Unit*left
        end
        -- A cluttered ray that exceeds the native penetration budget is not
        -- sufficiently verified to redirect an automatic shot through it.
        return {Instance=nil,budgetExceeded=true}
    end
    function self:gunDirectionClear(target, direction, character)
        local hit = self:gunCast(target.origin,direction*(target.distance+3),character)
        return hit == nil or (hit.Instance and hit.Instance:IsDescendantOf(target.character)),hit
    end
    function self:target(kind, fresh)
        local camera, own = S.Workspace.CurrentCamera, validCharacter()
        local ownRoot = own and own:FindFirstChild("HumanoidRootPart")
        self.targetAudit = {reason = "no-eligible-killer",seen = 0,screen = 0,radius = 0,range = 0,
            blocked = 0,clear = 0,examined = 0,blocker = nil,rear = 0}
        if not camera or not ownRoot then
            self.targetAudit.reason = "missing-camera-or-character"
            return nil
        end
        local cached = self.targetCache[kind]
        local flashPart
        if kind=="flashlight" then
            flashPart=self:activeFlashlight()
            if not flashPart then
                self.targetCache[kind]=nil
                self.targetAudit.reason="flashlight-inactive-or-input-unavailable"
                return nil
            end
        end
        local audit, best, bestScore = self.targetAudit, nil, nil
        local players = S.Players:GetPlayers()
        local origin = kind == "gun" and self:gunOrigin(own,ownRoot)
            or (flashPart and flashPart.Position)
        if not origin then audit.reason="missing-item-origin" return nil end
        self.flashParams = self.flashParams or RaycastParams.new()
        for index, player in ipairs(players) do
            if index>64 then break end
            if player ~= hub.player and Rules.role(player) == "killer" and not player:GetAttribute("IsDead")
                and not player:GetAttribute("HasEscaped") then
                local character = player.Character
                local humanoid = character and character:FindFirstChildOfClass("Humanoid")
                if character and humanoid and finite(humanoid.Health) and humanoid.Health > 0
                    and not character:GetAttribute("IsDead") and character:IsDescendantOf(S.Workspace) then
                    audit.seen += 1
                    -- Prefer the large central hurtbox. If it is covered by map
                    -- geometry, try other real body parts instead of silently
                    -- giving up or shooting through the obstacle.
                    -- A visible torso is not a clear route to a killer's face.
                    -- Prefer the actual Head whenever the rig has one. A rig
                    -- without Head retains an explicitly unverified fallback.
                    local head=character:FindFirstChild("Head")
                    local candidates = kind == "gun" and {"UpperTorso","Torso","HumanoidRootPart","Head"}
                        or head and head:IsA("BasePart") and {"Head"}
                        or {"UpperTorso","Torso","HumanoidRootPart"}
                    for priority, partName in ipairs(candidates) do
                        local aim = character:FindFirstChild(partName)
                        if aim and aim:IsA("BasePart") then
                            audit.examined += 1
                            local point, onScreen = camera:WorldToViewportPoint(aim.Position)
                            local centre = camera.ViewportSize * .5
                            local score = (Vector2.new(point.X, point.Y) - centre).Magnitude
                            local delta = aim.Position - origin
                            local range = kind == "flashlight" and 80 or 1000
                            local front,bodyDot,headDot=true,nil,nil
                            if kind=="flashlight" then
                                local body=character:FindFirstChild("HumanoidRootPart")
                                front,bodyDot=Assist.flashAngle(origin,body and body.Position,
                                    body and body.CFrame and body.CFrame.LookVector)
                                if front and head and head:IsA("BasePart") then
                                    front,headDot=Assist.flashAngle(origin,head.Position,head.CFrame and head.CFrame.LookVector)
                                end
                            end
                            -- Magic flashlight acquires around the player,
                            -- independently of the gun's crosshair radius.
                            -- The physical beam still aims at the real target;
                            -- this does not change a server blind-angle rule.
                            local wide=kind=="flashlight"
                            if wide and delta.Magnitude>.01 then
                                score=math.deg(math.acos(math.clamp(camera.CFrame.LookVector:Dot(delta.Unit),-1,1)))*3
                            end
                            if not front then audit.rear+=1
                            elseif not wide and (not onScreen or point.Z <= 0) then audit.screen += 1
                            elseif not wide and score > hub.cfg.assist.radius then audit.radius += 1
                            elseif delta.Magnitude <= .01 or delta.Magnitude > range then audit.range += 1
                            else
                                local hit
                                if kind == "gun" then hit = self:gunCast(origin,delta,own)
                                else
                                    local params, ignore = self.flashParams, {own}
                                    params.FilterType,params.IgnoreWater = Enum.RaycastFilterType.Exclude,true
                                    -- Other characters can obstruct the beam;
                                    -- never erase them from the visibility test.
                                    params.FilterDescendantsInstances=ignore
                                    hit = S.Workspace:Raycast(origin,delta,params)
                                end
                                if hit and (not hit.Instance or not hit.Instance:IsDescendantOf(character)) then
                                    audit.blocked += 1
                                    audit.blocker = hit.Instance and hit.Instance.ClassName or "penetration-budget"
                                    for _, other in ipairs(players) do
                                        if hit.Instance and other ~= player and other.Character and hit.Instance:IsDescendantOf(other.Character) then
                                            audit.blocker = "another-player"
                                            break
                                        end
                                    end
                                else
                                    audit.clear += 1
                                    local sticky=kind=="flashlight" and cached and cached.own==own
                                        and cached.player==player and os.clock()-cached.at<.18 and 18 or 0
                                    local weightedScore = score + (kind == "gun" and (priority-1)*12 or (priority-1)*24)-sticky
                                    if not bestScore or weightedScore < bestScore then
                                        best, bestScore = {part = aim,character = character,player = player,
                                            humanoid = humanoid,direction = delta.Unit,origin = origin,
                                            distance = delta.Magnitude,chosenPart = partName,
                                            selectedScore = score,usedFallback = kind == "gun" and priority > 2
                                                or kind=="flashlight" and partName~="Head",
                                            bodyFacingDot=bodyDot,headFacingDot=headDot},weightedScore
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        if best then
            best.at, best.own, best.radius = os.clock(),own,hub.cfg.assist.radius
            self.targetCache[kind] = best
            audit.reason = "selected"
        else
            self.targetCache[kind] = nil
            if audit.seen == 0 then audit.reason = "no-eligible-killer"
            elseif audit.blocked > 0 then audit.reason = "blocked-line-of-sight"
            elseif audit.rear > 0 then audit.reason = "rear-angle-excluded"
            elseif audit.radius > 0 then audit.reason = "outside-aim-radius"
            elseif audit.screen > 0 then audit.reason = "offscreen"
            elseif audit.range > 0 then audit.reason = "outside-weapon-range"
            else audit.reason = "missing-target-body-parts" end
        end
        return best
    end
    function self:flashlightPose(direction)
        local character = validCharacter()
        local torso = character and character:FindFirstChild("Torso")
        local root = character and character:FindFirstChild("HumanoidRootPart")
        local arm = torso and torso:FindFirstChild("Right Shoulder")
        local joint = root and root:FindFirstChild("RootJoint")
        local neutral = arm and arm:GetAttribute("PortraitNeutralC0")
        if not joint or typeof(neutral) ~= "CFrame" then return nil end
        local basis = joint.C0 * joint.Transform * joint.C1:Inverse()
        local rotation = basis - basis.Position
        local _, yaw = rotation:ToEulerAnglesYXZ()
        local unyaw = CFrame.Angles(0, -yaw, 0) * rotation
        local pitch = math.clamp(math.asin(math.clamp(direction.Y, -1, 1)), -math.pi / 3, math.pi * 5 / 12)
        return arm, unyaw:Inverse() * neutral * CFrame.Angles(0, 0, pitch)
    end
    function self:intercept(remote, args)
        if not hub.active or not hub:roundActive() then return false, false end
        local name=self.watched[remote]
        if name then hub:cover("network","observed",{remote=name}) end
        if remote==self.remotes.parryRequest then hub:record("parry.native-request",{character=args[1]},true) end
        if hub.shieldCharge then
            if remote==self.remotes.shieldRush then hub.shieldCharge:onOutgoing("rush",args)
            elseif remote==self.remotes.shieldCharge then hub.shieldCharge:onOutgoing("charge",args)
            elseif remote==self.remotes.shieldWall then hub.shieldCharge:onOutgoing("wall",args) end
        end
        if remote == self.remotes.genResult or remote == self.remotes.healResult or remote == self.remotes.scourgeHit then
            local special = remote == self.remotes.scourgeHit
            local character = args[special and 4 or remote == self.remotes.genResult and 6 or 5]
            if character == hub.player.Character then
                local result = args[special and 2 or 1]
                hub:cover("skillCheck","native-result-submitted",{result=result})
                hub:record("skill.native-submission",{result = result,kind = special and "special" or remote == self.remotes.genResult and "generator" or "healing",
                    token = args[special and 3 or remote == self.remotes.genResult and 5 or 4],assisted = self.pendingSkill ~= nil and os.clock()-self.pendingSkill.at < .2},true)
                self.pendingSkill = nil
            end
        end
        if remote == self.remotes.fall and enabled("noFall") and validCharacter() then
            self.stats.falls = self.stats.falls + 1
            hub:record("fall.report-filtered",{character = hub.player.Character},true)
            hub:cover("noFall","report-filtered",{route="observed-remote"})
            return true, false
        end
        if remote == self.remotes.flashActivate then
            local character = hub.player.Character
            if typeof(args[1]) == "Instance" and args[1]:IsA("BasePart")
                and character and args[1]:IsDescendantOf(character) then
                self.flashPart = args[2] == true and args[1] or nil
                self.targetCache.flashlight=nil
            end
        elseif remote == self.remotes.gunFire and enabled("gun") and not hub.cfg.menuVisible and not hub.inputBlocked then
            local character = validCharacter()
            -- Track every physical firing attempt, including unassisted ones,
            -- using the game's own weapon hit-marker attribute.
            local validGun = character and typeof(args[1]) == "Instance"
                and args[1]:IsDescendantOf(character) and typeof(args[2]) == "Vector3"
            local gunShot = validGun and self:newGunShot(args[1],args[3]) or nil
            if validGun then
                local prepared = self.preparedShot
                self.preparedShot = nil
                if prepared and (prepared.character~=character or os.clock()-prepared.at>.05
                    or (args[2]-prepared.direction).Magnitude>.001) then prepared=nil end
                local target = prepared and prepared.target or (not prepared and self:target("gun",true))
                if target then
                    local direction = prepared and prepared.direction or target.direction
                    local camera = S.Workspace.CurrentCamera
                    -- Call the captured ORIGINAL native direction function. The
                    -- patched function reselects a target; invoking it during
                    -- FireServer could silently change the target a second time.
                    local originalAim = self.native.aim
                    if not prepared and type(originalAim) == "function" and camera then
                        local ok, result = pcall(originalAim, character, CFrame.lookAt(camera.CFrame.Position, target.part.Position))
                        if ok and typeof(result) == "Vector3" and result.Magnitude > .001
                            and result.Magnitude < math.huge then direction = result.Unit end
                    end
                    -- Recheck the exact native direction, not only the
                    -- preliminary origin-to-part line. Native compensation can
                    -- change the real flight path enough to strike nearby cover.
                    local clear,actualHit = self:gunDirectionClear(target,direction,character)
                    if not clear then
                        gunShot.details.route="native-unassisted-obstructed"
                        hub:record("aim.shot-unassisted",{shotId=gunShot.id,reason = "native-direction-blocked",
                            blocker = actualHit and actualHit.Instance and actualHit.Instance.ClassName or "penetration-budget",
                            part = target.part.Name,distance = target.distance,charge = args[3]},true)
                        if prepared and prepared.nativeDirection then args[2]=prepared.nativeDirection return false,true end
                        return false,false
                    end
                    args[2] = direction self.stats.gun = self.stats.gun + 1
                    self.observedTarget = {object = target.character,untilAt = os.clock()+5,nextAt = 0,kind = "gun"}
                    local details = {shotId=gunShot.id,target = target.character,part = target.part.Name,charge = args[3],
                        direction = direction,origin = target.origin,distance = target.distance,
                        targetPosition = target.part.Position,targetVelocity = target.part.AssemblyLinearVelocity,
                        carrying = target.character:GetAttribute("IsCarrying"),
                        targetSize = target.part.Size,usedFallback = target.usedFallback == true,
                        estimatedOrigin = target.origin,selectedScore = target.selectedScore,
                        route = "native-muzzle-and-blockcast-verified"}
                    gunShot.details = details
                    hub:record("aim.shot-submission",details,true)
                    return false, true
                end
                local audit = prepared and prepared.audit or self.targetAudit or {}
                hub:record("aim.shot-unassisted",{shotId=gunShot.id,reason = audit.reason or "no-visible-unblocked-killer",
                    charge = args[3],seen = audit.seen,examined = audit.examined,offscreen = audit.screen,
                    outsideRadius = audit.radius,outsideRange = audit.range,blocked = audit.blocked,
                    blocker = audit.blocker},true)
            else
                hub:record("aim.shot-unassisted",{reason = "invalid-weapon-or-character"},true)
            end
        elseif remote == self.remotes.look and self:activeFlashlight() then
            if typeof(args[6]) == "Vector3" then
                local target = self:target("flashlight", true)
                if target then
                    args[6] = target.direction
                    if not self.observedTarget or self.observedTarget.kind~="flashlight" or self.observedTarget.object~=target.character then
                        self.observedTarget = {object=target.character,untilAt=os.clock()+2,nextAt=0,kind="flashlight"}
                    else self.observedTarget.untilAt=os.clock()+2 end
                    local _, pose = self:flashlightPose(target.direction)
                    if pose and typeof(args[5]) == "CFrame" then args[5] = pose end
                    self.stats.flashlight = self.stats.flashlight + 1
                    local beam=self.flashBeam
                    if not beam or beam.target~=target.character or beam.item~=self.flashPart then
                        if beam then beam.endedAt=os.clock() self:finishFlashBeam(beam,"target-changed") end
                        beam={target=target.character,item=self.flashPart,character=hub.player.Character,
                            at=os.clock(),submissions=0,blindBefore=target.character:GetAttribute("Blindness")}
                        self.flashBeam=beam
                    end
                    beam.lastAt=os.clock() beam.submissions+=1
                    if os.clock() >= (self.nextFlashLog or 0) then
                        self.nextFlashLog = os.clock()+.5
                        hub:record("aim.beam-submission",{target = target.character,direction = target.direction,
                            origin=target.origin,distance=target.distance,part=target.part.Name,
                            carrying=target.character:GetAttribute("IsCarrying"),lineOfSight="client-clear",
                            headFallback=target.usedFallback,acquisition="wide-front-and-side-auto-aim",
                            bodyFacingDot=target.bodyFacingDot,headFacingDot=target.headFacingDot,
                            rearAnglesExcluded=true,
                            serverOutcome="unverified"},false)
                    end
                    return false, true
                elseif os.clock()>=(self.nextFlashRejectLog or 0) then
                    self.nextFlashRejectLog=os.clock()+.75
                    hub:record("aim.beam-unassisted",{reason=self.targetAudit.reason,
                        blocker=self.targetAudit.blocker,serverOutcome="unverified"},false)
                end
            end
        end
        return false, false
    end
    function self:mountNetwork()
        if self.networkInstalled or not hub:roundActive() then return self.networkInstalled end
        local hook=hub:api("hookfunction")
        if not hook then self.capabilities.network=false return false end
        local remote=self.remotes.gunFire or self.remotes.fall or self.remotes.look or self.remotes.genResult
        if not remote or type(remote.FireServer) ~= "function" then return false end
        -- Use the typed method, not the global __namecall dispatcher. Nested game
        -- method calls cannot change which native operation the saved method invokes.
        local target=remote.FireServer
        local records=hub.env.VEXED_VD_FIRE_HOOKS
        if type(records) ~= "table" then records={} hub.env.VEXED_VD_FIRE_HOOKS=records end
        local record=records[target]
        local wrap=hub:api("newcclosure") or function(fn) return fn end
        if not record then
            record={target=target}
            local old
            local wrapper=wrap(function(object,...)
                local owner=record.owner
                if owner and owner.scope.alive and owner.watched[object] then
                    local args=table.pack(...)
                    local ok,block,changed=pcall(owner.intercept,owner,object,args)
                    if not ok then owner.hubError("network-intercept",block) end
                    if ok and block then return end
                    if ok and changed then return old(object,table.unpack(args,1,args.n)) end
                end
                return old(object,...)
            end)
            local ok,original=pcall(hook,target,wrapper)
            if not ok or type(original) ~= "function" then self.capabilities.network=false return false end
            old,record.original,record.wrapper=original,original,wrapper
            records[target]=record
        end
        record.owner=self self.networkInstalled=true self.capabilities.network=true
        -- Reuse one inert forwarding hook after unload; restoring a shared method
        -- blindly could remove a hook installed later by another script.
        scope:add(function() if record.owner==self then record.owner=nil end end)
        hub:record("network.typed-method-attached",{},true)
        -- Some executors route native colon calls around a typed function hook.
        -- The bridge touches only our explicit RemoteEvent identity whitelist.
        -- Unknown operations immediately use the untouched namecall dispatcher.
        -- Known FireServer calls use the saved typed method, so nested calls in
        -- interception cannot corrupt which native operation is dispatched.
        local hookMeta,method=hub:api("hookmetamethod"),hub:api("getnamecallmethod")
        if hookMeta and method then
            local bridge=hub.env.VEXED_VD_REMOTE_BRIDGE
            if type(bridge)~="table" then
                bridge={} local oldNamecall
                local bridgeFn=wrap(function(object,...)
                    local owner=bridge.owner
                    if not owner or not owner.scope.alive or method()~="FireServer" or not owner.watched[object] then
                        return oldNamecall(object,...)
                    end
                    local args=table.pack(...)
                    local ok,block,changed=pcall(owner.intercept,owner,object,args)
                    if not ok then owner.hubError("network-intercept",block) end
                    if ok and block then return end
                    if ok and changed then return record.original(object,table.unpack(args,1,args.n)) end
                    return record.original(object,...)
                end)
                local ok,old=pcall(hookMeta,game,"__namecall",bridgeFn)
                if ok and type(old)=="function" then oldNamecall=old bridge.wrapper=bridgeFn hub.env.VEXED_VD_REMOTE_BRIDGE=bridge end
            end
            if bridge.wrapper then
                bridge.owner=self self.capabilities.colonDispatch=true
                scope:add(function() if bridge.owner==self then bridge.owner=nil end end)
                hub:record("network.whitelist-bridge-attached",{},true)
            end
        end
        return true
    end
    self.hubError=function(key,err) hub:report(key,err) end
    self.capabilities.network=hub:api("hookfunction") ~= nil
    local paths = {gunFire = "Items.Twist of Fate.Fire",
        gunVisualize = "Items.Twist of Fate.VisualizeBullet",
        flashActivate = "Items.Flashlight.Activate",
        look = "Game.UpdateCharacterLook", fall = "Mechanics.Fall", generator = "Generator.SkillCheckEvent",
        healing = "Healing.SkillCheckEvent", scourge = "KillerPerks.kingscourge.KingScourgeStart",
        scourgeEnd = "KillerPerks.kingscourge.KingScourgeEnd", genResult = "Generator.SkillCheckResultEvent",
        healResult = "Healing.SkillCheckResultEvent", scourgeHit = "KillerPerks.kingscourge.KingScourgeHit",parryRequest="Items.Parrying Dagger.parry",
        shieldRush="Items.Riot Shield.Rush", shieldCharge="Items.Riot Shield.Charge",
        shieldWall="Items.Riot Shield.WallContact"}
    local function challenge(kind, token, character)
        if character ~= hub.player.Character then return end
        if self.challenge and self.challenge.kind == kind and self.challenge.token == token then return end
        self.challenge = {kind = kind, token = token, character = character, at = os.clock()}
        hub:record("skill.start",{kind = kind, token = token},true)
        self.attempted, self.previousOffset = false, nil
    end
    function self:refreshRemotes()
        local root = S.Replicated:FindFirstChild("Remotes")
        for key, names in pairs(paths) do
            local remote = path(root, names)
            if remote and not remote:IsA("RemoteEvent") then remote = nil end
            local old = self.bound[key]
            if old and old.remote ~= remote then old.scope:destroy() self.bound[key] = nil end
            self.remotes[key] = remote
            if old and old.remote~=remote then self.watched[old.remote]=nil end
            if remote then self.watched[remote]=key end
            if remote and not self.bound[key] then
                local observer = scope:child()
                self.bound[key] = {remote = remote, scope = observer}
                if key == "generator" then observer:connect(remote.OnClientEvent, function(_, _, token, character) challenge("generator", token, character) end)
                elseif key == "healing" then observer:connect(remote.OnClientEvent, function(_, token, character) challenge("healing", token, character) end)
                elseif key == "scourge" then observer:connect(remote.OnClientEvent, function(_, _, _, token, character) challenge("special", token, character) end)
                elseif key == "gunFire" then observer:connect(remote.OnClientEvent,function(...)
                    local shot,candidates = Assist.matchShot(self.gunShots,self.trackedGun,hub.player.Character,os.clock(),2,"fireAcknowledged")
                    local age = shot and os.clock()-shot.at or nil
                    if shot then shot.fireAcknowledged = true end
                    hub:record("aim.gun-feedback",{candidates=candidates,
                        relatedShot = shot and {id=shot.id,target=shot.details.target,
                            part=shot.details.part,charge=shot.details.charge,elapsed=age} or nil,
                        attribution=shot and "unique-item-time-correlation" or "unassigned",
                        note="Native Fire feedback has no shot ID; this is not a hit receipt"},true)
                end)
                elseif key == "gunVisualize" then observer:connect(remote.OnClientEvent,
                    function(startPos,endPos,speed,visualType,gunInstance)
                        local character = hub.player.Character
                        if typeof(gunInstance) ~= "Instance" or not character
                            or not gunInstance:IsDescendantOf(character)
                            or typeof(startPos) ~= "Vector3" or typeof(endPos) ~= "Vector3" then return end
                        local shot,candidates = Assist.matchShot(self.gunShots,gunInstance,character,os.clock(),2,"bulletVisualized")
                        local age = shot and os.clock()-shot.at or nil
                        local associated = shot~=nil
                        local distanceToTarget
                        if associated and typeof(shot.details.targetPosition) == "Vector3" then
                            local pathVector = endPos - startPos
                            local lengthSquared = pathVector:Dot(pathVector)
                            if lengthSquared > .0001 then
                                local t = math.clamp((shot.details.targetPosition - startPos):Dot(pathVector) / lengthSquared,0,1)
                                distanceToTarget = (shot.details.targetPosition - (startPos + pathVector*t)).Magnitude
                            end
                        end
                        if associated then shot.bulletVisualized = true end
                        hub:record("aim.bullet-visualized",{start = startPos,finish = endPos,
                            projectileSpeed = speed,visualType = visualType,
                            shotId=shot and shot.id or nil,candidates=candidates,
                            correlated = associated == true, elapsed = age,
                            distanceToSnapshotTarget = distanceToTarget,
                            target = associated and shot.details.target or nil,
                            charge = associated and shot.details.charge or nil},true)
                    end)
                elseif key == "scourgeEnd" then observer:connect(remote.OnClientEvent, function(_, token, character)
                    if self.challenge and self.challenge.kind == "special" and self.challenge.token == token and character == hub.player.Character then self.challenge = nil end
                end) end
            end
        end
    end
    self:refreshRemotes()
    local function patch(module, key, factory)
        if not scope.alive then return false end
        if not module or type(module[key]) ~= "function" then return false end
        local seen = self.patches[module]
        if seen and seen[key] then return true end
        local original = module[key]
        local wrapper = factory(original)
        local ok = pcall(scope.patch, scope, module, key, wrapper)
        if ok then
            if not seen then seen = {} self.patches[module] = seen end
            seen[key] = true
        end
        return ok
    end
    function self:mountModules()
        if self.modulesReady or not scope.alive or not hub:roundActive() then return end
        self:mountNetwork()
        local animations = hub:module("Survivors.SurvivorAnimationsController")
        local vault = hub:module("Survivors.SurvivorVault")
        local fov = hub:module("FOVController")
        local facing = hub:module("Survivors.SurvivorFacing")
        if fov and self.modules.fov~=fov then
            self.native.override,self.native.tween=fov.IsOverrideActive,fov.IsTweening
        end
        self.modules.fov = fov
        self.modules.keybinds = hub:module("Survivors.KeybindsConfig")
        self.modules.effects = hub:module("Items.TwistOfFate.TwistoffateEffects")
        self.native.aim=self.modules.effects and (self.native.aim or self.modules.effects.aimDirection)
        patch(self.modules.effects,"aimDirection",function(original)
            return function(character,cameraFrame,...)
                local nativeDirection=original(character,cameraFrame,...)
                if enabled("gun") and not hub.cfg.menuVisible and not hub.inputBlocked and character==validCharacter() then
                    local ok,target=pcall(self.target,self,"gun",true)
                    if ok and target then
                        local aimed=CFrame.lookAt(cameraFrame.Position,target.part.Position)
                        local direction=original(character,aimed,...)
                        local checked,clear=pcall(self.gunDirectionClear,self,target,direction,character)
                        if checked and clear then
                            self.preparedShot={at=os.clock(),character=character,target=target,direction=direction,nativeDirection=nativeDirection}
                            hub:cover("gun","direction-produced",{target=target.character,route="native-aim-and-hull"})
                            self.observedTarget={object=target.character,untilAt=os.clock()+5,nextAt=0,kind="gun"}
                            return direction
                        end
                        self.targetAudit={reason="native-direction-blocked"}
                    end
                    self.preparedShot={at=os.clock(),character=character,direction=nativeDirection,audit=self.targetAudit}
                end
                return nativeDirection
            end
        end)
        self.capabilities.haste = patch(animations, "_getSpeedBoost", function(original)
            return function(controller, ...)
                local amount = original(controller, ...)
                self:observeController(controller)
                local root=controller.humanoidRootPart
                local rush=hub.shieldCharge and hub.shieldCharge.rush
                local shieldActive=(hub.shieldSteer and hub.shieldSteer.active)
                    or (rush and rush.character==controller.character and rush.ackAt~=nil and not rush.ended)
                local action=hub.actionOwner and hub.actionOwner.untilAt>os.clock()
                if enabled("haste") and finite(amount) and amount>0 and controller.character == validCharacter()
                    and not action and not shieldActive and not controller.isDroppingPallet and not controller.isVaulting
                    and not (root and root:FindFirstChild("RushVelocity")) then return amount * 1.02 end
                return amount
            end
        end)
        patch(animations,"_checkConditions",function(original)
            return function(controller,...)
                self:observeController(controller)
                if enabled("noFall") and controller.character==validCharacter() and controller.isSlowedFromFall then
                    controller.isSlowedFromFall=false
                    -- These are the captured controller's fall-only base fields.
                    -- Other speedboost, action and killer slow sources remain native.
                    controller.runSpeed,controller.normalWalkSpeed,controller.crouchSpeed=17,10,6
                    hub:cover("noFall","local-fall-state-cleared",{distance=controller.fallDistance})
                end
                return original(controller,...)
            end
        end)
        local validator = patch(vault, "evaluate", function(original)
            return function(samples, snapshot, ...)
                if enabled("fastVault") and not hub.inputBlocked and not hub.cfg.menuVisible
                    and hub:isFocused() and not S.Input:GetFocusedTextBox()
                    and validCharacter() and Assist.vaultEligible(snapshot,down(S.Input,"LeftShift")) then
                    if os.clock()>=(self.nextVaultAssistLog or 0) then
                        self.nextVaultAssistLog=os.clock()+.3
                        hub:record("vault.fast-tier-request",{allowedSpeed=snapshot.allowedSpeed,
                            facingDot=snapshot.facing.Unit:Dot(snapshot.axis.Unit),
                            intentDot=snapshot.intent.Unit:Dot(snapshot.axis.Unit),
                            tier="native-fast",serverAccepted=false},false)
                    end
                    return true, "ready", 4
                end
                return original(samples, snapshot, ...)
            end
        end)
        local action = patch(animations, "_onVaultAnimation", function(original)
            return function(controller, point, sprinting, ...)
                hub:record("vault.native-action",{point=point,sprinting=sprinting},true)
                hub:cover("fastVault","native-action-observed",{sprinting=sprinting})
                local started=os.clock()
                local result=table.pack(original(controller, point, sprinting, ...))
                local character=controller and controller.character
                if character==hub.player.Character then
                    hub:record("vault.native-tier",{tier=character:GetAttribute("VaultTier"),
                        reason=character:GetAttribute("VaultReason"),nativeCallSeconds=os.clock()-started,
                        serverAccepted=false},false)
                end
                return table.unpack(result,1,result.n)
            end
        end)
        self.capabilities.fastVault = validator and action
        self.capabilities.flashFacing = patch(facing, "request", function(original)
            return function(root, direction, ...)
                if self:activeFlashlight() then
                    local character = validCharacter()
                    if character and root == character:FindFirstChild("HumanoidRootPart") then
                        local target = self:target("flashlight")
                        if target then direction = target.direction end
                    end
                end
                return original(root, direction, ...)
            end
        end)
        self.capabilities.gun=self.modules.effects and type(self.modules.effects.aimDirection)=="function" or false
        self.modulesReady = animations ~= nil and vault ~= nil and fov ~= nil and facing ~= nil
    end
    function self:observeOutcome(now)
        if now < (self.nextOutcome or 0) then return end
        self.nextOutcome=now+.1
        local beam=self.flashBeam
        if beam then
            if beam.target.Parent then
                local current=beam.target:GetAttribute("Blindness")
                if current~=beam.blindBefore then beam.blindStateChanged=true end
            end
            if not self:activeFlashlight() or hub.player.Character~=beam.character
                or now-beam.lastAt>.35 or not beam.target.Parent then
                self:finishFlashBeam(beam,"beam-ended-or-unavailable") self.flashBeam=nil
            end
        end
        for i=#self.gunShots,1,-1 do
            local shot=self.gunShots[i]
            if not shot.outcomeLogged and now - shot.at >= 5 then
                shot.outcomeLogged = true
                hub:record("aim.shot-outcome",{shotId=shot.id,charge=shot.details.charge,
                    target=shot.details.target,route=shot.details.route,
                    fireAcknowledged=shot.fireAcknowledged,
                    bulletVisualized=shot.bulletVisualized,
                    hitReceipt=shot.hitReceipt,
                    classification=shot.hitReceipt and "native-hit-feedback-correlated" or "hit-receipt-unconfirmed",
                    meaning="tofHitAt is native item hit feedback, not target-specific stun/save proof; absent or ambiguous feedback is unconfirmed"},true)
            end
            if shot.outcomeLogged then table.remove(self.gunShots,i) end
        end
        local target = self.observedTarget
        if not target then return end
        if not target.object.Parent or now > target.untilAt then self.observedTarget = nil return end
        if now < target.nextAt then return end target.nextAt = now+.1
        local object = target.object
        local carrying,blind,stun,speed = object:GetAttribute("IsCarrying"),object:GetAttribute("Blindness"),object:GetAttribute("IsStunned"),object:GetAttribute("speedboost")
        if not target.sampled or carrying ~= target.carrying or blind ~= target.blind or stun ~= target.stun or speed ~= target.speed then
            target.sampled,target.carrying,target.blind,target.stun,target.speed = true,carrying,blind,stun,speed
            hub:record("aim.observed-state",{kind = target.kind,target = object,carrying = carrying,blindness = blind,stunned = stun,speedboost = speed,
                attribution="observed-target-state-only",saveConfirmed=false},true)
        end
    end
    function self:finishFlashBeam(beam,reason)
        hub:record("aim.beam-outcome",{target=beam.target,submissions=beam.submissions,
            beamSeconds=math.max(0,(beam.lastAt or beam.at)-beam.at),reason=reason,
            blindStateChanged=beam.blindStateChanged==true,
            classification=beam.blindStateChanged and "target-blind-state-changed" or "blind-unconfirmed",
            attribution="observed-target-state-only",saveConfirmed=false},true)
    end
    function self:flashlightStep()
        local target = self:activeFlashlight() and self:target("flashlight")
        if target then
            local arm, pose = self:flashlightPose(target.direction)
            if arm and pose then
                if self.ownedArm and self.ownedArm ~= arm then hub:restoreOwned(self.ownedArm, "C0") end
                self.ownedArm = arm
                hub:writeOwned(arm, "C0", pose)
                return
            end
        end
        if self.ownedArm then hub:restoreOwned(self.ownedArm, "C0") self.ownedArm = nil end
    end
    function self:release(owner)
        if hub.inputs then
            if owner then hub.inputs:releaseOwner(owner)
            else hub.inputs:releaseOwner("skillCheck") hub.inputs:releaseOwner("parry") end
        end
        for key, press in pairs(self.pressed) do
            if not owner or press.owner == owner then self.pressed[key] = nil end
        end
    end
    scope:add(function()
        self:release()
        if self.flashBeam then self:finishFlashBeam(self.flashBeam,"unloaded") self.flashBeam=nil end
        self.challenge, self.flashPart = nil, nil
    end)
    function self:pulse(key, owner)
        owner = owner or "skillCheck"
        if not hub.inputs or not scope.alive or not hub:isFocused() or hub.inputBlocked
            or hub.cfg.menuVisible or S.Input:GetFocusedTextBox() then return false end
        local token = hub.inputs:acquire(owner,key)
        if not token then return false end
        local press = {owner=owner,token=token}
        self.pressed[key] = press
        task.delay(.035,function()
            hub.inputs:release(owner,key,token)
            if self.pressed[key] == press then self.pressed[key] = nil end
        end)
        return true
    end
    local function visible(object)
        local node = object
        while node and node ~= hub.player do
            if node:IsA("GuiObject") and not node.Visible then return false end
            if node:IsA("LayerCollector") and not node.Enabled then return false end
            node = node.Parent
        end
        return true
    end
    function self:skill(delta, now)
        if not enabled("skillCheck") then self:release("skillCheck") return end
        if hub.inputBlocked or hub.cfg.menuVisible or (hub.cursor and hub.cursor.nativeMenu()) or not hub:isFocused() then
            self:release("skillCheck") return
        end
        local character = validCharacter()
        if not character or S.Input:GetFocusedTextBox() then self:release("skillCheck") return end
        local pg = hub.player:FindFirstChildOfClass("PlayerGui")
        local gui = pg and pg:FindFirstChild("SkillCheckPromptGui")
        local check = gui and gui:FindFirstChild("Check")
        local line, goal = check and check:FindFirstChild("Line"), check and check:FindFirstChild("Goal")
        if not line or not goal or not visible(check) then
            if self.challenge and self.challenge.started then self.challenge = nil end
            self.lastGui, self.lastGoal, self.previousOffset, self.attempted = nil, nil, nil, false
            return
        end
        local context = character:FindFirstChild("CheckInterractable")
        local repairing = context and context:GetAttribute("isRepairing")
        local healing = context and context:GetAttribute("isHealing")
        local current = self.challenge and self.challenge.character == character and self.challenge
        local kind = Assist.skillKind(current,character,repairing,healing,now)
        if not kind then
            self:release("skillCheck")
            hub:cover("skillCheck","unsupported-or-unmatched-challenge")
            return
        end
        current.started = true
        if self.lastGui ~= check or (kind == "special" and self.lastGoal ~= goal.Rotation) then
            self.attempted, self.previousOffset = false, nil
        end
        self.lastGui, self.lastGoal = check, goal.Rotation
        local offset = line.Rotation - goal.Rotation
        local rotationSpeed = 360 / math.max(1.3 * (character:GetAttribute("skillcheckspeed") or 1), .4)
        if not self.attempted and now - self.lastPulse > .09 and Rules.skill(offset, self.previousOffset, delta, rotationSpeed) then
            -- Stay inside the actual best-result interval while the native key handler runs.
            local previous = line.Rotation
            line.Rotation = goal.Rotation + 109
            local key = hub.player:GetAttribute("kb_skillcheck") or "Space"
            self.pendingSkill = {at = now,kind = kind}
            if self:pulse(key) then
                self.attempted, self.lastPulse = true, now
                self.stats.skill = self.stats.skill + 1
                hub:cover("skillCheck","input-produced",{kind=kind})
                hub:record("skill.input-attempt",{kind = kind,key = key,offset = offset,goal = goal.Rotation},true)
            else
                self.pendingSkill = nil
                line.Rotation = previous
                if now - self.lastPulse > 3 then hub:report("skill-input", "Skill-check input is unavailable or its key is already held") self.lastPulse = now end
            end
        end
        self.previousOffset = offset
    end
    scope:connect(hub.player.CharacterRemoving, function()
        self:release() self.challenge,self.flashPart,self.lastGui,self.preparedShot,self.controller=nil,nil,nil,nil,nil
        self.observedTarget,self.pendingSkill=nil,nil
        table.clear(self.targetCache)
        if self.gunWatchScope then self.gunWatchScope:destroy() self.gunWatchScope=nil end
        self.trackedGun=nil
    end)
    return self
end
return Assist

end)()

local Pallet = (function()
local Pallet = {}
local function flat(v) return Vector3.new(v.X,0,v.Z) end
local function finite(n) return type(n) == "number" and n == n and math.abs(n) < math.huge end
local function vector(v) return typeof(v) == "Vector3" and finite(v.X) and finite(v.Y) and finite(v.Z) end
local decisionNumbers={"delay","x","z","vx","vz","hx","hz","confidence","history","speed","distance","insideFor"}
-- Remote characters can replicate position while their assembly velocity is
-- zero or points along an old animation. Hold each real displacement sample
-- between packets instead of alternating that sample with a per-frame zero.
function Pallet.motion(old,position,native,now)
    if not vector(position) or not finite(now) then return nil end
    native=vector(native) and flat(native) or nil
    if native and native.Magnitude>65 then native=nil end
    if not old or not finite(old.at) or now<=old.at or now-old.at>.2 then
        return {at=now,position=position,sampleAt=now,samplePosition=position,movedAt=now,
            velocity=native or Vector3.new(),confidence=.4,history=0,steadyFor=0,
            source="native-unconfirmed",samples=0,native=native}
    end
    local dt=now-old.at
    local movement=flat(position-old.position).Magnitude
    local discontinuous=movement>math.max(6,65*dt)
    local nextState=table.clone(old)
    nextState.at,nextState.position=now,position
    nextState.native=native
    if native and old.native and native.Magnitude>2 and old.native.Magnitude>2
        and native.Unit:Dot(old.native.Unit)<.25 then nextState.reversalUntil=now+.22 end
    if movement>.02 then nextState.movedAt=now end
    local span=now-old.sampleAt
    local measured
    if span>=.065 and (movement>.02 or span>=.14) then
        measured=flat(position-old.samplePosition)/span
        nextState.sampleAt,nextState.samplePosition=now,position
        if measured.Magnitude>65 then measured=nil discontinuous=true end
    end
    if discontinuous then
        nextState.velocity,nextState.confidence,nextState.history,nextState.steadyFor=Vector3.new(),.1,0,0
        nextState.sampleAt,nextState.samplePosition,nextState.movedAt=now,position,now
        nextState.measured,nextState.measuredAt,nextState.samples=nil,nil,0
        nextState.reversalUntil,nextState.reversed,nextState.source=now+.22,true,"position-discontinuity"
        return nextState
    end
    local velocity,confidence=old.velocity,old.confidence or .4
    if measured then
        nextState.measured,nextState.measuredAt=measured,now
        nextState.samples=(old.samples or 0)+1
        velocity=measured
        local nativeAgrees=native and native.Magnitude>1 and measured.Magnitude>1
            and native.Unit:Dot(measured.Unit)>=.8
            and native.Magnitude/measured.Magnitude>=.5 and native.Magnitude/measured.Magnitude<=2
        if nativeAgrees then
            velocity=native
        end
        nextState.measured=velocity
        local previous=old.velocity
        if previous.Magnitude<=2 and old.lastTravelVelocity and old.lastTravelAt
            and now-old.lastTravelAt<=.35 then previous=old.lastTravelVelocity end
        local before,after=previous.Magnitude,velocity.Magnitude
        local reversed=before>2 and after>2 and velocity.Unit:Dot(previous.Unit)<.25
        if reversed then nextState.reversalUntil=now+.22 end
        confidence=math.clamp(1-(velocity-old.velocity).Magnitude/24,.35,.98)
        if nextState.samples==1 then confidence=nativeAgrees and .90 or math.min(confidence,.65)
        elseif not reversed and before>=2 and after>=2 and velocity.Unit:Dot(previous.Unit)>=.94 then
            confidence=math.max(confidence,.88)
        end
        nextState.source="observed-position"
        if after>2 then nextState.lastTravelVelocity,nextState.lastTravelAt=velocity,now end
    elseif old.measured and old.measuredAt and now-old.measuredAt<=.18 then
        velocity=old.measured nextState.source="held-position-sample"
    elseif native then
        velocity,confidence=native,.4 nextState.source="native-unconfirmed"
    else
        velocity,confidence=Vector3.new(),.1 nextState.source="motion-unavailable"
    end
    nextState.velocity,nextState.confidence=velocity,confidence
    nextState.reversed=now<(nextState.reversalUntil or 0)
    nextState.history=math.min(.5,(old.history or 0)+dt)
    nextState.steadyFor=not nextState.reversed and confidence>=.72
        and math.min(.5,(old.steadyFor or 0)+dt) or 0
    return nextState
end
-- A conservative client estimate, not the unobserved server stun volume.
-- Intersect a short motion segment with the inner footprint, then require the
-- estimated contact time to lie inside it. Reversals remove speculative entries.
function Pallet.decide(s)
    if type(s)~="table" or not s.available or not finite(s.height) or not finite(s.maxHeight)
        or s.height > s.maxHeight then return false,"unavailable-or-height" end
    if s.obstructed or s.reachable==false then return false,"obstructed-or-unreachable" end
    for _,key in ipairs(decisionNumbers) do
        if not finite(s[key]) then return false,"invalid-timing" end
    end
    if s.steadyFor~=nil and (not finite(s.steadyFor) or s.steadyFor<0) then return false,"invalid-timing" end
    if s.delay<0 or s.delay>1.0 or s.hx<=0 or s.hz<=0 then return false,"invalid-timing" end
    local inside = math.abs(s.x) <= s.hx and math.abs(s.z) <= s.hz
    local enter,leave = 0,math.clamp(s.delay+.15,.32,.7)
    for _,axis in ipairs({{s.x,s.vx,s.hx},{s.z,s.vz,s.hz}}) do
        local p,v,h = axis[1],axis[2],axis[3]
        if math.abs(v) < .15 then if math.abs(p) > h then enter = math.huge break end
        else
            local a,b = (-h-p)/v,(h-p)/v
            if a > b then a,b = b,a end
            enter,leave = math.max(enter,a),math.min(leave,b)
        end
    end
    local stable = s.confidence >= .72 and not s.reversed
    local deep = math.abs(s.x) < s.hx-.35 and math.abs(s.z) < s.hz-.35
    -- Actual, repeated occupancy is usable even when velocity replication is
    -- poor. The completed match crossed the real footprint for 55ms while
    -- confidence was .1; waiting for a zero-velocity frame produced a trade.
    if inside and s.insideFor>=.035 and s.history>=.10 and s.facing
        and s.distance<=8 and s.height<=3 and s.delay<=.45
        and finite(s.pointDistance) and s.pointDistance<=3.5 then
        return true,"observed-close-occupancy-block",{delay=s.delay,insideFor=s.insideFor,
            confidence=s.confidence,predictedStun=false}
    end
    -- A confirmed close and facing threat can demand a defensive pallet even
    -- before a reliable killer animation or predicted pallet stun is visible.
    -- This is a last-chance BLOCK request, not a promised stun. The rc34
    -- recorded injury occurred while held-LMB was armed, the killer was ~3
    -- studs away and a high-confidence estimate was vetoed as feint-reversal.
    -- Only use it near the actual native drop side, inside a bounded pallet
    -- neighborhood, and with a settled observed threat; it cannot turn an
    -- outside or far-away bait into an automatic drop.
    local closeDefence = finite(s.pointDistance) and s.pointDistance <= 4
        and s.distance <= 5.75 and s.height <= 3 and s.delay <= .45
        and s.confidence >= .35 and s.history >= .10
        and (s.facing or s.attacking)
        and math.abs(s.x) <= s.hx + 4.75 and math.abs(s.z) <= s.hz + 4.75
        and (s.distance<=4.25 or math.abs(s.x)<=s.hx+3 and math.abs(s.z)<=s.hz+3)
        and (s.distance <= 5.75 or s.attacking or (finite(s.relativeClosing) and s.relativeClosing >= 1))
    if closeDefence then
        return true,"close-threat-defensive-block",{delay=s.delay,distance=s.distance,
            pointDistance=s.pointDistance,reversed=s.reversed,confidence=s.confidence}
    end
    -- A native observed swing in a reachable lane may beat delayed motion
    -- replication. This independent cue-based path never guesses a killer's
    -- private inputs: require facing, bounded approach, a valid pallet side
    -- and a near-term physical crossing even when network samples are noisy.
    -- Reversing killers remain excluded except at confirmed deep contact.
    local unstableSwing=(s.highPing==true or s.confidence<.55) and s.attacking
        and s.facing and s.history>=.06 and s.height<=3.2
        and s.distance<=10.5 and finite(s.pointDistance) and s.pointDistance<=5
        and s.delay<=.75 and (s.confidence>=.25 or (inside and s.distance<=5))
        and (not s.reversed or (inside and s.distance<=4.25))
        and (not finite(s.relativeClosing) or s.relativeClosing>=-1)
        and (inside or (finite(enter) and enter>=0 and enter<=math.min(.35,s.delay+.1)
            and leave>=.12))
    if unstableSwing then
        return true,"latency-swing-prearm",{enter=enter,leave=leave,delay=s.delay,
            confidence=s.confidence,ping=s.ping,pointDistance=s.pointDistance}
    end
    -- A reversal invalidates the projected approach, but must not suppress a
    -- newly observed close swing after the killer has actually re-entered.
    -- Current deep occupancy, a settled heading and closing motion are required;
    -- a shallow edge or an outside prediction never bypasses the feint guard.
    if s.reversed then
        if deep and s.attacking and s.facing and s.confidence>=.85 and s.history>=.12
            and finite(s.steadyFor) and s.steadyFor>=.06 and s.insideFor>=.03
            and s.distance<=6 and s.height<=3 and finite(s.relativeClosing) and s.relativeClosing>=2
            and finite(s.hitTime) and s.hitTime<=.15 and leave>=.07 then
            return true,"recommitted-close-attack",{enter=enter,leave=leave,delay=s.delay,hitTime=s.hitTime}
        end
        return false,"feint-reversal"
    end
    -- In the rc24 trade the pallet dropped in 63ms but damage resolved
    -- 217ms after request and stun only at 418ms. Request earlier whenever
    -- an actually attacking killer approaches the legitimate native footprint.
    local prearmLane=inside or (finite(enter) and enter>=0
        and enter<=math.min(.78,s.delay+.30) and leave>=.10)
    local attackPrearm=stable and s.history>=.075 and s.confidence>=.72
        and s.attacking and s.facing and not s.reversed
        and s.height<=3.2 and s.distance<=13 and s.speed>=7.5
        and finite(s.relativeClosing) and s.relativeClosing>=3.5
        and s.delay<=.63 and prearmLane and leave>=math.max(.10,math.min(s.delay,.32))
    if attackPrearm then
        return true,"committed-attack-early-prearm",{
            enter=enter,leave=leave,delay=s.delay,confidence=s.confidence,
            distance=s.distance,relativeClosing=s.relativeClosing,
            hitTime=s.hitTime}
    end
    -- The rc33 trade had no replicated attack cue when requested: damage was
    -- observed 149 ms later, before the stun observation at 175 ms. A close,
    -- sustained fast approach therefore gets a bounded 60 ms lead even without
    -- the animation. Require an actual lane crossing and enough occupancy;
    -- motion toward the survivor alone is not a pallet contact prediction.
    local closeCommitment=not inside and stable and s.facing and s.history>=.18 and s.confidence>=.82
        and (s.steadyFor==nil or s.steadyFor>=.09)
        and s.height<=3.2 and s.distance<=11 and s.speed>=14
        and finite(s.relativeClosing) and s.relativeClosing>=12 and s.delay<=.4
        and finite(enter) and enter>0 and enter<=s.delay+.06
        and leave-enter>=.09 and leave>=s.delay+.025
    if closeCommitment then
        return true,"committed-closing-early-prearm",{enter=enter,leave=leave,delay=s.delay,confidence=s.confidence,
            distance=s.distance,relativeClosing=s.relativeClosing,lead=.06}
    end
    -- A fixed 160 ms entry horizon was shorter than the measured drop delay
    -- at higher ping, making the useful early contact window unreachable.
    local horizon=math.clamp(s.delay+.06,.16,.45)
    local predictive=stable and s.history>=.09 and enter>0 and enter<horizon
    if enter>.16 then predictive=predictive and s.history>=.18 and s.confidence>=.85 end
    -- Stable current overlap need not wait another 50 ms just because it is
    -- near an edge. The leave-time test still requires occupancy at impact.
    local settled = stable and s.confidence >= .85 and s.history >= .12
    local credible = (inside and (deep or s.insideFor >= .05 or settled)) or predictive
    -- The other rc33 drop was a distant, non-attacking outside projection and
    -- produced no observed stun. Keep that speculative path within a contact
    -- distance scaled by the native windup; real overlap and observed attacks
    -- continue through their own checks.
    if not inside and not s.attacking and s.distance>math.clamp(7+s.speed*s.delay,11,13) then
        return false,"waiting-for-committed-contact"
    end
    local window = credible and s.delay >= enter+.015 and s.delay <= leave-.025
    if inside and s.speed < .4 and deep then window = s.delay < .6 end
    local beforeHit = not s.attacking or s.hitTime == nil or s.delay+.025 < s.hitTime
    if window and beforeHit then return true,"stun-before-hit-window",{enter = enter,leave = leave,delay = s.delay,confidence = s.confidence} end
    -- Recorded fatal encounter: stable fast contact reached the pallet area
    -- before the normal full-delay predictor requested a drop.
    local closeFastContact = inside and stable and s.confidence >= .85 and s.history >= .12
        and s.insideFor >= .02 and s.facing and s.distance <= 6 and s.speed >= 12
        and (not finite(s.relativeClosing) or s.relativeClosing >= 2)
        and s.height <= 3 and leave >= math.max(.07, math.min(s.delay, .10))
    if closeFastContact then
        return true,"close-fast-contact-preemptive",{enter=enter,leave=leave,delay=s.delay,confidence=s.confidence}
    end
    local defensiveReach=math.min(12,7+s.speed*math.min(s.delay,.2))
    local inApproachLane=finite(enter) and enter>=0 and enter<=s.delay+.05 and leave>.06
    if stable and s.history>=.075 and s.attacking and s.facing and s.distance<=defensiveReach
        and (inside or inApproachLane) and finite(s.relativeClosing) and s.relativeClosing>=2
        and finite(s.hitTime) and s.hitTime<=s.delay+.10 and s.height<=3 then
        return true,"defensive-imminent-attack",{enter = enter,leave = leave,delay = s.delay,hitTime = s.hitTime}
    end
    return false,s.reversed and "feint-reversal" or (not credible and "outside-confident-window" or "waiting-for-contact-window")
end
-- Native one-way ping can exceed the old 250ms clipping threshold. Keep
-- input bounded and add only measured jitter, not an invented killer RTT.
function Pallet.effectivePing(raw,jitter)
    if not finite(raw) or raw<0 then return nil end
    local base=math.clamp(raw,.015,.45)
    local variance=finite(jitter) and math.clamp(jitter,0,.10) or 0
    return math.min(.55,base+variance)
end
-- Bounded samples are summarized only after an outcome, never per frame.
function Pallet.latencySummary(samples)
    if #samples==0 then return nil end
    local sorted, total = table.clone(samples),0
    table.sort(sorted)
    for _,value in ipairs(sorted) do total+=value end
    return {count=#sorted,mean=total/#sorted,p50=sorted[math.ceil(#sorted*.5)],p95=sorted[math.ceil(#sorted*.95)],max=sorted[#sorted]}
end
local attackIds = { ["101636125032002"] = true,["77081789642514"] = true,["100014992013740"] = true,["136820376940910"] = true }
local holdIds = { ["125430111937587"] = true }
local stunIds = { ["97354662952727"] = true }
function Pallet.cue(character)
    local humanoid=character:FindFirstChildOfClass("Humanoid")
    local animator=humanoid and humanoid:FindFirstChildOfClass("Animator")
    local result={attacking=false,holding=false,stunned=character:GetAttribute("IsStunned")==true}
    if not animator then return result end
    local ok,tracks=pcall(animator.GetPlayingAnimationTracks,animator)
    if not ok then return result end
    for _,track in ipairs(tracks) do
        local animation=track.Animation local id=animation and animation.AnimationId:match("(%d+)$")
        local name=animation and animation.Name:lower() or ""
        local attack=id and (attackIds[id] or name:match("^attack%d*$") or name=="basicattack" or name=="swing" or name=="lunge")
        if attack and track.IsPlaying~=false and (track.Speed==nil or track.Speed>0)
            and (track.WeightCurrent==nil or track.WeightCurrent>.05) then
            result.attacking,result.id,result.track=true,id,track
            result.time,result.speed,result.length=track.TimePosition or 0,track.Speed or 1,track.Length or 0
        end
        if id and holdIds[id] then result.holding=true end
        if id and stunIds[id] then result.stunned=true end
    end
    return result
end
function Pallet.mount(hub)
    local S,scope = hub.S,hub.scope:child()
    local self = {scope = scope,next = 0,nextCandidate = 0,history = {},cooldown = setmetatable({},{__mode="k"}),
        extensionRejected = setmetatable({},{__mode="k"}),rejections = setmetatable({},{__mode="k"}),press = 0,
        latencies={drop={},stun={},reaction={}},ping = .06,rawPing=.06,pingJitter=0,nextPing = 0,held = false,stats = {requests = 0,accepted = 0,rejected = 0,stuns = 0,trades = 0},remoteScopes = {}}
    local function record(kind,data,important) hub:record("pallet."..kind,data,important) end
    function self:mountModules()
        if not hub:roundActive() then return end
        self.actions = hub:module("Survivors.SurvivorActions")
        self.proximityModule = hub:module("Survivors.SurvivorProximity")
        self.config = hub:module("Survivors.SurvivorConfig")
        self.capable = self.actions and type(self.actions.startPalletDrop) == "function" and self.proximityModule and type(self.proximityModule.new) == "function"
    end
    function self:context(character)
        if self.ctx and self.ctx.character == character and self.ctx.script.Parent == character
            and self.ctx.humanoidRootPart.Parent == character and self.ctx.script.Enabled ~= false then return self.ctx end
        local root,humanoid,script = character:FindFirstChild("HumanoidRootPart"),character:FindFirstChildOfClass("Humanoid"),character:FindFirstChild("CheckInterractable")
        if not root or not humanoid or not script or script.Enabled == false or not self.capable then return nil end
        local ctx = {player = hub.player,character = character,humanoidRootPart = root,humanoid = humanoid,script = script,checkPartDoingAction = true,prompts = {},state = {}}
        local pg = hub.player:FindFirstChildOfClass("PlayerGui") local prompts = pg and pg:FindFirstChild("pcprompts")
        ctx.prompts.palletDrop = prompts and prompts:FindFirstChild("PalletDropPromptGui",true)
        ctx.proximity = self.proximityModule.new(ctx)
        local nativeFind = ctx.proximity.findBestPalletDropPoint
        -- One-stud edge allowance only after the ordinary native search fails.
        -- Pass the real position/motion to the native request; server acceptance
        -- is observed separately. No global reach patch or survivor relocation.
        ctx.proximity.findBestPalletDropPoint = function(proximity,radius,preferred)
            ctx.extraReach = false
            local base = self.config and self.config.TRAVERSAL_DETECTION_RADIUS or 5
            local ordinary = nativeFind(proximity,radius,preferred)
            if ordinary then
                -- The native preferred-side fallback accepts points beyond its
                -- initial search radius. Preserve the origin of an expanded
                -- candidate through the final/native rechecks so a refusal
                -- still disables that extension for this pallet.
                local inherited=ctx.extendedPoint==ordinary and (ordinary.Position-root.Position).Magnitude>base
                if inherited then
                    local model=ordinary.Parent
                    if model and model.Name=="Intact" then model=model.Parent end
                    if self.extensionRejected[model] then return nil end
                else ctx.extendedPoint=nil end
                ctx.extraReach=inherited return ordinary
            end
            local expanded = nativeFind(proximity,base+1,preferred)
            if not expanded or (expanded.Position-root.Position).Magnitude > base+1 then return nil end
            local model = expanded.Parent
            if model and model.Name == "Intact" then model = model.Parent end
            if not model or self.extensionRejected[model] then return nil end
            ctx.extendedPoint,ctx.extraReach = expanded,true return expanded
        end
        self.ctx = ctx return ctx
    end
    local blocked = {"Trapped","Rooted","Immobile","IsStunned","IsCarried","IsHooked","Dying","lock_palletdrop","Aiming"}
    local busy = {"isVaulting","isSliding","isDroppingPallet","isRepairing","isHealing","isUnhooking","isExiting","vaultYield","interactYield"}
    function self:available(ctx)
        if not ctx or hub.player.Character ~= ctx.character or ctx.humanoid.Health <= 0 or ctx.humanoidRootPart.Anchored or ctx.humanoidRootPart:HasTag("doing action") then return false end
        for _,name in ipairs(blocked) do if ctx.character:GetAttribute(name) then return false end end
        for _,name in ipairs(busy) do if ctx.script:GetAttribute(name) then return false end end
        if (ctx.character:GetAttribute("HookCount") or 0) >= 3 then return false end
        local ragdoll = ctx.character:FindFirstChild("RagdollTrigger") if ragdoll and ragdoll.Value then return false end
        if hub.player:GetAttribute("TofAimZoom") or (hub.assist and hub.assist.flashPart) then return false end
        -- Right mouse can be native camera-look while sprinting; it is not
        -- proof an item is aiming. Actual native item locks (Aiming,
        -- TofAimZoom, flashlight, override-look) already gate above.
        -- Rejecting every held RMB silently prevented a held-LMB drop.
        if ctx.character:GetAttribute("overridelookscript") then return false end
        return true
    end
    function self:armed()
        if not hub.active or not hub:roundActive() or not hub.cfg.assist.pallet or not hub:isFocused() or hub.cfg.menuVisible or S.Input:GetFocusedTextBox() then return false end
        if hub.inputBlocked or hub.actionOwner and hub.actionOwner.untilAt>os.clock() then return false end
        return self.held and S.Input:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
    end
    scope:connect(S.Input.InputBegan,function(input,processed)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            self.held = not processed and not hub.cfg.menuVisible
            if self.held then self.next = 0 self.press+=1 end
            record("armed-input",{held=self.held,processed=processed==true},false)
        end
    end)
    scope:connect(S.Input.InputEnded,function(input) if input.UserInputType == Enum.UserInputType.MouseButton1 then self.held = false end end)
    scope:connect(S.Input.WindowFocusReleased,function() self.held = false end)
    local function modelFor(point)
        local node = point and point.Parent
        if node and node.Name == "Intact" then node = node.Parent end
        return node and node:IsA("Model") and node or nil
    end
    local function upright(model)
        local state = model:GetAttribute("PalletState")
        return (state == nil or state == "Upright") and not model:GetAttribute("BreakthroughSmashed") and not model:GetAttribute("PursuitSmashed") and not model:HasTag("Blocked")
    end
    local function cues(character)
        local cue=Pallet.cue(character)
        return cue.attacking,cue.holding,cue.stunned,cue.id
    end
    function self:nearest(ctx,now)
        local best,bestDistance
        if not self.playerCache or now>=(self.nextPlayers or 0) then
            self.playerCache=S.Players:GetPlayers() self.nextPlayers=now+.2
        end
        for _,player in ipairs(self.playerCache) do
            if player.Parent and player ~= hub.player and Rules.role(player) == "killer" and not player:GetAttribute("IsDead") then
                local character = player.Character local root = character and character:FindFirstChild("HumanoidRootPart")
                local hum = character and character:FindFirstChildOfClass("Humanoid")
                if root and hum and hum.Health > 0 then
                    local distance = (root.Position-ctx.humanoidRootPart.Position).Magnitude
                    if distance <= 24 and (not bestDistance or distance < bestDistance) then best,bestDistance = {character = character,root = root,humanoid = hum},distance end
                end
            end
        end
        if not best then return nil end
        local state=Pallet.motion(self.history[best.character],best.root.Position,best.root.AssemblyLinearVelocity,now)
        if not state then return nil end
        best.velocity,best.reversed,best.confidence=state.velocity,state.reversed==true,state.confidence
        best.history,best.steadyFor,best.distance=state.history,state.steadyFor,bestDistance
        best.motionSource,best.motionSamples=state.source,state.samples
        if self.historyCharacter and self.historyCharacter~=best.character then self.history[self.historyCharacter]=nil end
        self.historyCharacter=best.character self.history[best.character]=state
        best.attackCue=Pallet.cue(best.character)
        best.attacking,best.holding,best.stunned,best.cue=best.attackCue.attacking,best.attackCue.holding,best.attackCue.stunned,best.attackCue.id
        return best
    end
    function self:clearPaths(ctx,point,enemy,model,box)
        if math.abs((point.Position.Y+1.4)-ctx.humanoidRootPart.Position.Y)>3.5 then return false,"drop-side-height" end
        self.pathParams=self.pathParams or RaycastParams.new()
        local params=self.pathParams
        params.FilterType,params.IgnoreWater=Enum.RaycastFilterType.Exclude,true
        params.RespectCanCollide=true
        params.FilterDescendantsInstances={ctx.character,enemy.character,model}
        local own=ctx.humanoidRootPart.Position
        local target=Vector3.new(point.Position.X,own.Y,point.Position.Z)
        local delta=target-own
        if delta.Magnitude>.05 and S.Workspace:Raycast(own,delta,params) then return false,"blocked-player-approach" end
        local enemyTarget=Vector3.new(box.Position.X,enemy.root.Position.Y,box.Position.Z)
        delta=enemyTarget-enemy.root.Position
        if delta.Magnitude>.05 and S.Workspace:Raycast(enemy.root.Position,delta,params) then return false,"blocked-killer-approach" end
        return true
    end
    function self:estimate(ctx,point,enemy,now)
        local model = modelFor(point)
        if not model or not upright(model) or (self.cooldown[model] or 0) > now then return nil end
        local rejected=self.rejections[model]
        if rejected and rejected.press==self.press then
            if rejected.failures>=2 then return nil end
            if rejected.reason=="native-action-did-not-start" then
                if now-rejected.at<.35 then return nil end
            else
                -- A server refusal may recover after moving to a valid side or
                -- back into ordinary reach. Time alone never repeats it, and
                -- one press permits at most one corrected-geometry retry.
                local radius=self.config and self.config.TRAVERSAL_DETECTION_RADIUS or 5
                local corrected=point~=rejected.point or rejected.position
                    and flat(ctx.humanoidRootPart.Position-rejected.position).Magnitude>=.75
                if not corrected or (point.Position-ctx.humanoidRootPart.Position).Magnitude>radius then return nil end
            end
        end
        local box = model:FindFirstChild("hitbox")
        if not box or not box:IsA("BasePart") or box.Size.X > 24 or box.Size.Z > 24 or box.Size.Y > 18 then return nil end
        local localPosition = box.CFrame:PointToObjectSpace(enemy.root.Position)
        local localVelocity = box.CFrame:VectorToObjectSpace(enemy.velocity)
        local hx,hz = math.max(.5,box.Size.X*.5-.25),math.max(.5,box.Size.Z*.5-.25)
        local inside = math.abs(localPosition.X)<=hx and math.abs(localPosition.Z)<=hz
        if self.insideModel ~= model or self.insideEnemy ~= enemy.character or not inside then self.insideAt = now end
        self.insideModel,self.insideEnemy = model,enemy.character
        local target = (point.CFrame*CFrame.new(.05,1.4,.4)).Position
        local approach = flat(ctx.humanoidRootPart.Position-target).Magnitude
        local speed = math.clamp(ctx.humanoid.WalkSpeed,1,40)
        -- Match SurvivorAnimationsController:_onPalletDrop: its windup uses
        -- run/walk base * native boost, rather than the smoothed/turn-capped
        -- Humanoid.WalkSpeed which can still be catching up at the request.
        local controller = hub.assist and hub.assist.controller
        if controller and controller.character == ctx.character and type(controller._getSpeedBoost)=="function" then
            local base = ctx.character:GetAttribute("Sprinting") and controller.runSpeed or controller.normalWalkSpeed
            local ok,boost = pcall(controller._getSpeedBoost,controller)
            if ok and finite(base) and finite(boost) and base>0 and boost>0 then speed = math.clamp(base*boost,1,40) end
        end
        local config = self.config or {}
        -- Keep the estimate tied to native windup + ping. Observed stun latency
        -- also includes when the killer enters, so sparse outcome samples are
        -- diagnostics, not a reliable learned transport/arming delay.
        local delay = math.max(approach/speed-math.max(config.PALLET_DROP_LEAD or .15,(config.PALLET_DROP_START_RADIUS or 2)/speed),0)
            +(config.PALLET_STUN_ARM or .1)+self.ping+.035
        local toOwn = flat(ctx.humanoidRootPart.Position-enemy.root.Position)
        local facing = toOwn.Magnitude > .01 and flat(enemy.root.CFrame.LookVector):Dot(toOwn.Unit) > .25
        local ownVelocity = vector(ctx.humanoidRootPart.AssemblyLinearVelocity) and flat(ctx.humanoidRootPart.AssemblyLinearVelocity) or Vector3.new()
        if ownVelocity.Magnitude>65 then ownVelocity=Vector3.new() end
        local closing = toOwn.Magnitude > .01 and (enemy.velocity-ownVelocity):Dot(toOwn.Unit) or 0
        -- Attack contact timing is explicitly an estimate; no invented per-killer
        -- windup constants or assumption of access to the killer's private input.
        local hitTime = enemy.attacking and facing and math.max(0,(enemy.distance-5.5)/math.max(closing,1)) or nil
        local state = {available = true,x = localPosition.X,z = localPosition.Z,vx = localVelocity.X,vz = localVelocity.Z,hx = hx,hz = hz,
            height = math.abs(enemy.root.Position.Y-ctx.humanoidRootPart.Position.Y),maxHeight = 3.5,delay = delay,
            confidence = enemy.confidence,reversed = enemy.reversed,history = enemy.history,steadyFor=enemy.steadyFor,speed = enemy.velocity.Magnitude,
            ownVelocity = ownVelocity,relativeClosing = closing,windupSpeed = speed,holding = enemy.holding,
            insideFor = now-(self.insideAt or now),attacking = enemy.attacking,facing = facing,distance = enemy.distance,hitTime = hitTime,
            pointDistance = (point.Position-ctx.humanoidRootPart.Position).Magnitude,
            motionSource=enemy.motionSource,motionSamples=enemy.motionSamples,
            ping=self.ping,highPing=self.ping>=.17}
        local drop,reason,window = Pallet.decide(state)
        if drop then
            local clear,blockedReason=self:clearPaths(ctx,point,enemy,model,box)
            if not clear then drop,reason=false,blockedReason state.obstructed=true end
        end
        return {drop = drop,reason = reason,window = window,state = state,model = model,point = point,enemy = enemy,geometry = "client-hitbox-estimate",cue = enemy.cue}
    end
    function self:observe(now)
        local attempt = self.pending if not attempt then return end
        if hub.player.Character ~= attempt.character then self:finishAttempt("character-changed") return end
        if not attempt.model.Parent then self:finishAttempt("target-removed") return end
        local controller=hub.assist and hub.assist.controller
        if attempt.started and attempt.script and not attempt.script:GetAttribute("isDroppingPallet")
            and not (controller and controller.character==attempt.character and controller.isDroppingPallet)
            and not (attempt.root and attempt.root:HasTag("doing action")) then
            if hub.actionOwner==attempt.owner then
                hub.actionOwner=nil record("native-action-ended",{id=attempt.id,elapsed=now-attempt.at},false)
            end
        end
        local health = attempt.humanoid.Health
        if health < attempt.health then
            attempt.damage,attempt.damageAt=true,attempt.damageAt or now
            record("damage",{id=attempt.id,health=health,delta=health-attempt.health,elapsed=now-attempt.at},true)
            attempt.health=health
        end
        local state = attempt.model:GetAttribute("PalletState")
        if state == "Dropped" and not attempt.dropped then
            attempt.dropped,attempt.droppedAt = true,now self.stats.accepted += 1
            record("confirmed-drop",{id = attempt.id,elapsed = now-attempt.at,state = state},true)
        end
        local _,_,stunned = cues(attempt.enemy.character)
        if stunned and not attempt.stun then
            attempt.stun,attempt.stunAt=true,now
            record("observed-stun",{id=attempt.id,elapsed=now-attempt.at,attribution="target-state-transition"},true)
        end
        if now-attempt.at > 1.5+attempt.delay or state == "Broken" then self:finishAttempt("observation-complete") end
    end
    function self:finishAttempt(reason)
        local a = self.pending if not a then return end self.pending = nil
        if a.owner and hub.actionOwner==a.owner then hub.actionOwner=nil end
        if not a.dropped and (reason=="rejected" or reason=="native-action-did-not-start" or reason=="observation-complete") then
            local previous=self.rejections[a.model]
            local failures=previous and previous.press==a.press and previous.failures or 0
            self.rejections[a.model]={at=os.clock(),press=a.press,failures=failures+1,reason=reason,point=a.point,position=a.positionAtRequest}
            if reason=="native-action-did-not-start" then self.cooldown[a.model]=os.clock()+.35 end
        elseif a.dropped then self.rejections[a.model]=nil end
        local outcome = a.dropped and (a.stun and (a.damage and "stun-with-damage" or a.recentDamage and "stun-after-recent-damage" or "stun-no-damage-observed") or "drop-stun-unconfirmed") or "drop-unconfirmed"
        if a.stun and a.dropped then self.stats.stuns += 1 if a.damage then self.stats.trades += 1 end end
        local function sample(kind,value)
            if not value then return end
            local list=self.latencies[kind] list[#list+1]=value
            if #list>64 then table.remove(list,1) end
        end
        sample("drop",a.droppedAt and a.droppedAt-a.at)
        sample("stun",a.stunAt and a.stunAt-a.at)
        sample("reaction",a.recognizedAt and a.at-a.recognizedAt)
        self.stats.latency={drop=Pallet.latencySummary(self.latencies.drop),stun=Pallet.latencySummary(self.latencies.stun),reaction=Pallet.latencySummary(self.latencies.reaction)}
        record("outcome",{id = a.id,reason = reason,outcome = outcome,acceptedAnimation = a.animationAck,dropped = a.dropped,stun = a.stun,
            damage = a.damage,healthAtRequest=a.healthAtRequest,recentDamage=a.recentDamage,
            requestToDrop=a.droppedAt and a.droppedAt-a.at,requestToStun=a.stunAt and a.stunAt-a.at,
            requestToDamage=a.damageAt and a.damageAt-a.at,recognitionToRequest=a.recognizedAt and a.at-a.recognizedAt,
            stunAttribution="observed-transition-not-exclusive-causality",latency=self.stats.latency},true)
    end
    function self:refreshRemotes()
        local root = S.Replicated:FindFirstChild("Remotes") local folder = root and root:FindFirstChild("Pallet")
        for _,name in ipairs({"PalletDropEvent","PalletDropAnim"}) do
            local remote = folder and folder:FindFirstChild(name) local old = self.remoteScopes[name]
            if old and old.remote ~= remote then old.scope:destroy() self.remoteScopes[name] = nil end
            if remote and remote:IsA("RemoteEvent") and not self.remoteScopes[name] then
                local observer = scope:child() self.remoteScopes[name] = {remote = remote,scope = observer}
                observer:connect(remote.OnClientEvent,function(...)
                    local args = table.pack(...) local a = self.pending if not a then return end
                    if not a.id and a.script then
                        local id=a.script:GetAttribute("PalletDropRequestId")
                        if id and id~=a.previousRequestId then a.id=id end
                    end
                    if name == "PalletDropEvent" then
                        if a.id and args[1] == a.id and (args[2] == nil or args[2] == a.character) then
                            if a.extraReach then self.extensionRejected[a.model] = true end
                            self.stats.rejected += 1
                            record("rejected",{id=a.id,reason="native-PalletDropEvent",
                                elapsed=os.clock()-a.at,extraReach=a.extraReach,
                                distanceAtRequest=a.distanceAtRequest},true)
                            self.cooldown[a.model] = os.clock()+1 self:finishAttempt("rejected")
                        end
                    elseif a.id and args[3] == a.id and (args[4] == nil or args[4] == a.character) then a.animationAck = true record("animation-ack",{id = a.id},true) end
                end)
            end
        end
    end
    function self:step(now)
        if now < self.next then return end self.next = now+1/30
        self:observe(now)
        if not self:armed() or self.pending then
            hub:cover("pallet",self.pending and "pending" or hub.cfg.assist.pallet and "not-armed" or "disabled")
            -- Keep cheap nearby motion history warm before the button press.
            -- No proximity/action path or input is invoked in this branch.
            if not self.pending and hub.cfg.assist.pallet and hub:roundActive() and hub:isFocused()
                and not hub.cfg.menuVisible and not hub.inputBlocked and now >= (self.nextWarm or 0) then
                self.nextWarm=now+.1
                local character=hub.assist and hub.assist.validCharacter()
                local root=character and character:FindFirstChild("HumanoidRootPart")
                if root then self:nearest({humanoidRootPart=root},now) end
            end
            return
        end
        local character = hub.assist and hub.assist.validCharacter()
        local ctx = character and self:context(character)
        if not self:available(ctx) then hub:cover("pallet","blocked",{context=ctx~=nil,reason="native-action-or-item-state"}) return end
        if now >= self.nextPing then
            -- One lightweight ping sample every 400ms during an armed
            -- encounter. A rise changes the budget immediately; falling
            -- estimates recover without introducing unknown killer ping.
            self.nextPing = now+.40
            local ok,ping = pcall(hub.player.GetNetworkPing,hub.player)
            if ok and finite(ping) and ping>=0 then
                local raw=math.clamp(ping,.015,.45)
                local shift=math.abs(raw-(self.rawPing or raw))
                self.pingJitter=math.clamp((self.pingJitter or 0)*.72+shift*.28,0,.10)
                self.rawPing=raw
                self.ping=Pallet.effectivePing(raw,self.pingJitter) or self.ping
            end
        end
        local enemy = self:nearest(ctx,now) if not enemy or enemy.stunned then hub:cover("pallet","no-eligible-killer") return end
        if enemy.distance<=15 then self.next=now+1/60 end
        -- Refresh the native drop side each nearby frame: at lunge speed an
        -- 80-ms cached point can already be a full two studs out of date.
        local urgent = enemy.distance <= 12
        if now >= self.nextCandidate or not self.candidate or not self.candidate.Parent
            or (urgent and now >= (self.nextNearCandidate or 0)) then
            self.nextCandidate = now+.05
            self.nextNearCandidate = now+1/60
            self.candidate = ctx.proximity:findBestPalletDropPoint()
        end
        local point = self.candidate if not point or not point:IsDescendantOf(S.Workspace) then hub:cover("pallet","no-native-drop-side") return end
        local decision = self:estimate(ctx,point,enemy,now) if not decision then return end
        if enemy.attacking and decision.state.facing or decision.drop then
            if not self.threat or self.threat.model~=decision.model or self.threat.enemy~=enemy.character then
                self.threat={model=decision.model,enemy=enemy.character,at=now}
            end
        else self.threat=nil end
        self.lastDecision={at=now,reason=decision.reason,armed=self.held,distance=enemy.distance,
            confidence=decision.state.confidence,delay=decision.state.delay}
        hub:cover("pallet",decision.drop and "opportunity" or "waiting",{reason=decision.reason})
        if decision.reason ~= self.lastReason or now >= (self.nextDecisionLog or 0) then
            self.lastReason,self.nextDecisionLog = decision.reason,now+.5
            record("decision",{reason = decision.reason,state = decision.state,pallet = decision.model,point = point,cue = decision.cue,geometry = decision.geometry},decision.drop)
        end
        if not decision.drop then return end
        -- Re-evaluate native availability and side immediately before the one request.
        local fresh = ctx.proximity:findBestPalletDropPoint(nil,point)
        if fresh ~= point or not self:armed() or not self:available(ctx) or not upright(decision.model) then self.candidate = nil return end
        local box=decision.model:FindFirstChild("hitbox")
        if not box or not self:clearPaths(ctx,point,enemy,decision.model,box) then self.candidate=nil return end
        self.cooldown[decision.model] = now+2
        local a = {at = now,character = character,model = decision.model,point=point,enemy = enemy,humanoid = ctx.humanoid,health = ctx.humanoid.Health,delay = decision.state.delay,extraReach = ctx.extraReach,
            script=ctx.script,root=ctx.humanoidRootPart,positionAtRequest=ctx.humanoidRootPart.Position,press=self.press,
            previousRequestId=ctx.script:GetAttribute("PalletDropRequestId")}
        a.healthAtRequest=a.health
        a.recognizedAt=self.threat and self.threat.at or now
        a.distanceAtRequest=(point.Position-ctx.humanoidRootPart.Position).Magnitude
        local damage=hub.evidence and hub.evidence.lastDamage
        if damage and damage.character==character and now-damage.at<.6 then
            a.recentDamage={secondsBeforeRequest=now-damage.at,amount=damage.amount}
        end
        self.pending = a
        a.owner={kind="pallet",untilAt=now+2} hub.actionOwner=a.owner
        record("action-start",{point=point,reason=decision.reason},true)
        local ok,err = xpcall(function() self.actions.startPalletDrop(ctx,point) end,function(e) return tostring(e).."\n"..debug.traceback() end)
        local requestId=ctx.script:GetAttribute("PalletDropRequestId")
        a.id=a.id or (requestId~=a.previousRequestId and requestId or nil)
        if not a.id or a.id==a.previousRequestId then
            record("request-error",{error = tostring(err),id = a.id,stage="native-action"},true)
            if self.pending==a then self:finishAttempt("native-action-did-not-start") end return
        end
        -- Once the native method created a fresh request ID it may already have
        -- sent the request even if a later local animation call failed. Observe
        -- that attempt instead of issuing a duplicate to compensate for error.
        a.started=true
        if not ok then record("request-error",{error=tostring(err),id=a.id,stage="after-native-request"},true) end
        self.stats.requests += 1 record("request",{id = a.id,point = point,reason = decision.reason,delay = a.delay,ping = self.ping,rawPing=self.rawPing,pingJitter=self.pingJitter,extraReach = a.extraReach,
            healthAtRequest=a.healthAtRequest,recentDamage=a.recentDamage,distanceToPoint = (point.Position-ctx.humanoidRootPart.Position).Magnitude,
            killerDistance=enemy.distance,killerSpeed=enemy.velocity.Magnitude,
            killerAttacking=enemy.attacking,relativeClosing=decision.state.relativeClosing,
            estimatedHitTime=decision.state.hitTime},true)
    end
    scope:connect(hub.player.CharacterRemoving,function() self:finishAttempt("character-removing") self.ctx,self.candidate,self.held,self.threat = nil,nil,false,nil table.clear(self.history) end)
    scope:add(function() self:finishAttempt("unload") end)
    self:refreshRemotes()
    return self
end
return Pallet

end)()

local Evidence = (function()
-- Runtime evidence uses game state and primitive UI caches, never protected GUI.
local Evidence={}
-- Narrow post-shield release guard. This never writes WalkSpeed directly:
-- the original survivor controller decides its native desired speed.
function Evidence.canRepairPostShield(state)
    local earliest=type(state)=="table" and state.stopReason=="wall" and .85 or 1.15
    if type(state)~="table" or state.serverStopped~=true
        or type(state.stopAge)~="number" or state.stopAge<earliest or state.stopAge>8
        or state.nativeConstraint or state.nativeSlow or state.locked
        or state.crouching or not state.moving or state.actionBusy
        or type(state.walkSpeed)~="number" or state.walkSpeed<0
        or state.walkSpeed>=4.5 or type(state.physicalSpeed)~="number"
        or state.physicalSpeed>=3.5 then return false end
    return true
end
local actionNames={"isVaulting","isSliding","isDroppingPallet","isRepairing","isHealing","isUnhooking","isExiting"}
local lockNames={"Rooted","MovementLocked","IsBeingHealed","IsCarried","IsHooked","Trapped","Ragdolled","Immobile","Aiming","PaceCap","PullPace","Sprinting"}
function Evidence.mount(hub)
    local S,scope=hub.S,hub.scope:child()
    local self={next=0,phase=nil,match=0,flashCandidates={},observers=setmetatable({},{__mode="k"}),lastSlow=nil}
    function self:gate()
        -- The UI publishes visibility into config as a plain boolean. Native
        -- callbacks cannot read a protected ScreenGui even when hidden.
        local ok,blocked=pcall(function()
            return (S.Gui and S.Gui.MenuIsOpen==true) or S.Input:GetFocusedTextBox()~=nil
                or (hub.cursor and hub.cursor.nativeMenu and hub.cursor.nativeMenu()==true)
        end)
        local wasBlocked=hub.inputBlocked
        hub.inputBlocked=not ok or blocked==true
        if hub.inputBlocked and not wasBlocked and hub.inputs then hub.inputs:releaseAll("native-ui") end
        if not ok then hub:report("input-state",blocked) end
    end
    local renderName="VexedVD_InputState"
    S.Run:BindToRenderStep(renderName,Enum.RenderPriority.Camera.Value-3,function() self:gate() end)
    scope:add(function() S.Run:UnbindFromRenderStep(renderName) end)
    local function flashlightPart(object)
        return object:IsA("BasePart") and type(object:GetAttribute("remaining"))=="number"
            and (object:HasTag("FocusBeam") or object.Name:lower():find("flashlight",1,true)~=nil)
    end
    function self:attach(character)
        if self.charScope then self.charScope:destroy() end
        self.charScope=scope:child() self.character=character self.flashCandidates={} self.previous=nil self.stall=nil self.lastDamage=nil self.lastSlow=nil self.fallTop=nil self.snapshot=nil
        if hub.assist.flashPart and (not character or not hub.assist.flashPart:IsDescendantOf(character)) then
            hub.assist.flashPart=nil
        end
        if not character then return end
        local function inspect(object)
            if flashlightPart(object) then self.flashCandidates[object]=true end
        end
        for _,object in ipairs(character:GetDescendants()) do inspect(object) end
        self.charScope:connect(character.DescendantAdded,inspect)
        self.charScope:connect(character.DescendantRemoving,function(object)
            self.flashCandidates[object]=nil
            if hub.assist.flashPart==object then hub.assist.flashPart=nil end
        end)
        local humanoid,context,healthScope,contextScope
        local function bindChild(object)
            if object:IsA("Humanoid") and (not humanoid or humanoid.Parent~=character) then
                if healthScope then healthScope:destroy() end
                humanoid=object healthScope=self.charScope:child()
                local health=object.Health
                healthScope:connect(object:GetPropertyChangedSignal("Health"),function()
                if object~=humanoid or object.Parent~=character then return end
                local current=object.Health
                if current<health then
                    self.lastDamage={at=os.clock(),amount=health-current,character=character}
                    local last=hub.pallet and hub.pallet.lastDecision
                    local age=last and os.clock()-last.at
                    local context=age and age<=1 and {reason=last.reason,secondsAgo=age,armed=last.armed,
                        distance=last.distance,confidence=last.confidence,delay=last.delay} or nil
                    hub:record("movement.damage-observed",{previous=health,health=current,amount=health-current,
                        pendingPallet=hub.pallet and hub.pallet.pending~=nil,
                        pendingParry=hub.parry and hub.parry.pending~=nil,
                        palletDecision=context,
                        parryToolEquipped=hub.parry and hub.parry.tool~=nil},true)
                end
                health=current
                end)
            end
            if object.Name=="CheckInterractable" and (not context or context.Parent~=character) then
                if contextScope then contextScope:destroy() end
                context=object contextScope=self.charScope:child()
                contextScope:connect(object.AttributeChanged,function(name)
                    if object~=context or object.Parent~=character then return end
                    if table.find(actionNames,name) or name=="VaultTier" or name=="VaultReason" then
                        hub:record("action.state",{name=name,value=object:GetAttribute(name)},true)
                    end
                end)
            end
        end
        -- CharacterAdded can precede both instances. Subscribe before inspecting
        -- existing children so delayed replication cannot lose the whole life.
        self.charScope:connect(character.ChildAdded,bindChild)
        for _,object in ipairs(character:GetChildren()) do bindChild(object) end
        self.charScope:connect(character.AttributeChanged,function(name)
            if table.find(lockNames,name) or name=="speedboost" or name=="ParryLands" then
                hub:record("movement.flag",{name=name,value=character:GetAttribute(name)},true)
            end
        end)
    end
    function self:observeSlows()
        local root=S.Replicated:FindFirstChild("Remotes") local mechanics=root and root:FindFirstChild("Mechanics")
        for _,name in ipairs({"Slow","Slowserver"}) do
            local object=mechanics and mechanics:FindFirstChild(name)
            if object and not self.observers[object] then
                local event=object:IsA("BindableEvent") and object.Event or object:IsA("RemoteEvent") and object.OnClientEvent
                if event then
                    self.observers[object]=true
                    scope:connect(event,function(speed,duration,tail)
                        self.lastSlow={source=name,speed=speed,duration=duration,tail=tail,at=os.clock()}
                        hub:record("movement.slow-observed",self.lastSlow,true)
                    end)
                end
            end
        end
    end
    function self:step(now)
        if now<self.next then return end self.next=now+.1
        local active=hub:roundActive()
        if active~=self.phase then
            self.phase=active if active then self.match+=1 end
            hub:record(active and "match.start" or "match.waiting",{match=self.match,coverage=hub.coverage},true)
            if not hub.recorder.closed then hub.recorder:flush(active and "match-start" or "match-boundary") end
        end
        if hub.player.Character~=self.character then self:attach(hub.player.Character) end
        if hub.assist.flashPart and (not self.character or not hub.assist.flashPart:IsDescendantOf(self.character)) then
            hub.assist.flashPart=nil
        end
        for part in pairs(self.flashCandidates) do
            if not self.character or not part:IsDescendantOf(self.character) then
                self.flashCandidates[part]=nil
                if hub.assist.flashPart==part then hub.assist.flashPart=nil end
            else
                local light=part:FindFirstChildWhichIsA("SpotLight",true)
                if light then
                    local on=light.Enabled==true and (part:GetAttribute("remaining") or 0)>0
                    if on then hub.assist.flashPart=part elseif hub.assist.flashPart==part then hub.assist.flashPart=nil end
                    hub:cover("flashlight",on and "active-observed" or "equipped-idle",{part=part,fuel=part:GetAttribute("remaining"),route="native-light"})
                end
            end
        end
        if not active then self.snapshot=nil self.previous=nil self.stall=nil self.fallTop=nil return end
        local character=self.character local root=character and character:FindFirstChild("HumanoidRootPart")
        local hum=character and character:FindFirstChildOfClass("Humanoid")
        if not root or not hum then return end
        local context=character:FindFirstChild("CheckInterractable")
        local flags,busy={},false
        for _,name in ipairs(actionNames) do local value=context and context:GetAttribute(name) flags[name]=value if value then busy=true end end
        for _,name in ipairs(lockNames) do local value=character:GetAttribute(name) flags[name]=value end
        local state={position=root.Position,velocity=root.AssemblyLinearVelocity,move=hum.MoveDirection,walkSpeed=hum.WalkSpeed,
            health=hum.Health,anchored=root.Anchored,autoRotate=hum.AutoRotate,grounded=hum.FloorMaterial~=Enum.Material.Air,
            flags=flags,boost=character:GetAttribute("speedboost"),slow=self.lastSlow,action=hub.actionOwner}
        self.snapshot=state
        local controller=hub.assist.controller
        if controller then state.controller={target=controller.targetBaseWalkSpeed,smoothed=controller.smoothedBaseWalkSpeed,
            cantUpdate=controller.cantupdatespeed,turnFactor=controller.currentTurnSlowFactor,fallSlow=controller.isSlowedFromFall,
            vaulting=controller.isVaulting,hitAnimation=controller.isHitAnimating} end
        local moving=hum.MoveDirection.Magnitude>.1
        local speed=Vector3.new(state.velocity.X,0,state.velocity.Z).Magnitude
        local restricted=state.anchored or flags.IsHooked or flags.IsCarried or flags.Rooted or flags.Ragdolled or flags.MovementLocked or flags.IsBeingHealed
        local rush=hub.shieldCharge and hub.shieldCharge.rush
        local stopAge=rush and rush.serverStopped and rush.ended and rush.endAt and now-rush.endAt or nil
        local latestSlow=self.lastSlow
        local slowAge=latestSlow and now-latestSlow.at
        local delay=latestSlow and math.max(2,
            (type(latestSlow.duration)=="number" and latestSlow.duration or 0)
            +(type(latestSlow.tail)=="number" and latestSlow.tail or 0)+.75) or 0
        local nativeSlow=slowAge and slowAge>=0 and slowAge<delay
        local constraint=root:FindFirstChild("RushVelocity")
        local postShield=Evidence.canRepairPostShield({
            serverStopped=stopAge~=nil,stopAge=stopAge,
            stopReason=rush and rush.endReason,
            nativeConstraint=constraint~=nil,nativeSlow=nativeSlow,
            locked=restricted or flags.Trapped or flags.Immobile
                or flags.PaceCap~=nil or root:HasTag("doing action")
                or hub.actionOwner and hub.actionOwner.untilAt>now,
            crouching=controller and (controller.isCrouching or controller.isCrouched)
                or context and context:GetAttribute("isCrouching"),
            moving=hum.MoveDirection.Magnitude>.35,actionBusy=busy,
            walkSpeed=hum.WalkSpeed,physicalSpeed=speed})
        local stopped=moving and speed<.3 and not busy and not restricted
            and hum.Health>50 and not hub.cfg.menuVisible
        local slowAfterShield=postShield and not hub.cfg.menuVisible and hum.Health>0
        if stopped or slowAfterShield then
            self.stall=self.stall or {at=now,logged=false}
            if not self.stall.logged and now-self.stall.at>=.15 then
                self.stall.logged=true hub:record("movement.stall",{duration=now-self.stall.at,state=state},true)
            end
            -- Resume only a stranded native target when the native controller
            -- reports no lock. Do not override slows, actions or movement flags.
            local c=controller
            local shieldBusy=(hub.shieldSteer and hub.shieldSteer.active==true)
                or constraint~=nil
                or (rush and rush.ackAt~=nil and not rush.ended)
            local locked=shieldBusy or flags.Rooted or flags.MovementLocked or flags.IsBeingHealed or flags.IsCarried or flags.IsHooked
                or flags.Trapped or flags.Ragdolled or flags.Immobile or root.Anchored or root:HasTag("doing action")
                or type(flags.PaceCap)=="number" and flags.PaceCap<=.1
            local wallRecovery=slowAfterShield and rush and rush.endReason=="wall"
            local waitForStall=wallRecovery and .40 or .60
            if c and now-self.stall.at>waitForStall and now>=(self.nextRecovery or 0)
                and (hum.WalkSpeed<.1 or slowAfterShield)
                and not locked and not nativeSlow
                and not c.cantupdatespeed and not c.isVaulting and not c.isSlideingPallet
                and not c.isDroppingPallet and not c.isHitAnimating and not c.isEmoting
                and not c.isCrouching and not c.isCrouched
                and type(c._movementLocked)=="function"
                and type(c._getDesiredBaseSpeed)=="function"
                and type(c._setWalkSpeedSmooth)=="function"
                and (not slowAfterShield or not rush.speedRepairAttempted) then
                self.nextRecovery=now+2
                if c:_movementLocked()==false then
                    local desired=c:_getDesiredBaseSpeed()
                    if type(desired)=="number" and desired>7 and desired<60 then
                        if slowAfterShield then rush.speedRepairAttempted=true end
                        c:_setWalkSpeedSmooth(desired)
                        hub:record("movement.native-recovery",{
                            desired=desired,state=state,
                            mode=slowAfterShield and "postserver-shield-slow" or "stranded-native-zero",
                            stopReason=rush and rush.endReason,
                            serverStunNotInferred=true},true)
                    end
                end
            end
        elseif self.stall then
            if self.stall.logged then hub:record("movement.stall-ended",{duration=now-self.stall.at,state=state},true) end
            self.stall=nil
        end
        if self.previous and now-self.previous.at<1 then
            local delta=(root.Position-self.previous.position).Magnitude
            if delta>math.max(8,hum.WalkSpeed*(now-self.previous.at)*2.5) and not busy then
                hub:record("movement.abrupt-displacement",{distance=delta,elapsed=now-self.previous.at,state=state},true)
            end
            if state.grounded and not self.previous.grounded and self.fallTop then
                local distance=self.fallTop-root.Position.Y
                if distance>=3 then hub:record("fall.landing-observed",{distance=distance,state=state},true) end
                self.fallTop=nil
            end
        end
        if not state.grounded then self.fallTop=math.max(self.fallTop or root.Position.Y,root.Position.Y) end
        self.previous={at=now,position=root.Position,grounded=state.grounded}
        hub:cover("haste",hub.cfg.assist.haste and "movement-observed" or "disabled",{walkSpeed=hum.WalkSpeed,velocity=speed,boost=state.boost})
        if now>=(self.nextSummary or 0) then
            self.nextSummary=now+15
            hub:record("coverage.summary",{coverage=hub.coverage,errors=hub.errors,capabilities=hub.assist.capabilities},false)
        end
    end
    self:attach(hub.player.Character)
    self:observeSlows() self:gate()
    return self
end
return Evidence

end)()

local Parry = (function()
-- Item-aware defensive helper. Uses observed attack playback, relative motion and local RTT only.
-- rc50: broad live cue recognition, impact-window timing and fast recovery.
local Parry={}
local function finite(n) return type(n)=="number" and n==n and math.abs(n)<math.huge end
local function flat(v) return Vector3.new(v.X,0,v.Z) end
local function vector(v) return typeof(v)=="Vector3" and finite(v.X) and finite(v.Y) and finite(v.Z) end
local function normalize(value)
    return type(value)=="string" and value:lower():gsub("[^%w]","") or ""
end
local attackIds={["101636125032002"]=true,["77081789642514"]=true,["100014992013740"]=true,["136820376940910"]=true}
local attackWords={"basicattack","lightattack","heavyattack","primaryattack","weaponattack","attack","swing","lunge","slash","stab",
    "strike","melee","thrust","cleave","smash","chop","swipe","bite","claw","punch","m1"}
local nonAttackWords={"idle","walk","run","sprint","jog","jump","fall","land","vault","climb","crouch","carry","pickup","grab",
    "hook","stun","recover","intro","spawn","equip","unequip","emote","taunt","inspect","break","destroy","repair","heal"}
local function containsAny(name,words)
    for _,word in ipairs(words) do if name:find(word,1,true) then return true end end
    return false
end
local function actionPriority(track)
    local ok,name=pcall(function() return track.Priority and track.Priority.Name end)
    if ok and type(name)=="string" and name:lower():find("action",1,true) then return true end
    local vok,value=pcall(function() return track.Priority and track.Priority.Value end)
    return vok and finite(value) and value>=2
end
function Parry.classify(track)
    if not track then return nil end
    local animation=track.Animation
    local id=animation and type(animation.AnimationId)=="string" and animation.AnimationId:match("(%d+)$") or nil
    local name=normalize((animation and animation.Name or "").." "..(track.Name or ""))
    if id and attackIds[id] then return "known-id",1,id,name end
    if containsAny(name,attackWords) or name:match("^attack%d*$") or name:match("^basicattack%d*$") then
        return "named-attack",.92,id,name
    end
    if containsAny(name,nonAttackWords) then return nil end
    local length=finite(track.Length) and math.max(0,track.Length) or 0
    local durationOk=length==0 or length>=.12 and length<=3.2
    if track.Looped~=true and durationOk and actionPriority(track) then
        return "action-fallback",.62,id,name
    end
    return nil
end
function Parry.cooldown(value)
    return type(value)=="number" and value==value and value>=0 and value<=600 and value or nil
end
function Parry.cue(character,distance)
    local humanoid=character and character:FindFirstChildOfClass("Humanoid")
    local animator=humanoid and humanoid:FindFirstChildOfClass("Animator")
    local best={attacking=false,stunned=character and character:GetAttribute("IsStunned")==true or false}
    if not animator then return best end
    local ok,tracks=pcall(animator.GetPlayingAnimationTracks,animator)
    if not ok or type(tracks)~="table" then return best end
    local bestRank=-math.huge
    for _,track in ipairs(tracks) do
        local kind,confidence,id,name=Parry.classify(track)
        local speed=finite(track.Speed) and track.Speed or 1
        local weight=finite(track.WeightCurrent) and track.WeightCurrent or 1
        local nearbyFallback=kind~="action-fallback" or not finite(distance) or distance<=12
        if kind and nearbyFallback and track.IsPlaying~=false and speed>0 and weight>.05 then
            local time=finite(track.TimePosition) and math.max(0,track.TimePosition) or 0
            local age=time/math.max(speed,.1)
            local rank=confidence*10-math.min(age,2)*.08+math.min(weight,1)*.05
            if rank>bestRank then
                bestRank=rank
                best={attacking=true,stunned=best.stunned,id=id or name or kind,kind=kind,confidence=confidence,name=name,
                    track=track,animator=animator,time=time,speed=speed,weight=weight,
                    length=finite(track.Length) and math.max(0,track.Length) or 0,age=age}
            end
        end
    end
    return best
end
-- Pure threat gate so timing behavior can be regression-tested without a live client.
function Parry.decide(s)
    if type(s)~="table" or not s.attacking or s.stunned then return false,"no-active-attack" end
    for _,key in ipairs({"distance","height","facingDot","closing","attackAge"}) do
        if not finite(s[key]) then return false,"invalid-threat-data" end
    end
    if s.distance<0 or s.distance>28 or math.abs(s.height)>4.5 then return false,"outside-geometry" end
    local ping=finite(s.ping) and math.clamp(s.ping,.015,.45) or .06
    local jitter=finite(s.jitter) and math.clamp(s.jitter,0,.14) or 0
    local confidence=finite(s.confidence) and math.clamp(s.confidence,0,1) or .45
    local cueConfidence=finite(s.cueConfidence) and math.clamp(s.cueConfidence,0,1) or .8
    local fallback=s.kind=="action-fallback"
    local facingFloor=s.distance<=4.5 and -.35 or s.distance<=7.5 and -.05 or s.distance<=10 and .08 or .20
    if s.facingDot<facingFloor then return false,"attack-facing-away" end
    if s.closing< -7 and s.distance>9 then return false,"threat-separating" end
    local lead=math.clamp(.11+ping*1.55+jitter*2.0+(1-confidence)*.045+(1-cueConfidence)*.035,.18,.48)
    local baseReach=fallback and 7.35 or 8.4
    local gap=math.max(0,s.distance-baseReach)
    local impact=gap<=0 and 0 or (s.closing>.2 and gap/s.closing or math.huge)
    local progress=finite(s.attackProgress) and s.attackProgress or nil
    if progress and progress>.96 then return false,"attack-recovery-phase" end
    local maxAge=fallback and 1.05 or 1.45
    if not progress and s.attackAge>maxAge then return false,"attack-too-late" end
    local armAt=math.max(.018,(fallback and .055 or .035)-ping*.12)
    if s.attackAge<armAt and s.distance>4.25 and s.closing<10 then
        return false,"windup-not-armed",{lead=lead,impact=impact,gap=gap}
    end
    if gap>0 and impact>lead then return false,"impact-not-imminent",{lead=lead,impact=impact,gap=gap} end
    local projectedReach=baseReach+math.max(s.closing,0)*lead+(fallback and .4 or .8)
    if s.distance>projectedReach then return false,"outside-predicted-reach",{lead=lead,impact=impact,gap=gap,reach=projectedReach} end
    local urgency=(impact==math.huge and 1 or impact)*10+s.distance*.02+(1-cueConfidence)*.35
    return true,gap<=0 and "inside-melee-reach" or "predicted-impact",
        {lead=lead,impact=impact,gap=gap,reach=projectedReach,urgency=urgency,facingFloor=facingFloor,armAt=armAt}
end
function Parry.mount(hub)
    local S,scope=hub.S,hub.scope:child()
    local self={next=0,motion={history=setmetatable({},{__mode="k"})},controllers=setmetatable({},{__mode="k"}),
        attempts=setmetatable({},{__mode="k"}),actorScopes=setmetatable({},{__mode="k"}),cueSeen=setmetatable({},{__mode="k"}),
        stats={attempts=0,results=0,success=0,damage=0,cancelled=0,invalidCooldowns=0,predicted=0,fallbackCues=0},
        itemStates=setmetatable({},{__mode="k"}),ping=.06,rawPing=.06,pingJitter=0,nextPing=0,nextPlayers=0}
    local busy={"isVaulting","isSliding","isDroppingPallet","isRepairing","isHealing","isUnhooking","isExiting","vaultYield","interactYield"}
    local blockedStates={"Trapped","Rooted","Immobile","IsStunned","IsCarried","IsHooked","Dying","Aiming"}
    local function item()
        local character=hub.player.Character
        if not character then return nil end
        if self.tool and self.tool.Parent==character then return self.tool end
        for _,object in ipairs(character:GetChildren()) do
            local name=object.Name:lower():gsub("[%s_%-]","")
            if name=="parryingdagger" or object:FindFirstChild("parrying_dagger",true) then return object end
        end
    end
    local function capture(controller)
        if scope.alive and controller and controller.player==hub.player and controller.character==hub.player.Character and controller.tool then
            self.controllers[controller.tool]=controller
        end
    end
    function self:mountModule()
        if not scope.alive or not hub:roundActive() then return end
        local module=hub:module("Items.ParryingDagger.ParryClient")
        if not scope.alive or not module or self.module==module then return end
        if type(module.CanUse)~="function" or type(module.Parry)~="function" then return end
        self.module=module
        local originalCanUse,originalParry=module.CanUse,module.Parry
        self.nativeCanUse,self.nativeParry=originalCanUse,originalParry
        scope:patch(module,"CanUse",function(controller,...)
            capture(controller)
            return originalCanUse(controller,...)
        end)
        scope:patch(module,"Parry",function(controller,...)
            capture(controller)
            return originalParry(controller,...)
        end)
        self.capable=true hub:cover("parry","adapter-available")
    end
    function self:remotes()
        local root=S.Replicated:FindFirstChild("Remotes") local items=root and root:FindFirstChild("Items")
        local folder=items and items:FindFirstChild("Parrying Dagger")
        local remote=folder and folder:FindFirstChild("parryResult")
        if remote==self.boundRemote then return end
        if self.remoteScope then self.remoteScope:destroy() self.remoteScope=nil end
        self.boundRemote=nil
        if not remote or not remote:IsA("RemoteEvent") then return end
        local observer=scope:child() self.remoteScope,self.boundRemote=observer,remote
        observer:connect(remote.OnClientEvent,function(success,cooldown,permanent,reset,character)
            if character~=hub.player.Character or not item() then return end
            local now=os.clock()
            local duration=Parry.cooldown(cooldown)
            local pending=self.pending
            local correlated=pending~=nil and pending.character==character and pending.tool==self.tool
                and now-pending.at<=6 and reset~=true
            self.stats.results+=1
            if success==true and correlated then self.stats.success+=1 end
            if reset==true then
                self.locked=false self.nextReady=0 self.unknownUntil=0
            else
                self.locked=permanent==true
                if duration~=nil then
                    self.nextReady=now+duration self.unknownUntil=0
                elseif not self.locked then
                    self.stats.invalidCooldowns+=1
                    local controller=self.controllers[self.tool]
                    self.unknownUntil=now+(controller and 1.25 or 8)
                end
            end
            hub:record("parry.server-result",{success=success,cooldown=duration,validCooldown=duration~=nil,
                permanent=permanent,reset=reset,pending=correlated,unknownUntil=self.unknownUntil},true)
            if correlated then
                pending.result=success pending.resultAt=now
                self:finish("server-result")
            end
        end)
    end
    function self:finish(reason)
        local a=self.pending if not a then return end self.pending=nil
        local character=a.character local hum=a.humanoid
        local same=hub.player.Character==character
        local lands=same and (character:GetAttribute("ParryLands") or 0)>a.lands or false
        local damage=hum and hum.Health<a.health or false
        if damage then self.stats.damage+=1 end
        if a.track and not a.dispatched then self.attempts[a.track]=nil end
        if reason=="safety-cancelled" or reason=="native-start-cancelled" or reason=="native-readiness-changed" then self.stats.cancelled+=1 end
        hub:record("parry.outcome",{reason=reason,serverSuccess=a.result,lands=lands,damage=damage,
            damagePrevented="unverified-counterfactual",elapsed=os.clock()-a.at,
            target=a.target,impact=a.impact,lead=a.lead},true)
        if hub.inputs then hub.inputs:releaseOwner("parry") end
        if a.owner and hub.actionOwner==a.owner then hub.actionOwner=nil end
    end
    function self:inputSafe(character,tool)
        return scope.alive and hub.active and hub.player.Character==character and self.tool==tool
            and hub:roundActive() and hub.cfg.assist.parry and not hub.cfg.menuVisible and not hub.inputBlocked
            and not S.Input:GetFocusedTextBox() and hub:isFocused()
    end
    function self:watchAnimator(animator)
        if not animator or self.actorScopes[animator] then return end
        local observer=scope:child() self.actorScopes[animator]=observer
        observer:connect(animator.AnimationPlayed,function(track)
            self.attempts[track]=nil self.cueSeen[track]=nil
        end)
    end
    function self:samplePing(now)
        if now<(self.nextPing or 0) then return end
        self.nextPing=now+.35
        local ok,ping=pcall(hub.player.GetNetworkPing,hub.player)
        if ok and finite(ping) and ping>=0 then
            local raw=math.clamp(ping,.015,.45)
            local shift=math.abs(raw-(self.rawPing or raw))
            self.pingJitter=math.clamp((self.pingJitter or 0)*.72+shift*.28,0,.12)
            self.rawPing=raw
            self.ping=math.clamp(raw+self.pingJitter*.75,.015,.45)
        end
    end
    function self:findThreat(root,character,now)
        if not self.playerCache or now>=(self.nextPlayers or 0) then
            self.playerCache=S.Players:GetPlayers() self.nextPlayers=now+.15
        end
        local ownNative=vector(root.AssemblyLinearVelocity) and flat(root.AssemblyLinearVelocity) or Vector3.new()
        local best,bestScore,bestRejected
        for _,player in ipairs(self.playerCache) do
            if player.Parent and player~=hub.player and Rules.role(player)=="killer" and not player:GetAttribute("IsDead") then
                local enemyCharacter=player.Character
                local enemyRoot=enemyCharacter and enemyCharacter:FindFirstChild("HumanoidRootPart")
                local enemyHum=enemyCharacter and enemyCharacter:FindFirstChildOfClass("Humanoid")
                if enemyRoot and enemyHum and enemyHum.Health>0 then
                    local delta=root.Position-enemyRoot.Position
                    local distance=delta.Magnitude
                    if distance<=24 and distance>.01 then
                        local cue=Parry.cue(enemyCharacter,distance)
                        if cue.attacking and not cue.stunned and cue.track then
                            self:watchAnimator(cue.animator)
                            if not self.cueSeen[cue.track] then
                                self.cueSeen[cue.track]=true
                                if cue.kind=="action-fallback" then self.stats.fallbackCues+=1 end
                                hub:record("parry.cue-observed",{cue=cue.id,kind=cue.kind,name=cue.name,
                                    confidence=cue.confidence,length=cue.length,distance=distance},false)
                            end
                            local previous=self.attempts[cue.track]
                            if previous and (cue.time+.005<(previous.time or cue.time) or now-(previous.at or now)>2.2) then
                                self.attempts[cue.track]=nil previous=nil
                            end
                            if not previous then
                                local state=Pallet.motion(self.motion.history[enemyCharacter],enemyRoot.Position,enemyRoot.AssemblyLinearVelocity,now)
                                if state then
                                    self.motion.history[enemyCharacter]=state
                                    local direction=flat(delta)
                                    local look=flat(enemyRoot.CFrame.LookVector)
                                    if direction.Magnitude>.01 and look.Magnitude>.01 then
                                        local unit=direction.Unit
                                        local facing=look.Unit:Dot(unit)
                                        local relativeClosing=(state.velocity-ownNative):Dot(unit)
                                        local progress=cue.length>0 and cue.time/cue.length or nil
                                        local ok,reason,window=Parry.decide({attacking=true,stunned=false,distance=distance,height=delta.Y,
                                            facingDot=facing,closing=relativeClosing,attackAge=cue.age or cue.time/math.max(cue.speed,.1),
                                            attackProgress=progress,ping=self.ping,jitter=self.pingJitter,confidence=state.confidence,
                                            cueConfidence=cue.confidence,kind=cue.kind})
                                        if ok then
                                            self.rayParams=self.rayParams or RaycastParams.new()
                                            local params=self.rayParams
                                            params.FilterType=Enum.RaycastFilterType.Exclude
                                            params.FilterDescendantsInstances={character,enemyCharacter}
                                            params.IgnoreWater=true params.RespectCanCollide=true
                                            local obstructed=S.Workspace:Raycast(root.Position,enemyRoot.Position-root.Position,params)~=nil
                                            if not obstructed then
                                                local score=window.urgency
                                                if not bestScore or score<bestScore then
                                                    bestScore=score
                                                    best={player=player,character=enemyCharacter,root=enemyRoot,humanoid=enemyHum,
                                                        cue=cue,state=state,distance=distance,closing=relativeClosing,facing=facing,
                                                        window=window,reason=reason,score=score}
                                                end
                                            else bestRejected="obstructed" end
                                        else bestRejected=reason end
                                    end
                                end
                            else bestRejected="attack-already-attempted" end
                        elseif cue.stunned then bestRejected="killer-stunned" end
                    end
                end
            end
        end
        return best,bestRejected
    end
    function self:step(now)
        if now<self.next then return end
        self.next=now+(hub.cfg.assist.parry and 1/60 or .2)
        local tool=item()
        if tool~=self.tool then
            self:finish("item-changed")
            if self.tool then
                self.itemStates[self.tool]={nextReady=self.nextReady,locked=self.locked,unknownUntil=self.unknownUntil}
            end
            self.tool=tool
            local saved=tool and self.itemStates[tool]
            self.nextReady=saved and saved.nextReady or 0
            self.locked=saved and saved.locked or false
            self.unknownUntil=saved and saved.unknownUntil or 0
            self.attempts=setmetatable({},{__mode="k"})
            hub:record("parry.item",{equipped=tool~=nil,item=tool},false)
        end
        if self.pending then
            if self.pending.character~=hub.player.Character or not tool then
                self:finish("character-or-item-changed")
            elseif not self:inputSafe(self.pending.character,tool) then
                self:finish("safety-cancelled")
            elseif now-self.pending.at>(self.pending.nativeRunning and 2.5 or 1.5) then
                if self.pending.result==nil then
                    local controller=self.controllers[tool]
                    self.unknownUntil=math.max(self.unknownUntil or 0,now+(controller and 1.25 or 8))
                end
                self:finish("observation-complete")
            end
        end
        local function blocked(reason,data) hub:cover("parry",reason,data) end
        if not hub.cfg.assist.parry then blocked("disabled") return end
        if not tool then blocked("not-equipped") return end
        if not hub:roundActive() or hub.cfg.menuVisible or hub.inputBlocked or S.Input:GetFocusedTextBox() or not hub:isFocused() then blocked("input-or-round-blocked") return end
        if self.pending or self.locked or now<(self.nextReady or 0) then blocked("cooldown-or-resolving") return end
        local controller=self.controllers[tool]
        if (self.unknownUntil or 0)>now then
            local recovered=false
            if controller and self.nativeCanUse then
                local ok,ready=pcall(self.nativeCanUse,controller)
                if ok and ready then
                    self.unknownUntil=0 recovered=true
                    hub:record("parry.cooldown-recovery",{route="native-ready-early"},false)
                end
            end
            if not recovered then blocked("cooldown-uncertain",{remaining=self.unknownUntil-now}) return end
        elseif (self.unknownUntil or 0)>0 then
            self.unknownUntil=0
            hub:record("parry.cooldown-recovery",{route=controller and "native-controller" or "fallback-timeout"},false)
        end
        if hub.actionOwner and hub.actionOwner.untilAt>now then blocked("another-action") return end
        local character=hub.assist.validCharacter()
        local root=character and character:FindFirstChild("HumanoidRootPart")
        local hum=character and character:FindFirstChildOfClass("Humanoid")
        if not root or not hum or root.Anchored or root:HasTag("doing action") or character:HasTag("Silenced") then blocked("character-state") return end
        for _,name in ipairs(blockedStates) do if character:GetAttribute(name) then blocked(name) return end end
        local ragdoll=character:FindFirstChild("RagdollTrigger")
        if ragdoll and ragdoll.Value then blocked("ragdoll") return end
        local context=character:FindFirstChild("CheckInterractable")
        for _,name in ipairs(busy) do if context and context:GetAttribute(name) then blocked(name) return end end
        if controller and self.nativeCanUse then
            local ok,ready=pcall(self.nativeCanUse,controller)
            if not ok or not ready then blocked("native-not-ready") return end
        end
        self:samplePing(now)
        local enemy,rejected=self:findThreat(root,character,now)
        if not enemy then blocked(rejected or "no-imminent-threat") return end
        self.attempts[enemy.cue.track]={at=now,time=enemy.cue.time,character=enemy.character,provisional=true}
        local owner={kind="parry",untilAt=now+1.8}
        hub.actionOwner=owner
        self.pending={at=now,character=character,humanoid=hum,tool=tool,health=hum.Health,
            lands=character:GetAttribute("ParryLands") or 0,owner=owner,target=enemy.character,track=enemy.cue.track,
            impact=enemy.window.impact,lead=enemy.window.lead,threatScore=enemy.score}
        local ok,result
        if controller and self.nativeParry then
            local attempt=self.pending
            attempt.nativeRunning=true
            task.spawn(function()
                if not self:inputSafe(character,tool) or self.pending~=attempt or hub.actionOwner~=owner then
                    if self.pending==attempt then self:finish("native-start-cancelled") end
                    return
                end
                local readyOk,ready=pcall(self.nativeCanUse,controller)
                if not readyOk or not ready then
                    if self.pending==attempt then self:finish("native-readiness-changed") end
                    return
                end
                attempt.dispatched=true
                local good,err=pcall(self.nativeParry,controller)
                attempt.nativeRunning=false
                if not good then
                    hub:report("parry-native",err)
                    if self.pending==attempt then self:finish("native-call-error") end
                end
            end)
            ok,result=true,true
        else
            if not self:inputSafe(character,tool) then self:finish("native-start-cancelled") blocked("input-unavailable") return end
            local key=hub.player:GetAttribute("kb_item") or "MouseButton2"
            ok,result=pcall(hub.assist.pulse,hub.assist,key,"parry")
            if ok and result and self.pending then self.pending.dispatched=true end
        end
        if not ok or not result then
            self.attempts[enemy.cue.track]=nil
            self:finish("input-unavailable") blocked("input-unavailable") return
        end
        self.stats.attempts+=1 self.stats.predicted+=enemy.reason=="predicted-impact" and 1 or 0
        hub:record("parry.attempt",{cue=enemy.cue.id,time=enemy.cue.time,age=enemy.cue.age,distance=enemy.distance,
            closing=enemy.closing,facing=enemy.facing,ping=self.ping,jitter=self.pingJitter,
            impact=enemy.window.impact,lead=enemy.window.lead,reach=enemy.window.reach,score=enemy.score,
            decision=enemy.reason,cueKind=enemy.cue.kind,cueConfidence=enemy.cue.confidence,
            route=controller and "native-controller" or "native-item-input"},true)
    end
    scope:connect(hub.player.CharacterRemoving,function()
        self:finish("character-removing") self.tool=nil
        self.nextReady,self.locked,self.unknownUntil=0,false,0
        table.clear(self.itemStates) table.clear(self.motion.history)
    end)
    self:remotes()
    scope:add(function() self:finish("unload") end)
    return self
end
return Parry

end)()

local ShieldSteer = (function()
-- Bounded player-led correction of one native constraint per accepted rush.
-- A matched stop permanently revokes this attempt. Never adopt native coast.
-- No generated input/remote, targeting, teleport or contact-volume changes.
local ShieldSteer={}
local function flat(v) return Vector3.new(v.X,0,v.Z) end
local function number(n) return type(n)=="number" and n==n and math.abs(n)<math.huge end
-- Use the exact same requested phase speed to predict Left Alt pursuit and
-- write native RushVelocity. Never treat this value as accepted physical speed.
function ShieldSteer.requestedSpeed(base,charged,enabled,fastRamp,age,rampSeconds)
    if not number(base) or base<0 then return nil end
    local multiplier=charged and 1.05 or 1.07
    local ceiling=charged and 23.4 or 18.9
    local requested=enabled and math.min(base*multiplier,ceiling) or base
    if enabled and fastRamp and not charged and number(age) and age>=0 and age<=4.25 then
        local seconds=number(rampSeconds) and math.clamp(rampSeconds,1.5,4) or 2
        local ramp=10+7*math.clamp(age/seconds,0,1)
        return math.min(math.max(base,ramp)*multiplier,ceiling),ramp
    end
    return requested,nil
end
function ShieldSteer.relativeIntent(heading,side,forward)
    if not heading or not number(heading.X) or not number(heading.Y) or not number(heading.Z)
        or not number(side) or not number(forward) then return nil end
    heading=flat(heading)
    if heading.Magnitude<.05 then return nil end
    heading=heading.Unit
    local right=Vector3.new(-heading.Z,0,heading.X)
    local direction=right*math.clamp(side,-1,1)+heading*math.clamp(forward,-1,1)
    return direction.Magnitude>1 and direction.Unit or direction
end
function ShieldSteer.manualTurnRate(charged,yaw)
    if not number(yaw) or yaw<0 then return nil end
    local fine=charged and 28 or 24
    local broad=charged and 72 or 64
    return fine+(broad-fine)*math.clamp((math.deg(yaw)-6)/44,0,1)
end
-- Physical collision detection is game-owned. No anticipatory wall raycast:
-- forward speed and bounded manual turning remain available in corridors,
-- next to walls, and until a matched native stop closes the rush.
function ShieldSteer.mount(hub)
    local S,scope=hub.S,hub.scope:child()
    local self={scope=scope,next=0,nextSearch=0,nextLog=0,nextRemote=0,nextChargeUi=0,root=nil,velocity=nil,rushSince=nil,
        bound=setmetatable({},{__mode="k"}),lastApplied=nil,nativeSpeed=nil,charge=false,
        serverStopped=false,serverStopAt=nil,stallSince=nil,stallLogged=false,lastTurnSign=1,
        active=false,ownerAttempt=nil,
        stats={rushes=0,turnCorrections=0,speedCorrections=0,failedWrites=0,signals=0,
            serverStopGuards=0,collisionGuards=0,postStopWrites=0,coastSuppressed=0,
            barObservations=0,barFound=0,lastAge=0,lastBarScale=0,
            lastErrorDegrees=0,lastBaseSpeed=0,lastRequestedSpeed=0,
            stalledMovementObservations=0,preCollisionSpeedSuppression=0,
            emergencyTurnCorrections=0,nativeHeadingUnavailable=0,
            physicsCorrections=0,nativeOverwritesObserved=0,physicsLeaseRejected=0,
            relativeInputFrames=0}}

    -- Restore the original speed magnitude only when our last write is still
    -- the current vector. Never overwrite newer native velocity updates.
    local function clearCorrection(restore)
        self.physicsLease=nil
        local constraint=self.velocity
        local a=self.ownerAttempt
        if restore and a and hub.shieldCharge then
            local _,state=hub.shieldCharge:readNativeHeading(a,self.root,os.clock())
            restore=state=="native-controller-ready" or state=="waiting-for-native-controller"
        end
        if restore and a and not a.ended and not self.serverStopped and self.active
            and a.character==hub.player.Character and constraint and constraint.Parent
            and self.lastApplied and self.nativeSpeed then
            local ok,native=pcall(function() return constraint.VectorVelocity end)
            if ok and (native-self.lastApplied).Magnitude<.1 then
                local heading=flat(native)
                if heading.Magnitude>.1 then
                    pcall(function()
                        constraint.VectorVelocity=heading.Unit*self.nativeSpeed+Vector3.new(0,native.Y,0)
                    end)
                end
            end
        end
        self.lastApplied,self.nativeSpeed,self.charge=nil,nil,false
    end
    local function finish(reason,restore)
        if self.velocity then
            clearCorrection(restore==true)
            hub:record("shield.rush-ended",{reason=reason,age=self.rushSince and os.clock()-self.rushSince},true)
        end
        self.velocity,self.rushSince=nil,nil
        self.stallSince,self.stallLogged=nil,false
        self.active=false
        -- No physical steering intent may leak into a later rush.
        self.keyTurn,self.keyForward,self.keyTurnRoot,self.keyTurnAt=nil,nil,nil,nil
    end
    function self:onAccepted(attempt,now)
        if attempt==self.ownerAttempt then return end
        finish("new-server-accepted-attempt",false)
        self.ownerAttempt=attempt
        self.serverStopped,self.serverStopAt=false,nil
        self.intent,self.intentRoot,self.intentAt=nil,nil,nil
        self.keyTurn,self.keyForward,self.keyTurnRoot,self.keyTurnAt=nil,nil,nil,nil
        self.lastKeyboardAt=nil self.controlMode=nil
        if hub.shieldHoming then hub.shieldHoming:onAccepted(attempt,now) end
        self.nextSearch,self.lastStep=0,now
    end
    function self:onServerStop(attempt,reason,now)
        if self.ownerAttempt~=attempt then return end
        self.serverStopped,self.serverStopAt=true,now
        if hub.shieldHoming then hub.shieldHoming:onServerStop(attempt,reason,now) end
        if attempt.serverStopped then self.stats.serverStopGuards+=1 end
        local physical=self.root and flat(self.root.AssemblyLinearVelocity).Magnitude or nil
        hub:record("shield.server-stop-guard",{attempt=attempt.id,reason=reason,
            physicalSpeed=physical,nativeConstraintPresent=self.velocity~=nil,
            elapsedSinceObserved=self.rushSince and now-self.rushSince,
            correctionRevoked=true,velocityWrite=false,authoritativeStop=attempt.serverStopped==true},true)
        -- A restoration write here can revive stale native motion. Discard the
        -- correction ownership synchronously; native cleanup owns the stop.
        finish("server-stop:"..tostring(reason),false)
    end
    function self:captureIntent(now)
        self.controlMode=nil
        self.keyTurn,self.keyForward,self.keyTurnRoot,self.keyTurnAt=nil,nil,nil,nil
        local character=hub.player.Character
        local a=hub.shieldCharge and hub.shieldCharge.rush
        local root=character and character:FindFirstChild("HumanoidRootPart")
        local humanoid=character and character:FindFirstChildOfClass("Humanoid")
        if not hub.active or not a or a.ended or not a.ackAt or a.character~=character
            or not root or not humanoid then
            self.intent,self.intentRoot,self.intentAt=nil,nil,nil return
        end
        local input=humanoid.MoveDirection
        if not number(input.X) or not number(input.Y) or not number(input.Z) then
            self.intent,self.intentRoot,self.intentAt=nil,nil,nil return
        end
        if hub.cfg.assist.shieldSteer and hub:roundActive() and self.active and self.ownerAttempt==a
            and not self.serverStopped and not a.serverStopped and a.constraint==self.velocity
            and a.constraint and a.constraint.Parent==root and root:FindFirstChild("RushVelocity")==a.constraint
            and hub.shieldCharge.profileVerified and not hub.cfg.menuVisible and not hub.inputBlocked
            and hub:isFocused() and not S.Input:GetFocusedTextBox() and humanoid.Health>0 and not root.Anchored
            and not (hub.actionOwner and hub.actionOwner.untilAt>now)
            and type(humanoid.Move)=="function" and type(S.Input.IsKeyDown)=="function"
            and Enum.KeyCode.W and Enum.KeyCode.A and Enum.KeyCode.S and Enum.KeyCode.D then
            local heading,state=hub.shieldCharge:readNativeHeading(a,root,now)
            if heading and state=="native-controller-ready" then
                local ok,w,aa,ss,dd=pcall(function()
                    return S.Input:IsKeyDown(Enum.KeyCode.W),S.Input:IsKeyDown(Enum.KeyCode.A),
                        S.Input:IsKeyDown(Enum.KeyCode.S),S.Input:IsKeyDown(Enum.KeyCode.D)
                end)
                if ok then
                    local held=w or aa or ss or dd
                    -- Preserve *physical* A/D ownership separately from Humanoid.MoveDirection.
                    -- The game's camera-relative input may be replaced between render and Heartbeat.
                    -- Side is +1 for D (character right), -1 for A (character left).
                    local side=(dd and 1 or 0)-(aa and 1 or 0)
                    local forward=(w and 1 or 0)-(ss and 1 or 0)
                    self.keyTurn,self.keyForward,self.keyTurnRoot,self.keyTurnAt=side,forward,root,now
                    if held then self.lastKeyboardAt=now end
                    if held or self.lastKeyboardAt and now-self.lastKeyboardAt<=.15 then
                        local relative=ShieldSteer.relativeIntent(heading,side,forward)
                        if relative and pcall(humanoid.Move,humanoid,relative,false) then
                            input=relative self.controlMode="shield-relative-keyboard"
                            self.stats.relativeInputFrames+=1
                        end
                    end
                end
            end
        end
        self.intent,self.intentRoot,self.intentAt=flat(input),root,now
    end
    -- Native render can replace a Heartbeat magnitude before the next physics
    -- step. Reconcile only that exact, freshly validated rush constraint just
    -- before simulation; preserve its rendered direction and vertical speed.
    function self:physicsStep(now)
        local lease=self.physicsLease
        if not lease then return end
        local a,root,constraint=lease.attempt,lease.root,lease.constraint
        local character=hub.player.Character
        local humanoid=character and character:FindFirstChildOfClass("Humanoid")
        if not hub.active or not hub.cfg.assist.shieldSteer or not hub:roundActive()
            or hub.cfg.menuVisible or hub.inputBlocked or not hub:isFocused()
            or S.Input:GetFocusedTextBox() or (hub.actionOwner and hub.actionOwner.untilAt>now)
            or not humanoid or humanoid.Health<=0 or root.Anchored
            or now<lease.at or now-lease.at>.12 or a~=self.ownerAttempt
            or not self.active or self.serverStopped or a.ended or a.serverStopped
            or not a.ackAt or now<a.ackAt or now-a.ackAt>37 or a.character~=character
            or hub.shieldCharge.rush~=a or not hub.shieldCharge.profileVerified
            or root.Parent~=character or a.constraint~=constraint or self.velocity~=constraint
            or constraint.Parent~=root or root:FindFirstChild("RushVelocity")~=constraint then
            self.physicsLease=nil self.stats.physicsLeaseRejected+=1 return
        end
        local _,state=hub.shieldCharge:readNativeHeading(a,root,now)
        if state=="native-impact-pause" or state=="native-controller-ended"
            or state=="native-ownership-ended" then self.physicsLease=nil return end
        local native=constraint.VectorVelocity
        local horizontal=flat(native)
        local speed=horizontal.Magnitude
        if not number(speed) or not number(native.Y) or speed<9 or speed>25 then
            self.physicsLease=nil return
        end
        local previous=self.lastApplied and flat(self.lastApplied).Magnitude
        if not previous or math.abs(speed-previous)>=.09 then
            if previous then self.stats.nativeOverwritesObserved+=1 end
            self.nativeSpeed,self.charge=speed,speed>=19
        end
        local age=number(a.nativeRushStartedAt) and now-a.nativeRushStartedAt or now-a.ackAt
        local requested=ShieldSteer.requestedSpeed(self.nativeSpeed or speed,self.charge,true,
            a.fastRamp,age,a.rampTarget)
        if not requested or math.abs(requested-speed)<.025 then return end
        local proposal=horizontal.Unit*requested+Vector3.new(0,native.Y,0)
        local ok=pcall(function() constraint.VectorVelocity=proposal end)
        if ok then
            self.lastApplied=proposal self.stats.physicsCorrections+=1
            self.stats.lastRequestedSpeed=requested
        else
            self.physicsLease=nil self.stats.failedWrites+=1
        end
    end
    -- Observe the game's *real* shield GUI. Don't make this progress bar
    -- faster unless a shortened stun-ready time is actually server-accepted.
    function self:observeChargeUi(now)
        if not self.velocity or now<self.nextChargeUi then return end
        self.nextChargeUi=now+.7
        local playerGui=hub.player:FindFirstChildOfClass("PlayerGui")
        local item=playerGui and playerGui:FindFirstChild("ItemFrame",true)
        local gui=item and (item:FindFirstChild("Gui",true) or item:FindFirstChild("Gui-mob",true))
        local bar=gui and gui:FindFirstChild("Bar",true)
        self.stats.barObservations+=1
        if not bar or not bar:IsA("GuiObject") then
            if self.stats.barObservations<=2 then
                hub:record("shield.native-bar-missing",{age=self.rushSince and now-self.rushSince},false)
            end
            return
        end
        self.stats.barFound+=1
        self.stats.lastAge=self.rushSince and now-self.rushSince or 0
        self.stats.lastBarScale=bar.Size.X.Scale
        hub:record("shield.native-bar",{age=self.stats.lastAge,scale=bar.Size.X.Scale,
            offset=bar.Size.X.Offset,visible=bar.Visible,
            parentVisible=gui:IsA("GuiObject") and gui.Visible or nil,
            source="ItemFrame.Gui.Bar",purpose="observed-not-assumed"},false)
    end
    function self:step(now)
        if now<self.next then return end
        local dt=math.clamp(now-(self.lastStep or now),0,.06)
        self.lastStep,self.next=now,now+1/45
        local character=hub.player.Character
        local root=character and character:FindFirstChild("HumanoidRootPart")
        if not root or not hub:roundActive() then
            finish("round-ended",false) self.root=nil
            hub:cover("shieldSteer","waiting-for-round") return
        end
        if root~=self.root then finish("character-changed",false) self.root=root end
        local a=hub.shieldCharge and hub.shieldCharge.rush
        local accepted=a and a.character==character and a.ackAt and not a.ended
            and now>=a.ackAt and now-a.ackAt<=37
        if not accepted then
            finish(a and a.ended and "attempt-ended" or "awaiting-server-acceptance",false)
            hub:cover("shieldSteer",a and a.ended and "server-ended-native-control" or "waiting-for-server-rush")
            return
        end
        if a~=self.ownerAttempt then self:onAccepted(a,now) end
        if self.serverStopped then return end
        if not hub.shieldCharge.profileVerified then
            clearCorrection(true)
            hub:cover("shieldSteer","native-profile-unverified") return
        end
        local constraint=self.velocity
        if constraint and (not constraint.Parent or constraint.Parent~=root) then
            finish("native-constraint-ended",false)
            self.stats.coastSuppressed+=1
            hub:record("shield.native-constraint-ended",{attempt=a.id,
                awaitingServerStop=not a.ended,coastCorrectionSuppressed=true},false)
            return
        end
        if not constraint then
            -- The motion monitor may have already observed the same original
            -- RushVelocity before steering's 45Hz update. Accept only its
            -- *identical* attempt-owned object; a different same-name coast
            -- constraint remains excluded even before RushStop arrives.
            local owned=a.constraint
            local found=root:FindFirstChild("RushVelocity")
            if owned and found~=owned then
                hub:cover("shieldSteer","native-coast-unmodified") return
            end
            if now<self.nextSearch then return end
            self.nextSearch=now+.06
            if not found or found==a.preexistingVelocity or not found:IsA("LinearVelocity")
                or found.RelativeTo~=Enum.ActuatorRelativeTo.World
                or found.VelocityConstraintMode~=Enum.VelocityConstraintMode.Vector then
                hub:cover("shieldSteer","waiting-for-native-rush") return
            end
            a.constraint=found
            a.constraintObservedAt=a.constraintObservedAt or now
            self.velocity,constraint=found,found
            self.active=true self.stats.rushes+=1
            self.rushSince=a.ackAt
            self.nextChargeUi=0 self.stats.barObservations=0
            self.stallSince,self.stallLogged=nil,false
            clearCorrection(false)
            hub:record("shield.rush-observed",{attempt=a.id,native="RiotShieldClient.RushVelocity",
                source="server-accepted-attempt",stunReadyTime="server-unverified"},true)
        end
        self:observeChargeUi(now)
        local pursuitHeld=hub.shieldHoming and hub.shieldHoming.held and hub.cfg.assist.shieldHoming
        if not hub.cfg.assist.shieldSteer and not pursuitHeld then
            clearCorrection(true)
            hub:cover("shieldSteer","disabled") return
        end
        if hub.cfg.menuVisible or hub.inputBlocked or not hub:isFocused()
            or S.Input:GetFocusedTextBox() or (hub.actionOwner and hub.actionOwner.untilAt>now) then
            clearCorrection(true)
            hub:cover("shieldSteer","paused-input") return
        end
        local humanoid=character:FindFirstChildOfClass("Humanoid")
        if not humanoid or humanoid.Health<=0 or root.Anchored then return end

        local native=constraint.VectorVelocity
        local horizontal=flat(native)
        local observedSpeed=horizontal.Magnitude
        local nativeHeading,nativeState=hub.shieldCharge:readNativeHeading(a,root,now)
        if nativeState=="native-impact-pause" or nativeState=="native-controller-ended"
            or nativeState=="native-ownership-ended" then
            clearCorrection(false)
            if hub.shieldHoming then hub.shieldHoming:suspend("NATIVE RUSH PAUSED") end
            hub:cover("shieldSteer",nativeState) return
        end
        if not number(observedSpeed) or not number(native.Y) or observedSpeed<9 or observedSpeed>25 then
            clearCorrection(false) return -- native cooldown / anomalous movement
        end
        -- A low physical speed against a wall is diagnostic only.
        -- Do not disable speed or turning before the server signals RushStop:
        -- the player may be turning out of a corridor at this exact instant.
        local physicalSpeed=flat(root.AssemblyLinearVelocity).Magnitude
        if self.rushSince and now-self.rushSince>.55
            and observedSpeed>=10.5 and physicalSpeed<3.25 then
            self.stallSince=self.stallSince or now
            if not self.stallLogged and now-self.stallSince>=.12 then
                self.stallLogged=true
                self.stats.stalledMovementObservations+=1
                hub:record("shield.rush-contact-stall-observed",{
                    attempt=a.id,physicalSpeed=physicalSpeed,
                    nativeDesiredSpeed=observedSpeed,
                    rushAge=now-self.rushSince,
                    playerAssistPreserved=true,
                    note="observation-only; server stop owns rush termination"},true)
            end
        else
            self.stallSince,self.stallLogged=nil,false
        end

        -- Detect whether the game's controller supplied a fresh speed. If
        -- this is our own previously written vector, retain the original
        -- baseline instead of compounding a percentage boost every frame.
        -- A direction or Y change alone does not imply a fresh native
        -- speed. Compare horizontal magnitudes so a changed heading cannot
        -- accidentally compound the previously requested boost.
        local previousRequested=self.lastApplied and flat(self.lastApplied).Magnitude
        if not previousRequested or math.abs(observedSpeed-previousRequested)>=.09 then
            self.nativeSpeed=observedSpeed
            self.charge=observedSpeed>=19
        end
        local baseSpeed=self.nativeSpeed or observedSpeed
        local charged=self.charge
        -- Use the native rush clock rather than RushResult acknowledgement.
        -- Both Q lead and the velocity correction share this same profile.
        local rampAge=a.nativeRushStartedAt and number(a.nativeRushStartedAt)
            and math.max(0,now-a.nativeRushStartedAt) or math.max(0,now-a.ackAt)
        local requestedSpeed,rampCorrectedSpeed=ShieldSteer.requestedSpeed(
            baseSpeed,charged,hub.cfg.assist.shieldSteer,
            a.fastRamp,rampAge,a.rampTarget)
        -- Rush consumes MoveDirection with Humanoid:Move(zero). Read the
        -- pre-Rush sample, including a genuine zero when WASD is released.
        -- Camera movement alone must never countersteer native manual input.
        local desired=self.intentRoot==root and self.intentAt and now>=self.intentAt
            and now-self.intentAt<=.12 and self.intent or flat(humanoid.MoveDirection)
        -- A/D are yaw commands, not one-off sideways world-space targets.
        -- Read only an accepted, currently owned rush's fresh physical keys.
        local keyboardFresh=self.keyTurnRoot==root and self.keyTurnAt
            and now>=self.keyTurnAt and now-self.keyTurnAt<=.12
        local keyboardSide=keyboardFresh and self.keyTurn or 0
        local keyboardForward=keyboardFresh and self.keyForward or 0
        local manualInput=desired.Magnitude>=.15 or keyboardSide~=0
        if desired.Magnitude<.05 then desired=horizontal end
        local predictionSpeed=number(physicalSpeed) and physicalSpeed>=3
            and math.min(requestedSpeed or baseSpeed,physicalSpeed) or baseSpeed
        local guided=nativeHeading and hub.shieldHoming and hub.shieldHoming:direction(root,now,predictionSpeed)
        if not nativeHeading and pursuitHeld and hub.shieldHoming then
            self.stats.nativeHeadingUnavailable+=1
            hub.shieldHoming:suspend("WAITING FOR NATIVE CONTROLLER")
        end
        if guided then
            desired=guided -- Held Left Alt explicitly owns pursuit steering.
        elseif keyboardSide~=0 and nativeHeading then
            -- Rebase the A/D turn target on this frame's actual native heading.
            -- Never trust an inverted camera vector or stale captured MoveDirection.
            local direct=ShieldSteer.relativeIntent(nativeHeading,keyboardSide,keyboardForward)
            if direct then
                desired=direct
                self.controlMode="shield-explicit-key-turn"
            end
        end
        if not number(desired.Magnitude) or desired.Magnitude<.05 then desired=horizontal end
        local current,target=nativeHeading or horizontal.Unit,desired.Unit
        local dot=math.clamp(current:Dot(target),-1,1)
        local yaw=math.acos(dot)
        -- Keep manual turning active even for 90-180 degree escape input.
        -- Bounded rotational velocity avoids instantaneous reversals and
        -- never uses physical wall proximity to reduce steering.
        local emergency=yaw>=math.rad(32)
        local configuredRate=hub.cfg.assist.shieldHomingTurnRate
        local autoRate=number(configuredRate) and math.clamp(configuredRate,80,240) or 160
        if guided and hub.shieldHoming and type(hub.shieldHoming.distance)=="number" then
            local distance=hub.shieldHoming.distance
            if distance<18 then autoRate=math.min(240,autoRate*1.25)
            elseif distance>70 then autoRate=autoRate*.85 end
        end
        local manualRate=ShieldSteer.manualTurnRate(charged,yaw)
        -- Releasing Left Alt while genuinely steering with WASD should hand control
        -- back responsively. Fade from a bounded 110deg/s to the native
        -- manual correction in .4s; no instant heading change, no camera
        -- or position rewrite, and never continue Left Alt target selection.
        local homing=hub.shieldHoming
        local releaseAge=homing and homing.lastManualHandoffAt
            and now-homing.lastManualHandoffAt
        if not guided and not pursuitHeld and manualInput and homing
            and homing.lastManualHandoffAttempt==a
            and number(releaseAge) and releaseAge>=0 and releaseAge<.4 then
            manualRate+=math.max(0,110-manualRate)*(1-releaseAge/.4)
        end
        local rate=math.rad(guided and autoRate or manualRate)
        local heading=current
        local turned=false
        if nativeHeading and yaw>=math.rad(.75) and dt>0 then
            if not guided and keyboardSide~=0 then
                -- Native yaw sign: + is character-left, - is character-right.
                -- Physical A=-1 => + yaw; D=+1 => - yaw, even when looking back.
                self.lastTurnSign=-keyboardSide
            else
                local crossY=current.Z*target.X-current.X*target.Z
                if math.abs(crossY)>.0001 then
                    self.lastTurnSign=crossY>0 and 1 or -1
                end
            end
            local angle=math.min(yaw,rate*dt)
            local theta=(self.lastTurnSign or 1)*angle
            local cs,sn=math.cos(theta),math.sin(theta)
            -- Horizontal-only yaw avoids changes to Y velocity and costs no
            -- workspace query, CFrame allocation or camera manipulation.
            local rotated=Vector3.new(current.X*cs+current.Z*sn,0,
                current.Z*cs-current.X*sn)
            if rotated.Magnitude>.1 then
                heading=rotated.Unit
                turned=true
            end
        end

        -- Prediction and physical velocity now share one exact per-phase
        -- target. Left Alt pursuit cannot predict stock speed while the
        -- native constraint is requesting +7% normal / +5% charged.
        local boosted=requestedSpeed or baseSpeed
        self.physicsLease=hub.cfg.assist.shieldSteer and
            {attempt=a,root=root,constraint=constraint,at=now} or nil
        -- Preserve bounded normal and charged requests only while the exact
        -- native rush is active; stop processing immediately on a server stop.
        -- onServerStop irrevocably revokes both corrections; a separate,
        -- attempt-owned cleanup handles any stale post-stop native velocity.
        if not turned and math.abs(boosted-observedSpeed)<.025 then return end
        -- The native render loop applies its private heading to root facing,
        -- collision sweeps and velocity together. Keep this frame's velocity
        -- on its already-rendered course; never introduce sideways drift by
        -- writing the next heading into velocity ahead of the native body.
        local proposed=horizontal.Unit*boosted+Vector3.new(0,native.Y,0)
        -- Revalidate at the final write site. A stopped attempt never writes,
        -- including restoration paths and delayed constraint discovery.
        if a.ended or self.serverStopped or self.ownerAttempt~=a or a.constraint~=constraint then return end
        if turned then
            local wrote,reason=hub.shieldCharge:writeNativeHeading(a,root,heading,nativeHeading,now)
            if not wrote then
                hub:cover("shieldSteer",reason) return
            end
            self.stats.turnCorrections+=1
            if emergency then self.stats.emergencyTurnCorrections+=1 end
        end
        if math.abs(boosted-observedSpeed)>.025 then
            if a.ended or self.serverStopped or self.ownerAttempt~=a
                or a.constraint~=constraint or constraint.Parent~=root
                or root:FindFirstChild("RushVelocity")~=constraint then return end
            local ok=pcall(function() constraint.VectorVelocity=proposed end)
            if not ok then
                self.stats.failedWrites+=1
                clearCorrection(false)
                hub:cover("shieldSteer","write-unavailable")
                return
            end
            self.lastApplied=proposed
            self.stats.speedCorrections+=1
        end
        self.stats.lastErrorDegrees,self.stats.lastBaseSpeed,self.stats.lastRequestedSpeed=math.deg(yaw),baseSpeed,boosted
        hub:cover("shieldSteer",guided and "left-alt-homing-killer"
            or nativeHeading and "manual-course-adjustment" or "native-forward-only")
        if now>=self.nextLog then
            self.nextLog=now+1.75
            hub:record("shield.manual-turn",{nativeSpeed=baseSpeed,requestedSpeed=boosted,
                errorDegrees=math.deg(yaw),addedDegrees=turned and math.deg(math.min(yaw,rate*dt)) or 0,
                physicalSpeed=flat(root.AssemblyLinearVelocity).Magnitude,
                requestedMinusPhysical=boosted-flat(root.AssemblyLinearVelocity).Magnitude,
                normalMultiplier=not charged and 1.07 or nil,
                chargedMultiplier=charged and 1.05 or nil,
                qPredictionSpeed=guided and boosted or nil,
                pursuitInputKey="LeftAlt",pursuitPredictionSpeed=guided and predictionSpeed or nil,
                pursuitPredictionSource=physicalSpeed>=3 and "observed-physical-speed" or "native-speed-fallback",
                preSimulationAvailable=self.preSimulationAvailable==true,
                manualControlMode=self.controlMode or "native-input",
                physicsCorrections=self.stats.physicsCorrections,
                nativeOverwritesObserved=self.stats.nativeOverwritesObserved,
                qManualHandoffDegreesPerSecond=not guided and manualRate or nil,
                leftAltManualHandoffDegreesPerSecond=not guided and manualRate or nil,
                charged=charged,qHoming=guided~=nil,leftAltPursuit=guided~=nil,
                nativeHeadingSynchronized=turned,nativeControllerAvailable=nativeHeading~=nil,
                lockTarget=guided and hub.shieldHoming.targetName or nil,
                rampTarget=a.rampTarget,
                rampCorrectedSpeed=rampCorrectedSpeed,
                nativeRampAge=rampAge,source="native-RushVelocity"},false)
        end
    end
    if S.Run and type(S.Run.BindToRenderStep)=="function" then
        local intentName="VexedVD_ShieldIntent"
        S.Run:BindToRenderStep(intentName,Enum.RenderPriority.Character.Value,function()
            self:captureIntent(os.clock())
        end)
        scope:add(function() S.Run:UnbindFromRenderStep(intentName) end)
    end
    if S.Run and S.Run.PreSimulation then
        self.preSimulationAvailable=true
        scope:connect(S.Run.PreSimulation,function()
            hub:guard("shield-physics",self.physicsStep,self,os.clock())
        end)
    end
    scope:add(function() finish("unload",true) self.ownerAttempt=nil end)
    return self
end
return ShieldSteer

end)()

local ShieldHoming = (function()
-- Hold-Left-Alt Riot Shield guidance. Only selects a real enemy killer during a
-- server-accepted, native RushVelocity-owned rush. Never initiates a rush,
-- moves the character directly, changes hitboxes, or fabricates stun receipts.
local ShieldHoming={}
local function flat(v) return Vector3.new(v.X,0,v.Z) end
local function number(n) return type(n)=="number" and n==n and math.abs(n)<math.huge end
local function finiteVector(v)
    local kind=typeof(v)
    return (kind=="Vector3" or type(v)=="table")
        and number(v.X) and number(v.Y) and number(v.Z)
end

-- Replication freshness is time since meaningful position/velocity change,
-- not time since this helper last ran. Reject large jumps as a motion sample.
function ShieldHoming.sampleMotion(previous,position,velocity,now)
    if not finiteVector(position) or not finiteVector(velocity) or not number(now) then return nil end
    local raw=flat(velocity)
    if raw.Magnitude>24 then raw=raw.Unit*24 end
    local sample={position=position,reported=raw,at=now,changedAt=now,motion=raw}
    if not previous or now<previous.at then return sample,0 end
    local dt=now-previous.at
    local moved=flat(position-previous.position)
    local changed=flat(position-(previous.changedPosition or previous.position)).Magnitude>.055
        or (raw-(previous.changedVelocity or previous.reported)).Magnitude>.25
    sample.changedAt=changed and now or previous.changedAt
    sample.changedPosition=changed and position or previous.changedPosition or previous.position
    sample.changedVelocity=changed and raw or previous.changedVelocity or previous.reported
    if moved.Magnitude>math.max(8,40*dt) then
        sample.motion=Vector3.new(0,0,0) sample.jumpUntil=now+.15
    elseif previous.jumpUntil and now<previous.jumpUntil then
        sample.motion=Vector3.new(0,0,0) sample.jumpUntil=previous.jumpUntil
    elseif dt>=.015 and dt<=.25 and moved.Magnitude>.055 then
        local measured=moved/dt
        if measured.Magnitude<=28 and raw.Magnitude>2 and measured.Magnitude>2
            and raw.Unit:Dot(measured.Unit)>.3 then
            sample.motion=raw*.65+measured*.35
            if sample.motion.Magnitude>24 then sample.motion=sample.motion.Unit*24 end
        end
    end
    return sample,math.max(0,now-sample.changedAt)
end
function ShieldHoming.predict(origin,position,velocity,rushSpeed,previousVelocity,age,heading,turnRate)
    if not finiteVector(origin) or not finiteVector(position) or not finiteVector(velocity) or not number(rushSpeed)
        or rushSpeed<1 then return nil,0 end
    local delta=flat(position-origin)
    local distance=delta.Magnitude
    if not number(distance) or distance<.001 then return flat(position),0 end
    local speed=math.min(flat(velocity).Magnitude,24)
    local direction=speed>.01 and flat(velocity).Unit or Vector3.new(0,0,0)
    local changed=finiteVector(previousVelocity) and flat(previousVelocity).Magnitude>2 and speed>2
        and flat(previousVelocity).Unit:Dot(direction)<.15
    -- When the killer reverses sharply, reduce lead rather than chasing
    -- their previous direction. Close contact prioritizes their true body.
    local horizon=math.clamp((distance-3)/math.max(rushSpeed,10)*.22,.035,.32)
    if distance<9 then horizon*=.38 end
    if changed then horizon=math.min(horizon,.045) end
    if number(age) and age>.16 then horizon=math.min(horizon,.065) end
    if finiteVector(heading) and flat(heading).Magnitude>.1 and number(turnRate) then
        local angle=math.acos(math.clamp(flat(heading).Unit:Dot(delta.Unit),-1,1))
        local turning=angle/math.rad(math.clamp(turnRate,80,240))
        horizon/=1+turning*2
    end
    local offset=direction*math.min(speed*horizon,7)
    return flat(position)+offset,horizon
end

function ShieldHoming.mount(hub)
    local S,scope=hub.S,hub.scope:child()
    -- Physical Left Alt controls pursuit. Focus loss (Alt+Tab) releases the hold.
    local holdKey=Enum.KeyCode.LeftAlt
    local self={scope=scope,held=false,target=nil,root=nil,nextScan=0,
        state="ARMED",targetName=nil,carrying=false,distance=nil,leadTime=0,
        previousVelocity=nil,previousSample=nil,lockedAt=nil,lockedSince=nil,
        lastManualHandoffAt=nil,lastManualHandoffAttempt=nil,
        stats={holds=0,locks=0,trackingFrames=0,occluded=0,noKiller=0,
            released=0,serverStops=0,invalidRush=0,predictedJukes=0,invalidTargets=0,
            leadPathFallbacks=0}}
    local function resetTarget(state)
        self.target,self.root,self.targetName=nil,nil,nil
        self.previousVelocity,self.previousSample,self.motionSample=nil,nil,nil
        self.corridorCache=nil self.routeState=nil
        self.carrying,self.distance,self.leadTime=false,nil,0
        self.lockedAt,self.lockedSince=nil,nil
        self.nextScan=0
        self.state=state or "ARMED"
    end
    function self:release(why)
        if self.held then
            self.stats.released+=1
            -- Actual Left Alt release, including a recovered lost InputEnded,
            -- is eligible for a short manual WASD handoff. UI/focus/disable
            -- transitions never arm this path.
            if why=="RELEASED" or why=="KEY RELEASED" then
                self.lastManualHandoffAt=os.clock()
                self.lastManualHandoffAttempt=hub.shieldCharge and hub.shieldCharge.rush
            else
                self.lastManualHandoffAt,self.lastManualHandoffAttempt=nil,nil
            end
        end
        if self.held then
            local rush=hub.shieldCharge and hub.shieldCharge.rush
            hub:record("shield.pursuit-key",{
                inputKey="LeftAlt",phase="end",reason=why or "RELEASED",
                holdSeconds=self.holdStartedAt and os.clock()-self.holdStartedAt,
                rushAttempt=rush and rush.id,
                nativeRushAccepted=rush and rush.ackAt~=nil and not rush.ended or false,
                handoffArmed=self.lastManualHandoffAt~=nil},true)
        end
        self.holdStartedAt=nil
        self.held=false
        resetTarget(why or "RELEASED")
    end
    function self:suspend(why)
        resetTarget(self.held and why or "ARMED")
    end
    local function inputAllowed()
        return hub.active and hub.cfg.assist.shieldHoming==true and not hub.cfg.menuVisible
            and not hub.inputBlocked and hub:isFocused()
            and not S.Input:GetFocusedTextBox()
    end
    scope:connect(S.Input.InputBegan,function(input,processed)
        if input.KeyCode~=holdKey then return end
        local allowed=inputAllowed()
        local attempt=hub.shieldCharge and hub.shieldCharge.rush
        local steer=hub.shieldSteer
        local nativeOwned=attempt and attempt.ackAt and not attempt.ended
            and steer and steer.active and steer.ownerAttempt==attempt
            and steer.velocity and steer.velocity==attempt.constraint or false
        -- Some native shield bindings mark input as processed. Accept such
        -- input only when we own the accepted shield's exact constraint.
        if not allowed or (processed and not nativeOwned) then
            if os.clock()>=(self.nextRejectedInputLog or 0) then
                self.nextRejectedInputLog=os.clock()+2
                hub:record("shield.pursuit-key",{
                    inputKey="LeftAlt",phase="blocked",processed=processed==true,
                    cause=not allowed and "ui-focus-or-disabled" or "processed-without-owned-rush",
                    rushAttempt=attempt and attempt.id,
                    nativeRushAccepted=nativeOwned==true},false)
            end
            return
        end
        if not self.held then
            self.stats.holds+=1
            self.holdStartedAt=os.clock()
            hub:record("shield.pursuit-key",{
                inputKey="LeftAlt",phase="begin",processed=processed==true,
                nativeRushAccepted=nativeOwned==true,
                rushAttempt=attempt and attempt.id,
                stockStunCueSeconds=3},true)
        end
        self.held=true self.state="WAITING FOR RUSH"
    end)
    scope:connect(S.Input.InputEnded,function(input)
        if input.KeyCode==holdKey then self:release("RELEASED") end
    end)
    scope:connect(S.Input.WindowFocusReleased,function() self:release("FOCUS LOST") end)
    scope:add(function() self:release("UNLOADED") end)
    function self:onAccepted()
        self.lastManualHandoffAt,self.lastManualHandoffAttempt=nil,nil
        resetTarget(self.held and "ACQUIRING" or "ARMED")
    end
    function self:onServerStop()
        self.stats.serverStops+=1
        self.lastManualHandoffAt,self.lastManualHandoffAttempt=nil,nil
        resetTarget(self.held and "RUSH ENDED" or "ARMED")
    end
    local function validLease(root,now)
        local a=hub.shieldCharge and hub.shieldCharge.rush
        local steer=hub.shieldSteer
        return a and not a.ended and not a.serverStopped and a.ackAt
            and a.character==hub.player.Character and now>=a.ackAt
            and now-a.ackAt<=37 and steer and steer.active
            and not steer.serverStopped and steer.ownerAttempt==a
            and steer.velocity==a.constraint and a.constraint and a.constraint.Parent==root
            and root.Parent==a.character and root:FindFirstChild("RushVelocity")==a.constraint
    end
    local function sightClear(origin,position,enemyChar)
        local workspace=S.Workspace
        local params=RaycastParams.new()
        params.FilterType=Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances={hub.player.Character,enemyChar}
        params.IgnoreWater=true
        params.RespectCanCollide=true
        local from=origin+Vector3.new(0,1.1,0)
        local to=position+Vector3.new(0,1.1,0)-from
        local ok,hit=pcall(workspace.Raycast,workspace,from,to,params)
        return ok and hit==nil
    end
    local function corridorHeading(root,heading,position,enemyChar,now)
        local workspace=S.Workspace
        local hitbox=hub.shieldCharge and hub.shieldCharge.hitbox
        local size=hitbox and hitbox.COLLISION_SIZE
        if type(workspace.Blockcast)~="function" or not finiteVector(size)
            or size.X<=0 or size.Y<=0 or size.Z<=0 then
            self.routeState="WIDTH UNKNOWN" return heading
        end
        local cache=self.corridorCache
        if cache and now-cache.at<.08 and cache.enemy==enemyChar
            and (root.Position-cache.origin).Magnitude<1.25
            and (position-cache.position).Magnitude<1.25 then
            self.routeState=cache.state return cache.heading
        end
        local params=RaycastParams.new()
        params.FilterType=Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances={hub.player.Character,enemyChar}
        params.IgnoreWater,params.RespectCanCollide=true,true
        -- A thin swept section estimates lateral clearance. It does not
        -- replace the game's full collision volume or certify initial overlap.
        local section=Vector3.new(math.clamp(size.X,.5,10),math.clamp(size.Y,.5,6),math.min(size.Z,.5))
        local origin=root.Position+Vector3.new(0,1.1,0)
        local lookahead=math.min(flat(position-root.Position).Magnitude,8)
        if lookahead<.3 then return heading end
        local best,score,bestAngle=nil,-math.huge,nil
        for _,degrees in ipairs({0,10,-10,20,-20}) do
            local angle=math.rad(degrees)
            local cs,sn=math.cos(angle),math.sin(angle)
            local candidate=Vector3.new(heading.X*cs+heading.Z*sn,0,heading.Z*cs-heading.X*sn)
            local ok,hit=pcall(workspace.Blockcast,workspace,
                CFrame.lookAt(origin,origin+candidate),section,candidate*lookahead,params)
            if not ok then self.routeState="WIDTH QUERY UNAVAILABLE" return heading end
            local clear=not hit and lookahead or number(hit.Distance) and math.clamp(hit.Distance,0,lookahead) or 0
            local value=clear-math.abs(degrees)*.025
            if clear>=math.min(1.5,lookahead) and value>score then
                best,score,bestAngle=candidate,value,degrees
            end
            if degrees==0 and not hit then break end
        end
        self.routeState=not best and "NO CLEAR WIDTH" or bestAngle==0 and "DIRECT WIDTH ESTIMATE" or "CORRIDOR ADJUSTMENT"
        self.corridorCache={at=now,origin=root.Position,position=position,enemy=enemyChar,
            heading=best,state=self.routeState}
        self.stats.corridorQueries=(self.stats.corridorQueries or 0)+1
        return best
    end
    local function killerCandidate(player,origin,range)
        if player==hub.player or Rules.role(player)~="killer" then return nil end
        if player:GetAttribute("IsDead")==true or player:GetAttribute("HasEscaped")==true then return nil end
        local character=player.Character
        if not character or not character.Parent or character==hub.player.Character
            or character:GetAttribute("IsDead")==true then return nil end
        local root=character:FindFirstChild("HumanoidRootPart")
        local humanoid=character:FindFirstChildOfClass("Humanoid")
        if not root or root.Parent~=character or not humanoid or not number(humanoid.Health)
            or humanoid.Health<=0 or not finiteVector(root.Position) or not finiteVector(origin)
            or math.abs(root.Position.Y-origin.Y)>3.5 then return nil end
        local distance=flat(root.Position-origin).Magnitude
        if distance<1 or distance>range or not number(distance) then return nil end
        return {player=player,character=character,root=root,distance=distance,
            carrying=character:GetAttribute("IsCarrying")==true}
    end
    function self:direction(root,now,rushSpeed)
        if hub.cfg.assist.shieldHoming~=true then
            if self.held then self:release("DISABLED") end
            return nil
        end
        if not self.held then self.state="ARMED" return nil end
        if not inputAllowed() then self:release("INPUT UNAVAILABLE") return nil end
        -- Real physical release is authoritative even if an InputEnded
        -- callback was lost (e.g. executor focus transition).
        if type(S.Input.IsKeyDown)=="function" then
            local ok,down=pcall(S.Input.IsKeyDown,S.Input,holdKey)
            if ok and down==false then self:release("KEY RELEASED") return nil end
        end
        if not root or not validLease(root,now) then
            self.stats.invalidRush+=1
            resetTarget("WAITING FOR NATIVE RUSH")
            return nil
        end
        local configuredRange=hub.cfg.assist.shieldHomingRange
        local maxRange=number(configuredRange) and math.clamp(configuredRange,40,300) or 160
        local checkedTarget
        if now>=self.nextScan then
            self.nextScan=now+.075
            local chosen,score
            local blocked=false
            for index,player in ipairs(S.Players:GetPlayers()) do
                if index>64 then break end
                local candidate=killerCandidate(player,root.Position,maxRange)
                if candidate then
                    if sightClear(root.Position,candidate.root.Position,candidate.character) then
                        -- Carrying gives modest priority when multiple killer
                        -- candidates exist, but is NEVER required for lock.
                        local weight=candidate.distance-(candidate.carrying and 22 or 0)
                            -(candidate.player==self.target and 10 or 0)
                        if not score or weight<score then chosen,score=candidate,weight end
                    else blocked=true end
                end
            end
            if chosen then
                if self.target~=chosen.player then
                    self.stats.locks+=1 self.previousVelocity=nil
                    self.motionSample,self.corridorCache=nil,nil
                    self.previousSample=nil self.lockedSince=now
                    hub:record("shield.q-lock",{target=chosen.player.Name,
                        inputKey="LeftAlt",
                        carrying=chosen.carrying,dist=math.floor(chosen.distance),
                        serverStunConfirmed=false},true)
                end
                self.target,self.root=chosen.player,chosen.root
                self.targetName=chosen.player.Name
                self.carrying=chosen.carrying
                self.distance=chosen.distance self.lockedAt=now
                self.state="TRACKING"
                checkedTarget=chosen
            else
                if blocked then self.stats.occluded+=1
                else self.stats.noKiller+=1 end
                resetTarget(blocked and "LINE OF SIGHT BLOCKED" or "NO KILLER IN RANGE")
                self.nextScan=now+.075
                return nil -- preserve the precise reason instead of overwriting it with TARGET LOST
            end
        end
        local enemy=self.target
        local enemyRoot=self.root
        local current=checkedTarget or enemy and killerCandidate(enemy,root.Position,maxRange)
        if not current or current.root~=enemyRoot then
            self.stats.invalidTargets+=1
            resetTarget("TARGET LOST") return nil
        end
        -- Selection stays throttled; the selected target's validity and clear
        -- route do not. A corner, death, respawn or floor change revokes the
        -- next correction even inside the 75ms acquisition interval.
        if not checkedTarget and not sightClear(root.Position,enemyRoot.Position,current.character) then
            self.stats.occluded+=1
            resetTarget("LINE OF SIGHT BLOCKED") return nil
        end
        local position=enemyRoot.Position
        local velocity=enemyRoot.AssemblyLinearVelocity or Vector3.new(0,0,0)
        if not finiteVector(velocity) then resetTarget("TARGET MOTION UNAVAILABLE") return nil end
        local sample,updateAge=ShieldHoming.sampleMotion(self.motionSample,position,velocity,now)
        if not sample then resetTarget("TARGET MOTION UNAVAILABLE") return nil end
        local motion=sample.motion
        local reversed=finiteVector(self.previousVelocity) and flat(self.previousVelocity).Magnitude>2
            and motion.Magnitude>2 and flat(self.previousVelocity).Unit:Dot(motion.Unit)<.15
        local aim,horizon=ShieldHoming.predict(root.Position,position,motion,rushSpeed,
            self.previousVelocity,updateAge,root.CFrame.LookVector,hub.cfg.assist.shieldHomingTurnRate or 160)
        if reversed then self.stats.predictedJukes+=1 end
        self.previousVelocity,self.previousSample,self.motionSample=motion,now,sample
        self.targetUpdateAge,self.predictionSpeed=updateAge,rushSpeed
        if aim and (aim-flat(position)).Magnitude>.2
            and not sightClear(root.Position,Vector3.new(aim.X,position.Y,aim.Z),current.character) then
            aim=flat(position) horizon=0
            self.stats.leadPathFallbacks+=1
        end
        local heading=aim and flat(aim-root.Position)
        if not heading or heading.Magnitude<.2 then
            resetTarget("AT TARGET") return nil
        end
        self.distance=flat(position-root.Position).Magnitude
        self.leadTime=horizon
        self.carrying=enemy.Character:GetAttribute("IsCarrying")==true
        self.stats.trackingFrames+=1
        return corridorHeading(root,heading.Unit,position,current.character,now)
    end
    function self:status()
        return {state=self.state,held=self.held,key="LeftAlt",tracking=self.state=="TRACKING",
            target=self.targetName,carrying=self.carrying,
            distance=self.distance,leadSeconds=self.leadTime,
            targetUpdateAge=self.targetUpdateAge,predictionSpeed=self.predictionSpeed,
            route=self.routeState,
            stats=self.stats}
    end
    return self
end
return ShieldHoming

end)()

local ShieldMotion = (function()
-- rc.35 native shield timing and attempt ownership. All outcomes require the
-- matching character + sequence. No generated gameplay remote or synthetic input.
local M={}
local function validNumber(n) return type(n)=="number" and n==n and math.abs(n)<math.huge end
local function headingVector(v)
    local kind=typeof(v)
    if kind~="Vector3" and type(v)~="table" then return false end
    if not validNumber(v.X) or not validNumber(v.Y) or not validNumber(v.Z)
        or math.abs(v.Y)>.001 then return false end
    local size=v.X*v.X+v.Z*v.Z
    return size>.98 and size<1.02
end
function M.stopReason(value)
    -- Keep native reasons, including `wall`; do not normalize an unknown reason
    -- into an outcome. Slot 1 is the reason, not an arbitrary string argument.
    return type(value)=="string" and #value>0 and value:sub(1,64) or "unknown"
end
function M.cooldownSeconds(value)
    return validNumber(value) and value>=0 and value<=600 and value or nil
end
function M.matches(attempt,character,sequence)
    return attempt~=nil and attempt.character==character and attempt.sequence~=nil
        and sequence~=nil and attempt.sequence==sequence
end
function M.canApply(attempt,character,now)
    return attempt~=nil and attempt.character==character and attempt.ackAt~=nil
        and not attempt.ended and now>=attempt.ackAt and now-attempt.ackAt<=37
end
-- Reference timing is advisory. It is measured from our locally observed
-- native request, never treated as the remote server's stun eligibility.
function M.referenceAge(attempt,now)
    if not attempt or not attempt.ackAt or attempt.ended or type(now)~="number" then return nil end
    local began=attempt.requestAt or attempt.ackAt
    if not began or now<began then return nil end
    return math.max(0,now-began)
end
function M.burstEvidence(elapsed,activeAge,localExpiryAge,localExpiryDuration)
    if validNumber(activeAge) and activeAge>=3.8 then return "active-burst-near-four-observed" end
    if localExpiryDuration==4 and validNumber(localExpiryAge)
        and localExpiryAge>=3.95 and localExpiryAge<=4.5 then
        return "local-four-second-phase-expiry-observed"
    end
    if not validNumber(elapsed) or elapsed<0 then return "unverified" end
    if elapsed<3.8 then return "receipt-before-requested-window" end
    return "receipt-interval-only"
end
function M.readinessEvidence(age,target,patchTimely)
    local underThree=validNumber(age) and age>=0 and age<3
    local selected=underThree and validNumber(target) and target>=1 and target<3
        and age<=target+.2 and patchTimely==true
    return {underThree=underThree==true,withinSelectedWindow=selected==true,
        receiptAllowance=.2,classification=selected and "selected-window-receipt-observed"
            or underThree and "under-three-only" or "outside-early-window"}
end
function M.nativeProfile(config)
    return type(config)=="table" and config.STUN_READY_TIME==3 and config.RAMP_TIME==4
        and config.CHARGE_TIME==3 and config.START_SPEED==10 and config.RUSH_SPEED==17
        and config.CHARGE_SPEED==22
end
local function flagsOf(constants)
    local flags={}
    for _,value in pairs(constants) do if type(value)=="string" then flags[value]=true end end
    return flags
end
-- v11007 disassembly, not a search for whichever upvalue happens to equal 3:
-- Charge function75: gate U4; remote U5; character U6; sequence U7.
-- Rush renderer73: root U1; constraint U4; ramp U7; burst U11;
--                  WallContact U27; character U28; sequence U29.
-- The numeric constant K59[3] in renderer73 is the *terrain raycast distance*.
-- rc26 incorrectly changed that constant. It is NEVER a timer candidate here.
function M.selectNativeSlots(constants,source,upvalues,refs)
    if type(constants)~="table" or type(source)~="string"
        or not source:find("RiotShieldClient",1,true) or type(upvalues)~="table"
        or type(refs)~="table" or not refs.character or not refs.root then return nil end
    local f,u=flagsOf(constants),upvalues
    if f.clock and f.FireServer and f.charge and f.startup and f.transition and f.loop
        and f.Back and f.Out and f.Set and f.IsPlaying and f.Stop and f.Play
        and not f.charged and not f.Raycast
        and refs.charge and u[6]==refs.charge and u[7]==refs.character
        and type(u[1])=="boolean" and validNumber(u[5]) and u[5]>=1 and u[5]<=3
        and validNumber(u[8]) and ((refs.sequence==nil and u[1]==false) or (u[8]==refs.sequence and u[1]==true
            and validNumber(refs.rushStartedAt) and u[4]==refs.rushStartedAt)) then
        return {{kind="guard",index=5,original=3}}
    end
    if f.Clone and f.Frame and f.element and f.UIGradient and f.Offset and f.Create
        and f.TweenInfo and f.Play and not f.FireServer
        and u[4]==refs.root and refs.tween and u[6]==refs.tween
        and validNumber(u[5]) and u[5]>=1 and u[5]<=3 then
        return {{kind="cue",index=5,original=3}}
    end
    if f.VectorVelocity and f.AssemblyAngularVelocity and f.charged and f.MoveDirection
        and f.Raycast and f.Terrain and f.FireServer and f.GetValue and f.AdjustSpeed
        and u[2]==refs.root and refs.constraint and u[5]==refs.constraint
        and refs.wallContact and u[28]==refs.wallContact and u[29]==refs.character
        and u[1]==true and validNumber(u[30]) and (refs.sequence==nil or u[30]==refs.sequence)
        and u[9]==10 and u[10]==17 and u[15]==22
        and validNumber(u[8]) and u[8]>=1.5 and u[8]<=4
        and validNumber(u[12]) and u[12]>=3 and u[12]<=4 then
        return {{kind="ramp",index=8,original=4},{kind="burst",index=12,original=3}}
    end
    return nil
end
-- Captured immutable numbers are copied into each new renderer. Patching the
-- module table or an old renderer cannot repair this existing native factory.
-- These slots are from proto74/36/40 in both identical captured client builds.
function M.selectNativeCaptures(constants,source,u,refs)
    if type(constants)~="table" or type(source)~="string"
        or not source:find("RiotShieldClient",1,true) or type(u)~="table"
        or type(refs)~="table" or not refs.character or not refs.root then return nil end
    local f=flagsOf(constants)
    local function ready(v) return validNumber(v) and v>=1 and v<=3 end
    if refs.linkedKind=="start-anims" then
        if f.startup and f.transition and f.loop and f.GetNetworkPing and f.delay
            and f.Play and f.Stop and not f.FireServer and not f.Raycast
            and u[2]==refs.tracks and u[4]==refs.specs and u[6]==refs.player
            and type(u[7])=="function" and u[7]==refs.onStunReady and ready(u[5]) then
            return {{kind="animation-ready",index=5,original=3}}
        end
        return nil
    elseif refs.linkedKind=="resume-anims" then
        if f.clock and f.delay and f.loop and f.charge and f.Set and f.GetAttribute
            and not f.FireServer and not f.Raycast and u[12]==refs.character
            and u[2]==refs.tracks and u[6]==refs.fov and u[13]==refs.specs
            and u[14]==refs.onStunReady and ready(u[8])
            and validNumber(u[7]) and (refs.rushStartedAt==nil or u[7]==refs.rushStartedAt) then
            return {{kind="resume-ready",index=8,original=3}}
        end
        return nil
    end
    if f.resetImpactPrediction and f.RiotShieldWallProbe and f.COLLISION_SIZE
        and f.collisionCFrame and f.RushVelocity and f.RushAttachment and f.BindToRenderStep
        and f.AutoRotate and f.delay and f.overridelookscript and not f.charged and not f.FireServer
        and refs.humanoid and u[17]==refs.humanoid and u[8]==refs.character and u[19]==refs.root
        and refs.hitbox and u[20]==refs.hitbox and refs.wallContact and u[25]==refs.wallContact
        and refs.run and u[27]==refs.run and refs.tween and u[33]==refs.tween
        and type(u[1])=="boolean" and validNumber(u[2]) and validNumber(u[26])
        and (refs.sequence==nil or u[26]==refs.sequence)
        and type(u[9])=="function" and type(u[16])=="function"
        and type(u[28])=="function" and type(u[29])=="function"
        and type(u[36])=="table" and type(u[37])=="table" and type(u[13])=="table"
        and u[30]==10 and u[31]==17 and u[35]==22 and u[34]==.5
        and validNumber(u[10]) and u[10]>=1.5 and u[10]<=4 and ready(u[14])
        and validNumber(u[32]) and u[32]>=3 and u[32]<=4 then
        return {{kind="factory-ramp",index=10,original=4},
            {kind="factory-ready",index=14,original=3},{kind="factory-burst",index=32,original=3}}
    end
    return nil
end
function M.selectNativeStop(constants,source,upvalues,refs)
    if type(constants)~="table" or type(source)~="string"
        or not source:find("RiotShieldClient",1,true) or type(upvalues)~="table"
        or type(refs)~="table" or not refs.character or not refs.root then return false end
    local f=flagsOf(constants)
    return f.RushVelocity==true and f.RushAttachment==true and f.overridelookscript==true
        and f.Destroy==true and f.charged==true and f.wall==true and f.killerstun==true
        and upvalues[2]==refs.character and upvalues[21]==refs.root
        and type(upvalues[6])=="boolean"
end
-- Renderer73 U16 (debug slot17) is the heading used by native lookAt,
-- velocity and collision sweeps. Correcting velocity alone gets overwritten
-- next render and can move the body sideways relative to its contact volume.
function M.selectNativeHeading(constants,source,upvalues,refs)
    local slots=M.selectNativeSlots(constants,source,upvalues,refs)
    if not slots or slots[1].kind~="ramp" then return false end
    local f=flagsOf(constants)
    return f.CFrame==true and f.lookAt==true and f.Angles==true
        and refs.humanoid~=nil and upvalues[16]==refs.humanoid
        and headingVector(upvalues[17])
        and (upvalues[4]==nil or validNumber(upvalues[4]))
end
-- Retained for older external audits; a numeric constant is never a burst timer.
function M.selectBurstTimerConstant(_constants,_source) return nil end
local function basic(v)
    if type(v)=="string" or type(v)=="boolean" or type(v)=="number" then return v end
end
function M.mount(hub)
    local S,scope=hub.S,hub.scope:child()
    local o={scope=scope,next=.0,nextModule=0,nextRemotes=0,config=nil,original=nil,lastWritten=nil,
        rush=nil,pending=nil,epoch=0,resultRemote=nil,stopRemote=nil,uiWrites=0,
        stage="preparing",last="No shield attempt observed",lastAge=nil,
        configPatched=false,motionTablePatched=false,profileVerified=false,serverEarlyReceipt=false,
        cooldownRaw=nil,cooldownOrigin="not-observed",cooldownReceivedAt=nil,burstFinishedAge=nil,
        nextCooldownSample=0,cooldownSamples=0,lastCooldownBar=nil,firstBarFullAt=nil,barSeenEmpty=false,
        nextGc=0,liveGuardCount=0,liveCueCount=0,liveRampCount=0,liveBurstCount=0,scanCount=0,scanCandidates=0,
        scanRequested=true,scanHeap=nil,scanIndex=0,nextSlice=0,nextContact=0,
        scanPriority=nil,scanPriorityIndex=0,
        knownNative=setmetatable({},{__mode="k"}),
        knownFactories=setmetatable({},{__mode="k"}),
        constraintRetests=0,urgentSlices=0,cachedNativeChecks=0,
        acceptedRushes=0,stoppedRushes=0,staleSignals=0,nativeCleanupCalls=0,
        eligibleEarlyStunReceipts=0,extendedBurstCandidates=0,underThreeStunReceipts=0,
        targetReceipts={},capturePatchCounts={},startPreparations=0,disposed=false,
        stopObservers=setmetatable({},{__mode="k"}),
        lastTimingOutcome=nil,lastBurstPatchReady=false,
         staleVelocityRemoved=0,staleVelocityRemovalFailures=0,earlyCarryDropsObserved=0,
         carryOutcomeSummary=nil,serverStunCount=0,
         postStopSlowReports=0,independentVelocityObservations=0,
        nativeHeadingBindings=0,nativeHeadingWrites=0,nativeHeadingFailures=0,
        bound=setmetatable({},{__mode="k"}),lastStopReason=nil,scanMaxSeconds=0,
        nativePatches=setmetatable({},{__mode="k"}),
        -- One owner per exact native factory's indicator closure; restores
        -- only our own slot on unload/disable. No synthetic indicator GUI.
        indicatorFactories=setmetatable({},{__mode="k"}),
        nativeIndicatorInvocations=0,nativeIndicatorPrepared=0,
        nativeIndicatorSamples=0,nativeIndicatorGradientSamples=0,
        nativeIndicatorLaunchMismatches=0,
        burstConstants=setmetatable({},{__mode="k"}),
        nativeBurstConstantPatches=0,nativeBurstConstantCandidates=0,
        burstConstantAPIAvailable=false,introspectionError=nil}
    local function rampEnabled()
        return hub.cfg.assist.shieldFastRamp==true
    end
    local function rampSeconds()
        local v=hub.cfg.assist.shieldRampSeconds
        return validNumber(v) and math.clamp(v,1.5,4) or 2
    end
    local function settings()
        -- The real native stun-ready indicator remains three seconds. Only
        -- the separate manual Charge/boost gate can become locally available
        -- when normal acceleration finishes; no generated remote is sent.
        local linked=hub.cfg.assist.shieldBoostAfterRamp==true and rampEnabled()
        local manual=hub.cfg.assist.shieldCharge==true
        local target=linked and math.clamp(rampSeconds(),1.5,3)
            or manual and math.clamp(hub.cfg.assist.shieldChargeSeconds or 1.5,1,3) or 3
        return linked or manual,target
    end
    local function motionEnabled()
        return hub.cfg.assist.shieldMotion==true
    end
    local function readyKind(kind)
        -- Never accelerate cue, animation-ready or factory-ready timers.
        -- Those belong to the actual 3-second stun readiness indicator.
        return kind=="guard"
    end
    local function rampKind(kind) return kind=="ramp" or kind=="factory-ramp" end
    local function burstKind(kind) return kind=="burst" or kind=="factory-burst" end
    local function effectiveSettings()
        local a=o.rush
        if M.canApply(a,hub.player.Character,os.clock()) then
            return a.readyEnabled,a.target,a.motion,a.fastRamp,a.rampTarget
        end
        local enabled,target=settings()
        return enabled,target,motionEnabled(),rampEnabled(),rampSeconds()
    end
    local tween=S.Tween
    if not tween then pcall(function() tween=game:GetService("TweenService") end) end
    local function shieldRemotes()
        local r=S.Replicated:FindFirstChild("Remotes")
        local i=r and r:FindFirstChild("Items")
        return i and i:FindFirstChild("Riot Shield")
    end
    function o:restoreStartupTracks(a,reason)
        if not a or not a.startupTrackEdits then return end
        for track,entry in pairs(a.startupTrackEdits) do
            -- Restore only exact owned speed; never clobber another writer.
            local ok,speed=pcall(function() return track.Speed end)
            if ok and validNumber(speed) and math.abs(speed-entry.applied)<.015 then
                local restored=pcall(function() track:AdjustSpeed(entry.original) end)
                if restored then
                    hub:record("shield.startup-animation-restored",{
                        attempt=a.id,track=entry.kind,reason=reason},false)
                end
            end
            a.startupTrackEdits[track]=nil
        end
    end
    function o:observeStartupTracks(now)
        local a=self.rush
        if not M.canApply(a,hub.player.Character,now) or not a.fastRamp
            or not a.nativeStartupTracks or a.burstRequestedAt then return end
        local state=self:readNativeTiming(a,now)
        local age=state and state.rushAge or now-a.ackAt
        if not validNumber(age) or age>a.rampTarget+.25 then
            if not a.startupTrackSummaryLogged then
                a.startupTrackSummaryLogged=true
                hub:record("shield.startup-animation-summary",{
                    attempt=a.id,edited=a.startupTrackEditCount or 0,
                    noRecognizedPlayingTrack=(a.startupTrackEditCount or 0)==0,
                    nativeRushAge=age,
                    note="local track speed does not establish server phase completion"},false)
            end
            return
        end
        local tracks=a.nativeStartupTracks
        -- Playback state is distinct from the hitbox acceleration clock.
        -- Inspect exact native-linked tracks at most 11 times per rush; no
        -- camera capture, unrelated animator scan or per-frame recorder spam.
        if now>=(a.nextStartupProgress or 0)
            and (a.startupProgressSamples or 0)<11 then
            a.nextStartupProgress=now+.23
            a.startupProgressSamples=(a.startupProgressSamples or 0)+1
            local frames={}
            for _,kind in ipairs({"startup","transition"}) do
                local track=tracks[kind]
                if track then
                    local ok,playing,speed,timePos,length=pcall(function()
                        return track.IsPlaying,track.Speed,track.TimePosition,track.Length
                    end)
                    if ok then
                        frames[kind]={
                            playing=playing==true,speed=validNumber(speed) and speed or nil,
                            timePosition=validNumber(timePos) and timePos or nil,
                            length=validNumber(length) and length or nil}
                        a.lastStartupPlaying=a.lastStartupPlaying or {}
                        if a.lastStartupPlaying[kind]==true and not playing
                            and not (a.startupTransitionLogged and a.startupTransitionLogged[kind]) then
                            a.startupTransitionLogged=a.startupTransitionLogged or {}
                            a.startupTransitionLogged[kind]=true
                            hub:record("shield.startup-track-ended",{
                                attempt=a.id,track=kind,nativeRushAge=age,
                                localPlaybackTime=timePos,originalStunCueSeconds=3,
                                note="client track completed; server stun state remains unverified"},true)
                        end
                        a.lastStartupPlaying[kind]=playing==true
                    end
                end
            end
            hub:record("shield.startup-animation-progress",{
                attempt=a.id,nativeRushAge=age,
                activeRampTargetSeconds=a.rampTarget,
                stockStunCueSeconds=3,tracks=frames,
                nativeTrackTableVerified=true,
                note="original animation tracks only; no server phase assumption"},false)
        end
        for _,kind in ipairs({"startup","transition"}) do
            local track=tracks[kind]
            if track and not (a.startupTrackEdits and a.startupTrackEdits[track]) then
                local ok,valid,playing,speed=pcall(function()
                    return track:IsA("AnimationTrack"),track.IsPlaying,track.Speed
                end)
                if ok and valid and playing and validNumber(speed)
                    and math.abs(speed-1)<.035 and type(track.AdjustSpeed)=="function" then
                    local applied=1.12
                    local wrote=pcall(function() track:AdjustSpeed(applied) end)
                    local verified,readback=pcall(function() return track.Speed end)
                    if wrote and verified and validNumber(readback)
                        and math.abs(readback-applied)<.015 then
                        a.startupTrackEdits=a.startupTrackEdits or {}
                        a.startupTrackEdits[track]={kind=kind,original=speed,applied=applied}
                        a.startupTrackEditCount=(a.startupTrackEditCount or 0)+1
                        hub:record("shield.startup-animation-speed",{
                            attempt=a.id,track=kind,from=speed,to=readback,
                            nativeRushAge=age,source="exact-native-linked-animation-table",
                            note="visual startup 12% faster; native 3s stun cue unchanged"},true)
                    end
                end
            end
        end
    end
    function o:restore()
        self:restoreStartupTracks(self.rush,"hub-restore")
        if self.pending~=self.rush then self:restoreStartupTracks(self.pending,"hub-restore") end
        self:restoreStartPreparation()
        -- Restore the exact native factory slot before restoring the cue's
        -- captured duration. Never replace a foreign or new factory writer.
        for factory,owned in pairs(self.indicatorFactories) do
            local d=debug
            if d and type(d.getupvalue)=="function" and type(d.setupvalue)=="function" then
                local ok,current=pcall(d.getupvalue,factory,9)
                if ok and current==owned.wrapper then
                    pcall(d.setupvalue,factory,9,owned.original)
                end
            end
            self.indicatorFactories[factory]=nil
        end
        for a in pairs(self.stopObservers) do self:restoreStopObserver(a) end
        if self.config and self.original and self.lastWritten then
            for key,old in pairs(self.original) do
                if self.lastWritten[key]~=nil and self.config[key]==self.lastWritten[key] then
                    pcall(function() self.config[key]=old end)
                end
            end
        end
        self.config,self.original,self.lastWritten=nil,nil,nil
        self.configPatched,self.motionTablePatched=false,false
        self.profileVerified=false
        for fn,entries in pairs(self.nativePatches) do
            for index,entry in pairs(entries) do
                local d=debug
                if d and type(d.getupvalue)=="function" and type(d.setupvalue)=="function" then
                    local ok,value=pcall(d.getupvalue,fn,index)
                    if ok and value==entry.last then pcall(d.setupvalue,fn,index,entry.original) end
                end
            end
            self.nativePatches[fn]=nil
        end
        self.nativeBurstConstantPatches=0
        self.liveGuardCount,self.liveCueCount,self.liveRampCount,self.liveBurstCount=0,0,0,0
        self.capturePatchCounts={}
    end
    function o:patch(now)
        if now<self.nextModule then return end
        self.nextModule=now+.65
        local on,seconds,movement,fastRamp,rampTarget=effectiveSettings()
        if not on and not movement and not fastRamp then self:restore() end
        local modules=S.Replicated:FindFirstChild("Modules")
        local items=modules and modules:FindFirstChild("Items")
        local riot=items and items:FindFirstChild("RiotShield")
        local hitbox=riot and riot:FindFirstChild("RiotShieldHitbox")
        if not hitbox or not hitbox:IsA("ModuleScript") then self.stage="waiting for RiotShieldHitbox" return end
        local ok,cfg=pcall(require,hitbox)
        if not ok or type(cfg)~="table" then self.stage="native table unavailable" return end
        self.hitbox=cfg
        if not on and not movement and not fastRamp then
            self.profileVerified=M.nativeProfile(cfg)
            self.stage=self.profileVerified and "Native timings preserved" or "Native profile unverified"
            return
        end
        local keys={"STUN_READY_TIME","RAMP_TIME","CHARGE_TIME"}
        for _,key in ipairs(keys) do
            if not validNumber(cfg[key]) then
                self.stage="missing native timing key: "..key return
            end
        end
        if cfg~=self.config then
            self:restore()
            if not M.nativeProfile(cfg) then
                self.stage="Native shield profile changed; timing changes paused"
                return
            end
            self.config=cfg
            self.profileVerified=true
            self.original={
                STUN_READY_TIME=cfg.STUN_READY_TIME,
                RAMP_TIME=cfg.RAMP_TIME,
                CHARGE_TIME=cfg.CHARGE_TIME
            }
            self.lastWritten={}
        end
        -- Isolate stun, acceleration and optional burst timers. These are
        -- distinct client-side fields; server timing is not modified here.
        local wanted={
            STUN_READY_TIME=self.original.STUN_READY_TIME, -- immutable 3s stun cue
            RAMP_TIME=fastRamp and rampTarget or self.original.RAMP_TIME,
            CHARGE_TIME=movement and 4 or self.original.CHARGE_TIME -- requested native burst target; verify server result
        }
        local applied={}
        for key,value in pairs(wanted) do
            local owns=self.lastWritten[key]==nil or cfg[key]==self.lastWritten[key]
            if not owns then self.profileVerified=false end
            local did=owns and pcall(function() cfg[key]=value end)
            applied[key]=did and cfg[key]==value
            if applied[key] then self.lastWritten[key]=value end
        end
        -- The native STUN_READY_TIME table remains stock 3s. Only a
        -- verified Charge guard can have an earlier local boost input.
        self.configPatched=false
        self.rampTablePatched=fastRamp and applied.RAMP_TIME==true
        self.motionTablePatched=movement and applied.CHARGE_TIME==true
        if (fastRamp and not self.rampTablePatched)
            or (movement and not self.motionTablePatched) then
            self.stage="native config patch incomplete"
        elseif fastRamp and self.liveRampCount>0 then
            self.stage="Native fast startup ramp patched; server movement unverified"
        elseif movement and self.liveBurstCount>0 then
            self.stage="Native charged timer patched; server duration unverified"
        elseif on and seconds<3 and self.liveGuardCount>0 then
            self.stage="Native Charge gate patched; early server stun unverified"
        else
            self.stage="Client manual boost and ramp configured; native readbacks pending"
        end
        if self.profileVerified then self:prepareStart(riot,cfg,now) end
    end
    -- Preparation is only installed on the already-loaded, exact native module.
    -- No require of an uninitialised client, no replacement controller, no RPC.
    function o:restoreStartPreparation()
        local owned=self.startPreparation
        if not owned then return true end
        local read,current=pcall(function() return owned.module.start end)
        if not read then owned.restorePending=true return false end
        if current==owned.wrapper then
            pcall(function() owned.module.start=owned.original end)
            local verified,value=pcall(function() return owned.module.start end)
            if not verified or value==owned.wrapper then owned.restorePending=true return false end
        end
        self.startPreparation=nil
        return true
    end
    function o:prepareStart(riot,cfg,now)
        if self.startPreparation or self.disposed or now<(self.nextStartProbe or 0) then return end
        self.nextStartProbe=now+2
        local client=riot and riot:FindFirstChild("RiotShieldClient")
        local loaded=hub:api("getloadedmodules")
        local d=debug
        if not client or not client:IsA("ModuleScript") or type(loaded)~="function"
            or not d or type(d.getinfo)~="function" or type(d.getconstants)~="function"
            or type(d.getupvalues)~="function" then return end
        local listed,modules=pcall(loaded)
        if not listed or type(modules)~="table" then return end
        local found=false
        for i,module in ipairs(modules) do
            if i>4096 then break end
            if module==client then found=true break end
        end
        if not found then return end
        local ok,module=pcall(require,client)
        if not ok or type(module)~="table" or type(module.start)~="function" then return end
        local original=module.start
        local si,info=pcall(d.getinfo,original)
        local sc,constants=pcall(d.getconstants,original)
        local su,u=pcall(d.getupvalues,original)
        local source=si and type(info)=="table" and tostring(info.source or info.short_src or "") or ""
        if not sc or not su or type(constants)~="table" or type(u)~="table"
            or not source:find("RiotShieldClient",1,true) then return end
        local f,r=flagsOf(constants),shieldRemotes()
        if not r or not f.STUN_READY_TIME or not f.RAMP_TIME or not f.CHARGE_TIME
            or not f.CHARGE_EASE_TIME or not f.CharacterAdded or not f.Silenced
            or not f.Trapped or not f.GetPropertyChangedSignal or not f["Riot Shield"]
            or u[2]~=S.Players or u[3]~=cfg or u[10]~=tween or u[13]~=S.Run
            or u[14]~=r:FindFirstChild("WallContact") or u[15]~=r:FindFirstChild("Charge") then return end
        local descriptor={module=module,original=original,config=cfg}
        descriptor.wrapper=function(...)
            -- Every preparatory operation is protected; the native call itself
            -- remains outside pcall so its returns, yield and error are unchanged.
            pcall(function()
                if self.startPreparation==descriptor and (self.disposed or descriptor.restorePending) then
                    self:restoreStartPreparation()
                end
                if not self.disposed and self.startPreparation==descriptor
                    and module.start==descriptor.wrapper and self.config==cfg and self.profileVerified then
                    self.nextModule=0
                    self:patch(os.clock())
                    self.startPreparations+=1
                    self.scanRequested,self.nextGc,self.nextSlice=true,os.clock(),0
                end
            end)
            return original(...)
        end
        self.startPreparation=descriptor
        local wrote=pcall(function() module.start=descriptor.wrapper end)
        local verified,current=pcall(function() return module.start end)
        if wrote and verified and current==descriptor.wrapper then
            hub:record("shield.native-start-prepared",{source="exact-loaded-native-start",remoteCalls=0},false)
        else self:restoreStartPreparation() end
    end
    function o:captureContact(a,stage,now,force)
        if not a or a.character~=hub.player.Character then return end
        if not force and (now<self.nextContact or a.contactSamples>=8) then return end
        self.nextContact=now+.2
        local ok,data=pcall(function()
            local root=a.character:FindFirstChild("HumanoidRootPart")
            if not root then return nil end
            local nearest,nearestRoot,distance,nearestPlayer
            local players=S.Players:GetPlayers()
            for index,player in ipairs(players) do
                if index>64 then break end
                local character=player.Character
                local candidate=character and character:FindFirstChild("HumanoidRootPart")
                local killer=player~=hub.player and character and
                    ((player.Team and player.Team.Name=="Killer") or player:GetAttribute("RankedRole")=="Killer"
                    or (S.Tags and S.Tags:HasTag(character,"Killer")))
                if killer and candidate then
                    local d=(candidate.Position-root.Position).Magnitude
                    if not distance or d<distance then
                        nearest,nearestRoot,distance,nearestPlayer=character,candidate,d,player
                    end
                end
            end
            if not force and (not distance or distance>11) then return nil end
            local cfg=self.hitbox or self.config
            local result={attempt=a.id,stage=stage,age=a.ackAt and now-a.ackAt,
                serverStop=a.endReason,sequenceMatched=true,requestedReady=a.target,
                nativeChargeSeen=a.burstRequestedAt~=nil,distance=distance,
                physicalSpeed=Vector3.new(root.AssemblyLinearVelocity.X,0,root.AssemblyLinearVelocity.Z).Magnitude,
                geometryAvailable=false,serverEligibility="not-exposed"}
            if nearest then
                local localPoint=root.CFrame:PointToObjectSpace(nearestRoot.Position)
                result.targetOffset={x=localPoint.X,y=localPoint.Y,z=localPoint.Z}
                result.targetMorph=basic(nearest:GetAttribute("MorphedKiller"))
                local humanoid=nearest:FindFirstChildOfClass("Humanoid")
                result.targetAlive=humanoid and humanoid.Health>0 or false
                result.targetDead=nearestPlayer:GetAttribute("IsDead")==true
                result.targetState={}
                for _,key in ipairs({"IsStunned","Stunned","IsCarrying","Carrying","StunImmune","Invulnerable"}) do
                    result.targetState[key]=basic(nearest:GetAttribute(key))
                end
            end
            if cfg and type(cfg.killerCFrame)=="function" and type(cfg.collisionCFrame)=="function"
                and type(cfg.findHumanoidContact)=="function" and type(cfg.isValidWallPart)=="function" then
                local params=self.overlap
                if not params or self.overlapCharacter~=a.character then
                    params=OverlapParams.new()
                    params.FilterType=Enum.RaycastFilterType.Exclude
                    params.FilterDescendantsInstances={a.character}
                    params.MaxParts=32
                    self.overlap,self.overlapCharacter=params,a.character
                end
                local contacts=S.Workspace:GetPartBoundsInBox(cfg.killerCFrame(root),cfg.KILLER_SIZE,params)
                local killer,npc=cfg.findHumanoidContact(contacts,a.character)
                result.killerContact,result.npcContact=killer~=nil,npc~=nil
                result.contactQuerySaturated=#contacts>=32
                local probe
                local stop=a.nativeStop
                if stop and stop.character==a.character and debug and type(debug.getupvalue)=="function" then
                    local read,value=pcall(debug.getupvalue,stop.fn,20)
                    if read and typeof(value)=="Instance" and value:IsA("BasePart")
                        and value.Name=="RiotShieldWallProbe" and value.Parent then probe=value end
                end
                local walls=probe and S.Workspace:GetPartsInPart(probe,params)
                    or S.Workspace:GetPartBoundsInBox(cfg.collisionCFrame(root),cfg.COLLISION_SIZE,params)
                result.wallGeometry=probe and "native-collision-probe" or "bounding-box-estimate"
                result.wallContact=false
                for _,part in ipairs(walls) do
                    if cfg.isValidWallPart(part,a.character) then result.wallContact=true break end
                end
                result.wallQuerySaturated=#walls>=32
                result.nativeWallSuppressedByHumanoid=killer~=nil or npc~=nil
                result.geometryAvailable=true
            end
            if nearestRoot then
                for index,player in ipairs(players) do
                    if index>64 then break end
                    local char=player.Character
                    local carried=char and char:GetAttribute("IsCarried")==true
                    local carriedRoot=carried and char:FindFirstChild("HumanoidRootPart")
                    if carriedRoot and (carriedRoot.Position-nearestRoot.Position).Magnitude<=12 then
                        a.carried[char]=true
                    end
                end
            end
            return result
        end)
        if ok and data then
            a.contactSamples+=1
            -- Only the latest bounded geometry classification is retained;
            -- it can distinguish "killer overlap seen / server wall stop"
            -- from an actual server-confirmed killerstun. No new hit request.
            a.lastContact={
                observedAt=now,stage=stage,killerContact=data.killerContact==true,
                wallContact=data.wallContact==true,
                distance=data.distance,carrying=data.targetState
                    and data.targetState.IsCarrying==true or false,
                geometryAvailable=data.geometryAvailable==true}
            hub:record("shield.contact-snapshot",data,force==true)
        elseif not ok and not a.geometryError then
            a.geometryError=true
            hub:record("shield.contact-evidence-gap",{attempt=a.id,stage=stage,
                reason=tostring(data):sub(1,140)},false)
        end
    end
    function o:observeRelease(now)
        local a=self.rush
        -- A carried survivor could drop without a "killerstun" outcome. We
        -- therefore check *every matched native stop*, and never use the
        -- local animation as a success signal.
        if not a or not a.ended or not a.serverStopped or a.releaseChecked
            or not a.endAt or now-a.endAt<.8 then return end
        a.releaseChecked=true
        local tracked,released,cleared,hooked,unknown=0,0,0,0,0
        for char in pairs(a.carried) do
            tracked+=1
            if char.Parent then
                if char:GetAttribute("IsHooked")==true then hooked+=1
                elseif char:GetAttribute("IsCarried")==false then released+=1
                elseif char:GetAttribute("IsCarried")==nil then cleared+=1
                else unknown+=1 end
            else unknown+=1 end
        end
        local receiptAge=a.requestAt and a.endAt-a.requestAt
        local earlyContact=type(receiptAge)=="number" and receiptAge<2.90
        local data={attempt=a.id,tracked=tracked,released=released,
            clearedFlag=cleared,hooked=hooked,unknown=unknown,
            stopReason=a.endReason,elapsedFromRequest=receiptAge,
            nativeStunReceipt=a.endReason=="killerstun",
            subThreeSecondCandidate=earlyContact,attribution="timing-correlation-only"}
        self.carryOutcomeSummary=data
        if earlyContact and released>0 and a.endReason~="killerstun" then
            self.earlyCarryDropsObserved+=1
        end
        hub:record("shield.carry-outcome",data,true)
    end
    function o:newAttempt(character,sequence,now,source)
        self.epoch+=1
        local enabled,target=settings()
        local fastRamp=rampEnabled()
        local targetRamp=rampSeconds()
        local root=character and character:FindFirstChild("HumanoidRootPart")
        -- A pre-existing controller is not automatically owned by a new rush.
        local existing=source=="outgoing" and root and root:FindFirstChild("RushVelocity") or nil
        local ping
        local ok,v=pcall(function() return hub.player:GetNetworkPing() end)
        if ok and validNumber(v) and v>=0 and v<5 then ping=v end
        return {id=self.epoch,character=character,sequence=sequence,requestAt=now,
            requestNetworkPing=ping,diagnosticSchema="VD_SHIELD_WINDUP_V2",
            ackAt=nil,ended=false,source=source,target=enabled and target or 3,
            readyEnabled=enabled,motion=motionEnabled(),burstTarget=motionEnabled() and 4 or 3,
            boostLinkedToRamp=hub.cfg.assist.shieldBoostAfterRamp==true and fastRamp,
            nativeStunReadySeconds=3,
            fastRamp=fastRamp,rampTarget=fastRamp and targetRamp or 4,
            contactSamples=0,carried={},preexistingVelocity=existing}
    end
    function o:observeConstraint(now)
        local a=self.rush
        if not a or a.ended or not a.ackAt or a.constraint
            or a.character~=hub.player.Character or now-a.ackAt>5 then return end
        local root=a.character:FindFirstChild("HumanoidRootPart")
        local found=root and root:FindFirstChild("RushVelocity")
        if not found or found==a.preexistingVelocity
            or not found:IsA("LinearVelocity")
            or found.RelativeTo~=Enum.ActuatorRelativeTo.World
            or found.VelocityConstraintMode~=Enum.VelocityConstraintMode.Vector then return end
        -- Observed independently of optional steering; this exact object is
        -- the only one eligible for post-server-stop stale-velocity cleanup.
        a.constraint=found
        a.constraintObservedAt=now
        self.independentVelocityObservations+=1
        hub:record("shield.native-constraint-observed",
            {attempt=a.id,source="matched-accepted-active-rush",
             sinceAck=now-a.ackAt,steeringEnabled=hub.cfg.assist.shieldSteer},false)
    end
    function o:readNativeHeading(a,root,now)
        if self.rush~=a or not M.canApply(a,hub.player.Character,now)
            or a.serverStopped or not root or not a.constraint
            or a.constraint.Parent~=root or root:FindFirstChild("RushVelocity")~=a.constraint then
            return nil,"native-ownership-ended"
        end
        local controller=a.nativeController
        local d=debug
        if not controller or controller.character~=a.character or controller.root~=root
            or controller.constraint~=a.constraint or controller.sequence~=a.sequence
            or not d or type(d.getupvalues)~="function" then
            return nil,"waiting-for-native-controller"
        end
        local ok,u=pcall(d.getupvalues,controller.fn)
        if not ok or type(u)~="table" or u[1]~=true or u[2]~=root
            or u[5]~=a.constraint or u[16]~=controller.humanoid
            or u[29]~=a.character or u[30]~=a.sequence or not headingVector(u[17]) then
            return nil,"native-controller-ended"
        end
        -- Native impact prediction briefly owns a zero-velocity pause while
        -- the server answers WallContact. Never rotate or revive that pause.
        if u[4]~=nil then return nil,"native-impact-pause" end
        return u[17],"native-controller-ready"
    end
    function o:writeNativeHeading(a,root,heading,expected,now)
        if not headingVector(heading) then return false,"invalid-heading" end
        local current,reason=self:readNativeHeading(a,root,now)
        if not current or not expected or (current-expected).Magnitude>.001 then
            return false,current and "native-heading-changed" or reason
        end
        local d=debug
        if type(d.setupvalue)~="function" or type(d.getupvalue)~="function" then
            return false,"native-heading-write-unavailable"
        end
        local fn=a.nativeController.fn
        local wrote=pcall(d.setupvalue,fn,17,heading)
        local read,value=pcall(d.getupvalue,fn,17)
        if wrote and read and headingVector(value) and (value-heading).Magnitude<.001 then
            self.nativeHeadingWrites+=1
            return true
        end
        self.nativeHeadingFailures+=1
        return false,"native-heading-readback-failed"
    end
    function o:readNativeTiming(a,now)
        local controller=a and a.nativeController
        local d=debug
        if not a or not self.profileVerified or self.rush~=a or not a.ackAt or a.character~=hub.player.Character
            or not controller or controller.character~=a.character
            or controller.sequence~=a.sequence or controller.constraint~=a.constraint
            or not d or type(d.getupvalues)~="function" then return nil end
        local root=a.character:FindFirstChild("HumanoidRootPart")
        if root~=controller.root or not root or root.Parent~=a.character then return nil end
        local ok,u=pcall(d.getupvalues,controller.fn)
        if not ok or type(u)~="table" or type(u[1])~="boolean" or u[2]~=root
            or u[5]~=a.constraint or u[16]~=controller.humanoid
            or u[29]~=a.character or u[30]~=a.sequence
            or u[9]~=10 or u[10]~=17 or u[15]~=22
            or not validNumber(u[7]) or u[7]<0 or now-u[7]<-.05 or now-u[7]>40
            or not validNumber(u[8]) or u[8]<1.5 or u[8]>4
            or not validNumber(u[12]) or u[12]<3 or u[12]>4
            or (u[4]~=nil and not validNumber(u[4]))
            or (u[11]~=nil and (not validNumber(u[11]) or u[11]<u[7]
                or now-u[11]<-.05 or now-u[11]>40)) then return nil end
        local attached=a.constraint~=nil and a.constraint.Parent==root
            and root:FindFirstChild("RushVelocity")==a.constraint
        local velocity=root.AssemblyLinearVelocity
        local speed=velocity and validNumber(velocity.X) and validNumber(velocity.Z)
            and math.sqrt(velocity.X*velocity.X+velocity.Z*velocity.Z) or nil
        local state={at=now,active=u[1],paused=u[4]~=nil,constraintAttached=attached,
            rushStartedAt=u[7],rushAge=math.max(0,now-u[7]),chargeStartedAt=u[11],
            chargeAge=u[11] and math.max(0,now-u[11]) or nil,
            rampSeconds=u[8],burstSeconds=u[12],physicalSpeed=speed,gateClockMatched=false}
        local gate=a.nativeGate
        if gate and gate.character==a.character and gate.sequence==a.sequence then
            local gr,g=pcall(d.getupvalues,gate.fn)
            if gr and type(g)=="table" and g[7]==a.character and g[8]==a.sequence
                and g[6]==gate.remote and g[4]==u[7] and g[2]==u[11]
                and g[1]==u[1] and validNumber(g[5]) and g[5]>=1 and g[5]<=3 then
                state.gateClockMatched=true
                state.readySeconds=g[5]
            end
        end
        a.nativeRushStartedAt=u[7]
        if u[11] then a.nativeChargeStartedAt=u[11] end
        a.lastNativeReadback=state
        return state
    end
    function o:restoreStopObserver(a)
        local entry=a and a.stopObserver
        if not entry then return true end
        local d=debug
        if not d or type(d.getupvalue)~="function" or type(d.setupvalue)~="function" then
            entry.restorePending=true return false
        end
        local ok,current=pcall(d.getupvalue,entry.renderer,3)
        if not ok then entry.restorePending=true return false end
        if current==entry.wrapper then
            pcall(d.setupvalue,entry.renderer,3,entry.original)
            local verified,value=pcall(d.getupvalue,entry.renderer,3)
            if not verified or value==entry.wrapper then entry.restorePending=true return false end
        end
        -- A successfully read foreign replacement is never overwritten.
        a.stopObserver=nil
        self.stopObservers[a]=nil
        if not self.disposed and not a.ended and a.nativeController
            and a.nativeController.fn~=entry.renderer then
            self.scanRequested,self.nextGc,self.nextSlice=true,os.clock(),0
        end
        return true
    end
    function o:bindStopObserver(a,renderer,original)
        if a.stopObserver or self.disposed or not a.nativeStop or a.nativeStop.fn~=original then return end
        local d=debug
        if not d or type(d.getupvalue)~="function" or type(d.setupvalue)~="function" then return end
        local ok,current=pcall(d.getupvalue,renderer,3)
        if not ok or current~=original then return end
        local entry={renderer=renderer,original=original}
        entry.wrapper=function(...)
            local reason,localExpiry=...
            -- Observation cannot suppress a native stop, change its arguments,
            -- manufacture a return, or swallow an error from the original.
            pcall(function()
                if self.disposed and a.stopObserver==entry then self:restoreStopObserver(a) end
                if self.disposed or self.rush~=a or a.ended or a.stopObserver~=entry
                    or not a.nativeController or a.nativeController.fn~=renderer then return end
                local owned,value=pcall(d.getupvalue,renderer,3)
                if not owned or value~=entry.wrapper then return end
                local now=os.clock()
                local state=self:readNativeTiming(a,now)
                if not state or not state.active then return end
                if reason=="charged" and localExpiry==true and not a.localChargedExpiryAt then
                    a.localChargedExpiryAt=now
                    a.localChargedExpiryAge=state.chargeAge
                    a.localExpiryReadback=state
                end
                if not a.nativeLocalStopObserved then
                    a.nativeLocalStopObserved=true
                    hub:record("shield.native-local-stop",{attempt=a.id,reason=M.stopReason(reason),
                        localDurationExpiry=reason=="charged" and localExpiry==true,
                        nativeRushAge=state.rushAge,nativeChargeAge=state.chargeAge,
                        currentBurstSeconds=state.burstSeconds,constraintAttached=state.constraintAttached,
                        physicalSpeed=state.physicalSpeed,origin="owned-renderer-stop-call"},true)
                end
            end)
            return original(...)
        end
        -- Keep ownership even if an executor writes successfully and then its
        -- readback errors. Failed rollback remains tracked for a bounded retry.
        a.stopObserver=entry
        self.stopObservers[a]=true
        local wrote=pcall(d.setupvalue,renderer,3,entry.wrapper)
        local read,value=pcall(d.getupvalue,renderer,3)
        if not wrote or not read or value~=entry.wrapper then self:restoreStopObserver(a) end
    end
    function o:observeNativeTiming(now)
        local a=self.rush
        if not M.canApply(a,hub.player.Character,now) or now<(a.nextNativeReadback or 0) then return end
        a.nextNativeReadback=now+.05
        local state=self:readNativeTiming(a,now)
        if not state then return end
        if state.active and state.constraintAttached and not state.paused and state.rushAge<=3.75
            and not state.chargeAge and now>=(a.nextRampSample or 0)
            and (a.rampSamples or 0)<16 then
            a.nextRampSample=now+.21
            a.rampSamples=(a.rampSamples or 0)+1
            local root=a.character:FindFirstChild("HumanoidRootPart")
            local pos=root and root.Position
            local lastPos=a.lastRampPos
            local sampleGap=a.lastRampSampleAt and now-a.lastRampSampleAt or nil
            a.lastRampSampleAt=now
            if pos and not a.firstRampPos then a.firstRampPos=pos end
            if lastPos and pos then
                local dx,dz=pos.X-lastPos.X,pos.Z-lastPos.Z
                local distance=math.sqrt(dx*dx+dz*dz)
                if distance<15 and (not sampleGap or sampleGap<.7) then
                    a.rampTravelObserved=(a.rampTravelObserved or 0)+distance
                else
                    a.rampPathGaps=(a.rampPathGaps or 0)+1
                end
            end
            a.lastRampPos=pos
            local first=a.firstRampPos
            local displacement
            if first and pos then
                local dx,dz=pos.X-first.X,pos.Z-first.Z
                displacement=math.sqrt(dx*dx+dz*dz)
            end
            local commanded
            if a.constraint and state.constraintAttached then
                local vel=a.constraint.VectorVelocity
                if vel and validNumber(vel.X) and validNumber(vel.Z) then
                    commanded=math.sqrt(vel.X*vel.X+vel.Z*vel.Z)
                end
            end
            if state.physicalSpeed and state.physicalSpeed>=16.5 and not a.firstPhysical17Age then
                a.firstPhysical17Age=state.rushAge
            end
            a.rampNetDisplacement=displacement
            local desired=10+7*math.clamp(state.rushAge/math.max(a.rampTarget or 4,1.5),0,1)
            a.rampPhysicalPeak=math.max(a.rampPhysicalPeak or 0,state.physicalSpeed or 0)
            a.lastRampReadback=state.rampSeconds
            hub:record("shield.ramp-speed-sample",{
                attempt=a.id,rushAge=state.rushAge,sampleNumber=a.rampSamples,
                sampleGapSeconds=sampleGap,networkPingSeconds=a.requestNetworkPing,
                targetRampSeconds=a.rampTarget,
                nativeRampReadback=state.rampSeconds,
                nativeRampMatched=state.rampSeconds==a.rampTarget,
                theoreticalNativeSpeed=desired,
                physicalSpeed=state.physicalSpeed,nativeCommandedSpeed=commanded,
                physicalMinusNativeRequest=commanded and state.physicalSpeed
                    and state.physicalSpeed-commanded or nil,
                sampledNetDisplacement=displacement,
                samplePathGapCount=a.rampPathGaps or 0,
                firstPhysical17Age=a.firstPhysical17Age,
                measuredPathDistance=a.rampTravelObserved or 0,
                serverSpeedAcceptance="unknown",
                source="exact-native-RushVelocity-and-physical-assembly"},false)
            if state.rushAge>=a.rampTarget and not a.rampFinishLogged then
                a.rampFinishLogged=true
                hub:record("shield.ramp-target-reached",{
                    attempt=a.id,rushAge=state.rushAge,target=a.rampTarget,
                    nativeRampMatched=state.rampSeconds==a.rampTarget,
                    physicalSpeed=state.physicalSpeed,
                    firstPhysical17Age=a.firstPhysical17Age,
                    sampledPathDistance=a.rampTravelObserved or 0,
                    speed17Reached=(state.physicalSpeed or 0)>=16.5,
                    note="actual client physics; not independent server acceptance"},true)
            end
        end
        if not a.stockStun3Observed and state.rushAge>=3 and state.rushAge<=3.6 then
            a.stockStun3Observed=true
            hub:record("shield.stock-stun-cue-boundary",{
                attempt=a.id,nativeRushAge=state.rushAge,
                originalStunIndicatorDuration=a.indicatorLaunchSeconds,
                nativeIndicatorLaunchMatched=a.indicatorLaunchMatched==true,
                earlyBoostRequested=a.burstRequestedAt~=nil,
                chargedNativeAge=state.chargeAge,
                physicalSpeed=state.physicalSpeed,
                nativeRampSeconds=state.rampSeconds,
                stockReferenceSeconds=3,
                serverStunAccepted=false,
                note="locally elapsed original 3s; not evidence of a server stun"},true)
        end
        if a.burstRequestedAt and not a.ended
            and now-a.burstRequestedAt>=0 and now-a.burstRequestedAt<=1
            and now>=(a.nextBoostSample or 0) and (a.boostSamples or 0)<5 then
            a.boostSamples=(a.boostSamples or 0)+1
            a.nextBoostSample=now+.2
            hub:record("shield.early-boost-physical",{
                attempt=a.id,chargeAge=state.chargeAge,
                rushAge=state.rushAge,atOrAfterRamp=state.rushAge>=a.rampTarget,
                insideStockStunWindow=state.rushAge<3,
                nativeChargeFlagSeen=state.chargeAge~=nil,
                measuredSpeed=state.physicalSpeed,
                speed20Reached=(state.physicalSpeed or 0)>=20,
                chargedPhysicalMovementObserved=(state.physicalSpeed or 0)>=20
                    and state.chargeAge~=nil and state.constraintAttached,
                nativeControllerActive=state.active,
                constraintAttached=state.constraintAttached,
                nativePaused=state.paused,
                networkPingSeconds=a.requestNetworkPing,
                nativeRampSeconds=state.rampSeconds,
                chargedDurationReadback=state.burstSeconds,
                serverChargeAcknowledgement="not-exposed",
                note="client physical boost is not an accepted server stun"},false)
        end
        if state.active and state.constraintAttached and not state.paused and state.chargeAge
            and state.physicalSpeed and state.physicalSpeed>=20 then
            a.activeBurstObservedSeconds=math.max(a.activeBurstObservedSeconds or 0,state.chargeAge)
            if state.chargeAge>=3 and state.chargeAge<=4.2
                and now>=(a.nextBurstSample or 0) and (a.activeBurstSamplesPast3 or 0)<14 then
                a.nextBurstSample=now+.1
                a.activeBurstSamplesPast3=(a.activeBurstSamplesPast3 or 0)+1
                hub:record("shield.active-burst-sample",{attempt=a.id,nativeChargeAge=state.chargeAge,
                    physicalSpeed=state.physicalSpeed,currentBurstSeconds=state.burstSeconds,
                    nativeActive=true,constraintAttached=true,paused=false},false)
            end
        end
    end
    function o:onOutgoing(kind,args)
        local character=hub.player.Character
        local characterIndex=kind=="wall" and 2 or 1
        if not character or args[characterIndex]~=character then return end
        local now,sequence=os.clock(),basic(args[characterIndex+1])
        if sequence==nil then return end
        if kind=="wall" then
            local a=self.rush
            if not M.matches(a,character,sequence) or not M.canApply(a,character,now) then return end
            a.wallContactCount=(a.wallContactCount or 0)+1
            a.wallContactAt=now
            if a.wallContactCount<=4 then
                local state=self:readNativeTiming(a,now)
                hub:record("shield.native-wall-contact",{attempt=a.id,sequenceMatched=true,
                    nativeRushAge=state and state.rushAge,nativeChargeAge=state and state.chargeAge,
                    constraintAttached=state and state.constraintAttached,
                    source="observed-original-WallContact"},true)
            end
        elseif kind=="rush" then
            if M.matches(self.rush,character,sequence) and not self.rush.ended then return end
            -- A new native rush can follow a UI-toggle / item spawn faster
            -- than the normal 650ms configuration sampling interval.
            -- Do one bounded module-table read immediately, never await it
            -- or delay the game's original outgoing Rush request.
            if hub.cfg.assist.shieldCharge or hub.cfg.assist.shieldMotion
                or hub.cfg.assist.shieldFastRamp then
                self.nextModule=0
                self:patch(now)
            end
            -- Request native timing inspection immediately without delaying
            -- or replacing the game's actual outgoing Rush call.
            if hub.cfg.assist.shieldCharge or hub.cfg.assist.shieldMotion
                or hub.cfg.assist.shieldFastRamp then
                self.scanRequested=true
                self.nextGc=now
                self.nextSlice=now
            end
            local a=self:newAttempt(character,sequence,now,"outgoing")
            if M.canApply(self.rush,character,now) then self.pending=a else self.rush=a end
            self.last="Native rush requested; awaiting server"
            hub:record("shield.early-rush-request",{attempt=a.id,sequenceKnown=true,
                configured=a.target,diagnosticSchema=a.diagnosticSchema,
                nativeStartupRampSeconds=a.rampTarget,fastRampEnabled=a.fastRamp,
                manualBoostGateSeconds=a.target,boostLinkedToRamp=a.boostLinkedToRamp,
                chargedPhaseTargetSeconds=a.burstTarget,
                stockStunCueSeconds=3,networkPingSeconds=a.requestNetworkPing,
                manualPursuitKey="LeftAlt",qSteeringEnabled=hub.cfg.assist.shieldSteer==true,
                hasteEnabled=hub.cfg.assist.haste==true,
                hasteSuppressedDuringShield=true,
                source="native-remote-request",
                note="speed, manual boost, and original three-second stun are independently observed"},true)
        elseif kind=="charge" then
            local a=self.rush
            local matched=M.matches(a,character,sequence) and M.canApply(a,character,now)
            local state=matched and self:readNativeTiming(a,now) or nil
            if matched and not a.burstRequestedAt then
                a.burstRequestedAt=now
                a.burstAtChargeReadback=state
                a.burstPatchWasReady=state~=nil and state.active and state.constraintAttached
                    and not state.paused and state.burstSeconds==a.burstTarget
                    and state.chargeAge~=nil and state.chargeAge<=.25
                self:captureContact(a,"native-charge",now,true)
            end
            hub:record("shield.early-native-charge",{attempt=a and a.id,sameSequence=matched,
                nativeIndicatorLaunchSeen=a and a.indicatorLaunchAt~=nil,
                nativeIndicatorCueSeconds=a and a.indicatorLaunchSeconds,
                stockStunIndicatorSeconds=3,
                nativeBoostReadinessSeconds=a and a.target,
                nativeIndicatorLaunchMatched=a and a.indicatorLaunchMatched==true,
                nativeIndicatorVisualSamples=a and a.indicatorGradientSamples or 0,
                nativeIndicatorPreAck=a and a.indicatorLaunchPreAck==true,
                ageFromRequest=a and a.requestAt and now-a.requestAt or nil,
                ageFromAck=a and a.ackAt and now-a.ackAt or nil,
                currentBurstSeconds=state and state.burstSeconds,nativeChargeAge=state and state.chargeAge,
                nativeRushAge=state and state.rushAge,gateClockMatched=state and state.gateClockMatched or false,
                currentReadySeconds=state and state.readySeconds,constraintAttached=state and state.constraintAttached,
                currentReadbackVerified=a and a.burstPatchWasReady==true or false,
                rampTarget=a and a.rampTarget,
                observedNativeRampSeconds=state and state.rampSeconds,
                boostPressedAfterFastRamp=state and a and state.rushAge>=a.rampTarget or false,
                intendedBurstSeconds=a and a.burstTarget or (motionEnabled() and 4 or 3)},true)
        end
    end
    function o:onResult(accepted,value,character,sequence,now)
        if character~=hub.player.Character or (accepted~=true and accepted~=false) then return false end
        if sequence==nil then self.staleSignals+=1 return false end
        local a=M.matches(self.pending,character,sequence) and self.pending or self.rush
        if not M.matches(a,character,sequence) then
            -- Passive attachment can miss an outgoing request. A genuine local
            -- result may establish ownership only with no other live attempt.
            if M.canApply(self.rush,character,now) then self.staleSignals+=1 return false end
            if self.rush and self.rush.ended and self.rush.sequence==sequence then
                self.staleSignals+=1 return false
            end
            if self.rush and self.rush.character==character and validNumber(sequence)
                and validNumber(self.rush.sequence) and sequence<=self.rush.sequence then
                self.staleSignals+=1 return false
            end
            a=self:newAttempt(character,sequence,nil,"receipt-only")
        end
        if a.ended or a.ackAt then self.staleSignals+=1 return false end
        local cooldown=M.cooldownSeconds(value)
        hub:record("shield.cooldown-server-feedback",{attempt=a.id,numeric=cooldown~=nil,
            value=cooldown,accepted=accepted,likelySeconds=cooldown~=nil,
            source="RushResult argument 2"},true)
        if not accepted then
            a.ended,a.endAt,a.endReason=true,now,"request-rejected"
            if a==self.pending then self.pending=nil else self.rush=a end
            self.last="Server denied shield rush"
            return false
        end
        if M.canApply(self.rush,character,now) and self.rush~=a then
            self.rush.ended,self.rush.endAt,self.rush.endReason=true,now,"superseded-by-server-result"
        end
        self.rush,self.pending=a,nil
        a.ackAt=now
        self.nativeStop=nil
        self.acceptedRushes+=1
        self.cooldownRaw,self.cooldownOrigin=cooldown,"RushResult argument 2"
        self.cooldownReceivedAt,self.nextCooldownSample=now,now
        self.cooldownSamples,self.firstBarFullAt,self.barSeenEmpty=0,nil,false
        -- Do not force a redundant getgc() heap scan when the original
        -- outgoing-request scan is already underway. A one-time rescan after
        -- the exact native RushVelocity appears handles renderer discovery.
        if not self.scanHeap then
            self.scanRequested=true
            self.nextGc=now
        else
            -- A factory visited before ACK was not eligible to bind this
            -- attempt's tracks/gate. Recheck cached native functions first,
            -- without taking another heap snapshot or finishing 60k entries.
            local priority={}
            local added={}
            for fn,owner in pairs(self.knownFactories) do
                if owner==character then priority[#priority+1]=fn added[fn]=true end
                if #priority>=64 then break end
            end
            for fn in pairs(self.knownNative) do
                if not added[fn] then priority[#priority+1]=fn end
                if #priority>=128 then break end
            end
            -- The queue is popped from its end: exact factories first.
            local ordered={}
            for index=#priority,1,-1 do ordered[#ordered+1]=priority[index] end
            priority=ordered
            self.scanPriority,self.scanPriorityIndex=priority,#priority
            a.cachedFunctionsPrioritized=#priority
        end
        self.nextSlice=now
        self.last="Server accepted rush; stun readiness unverified"
        if hub.shieldSteer and hub.shieldSteer.onAccepted then hub.shieldSteer:onAccepted(a,now) end
        hub:record("shield.early-rush-accepted",{attempt=a.id,target=a.target,sequenceKnown=true,
            requestToAck=a.requestAt and now-a.requestAt or nil,tablePatched=self.configPatched,
            source=a.source},true)
        return true
    end
    function o:onStop(reason,character,sequence,now)
        if character~=hub.player.Character then return false end
        local a=self.rush
        if not M.matches(a,character,sequence) or not a.ackAt or a.ended then
            self.staleSignals+=1
            hub:record("shield.unmatched-stop",{reason=M.stopReason(reason),sequenceMatched=false},false)
            return false
        end
        reason=M.stopReason(reason)
        local elapsed=a.requestAt and now-a.requestAt
        local state=self:readNativeTiming(a,now)
        a.stopReadback=state
        a.stopOrigin=a.localChargedExpiryAt and a.localChargedExpiryAt<=now
            and "observed-local-expiry-before-inbound" or "inbound-without-observed-local-expiry"
        local candidate=reason=="killerstun" and validNumber(elapsed) and elapsed>=0 and elapsed<3
        -- This latch is synchronous and permanent for this accepted attempt.
        -- No constraint discovery, coast or delayed callback can reopen it.
        a.ended,a.endAt,a.endReason,a.serverStopped=true,now,reason,true
        self:restoreStartupTracks(a,"server-"..reason)
        if reason=="wall" then
            self.wallStopCount=(self.wallStopCount or 0)+1
            a.nextWallSample=now+.2
            a.wallSamples=0
            hub:record("shield.wall-stop",{attempt=a.id,
                nativeWallContactCount=a.wallContactCount or 0,
                fromRequest=elapsed,
                nativeConstraintMatched=state and state.constraintAttached or false,
                physicalSpeedAtStop=state and state.physicalSpeed,
                outcome="server-stop-wall-received-not-a-measured-self-stun"},true)
        end
        self:restoreStopObserver(a)
        self.lastStopReason=reason
        self.stoppedRushes+=1
        if reason=="killerstun" then self.serverStunCount+=1 end
        if hub.shieldSteer and hub.shieldSteer.onServerStop then
            hub.shieldSteer:onServerStop(a,reason,now)
        end
        self:captureContact(a,"server-stop",now,true)
        hub:record("shield.ramp-outcome",{
            attempt=a.id,configuredRamp=a.rampTarget,
            lastNativeRampReadback=state and state.rampSeconds or a.lastRampReadback,
            samples=a.rampSamples or 0,physicalPeak=a.rampPhysicalPeak,
            firstPhysical17Age=a.firstPhysical17Age,
            networkPingSeconds=a.requestNetworkPing,
            sampledPathGaps=a.rampPathGaps or 0,
            sampledNetDisplacement=a.rampNetDisplacement,
            startupTracksLocated=a.nativeStartupTracks~=nil,
            startupTrackSpeedEdits=a.startupTrackEditCount or 0,
            startupProgressSamples=a.startupProgressSamples or 0,
            observedPathDistance=a.rampTravelObserved or 0,
            nativeRushAge=state and state.rushAge,
            requestedCharge=a.burstRequestedAt~=nil,
            chargeAtRushAge=a.burstAtChargeReadback and a.burstAtChargeReadback.rushAge,
            actualEarlyBoostSamples=a.boostSamples or 0,
            serverStopReason=reason,serverStunReceipt=reason=="killerstun",
            note="native physics/readback and exact stop; server movement acceptance unproven"},true)
        if reason=="wall" and a.lastContact and a.lastContact.geometryAvailable
            and (state and state.rushAge and state.rushAge<3
                 or elapsed and elapsed<3) then
            hub:record("shield.early-contact-stop-classification",{
                attempt=a.id,serverReason="wall",
                nativeRushAge=state and state.rushAge,
                sinceRequest=elapsed,
                nativeChargeSeen=a.burstRequestedAt~=nil,
                killerGeometryObserved=a.lastContact.killerContact,
                wallGeometryObserved=a.lastContact.wallContact,
                killerDistance=a.lastContact.distance,
                carrierNearby=a.lastContact.carrying,
                note="client-local overlap does not prove a killer hit or stun"},true)
        end
        if reason=="charged" and a.burstRequestedAt then
            self.burstFinishedAge=now-a.burstRequestedAt
            self.lastBurstAttempt=a.id
            self.lastBurstPatchReady=a.burstPatchWasReady==true
            if self.lastBurstPatchReady and (a.activeBurstObservedSeconds or 0)>=3.8 then
                self.extendedBurstCandidates+=1
            end
            hub:record("shield.burst-stop-feedback",{attempt=a.id,sinceNativeCharge=self.burstFinishedAge,
                requestedDuration=a.burstTarget,sequenceMatched=true,
                localBurstTimerPatched=a.burstPatched==true,
                burstPatchBeforeNativeCharge=a.burstPatchWasReady==true,
                evidence=M.burstEvidence(self.burstFinishedAge,a.activeBurstObservedSeconds,a.localChargedExpiryAge,
                    a.localExpiryReadback and a.localExpiryReadback.burstSeconds),
                stopOrigin=a.stopOrigin,localChargedExpiryObserved=a.localChargedExpiryAt~=nil,
                localChargedExpiryAge=a.localChargedExpiryAge,activeBurstObservedSeconds=a.activeBurstObservedSeconds,
                activeBurstSamplesPast3=a.activeBurstSamplesPast3 or 0,
                nativeActiveAtReceipt=state and state.active,
                constraintAttachedAtReceipt=state and state.constraintAttached,
                currentBurstSeconds=state and state.burstSeconds,
                wallContactCount=a.wallContactCount or 0,
                note="Inbound receipt interval is not an independent server timer or active-speed duration"},true)
        end
        if candidate then self.serverEarlyReceipt=true end
        -- A real, matched early killerstun is the only acceptable candidate
        -- for evidence of an earlier server window. A successful local
        -- upvalue write *alone* never qualifies, and a late patch cannot
        -- explain an early stun.
        local timelyReady=candidate and a.readyEnabled and a.target<3
            and state~=nil and state.gateClockMatched and state.readySeconds==a.target
            and a.readyPatchAt~=nil and a.readyPatchAt<=now
            and a.readyPatchAt-state.rushStartedAt<=a.target
        local evidence=M.readinessEvidence(reason=="killerstun" and elapsed or nil,a.target,timelyReady)
        if evidence.underThree then self.underThreeStunReceipts+=1 end
        if evidence.withinSelectedWindow then
            local key=tostring(a.target)
            self.targetReceipts[key]=(self.targetReceipts[key] or 0)+1
        end
        local _,selected=settings()
        self.eligibleEarlyStunReceipts=self.targetReceipts[tostring(selected)] or 0
        self.lastTimingOutcome={
            attempt=a.id,earlyMatchedStun=candidate==true,
            patchedBeforeTarget=timelyReady==true,
            evidenceCount=self.eligibleEarlyStunReceipts,
            selectedWindowObserved=evidence.withinSelectedWindow,
            underThreeObserved=evidence.underThree,classification=evidence.classification,
            selectedSeconds=a.target,receiptAllowance=evidence.receiptAllowance,
            sinceNativeRush=state and state.rushAge,sinceOutgoingRush=elapsed,stopReason=reason,
            stopOrigin=a.stopOrigin,
            serverTimerProven=false
        }
        hub:record("shield.early-stun-evidence",self.lastTimingOutcome,true)
        self.lastAge=elapsed or (now-a.ackAt)
        self.last=reason=="killerstun" and "Server killerstun received; rescue is separate"
            or ("Server stop: "..reason)
        hub:record("shield.native-indicator-outcome",{
            attempt=a.id,selectedSeconds=a.target,
            indicatorNativeFunctionLocated=a.indicatorOriginal~=nil,
            indicatorLaunched=a.indicatorLaunchAt~=nil,
            indicatorCueSeconds=a.indicatorLaunchSeconds,
            stockStunIndicatorSeconds=3,boostInputTargetSeconds=a.target,
            indicatorLaunchMatched=a.indicatorLaunchMatched==true,
            indicatorVisualSamples=a.indicatorSamples or 0,
            nativeUIGradientFound=(a.indicatorGradientSamples or 0)>0,
            indicatorGradientSamples=a.indicatorGradientSamples or 0,
            nativeChargeRequested=a.burstRequestedAt~=nil,
            nativeGateReadbackSeconds=state and state.readySeconds,
            nativeGateClockMatched=state and state.gateClockMatched or false,
            nativeRushElapsed=state and state.rushAge,
            nativeChargeElapsed=state and state.chargeAge,
            chargedPhaseElapsed=a.burstRequestedAt and now-a.burstRequestedAt or nil,
            indicatorLaunchPreAck=a.indicatorLaunchPreAck==true,
            sinceOutboundRequest=elapsed,serverStopReason=reason,
            serverStunReceipt=reason=="killerstun",
            selectedWindowReceipt=evidence.withinSelectedWindow,
            stopOrigin=a.stopOrigin,
            note="local UI duration is distinct from actual server stun eligibility"},true)
        hub:record("shield.early-stop",{attempt=a.id,reason=reason,sequenceMatched=true,
            sinceRequest=elapsed,sinceAck=now-a.ackAt,nativeControls=true,
            candidateEarlyServerFeedback=candidate,target=a.target,
            earlyClientGateInstalled=a.readyPatched==true,
            readyPatchWithinRequestedWindow=a.readyPatchAt and a.requestAt
                and a.readyPatchAt-a.requestAt<=a.target or false,
            readyPatchElapsedFromAcceptance=a.readyPatchAt and a.readyPatchAt-a.ackAt or nil,
            burstPatchElapsedFromAcceptance=a.burstPatchAt and a.burstPatchAt-a.ackAt or nil,
            note="client patch timing is not server stun eligibility"},true)
        return true
    end
    function o:bind(now)
        if now<self.nextRemotes then return end
        self.nextRemotes=now+1
        local r=shieldRemotes()
        if not r then return end
        local response,stop=r:FindFirstChild("RushResult"),r:FindFirstChild("RushStop")
        if r~=self.remotesGroup or response~=self.resultRemote or stop~=self.stopRemote then
            if self.remoteScope then self.remoteScope:destroy() end
            self.remoteScope=scope:child()
            self.bound=setmetatable({},{__mode="k"})
            self.remotesGroup=r
        end
        self.resultRemote,self.stopRemote=response,stop
        for _,entry in ipairs({{response,"result"},{stop,"stop"}}) do
            local remote,kind=entry[1],entry[2]
            if remote and remote:IsA("RemoteEvent") and not self.bound[remote] then
                self.bound[remote]=true
                self.remoteScope:connect(remote.OnClientEvent,function(...)
                    local v=table.pack(...)
                    local handled
                    if kind=="result" then handled=self:onResult(v[1],v[2],v[3],basic(v[4]),os.clock())
                    else handled=self:onStop(v[1],v[2],basic(v[3]),os.clock()) end
                    if handled then
                        local args={}
                        for i=1,math.min(v.n,4) do args[tostring(i)]=basic(v[i]) end
                        hub:record("shield.server-signal",{name=kind=="result" and "RushResult" or "RushStop",
                            attempt=self.rush and self.rush.id,args=args},true)
                    end
                end)
            end
        end
    end

    function o:applyNativeRules(fn,ups,slots,character,now,enabled,selected,motion,a,fastRamp,rampTarget)
        local d=debug
        for _,rule in ipairs(slots) do
            local requested=readyKind(rule.kind) and selected or rampKind(rule.kind) and rampTarget or 4
            local shouldPatch=readyKind(rule.kind) and enabled and selected<3
                or rampKind(rule.kind) and fastRamp and rampTarget<4
                or burstKind(rule.kind) and motion
            local entries=self.nativePatches[fn]
            local prior=entries and entries[rule.index]
            local current=ups[rule.index]
            if shouldPatch and type(d.setupvalue)=="function" and (not prior or current==prior.last) then
                local wrote=current==requested or pcall(d.setupvalue,fn,rule.index,requested)
                local okRead,readback=pcall(d.getupvalue,fn,rule.index)
                if wrote and okRead and readback==requested then
                    entries=entries or {}
                    self.nativePatches[fn]=entries
                    entries[rule.index]={kind=rule.kind,original=prior and prior.original or rule.original,
                        last=requested,character=character}
                    if not prior or prior.last~=requested then
                        hub:record("shield.native-timer-upvalue",{kind=rule.kind,
                            slot=rule.index,from=current,to=requested,readbackVerified=true,
                            valueChanged=current~=requested,alreadyDesired=current==requested,
                            source="v11007 exact layout + current native identities"},true)
                    end
                    if M.canApply(a,character,now) and a.sequence~=nil then
                        if rule.kind=="burst" then
                            a.burstPatched=true
                            a.burstPatchAt=a.burstPatchAt or now
                        elseif rule.kind=="guard" then
                            a.readyPatched=true
                            a.readyPatchAt=a.readyPatchAt or now
                        elseif rampKind(rule.kind) then
                            a.rampPatched=true
                            a.rampPatchAt=a.rampPatchAt or now
                        end
                    end
                else self.introspectionError="Native timer write failed readback" end
            end
        end
    end
    -- Native RiotShieldClient's exact linked factory invokes its UIGradient
    -- indicator function as soon as a rush starts. Updating only a captured
    -- duration after that invocation cannot reschedule its existing tween.
    -- This attempt-owned wrapper adjusts the ORIGINAL native cue's duration
    -- immediately BEFORE that native function constructs its indicator.
    -- It never creates GUI objects, sends remotes or fabricates stun receipts.
    function o:prepareIndicatorFactory(factory,original,character)
        local existing=self.indicatorFactories[factory]
        if existing then return existing.original==original end
        local d=debug
        if not d or type(d.setupvalue)~="function" or type(d.getupvalue)~="function"
            or type(original)~="function" then return false end
        local owner={factory=factory,original=original,character=character}
        owner.wrapper=function(...)
            local now=os.clock()
            local on,selected,motion,fastRamp,rampTarget=effectiveSettings()
            -- The native indicator typically launches just BEFORE
            -- RushResult (~80-100ms in the rc40 live capture). An acknowledged
            -- rush is therefore not a valid prerequisite for correlating
            -- this callback. Prefer an active current request; if an old rush
            -- is still active, never borrow its indicator for a new pending
            -- request. The actual native call remains untouched.
            local a=self.rush
            if not a or a.ended then a=self.pending end
            local trusted=self.profileVerified and not self.disposed
                and self.indicatorFactories[factory]==owner
                and owner.character==hub.player.Character
            -- Observe the exact original UIGradient callback, never write its
            -- duration. A green 3-second native indicator must stay truthful.
            local readback
            local read,value=pcall(d.getupvalue,original,5)
            if read and validNumber(value) then readback=value end
            local synchronized=trusted and readback==3
            self.nativeIndicatorInvocations+=1
            if trusted and not synchronized then self.nativeIndicatorLaunchMismatches+=1 end
            local attemptOwned=a and a.character==character and not a.ended
                and a.sequence~=nil and validNumber(a.requestAt)
                and now>=a.requestAt and now-a.requestAt<=2.5
            if attemptOwned then
                a.indicatorLaunchAt=now
                a.indicatorOriginal=original
                a.indicatorLaunchSeconds=readback
                a.indicatorLaunchMatched=synchronized==true
                a.indicatorLaunchPreAck=a.ackAt==nil
                a.indicatorLaunchSource="exact-native-linked-factory"
            end
            hub:record("shield.native-indicator-launched",{
                attempt=attemptOwned and a.id or nil,
                beforeServerAck=attemptOwned and a.indicatorLaunchPreAck or nil,
                attemptOwned=attemptOwned==true,
                boostInputSeconds=on and selected or 3,stockStunIndicatorSeconds=3,
                nativeCueSeconds=readback,matched=synchronized==true,
                factoryOwned=self.indicatorFactories[factory]==owner,
                source="exact-native-RiotShieldClient-UIGradient",
                note="client native UI tween duration, not server stun eligibility"},true)
            return original(...)
        end
        local wrote=pcall(d.setupvalue,factory,9,owner.wrapper)
        local read,current=pcall(d.getupvalue,factory,9)
        if not wrote or not read or current~=owner.wrapper then
            -- Best-effort restore if the slot remains ours. Never clobber a
            -- replacement callback introduced by the game.
            if read and current==owner.wrapper then pcall(d.setupvalue,factory,9,original) end
            return false
        end
        self.indicatorFactories[factory]=owner
        self.nativeIndicatorPrepared+=1
        hub:record("shield.native-indicator-factory-prepared",{
            sequenceKnown=self.rush and self.rush.sequence~=nil or false,
            source="verified-native-factory-slot-9",initialDuration=3},false)
        return true
    end
    -- Passive, bounded inspection of the native UIGradient captured by its
    -- OWN indicator function. Avoid unrelated PlayerGui scans or arbitrary
    -- gradients: only objects reachable from exact native cue upvalues count.
    local function indicatorVisualSnapshot(original)
        local d=debug
        if not original or not d or type(d.getupvalues)~="function" then
            return nil,"native-cue-not-known" end
        local ok,ups=pcall(d.getupvalues,original)
        if not ok or type(ups)~="table" then return nil,"cue-upvalues-unavailable" end
        local checked=0
        local function visit(value)
            if checked>=48 or typeof(value)~="Instance" then return nil end
            checked+=1
            if value:IsA("UIGradient") then
                local parent=value.Parent
                local visible=nil
                if parent and parent:IsA("GuiObject") then visible=parent.Visible end
                local offset=value.Offset
                return {offsetX=offset.X,offsetY=offset.Y,
                    enabled=value.Enabled,parentClass=parent and parent.ClassName,
                    parentVisible=visible}
            end
            if not value:IsA("GuiObject") and not value:IsA("BillboardGui")
                and not value:IsA("ScreenGui") then return nil end
            local all=value:GetDescendants()
            for i=1,math.min(#all,24) do
                local candidate=visit(all[i])
                if candidate then return candidate end
            end
            return nil
        end
        for index=1,3 do
            local value=ups[index]
            local found=visit(value)
            if found then return found,"exact-native-cue-upvalue" end
            if type(value)=="table" then
                local n=0
                for _,child in pairs(value) do
                    n+=1 if n>8 then break end
                    local sub=visit(child)
                    if sub then return sub,"exact-native-cue-table" end
                end
            end
        end
        return nil,"native-indicator-gradient-not-exposed"
    end
    function o:observeNativeIndicator(now)
        local a=self.rush
        if not M.canApply(a,hub.player.Character,now) or not a.readyEnabled
            or a.target>=3 or a.burstRequestedAt
            or (a.indicatorSamples or 0)>=22 then return end
        local state=self:readNativeTiming(a,now)
        local age=state and state.rushAge
            or a.ackAt and now-a.ackAt or 0
        if age>4.15 or now<(a.nextIndicatorSample or 0) then return end
        a.nextIndicatorSample=now+.16
        a.indicatorSamples=(a.indicatorSamples or 0)+1
        self.nativeIndicatorSamples+=1
        local visual,source=indicatorVisualSnapshot(a.indicatorOriginal)
        if visual then
            self.nativeIndicatorGradientSamples+=1
            a.indicatorGradientSamples=(a.indicatorGradientSamples or 0)+1
        end
        local gateSeconds=state and state.readySeconds or nil
        local matchingGate=state and state.gateClockMatched and gateSeconds==a.target or false
        local launched=a.indicatorLaunchAt~=nil
        local nativeCueMatched=a.indicatorLaunchMatched==true
        local reached=age>=3
        if reached and not a.indicatorTargetLogged then
            a.indicatorTargetLogged=true
            hub:record("shield.native-indicator-selected-boundary",{
                attempt=a.id,age=age,target=3,boostInputTarget=a.target,
                actualNativeCueLaunch=launched,
                nativeCueMatched=nativeCueMatched,
                nativeGateMatched=matchingGate,
                visualObservable=visual~=nil,source=source,
                note="selected client boundary; NOT a server killer-stun receipt"},true)
        end
        hub:record("shield.native-indicator-visual-sample",{
            attempt=a.id,age=age,target=3,boostInputTarget=a.target,
            exactFactoryReady=self.nativeIndicatorPrepared>0,
            launchSeen=launched,launchDuration=a.indicatorLaunchSeconds,
            launchMatched=nativeCueMatched,
            gateReadySeconds=gateSeconds,gateClockMatched=matchingGate,
            nativeGui=visual,source=source,
            note="passive gradient readback; pixel drawing and server stun unverified"},false)
    end
    -- A heap snapshot is requested on controller/setting changes and acceptance,
    -- never at 1Hz for the entire round. Inspection is sliced into small budgets.
    -- Timer slots must match the disassembled layout and live native identities.
    function o:patchNativeClosures(now)
        local enabled,selected,motion,fastRamp,rampTarget=effectiveSettings()
        local character=hub.player.Character
        local root=character and character:FindFirstChild("HumanoidRootPart")
        local r=shieldRemotes()
        local d=debug
        local settingKey=tostring(enabled)..":"..tostring(selected)..":"..tostring(motion)
            ..":"..tostring(fastRamp)..":"..tostring(rampTarget)
        if self.scanCharacter~=character or self.scanSettings~=settingKey then
            self.scanCharacter,self.scanSettings=character,settingKey
            self.scanHeap,self.scanIndex=nil,0
            self.scanPriority,self.scanPriorityIndex=nil,0
            self.scanRequested,self.nextGc=true,now
        end
        -- Restore the exact original native indicator callback on a changed
        -- character or disabled early timing, even if shield motion remains
        -- enabled. This prevents stale visual-timing ownership.
        if not enabled or selected>=3 or not self.profileVerified then
            for factory,owned in pairs(self.indicatorFactories) do
                local ok,current=pcall(d.getupvalue,factory,9)
                if ok and current==owned.wrapper then
                    pcall(d.setupvalue,factory,9,owned.original)
                end
                self.indicatorFactories[factory]=nil
            end
        else
            for factory,owned in pairs(self.indicatorFactories) do
                if owned.character~=character then
                    local ok,current=pcall(d.getupvalue,factory,9)
                    if ok and current==owned.wrapper then
                        pcall(d.setupvalue,factory,9,owned.original)
                    end
                    self.indicatorFactories[factory]=nil
                end
            end
        end
        -- Restore only values this instance still owns, even while disabled.
        for fn,entries in pairs(self.nativePatches) do
            for index,entry in pairs(entries) do
                local keep=self.profileVerified and entry.character==character and
                    (readyKind(entry.kind) and enabled and selected<3
                        or rampKind(entry.kind) and fastRamp and rampTarget<4
                        or burstKind(entry.kind) and motion)
                if not keep then
                    if d and type(d.getupvalue)=="function" and type(d.setupvalue)=="function" then
                        local ok,current=pcall(d.getupvalue,fn,index)
                        if ok and current==entry.last then pcall(d.setupvalue,fn,index,entry.original) end
                    end
                    entries[index]=nil
                end
            end
            if not next(entries) then self.nativePatches[fn]=nil end
        end
        -- Controller ownership and cleanup are required with experimental
        -- timers OFF too. Discovery is read-only unless a selected timing or
        -- an active bounded steering correction explicitly owns a write.
        if not self.profileVerified or not root or not r or not hub:roundActive()
            or not character:FindFirstChild("Riot Shield") then
            self.scanHeap,self.scanIndex=nil,0
            self.scanPriority,self.scanPriorityIndex=nil,0
            self.liveGuardCount,self.liveCueCount,self.liveRampCount,self.liveBurstCount=0,0,0,0
            return
        end
        if not d or type(d.getinfo)~="function" or type(d.getconstants)~="function"
            or type(d.getupvalues)~="function" or type(d.getupvalue)~="function" then
            self.introspectionError="Exact native controller introspection unavailable"
            return
        end
        if self.scanRequested and not self.scanHeap and now>=self.nextGc then
            local getGC=hub:api("getgc")
            if not getGC then self.introspectionError="getgc unavailable; native timings retained" return end
            local began=os.clock()
            local ok,heap=pcall(getGC,false)
            self.scanMaxSeconds=math.max(self.scanMaxSeconds,os.clock()-began)
            if not ok or type(heap)~="table" then self.introspectionError="getgc failed" return end
            local priority={}
            for cached in pairs(self.knownNative) do priority[#priority+1]=cached end
            self.scanPriority,self.scanPriorityIndex=priority,#priority
            self.scanHeap,self.scanIndex,self.scanChecked=heap,#heap,0
            self.scanRequested=false
            self.scanCount+=1
            self.scanCandidates=0
        end
        if not self.scanHeap or now<self.nextSlice then return end
        local a=self.rush
        local eligible=M.canApply(a,character,now)
        local pendingNative=a and a.character==character and a.requestAt and not a.ended
            and not a.ackAt and now-a.requestAt<2.5
        local urgent=(eligible or pendingNative) and (
            enabled and selected<3 and not a.readyPatched
            or eligible and motion and not a.burstPatched
            or eligible and fastRamp and rampTarget<4 and not a.rampPatched
            or eligible and not a.nativeController
            or eligible and fastRamp and not a.nativeStartupTracks
                and now-a.ackAt<rampTarget+.25)
        self.nextSlice=now+(urgent and .014 or .032)
        if urgent then self.urgentSlices+=1 end
        local refs={character=character,root=root,constraint=a and a.constraint,
            humanoid=character:FindFirstChildOfClass("Humanoid"),
            charge=r:FindFirstChild("Charge"),wallContact=r:FindFirstChild("WallContact"),tween=tween,
            run=S.Run,hitbox=self.hitbox,player=hub.player,
            rushStartedAt=eligible and a.nativeRushStartedAt or nil,
            sequence=a and a.character==character and not a.ended and a.sequence or nil}
        local began,inspected=os.clock(),0
        local budget=urgent and .0023 or .0015
        local limit=urgent and 2200 or 1200
        while (self.scanPriorityIndex>0 or self.scanIndex>0)
            and self.scanChecked<60500 and inspected<limit do
            if inspected%32==0 and os.clock()-began>=budget then break end
            local fn
            if self.scanPriorityIndex>0 then
                fn=self.scanPriority[self.scanPriorityIndex]
                self.scanPriorityIndex-=1
                self.cachedNativeChecks+=1
            else
                fn=self.scanHeap[self.scanIndex]
                self.scanIndex-=1
            end
            self.scanChecked+=1 inspected+=1
            if type(fn)=="function" then
                local okInfo,info=pcall(d.getinfo,fn)
                local source=okInfo and type(info)=="table" and tostring(info.source or info.short_src or "") or ""
                if source:find("RiotShieldClient",1,true) then
                    self.knownNative[fn]=true
                    local okConstants,constants=pcall(d.getconstants,fn)
                    local okUps,ups=pcall(d.getupvalues,fn)
                    if okConstants and okUps and type(ups)=="table" then
                        local slots=M.selectNativeSlots(constants,source,ups,refs)
                            or M.selectNativeCaptures(constants,source,ups,refs)
                        if slots then
                            self.scanCandidates+=1
                            if eligible and M.selectNativeHeading(constants,source,ups,refs) then
                                if not a.nativeController or a.nativeController.fn~=fn then
                                    self:restoreStopObserver(a)
                                    a.nativeController={fn=fn,character=character,root=root,
                                        constraint=refs.constraint,sequence=a.sequence,humanoid=refs.humanoid}
                                    -- A guard visited before this renderer must be
                                    -- revisited with the actual native start clock.
                                    self.scanRequested,self.nextGc=true,now
                                    self.nativeHeadingBindings+=1
                                    hub:record("shield.native-heading-bound",{attempt=a.id,
                                        slot=17,source="native-facing-velocity-and-collision-heading",
                                        timersEnabled=enabled or motion or fastRamp},false)
                                end
                                if validNumber(ups[7]) then
                                    a.nativeRushStartedAt=ups[7]
                                    refs.rushStartedAt=ups[7]
                                end
                            end
                            if eligible and slots[1].kind=="guard" then
                                a.nativeGate={fn=fn,character=character,sequence=a.sequence,remote=refs.charge}
                            end
                            if slots[1].kind=="ramp" and type(ups[3])=="function"
                                and M.canApply(a,character,now) then
                                -- The active renderer directly captures its own
                                -- stop function. Do not choose a stale same-character
                                -- controller merely because its name matches.
                                local stopFn=ups[3]
                                if a.stopObserver and stopFn==a.stopObserver.wrapper then
                                    stopFn=a.stopObserver.original
                                end
                                local si,infoStop=pcall(d.getinfo,stopFn)
                                local sc,constantsStop=pcall(d.getconstants,stopFn)
                                local su,upvaluesStop=pcall(d.getupvalues,stopFn)
                                local sourceStop=si and type(infoStop)=="table"
                                    and tostring(infoStop.source or infoStop.short_src or "") or ""
                                if sc and su and M.selectNativeStop(constantsStop,sourceStop,upvaluesStop,refs) then
                                    a.nativeStop={fn=stopFn,character=character,root=root}
                                    self.nativeStop=a.nativeStop
                                    self:bindStopObserver(a,fn,stopFn)
                                end
                            end
                            self:applyNativeRules(fn,ups,slots,character,now,enabled,selected,motion,a,fastRamp,rampTarget)
                            if slots[1].kind=="factory-ramp" then
                                self.knownFactories[fn]=character
                                -- Follow only the exact native factory's own children;
                                -- a same-character stale animation closure is not enough.
                                local startFn,resumeFn=ups[16],ups[29]
                                local sr,startUps=pcall(d.getupvalues,startFn)
                                local rr,resumeUps=pcall(d.getupvalues,resumeFn)
                                if sr and rr and type(startUps)=="table" and type(resumeUps)=="table"
                                    and type(startUps[7])=="function" and startUps[7]==resumeUps[14] then
                                    local verifiedStart,verifiedResume=false,false
                                    for _,linked in ipairs({{startFn,"start-anims",startUps},{resumeFn,"resume-anims",resumeUps},
                                        {ups[9],"indicator"}}) do
                                        local li,infoChild=pcall(d.getinfo,linked[1])
                                        local lc,constantsChild=pcall(d.getconstants,linked[1])
                                        local lu,childUps=true,linked[3]
                                        if not childUps then lu,childUps=pcall(d.getupvalues,linked[1]) end
                                        local childSource=li and type(infoChild)=="table"
                                            and tostring(infoChild.source or infoChild.short_src or "") or ""
                                        if lc and lu and type(childUps)=="table" then
                                            local childRefs={character=character,root=root,tween=tween,
                                                linkedKind=linked[2],tracks=ups[36],specs=ups[37],player=hub.player,
                                                fov=ups[13],onStunReady=startUps[7],rushStartedAt=ups[2]}
                                            local childSlots=linked[2]=="indicator"
                                                and M.selectNativeSlots(constantsChild,childSource,childUps,childRefs)
                                                or M.selectNativeCaptures(constantsChild,childSource,childUps,childRefs)
                                            if childSlots then
                                                if linked[2]=="start-anims" then verifiedStart=true end
                                                if linked[2]=="resume-anims" then verifiedResume=true end
                                                self:applyNativeRules(linked[1],childUps,childSlots,character,now,enabled,selected,motion,a,fastRamp,rampTarget)
                                                if linked[2]=="indicator" and childSlots[1].kind=="cue" then
                                                    if eligible and a and a.character==character
                                                        and not a.indicatorOriginal then
                                                        -- An already-launched first rush cannot be
                                                        -- retimed retroactively. Retain its exact
                                                        -- native callback for post-match diagnosis.
                                                        a.indicatorOriginal=linked[1]
                                                        a.indicatorDiscoveredAfterLaunch=true
                                                    end
                                                    if enabled and selected<3 then
                                                        self:prepareIndicatorFactory(fn,linked[1],character)
                                                    end
                                                end
                                            end
                                        end
                                    end
                                    if eligible and a and a.fastRamp and verifiedStart and verifiedResume
                                        and startUps[2]==ups[36] and resumeUps[2]==ups[36]
                                        and a.nativeStartupTracks~=ups[36] then
                                        a.nativeStartupTracks=ups[36]
                                        hub:record("shield.native-startup-tracks-bound",{
                                            attempt=a.id,sinceAck=now-a.ackAt,
                                            exactFactoryAndBothChildren=true,
                                            cachedFunctionsPrioritized=a.cachedFunctionsPrioritized or 0},false)
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        self.scanMaxSeconds=math.max(self.scanMaxSeconds,os.clock()-began)
        local counts={guard=0,cue=0,ramp=0,burst=0}
        for _,entries in pairs(self.nativePatches) do
            for _,entry in pairs(entries) do
                if entry.character==character then counts[entry.kind]=(counts[entry.kind] or 0)+1 end
            end
        end
        self.liveGuardCount,self.liveCueCount,self.liveRampCount,self.liveBurstCount=counts.guard,counts.cue,counts.ramp,counts.burst
        self.capturePatchCounts=counts
        if (self.scanPriorityIndex<=0 and self.scanIndex<=0) or self.scanChecked>=60500 then
            self.scanHeap,self.scanIndex=nil,0
            self.scanPriority,self.scanPriorityIndex=nil,0
            hub:record("shield.native-timing-scan",{guard=counts.guard,cue=counts.cue,ramp=counts.ramp,
                burst=counts.burst,candidates=self.scanCandidates,scanned=self.scanChecked,
                maxSliceSeconds=self.scanMaxSeconds,constantWrites=0},false)
        end
    end
    -- Two-phase, attempt-owned cleanup. First offer the exact native stop
    -- closure .25s normally (.18s after an accepted wall stop). If the
    -- exact old controller remains .65s normally (.50s for a wall), remove
    -- only that stale local constraint. Preserve native stun/slow locks.
    function o:cleanupStopped(now)
        local a=self.rush
        local wallGrace=a and a.endReason=="wall"
        local nativeGrace=wallGrace and .18 or .25
        if not a or not a.ended or not a.serverStopped or not a.ackAt or not a.endAt
            or a.character~=hub.player.Character or now-a.endAt<nativeGrace
            or (a.endReason~="wall" and a.endReason~="killerstun"
                and a.endReason~="charged") then return end
        local root=a.character:FindFirstChild("HumanoidRootPart")
        local constraint=a.constraint
        local function originalStillPresent()
            return root and root.Parent==a.character and constraint and constraint.Parent==root
                and root:FindFirstChild("RushVelocity")==constraint and self.rush==a
                and a.character==hub.player.Character and a.ended and a.serverStopped
                and constraint:IsA("LinearVelocity")
        end
        if not a.cleanupChecked then
            a.cleanupChecked=true
            if not originalStillPresent() then
                hub:record("shield.stop-cleanup",{attempt=a.id,nativeConstraintGone=true},false)
                return
            end
            local descriptor=a.nativeStop
            local d=debug
            local valid=descriptor and descriptor.character==a.character and descriptor.root==root
            if valid and d and type(d.getupvalue)=="function" then
                local ok,active=pcall(d.getupvalue,descriptor.fn,6)
                valid=ok and active==true
            else valid=false end
            if valid then
                local ok,err=pcall(descriptor.fn,a.endReason)
                self.nativeCleanupCalls+=1
                hub:record("shield.stop-cleanup",{attempt=a.id,nativeCleanupCalled=true,
                    ok=ok,nativeConstraintGone=constraint.Parent==nil,
                    error=not ok and tostring(err):sub(1,120) or nil},true)
            else
                hub:record("shield.stop-cleanup",{attempt=a.id,nativeCleanupAvailable=false,
                    reason="No verified active native stop closure; awaiting stale-velocity grace"},true)
            end
        end
        local staleGrace=wallGrace and .50 or .65
        if a.staleCleanupChecked or now-a.endAt<staleGrace or not originalStillPresent() then return end
        a.staleCleanupChecked=true
        -- Destroy does not claim a server stun or alter the authoritative
        -- cooldown. It can only release a client-side velocity controller
        -- that is still attached after the matching server stop.
        local ok,err=pcall(function() constraint:Destroy() end)
        if ok and not constraint.Parent then self.staleVelocityRemoved+=1
        else self.staleVelocityRemovalFailures+=1 end
        hub:record("shield.stale-velocity-cleanup",{attempt=a.id,
            serverReason=a.endReason,removed=ok and constraint.Parent==nil,
            afterStop=now-a.endAt,mode="matching-old-native-constraint-only",
            error=not ok and tostring(err):sub(1,120) or nil},true)
    end
    -- Report slow movement *after* a matched server stop, including
    -- crawling at 1-4 studs/s. Observations must not release a valid
    -- native animation, action lock, slow debuff, or survivor state.
    function o:observePostStopSlow(now)
        local a=self.rush
        if a and a.ended and a.serverStopped and a.endReason=="wall"
            and a.character==hub.player.Character and a.endAt
            and now>=(a.nextWallSample or math.huge)
            and (a.wallSamples or 0)<7 and now-a.endAt<=2 then
            a.wallSamples=(a.wallSamples or 0)+1
            a.nextWallSample=now+.23
            local root=a.character:FindFirstChild("HumanoidRootPart")
            local hum=a.character:FindFirstChildOfClass("Humanoid")
            local actions=a.character:FindFirstChild("CheckInterractable")
            local controller=hub.assist and hub.assist.controller
            local physical=root and root.AssemblyLinearVelocity
            hub:record("shield.wall-recovery-sample",{
                attempt=a.id,afterStop=now-a.endAt,
                nativeConstraintAttached=root and root:FindFirstChild("RushVelocity")~=nil,
                physicalSpeed=physical and
                    Vector3.new(physical.X,0,physical.Z).Magnitude or nil,
                walkSpeed=hum and hum.WalkSpeed or nil,
                moving=hum and hum.MoveDirection.Magnitude>.35 or false,
                rootAnchored=root and root.Anchored or false,
                hitAnimation=controller and controller.isHitAnimating or false,
                movementLocked=controller and controller.cantupdatespeed or false,
                actionBusy=actions and (actions:GetAttribute("isDroppingPallet")
                    or actions:GetAttribute("isVaulting")) or false,
                explicitSlow=a.character:GetAttribute("Slow") or
                    a.character:GetAttribute("Slowserver"),
                note="passive-post-wall-observation-no-server-stun-timer-inference"},false)
        end
        if not a or not a.ended or not a.serverStopped or not a.endAt
            or a.slowReported or a.character~=hub.player.Character then return end
        local function resetSample() a.slowFirstAt,a.slowLastAt=nil,nil end
        local age=now-a.endAt
        if age<.85 or age>8 then resetSample() return end
        local root=a.character:FindFirstChild("HumanoidRootPart")
        local hum=a.character:FindFirstChildOfClass("Humanoid")
        if not root or not hum or hum.Health<=0 or hum.MoveDirection.Magnitude<.35
            or root.Anchored then resetSample() return end
        local actions=a.character:FindFirstChild("CheckInterractable")
        for _,key in ipairs({"isVaulting","isSliding","isDroppingPallet","isRepairing",
            "isHealing","isUnhooking","isExiting"}) do
            if actions and actions:GetAttribute(key)==true then resetSample() return end
        end
        for _,key in ipairs({"Rooted","MovementLocked","Immobile","Trapped","Ragdolled",
            "IsCarried","IsHooked","IsBeingHealed","IsUnhooking","Chained"}) do
            if a.character:GetAttribute(key)==true then resetSample() return end
        end
        local controller=hub.assist and hub.assist.controller
        if controller and controller.character==a.character
            and (controller.cantupdatespeed or controller.isVaulting or controller.isSlideingPallet
                or controller.isDroppingPallet or controller.isHitAnimating) then resetSample() return end
        if hub.actionOwner and hub.actionOwner.untilAt and hub.actionOwner.untilAt>now then resetSample() return end
        local speed=Vector3.new(root.AssemblyLinearVelocity.X,0,root.AssemblyLinearVelocity.Z).Magnitude
        local walk=hum.WalkSpeed
        if not validNumber(walk) or not validNumber(speed)
            or speed>=math.min(4,math.max(2.8,walk*.4)) then resetSample() return end
        if a.slowLastAt and now-a.slowLastAt>.35 then resetSample() end
        a.slowFirstAt=a.slowFirstAt or now
        a.slowLastAt=now
        if now-a.slowFirstAt<.5 then return end
        a.slowReported=true
        self.postStopSlowReports+=1
        local attr={}
        for _,key in ipairs({"Rooted","MovementLocked","Immobile","PaceCap","Trapped",
            "Ragdolled","IsCarried","IsHooked","IsBeingHealed","Sprinting","Aiming"}) do
            attr[key]=a.character:GetAttribute(key)
        end
        local constraint=root:FindFirstChild("RushVelocity")
        hub:record("shield.poststop-slow",{
            attempt=a.id,stopReason=a.endReason,afterStop=age,walkSpeed=walk,
            continuousSlowSeconds=now-a.slowFirstAt,nativeActionExcluded=true,
            physicalSpeed=speed,moveIntent=hum.MoveDirection.Magnitude,
            nativeVelocityPresent=constraint~=nil,
            exactOldVelocityPresent=constraint~=nil and constraint==a.constraint,
            staleCleanupComplete=a.staleCleanupChecked==true,
            oldConstraintTracked=a.constraint~=nil,
            autoRotate=hum.AutoRotate,rootAnchored=root.Anchored,
            flags=attr,actionOwner=hub.actionOwner and hub.actionOwner.owner or nil,
            category="poststop-slow-observation-not-verified-cause"},true)
    end
    -- ItemFrame's Bar is the recharge UI, distinct from the rush-stun
    -- readiness billboard. Observe bounded samples after server RushResult.
    -- This never writes the cooldown bar or assumes it uses shield-specific
    -- data if the player switches items.
    function o:observeCooldown(now)
        if not self.cooldownReceivedAt or now-self.cooldownReceivedAt>75
            or now<self.nextCooldownSample then return end
        self.nextCooldownSample=now+2
        local playerGui=hub.player:FindFirstChildOfClass("PlayerGui")
        local item=playerGui and playerGui:FindFirstChild("ItemFrame",true)
        local gui=item and (item:FindFirstChild("Gui",true) or item:FindFirstChild("Gui-mob",true))
        local bar=gui and gui:FindFirstChild("Bar",true)
        if not bar or not bar:IsA("GuiObject") then return end
        local progress=bar.Size.X.Scale
        -- Real match rc21: every one of 148 'progress' samples was 1.73,
        -- which is a UI layout scale, not normalized recharge progress.
        -- Do not flood the recorder or claim bar completion on this value.
        if not validNumber(progress) or progress<0 or progress>1 then
            if self.badCooldownBarValue~=progress then
                self.badCooldownBarValue=progress
                hub:record("shield.cooldown-bar-unreliable",{
                    scale=validNumber(progress) and progress or nil,
                    source="ItemFrame.Gui.Bar",reason="outside 0-to-1 range",
                    serverReply=self.cooldownRaw
                },true)
            end
            return
        end
        local age=now-self.cooldownReceivedAt
        self.cooldownSamples+=1
        self.lastCooldownBar=progress
        if progress<.5 then self.barSeenEmpty=true end
        if self.barSeenEmpty and progress>=.98 and not self.firstBarFullAt then
            self.firstBarFullAt=age
            hub:record("shield.cooldown-itembar-filled",{
                afterAck=age,serverReplyValue=self.cooldownRaw,
                note="UI completion only; possible unrelated equipped item"},true)
        end
        hub:record("shield.cooldown-itembar",{
            sinceAccepted=age,scale=progress,barVisible=bar.Visible,
            serverReplyValue=self.cooldownRaw,source="ItemFrame.Gui.Bar",
            itemSpecific=false},false)
    end
    function o:step(now)
        local a=self.rush
        if a and a.character~=hub.player.Character then
            self:restoreStopObserver(a)
            self:restoreStartupTracks(a,"character-changed")
            a.ended,a.endAt,a.endReason=true,now,"character-changed"
            if hub.shieldSteer and hub.shieldSteer.onServerStop then
                hub.shieldSteer:onServerStop(a,"character-changed",now)
            end
            self.rush,self.pending=nil,nil
        elseif a and not a.ended and (not hub:roundActive() or (a.ackAt and now-a.ackAt>37)
            or (not a.ackAt and a.requestAt and now-a.requestAt>2)) then
            self:restoreStopObserver(a)
            self:restoreStartupTracks(a,"observation-ended")
            a.ended,a.endAt,a.endReason=true,now,hub:roundActive() and "observation-timeout" or "round-ended"
            if hub.shieldSteer and hub.shieldSteer.onServerStop then
                hub.shieldSteer:onServerStop(a,a.endReason,now)
            end
        end
        if now>=self.next then
            self.next=now+.1
            if self.startPreparation and self.startPreparation.restorePending then self:restoreStartPreparation() end
            for attempt in pairs(self.stopObservers) do
                local entry=attempt.stopObserver
                if entry and (entry.restorePending or attempt.ended or attempt.character~=hub.player.Character) then
                    self:restoreStopObserver(attempt)
                end
            end
            self:bind(now)
            self:patch(now)
            self:observeCooldown(now)
            self:observeConstraint(now)
            local live=self.rush
            if M.canApply(live,hub.player.Character,now) and live.constraint
                and live.constraint.Parent and not live.constraintScanQueued then
                -- Exact native velocity was created after the outbound scan.
                -- Retry once with the correct renderer identity and prioritise
                -- previously validated RiotShieldClient functions.
                live.constraintScanQueued=true
                self.constraintRetests+=1
                self.scanHeap,self.scanIndex=nil,0
                self.scanPriority,self.scanPriorityIndex=nil,0
                self.scanRequested,self.nextGc,self.nextSlice=true,now,now
                hub:record("shield.constraint-timer-rescan",{
                    attempt=live.id,sinceAck=now-live.ackAt,
                    cause="original-native-RushVelocity-now-present"},false)
            end
            self:cleanupStopped(now)
            self:observeRelease(now)
            self:observePostStopSlow(now)
            self:observeNativeIndicator(now)
            self:observeStartupTracks(now)
            if M.canApply(self.rush,hub.player.Character,now) then
                self:captureContact(self.rush,"near-contact",now,false)
            end
        end
        self:patchNativeClosures(now)
        self:observeNativeTiming(now)
    end
    -- The native indicator follows its captured local input gate. Never run a
    -- competing gradient writer or turn receipt evidence into a visual promise.
    function o:draw(_now) end
    function o:status()
        local enabled,seconds=settings()
        local a=self.rush
        local now=os.clock()
        local age=M.referenceAge(a,now)
        local state=M.canApply(a,hub.player.Character,now) and self:readNativeTiming(a,now) or nil
        -- A prior attempt's receipt cannot be paired with the current stop reason.
        local receiptAge=a and a.id==self.lastBurstAttempt and self.burstFinishedAge or nil
        local selectedReceipts=self.targetReceipts[tostring(seconds)] or 0
        local phase=not a and "idle" or a.ended and "stopped" or not a.ackAt and "awaiting-acceptance"
            or not state and "unverified" or not state.active and "local-ended"
            or state.paused and "paused" or state.chargeAge~=nil and "charged"
            or state.readySeconds~=nil and state.rushAge>=state.readySeconds and "ready" or "rushing"
        local burstAge=a and a.burstRequestedAt and not a.ended
            and math.max(0,now-a.burstRequestedAt) or nil
        return {enabled=enabled,selectedSeconds=seconds,stage=self.stage,
            clientModulePatched=self.configPatched,
            activeNativeGatePatched=state~=nil and state.gateClockMatched and state.readySeconds==a.target,
            timingPhase=phase,observedNativeRushAge=state and state.active and state.rushAge or nil,
            observedNativeChargeAge=state and state.active and state.chargeAge or nil,
            currentNativeReadySeconds=state and state.readySeconds or nil,
            currentNativeBurstSeconds=state and state.burstSeconds or nil,
            nativeTimingReadAt=state and state.at or nil,nativeGateClockMatched=state and state.gateClockMatched or false,
            nativeConstraintAttached=state and state.constraintAttached or false,
            nativeReadinessCue=self.liveCueCount>0 and "local-gate-timing" or "native-or-unverified",
            currentCapturePatchCounts=self.capturePatchCounts,
            startPreparationInstalled=self.startPreparation~=nil
                and self.startPreparation.module.start==self.startPreparation.wrapper,
            startPreparations=self.startPreparations,
            localChargedExpiryObserved=a~=nil and a.localChargedExpiryAt~=nil,
            localChargedExpiryAge=a and a.localChargedExpiryAge or nil,
            stopOrigin=a and a.stopOrigin or nil,
            activeBurstObservedSeconds=a and a.activeBurstObservedSeconds or nil,
            activeBurstSamplesPast3=a and a.activeBurstSamplesPast3 or 0,
            selectedTargetStunReceipts=selectedReceipts,underThreeStunReceipts=self.underThreeStunReceipts,
            nativeProfileVerified=self.profileVerified,
            nativeHeadingBindings=self.nativeHeadingBindings,nativeHeadingWrites=self.nativeHeadingWrites,
            nativeHeadingFailures=self.nativeHeadingFailures,
            activeNativeHeadingBound=a~=nil and not a.ended and a.nativeController~=nil,
            nativeCuePatches=self.liveCueCount,
            nativeIndicatorFactoriesPrepared=self.nativeIndicatorPrepared,
            nativeIndicatorLaunches=self.nativeIndicatorInvocations,
            nativeIndicatorLaunchMismatches=self.nativeIndicatorLaunchMismatches,
            nativeIndicatorSamples=self.nativeIndicatorSamples,
            nativeIndicatorGradientSamples=self.nativeIndicatorGradientSamples,
            activeIndicatorLaunchMatched=a and a.indicatorLaunchMatched==true or false,
            activeIndicatorLaunchSeconds=a and a.indicatorLaunchSeconds or nil,
            activeIndicatorDiscoveredLate=a and a.indicatorDiscoveredAfterLaunch==true or false,
            activeIndicatorGradientSamples=a and a.indicatorGradientSamples or 0,
            motionConfigured=motionEnabled(),motionModulePatched=self.motionTablePatched,
            fastRampConfigured=rampEnabled(),rampModulePatched=self.rampTablePatched,
            normalRampTarget=a and not a.ended and a.rampTarget
                or rampEnabled() and rampSeconds() or 4,
            observedNativeRampSeconds=state and state.rampSeconds,
            observedPhysicalSpeed=state and state.physicalSpeed,
            rampObservedSamples=a and a.rampSamples or 0,
            rampPhysicalPeak=a and a.rampPhysicalPeak or nil,
            boostPhysicalSamples=a and a.boostSamples or 0,
            stockStunIndicatorSeconds=3,
            nativeBoostTargetSeconds=a and a.target or 3,
            boostLinkedToRamp=a and a.boostLinkedToRamp or false,
            startupAnimationSpeedUpApplied=a and (a.startupTrackEditCount or 0)>0 or false,
            burstDurationTarget=motionEnabled() and 4 or 3,
            requestedBurstSeconds=motionEnabled() and 4 or 3,requestedReadySeconds=seconds,
            nativeStunReferenceSeconds=3,stunReferenceAge=age,
            eligibleEarlyStunReceipts=selectedReceipts,
            nativeEarlyGradientEnabled=false,
            extendedBurstCandidates=self.extendedBurstCandidates,
            lastBurstPatchReady=receiptAge~=nil and self.lastBurstPatchReady or false,
            lastTimingOutcome=self.lastTimingOutcome,
            stunReferenceProgress=age and math.clamp(age/3,0,1) or nil,
            stunReferenceReached=age~=nil and age>=3 or false,
            activeBurstAge=burstAge,
            lastBurstPatchBeforeCharge=a and a.burstPatchWasReady==true or nil,
            lastReadyPatchWithinTarget=a and a.readyPatched and a.readyPatchAt
                and a.requestAt and a.readyPatchAt-a.requestAt<=a.target or false,
            nativeBurstPatched=if a and not a.ended then a.burstPatched==true else self.liveBurstCount>0,
            nativeReadyPatched=if a and not a.ended then a.readyPatched==true else self.liveGuardCount>0,
            observedBurstSeconds=receiptAge,
            burstServerObservedSeconds=receiptAge, -- legacy name: client receipt interval, not server clock
            burstReceiptAttempt=receiptAge~=nil and self.lastBurstAttempt or nil,
            burstEvidence=M.burstEvidence(receiptAge,a and a.activeBurstObservedSeconds,
                a and a.localChargedExpiryAge,a and a.localExpiryReadback and a.localExpiryReadback.burstSeconds),
            burstVerifiedByServer=false,
            readyPatchElapsedFromAck=a and a.readyPatchAt and a.ackAt and a.readyPatchAt-a.ackAt or nil,
            burstPatchElapsedFromAck=a and a.burstPatchAt and a.ackAt and a.burstPatchAt-a.ackAt or nil,
            lastStopReason=self.lastStopReason,
            lifecycleState=not a and "idle" or a.ended and "stopped" or a.ackAt and "accepted" or "requested",
            acceptedRushes=self.acceptedRushes,stoppedRushes=self.stoppedRushes,staleSignals=self.staleSignals,
            nativeCleanupCalls=self.nativeCleanupCalls,staleVelocityRemoved=self.staleVelocityRemoved,
             staleVelocityRemovalFailures=self.staleVelocityRemovalFailures,
             serverStunCount=self.serverStunCount,wallStopCount=self.wallStopCount or 0,
            earlyCarryDropsObserved=self.earlyCarryDropsObserved,
              postStopSlowReports=self.postStopSlowReports,
              independentVelocityObservations=self.independentVelocityObservations,
             lastCarryOutcome=self.carryOutcomeSummary,maxIntrospectionSliceSeconds=self.scanMaxSeconds,
            nativeBurstConstantPatches=self.nativeBurstConstantPatches,
            nativeBurstConstantCandidates=self.nativeBurstConstantCandidates,
            nativeBurstConstantAPI=self.burstConstantAPIAvailable,
            liveRampPatches=self.liveRampCount,liveBurstPatches=self.liveBurstCount,
            serverCooldownValue=self.cooldownRaw,cooldownSource=self.cooldownOrigin,
            cooldownUiSamples=self.cooldownSamples,lastCooldownBarScale=self.lastCooldownBar,
            cooldownUiFilledAfterAck=self.firstBarFullAt,
            serverEarlyFeedback=self.serverEarlyReceipt,earlyServerFeedback=self.serverEarlyReceipt,
            lastBurstFeedbackAge=receiptAge,
            nativeGuiWrites=self.uiWrites,lastOutcome=self.last,lastStunAge=self.lastAge,
            scans=self.scanCount,candidates=self.scanCandidates,
            constraintRetests=self.constraintRetests,
            cachedNativeChecks=self.cachedNativeChecks,
            urgentScanSlices=self.urgentSlices,
            inspectionError=self.introspectionError,
            current=a and {acknowledged=a.ackAt~=nil,nativeControls=true,
                target=a.target,sequenceKnown=a.sequence~=nil} or nil}
    end
    scope:add(function()
        o.disposed=true
        if o.rush and not o.rush.ended then o.rush.ended=true o.rush.endReason="unload" end
        o.scanHeap,o.scanPriority=nil,nil
        o:restore()
    end)
    return o
end
return M

end)()

local ShieldGuide = (function()
-- Visual only: current KillerConfig threshold plus KillerProximity eligibility.
-- killercarry identifies a pickup track, not a fixed animation/server duration.
local ShieldGuide={}
local function number(n) return type(n)=="number" and n==n and math.abs(n)<math.huge end
local function flat(v) return Vector3.new(v.X,0,v.Z) end
function ShieldGuide.bodyState(character,threshold)
    if not character or not character.Parent or character:GetAttribute("IsHooked") then return nil end
    local hum,root=character:FindFirstChildOfClass("Humanoid"),character:FindFirstChild("HumanoidRootPart")
    local progress=character:GetAttribute("HookedProgress")
    if not hum or not root or not root:IsA("BasePart") or not number(hum.Health) or hum.Health<=0
        or (progress~=nil and (not number(progress) or progress<2)) then return nil end
    if character:GetAttribute("IsCarried")==true then return "CARRIED",root end
    if number(threshold) and threshold>0 and hum.Health<=threshold then return "BODY",root end
end
function ShieldGuide.carrier(body,killers)
    local found=nil
    for _,name in ipairs({"HumanoidRootPart","UpperTorso","LowerTorso","Torso"}) do
        local part=body:FindFirstChild(name)
        if part and part:IsA("BasePart") then
            local ok,joints=pcall(part.GetJoints,part)
            if ok then for index,joint in ipairs(joints) do
                if index>24 then break end
                if joint:IsA("JointInstance") or joint:IsA("WeldConstraint") then
                    local other=joint.Part0==part and joint.Part1 or joint.Part1==part and joint.Part0
                    if other then for _,candidate in ipairs(killers) do
                        if candidate.character:GetAttribute("IsCarrying")==true
                            and other:IsDescendantOf(candidate.character) then
                            if found and found~=candidate then return nil end
                            found=candidate
                        end
                    end end
                end
            end end
        end
    end
    return found
end
function ShieldGuide.pickup(character)
    local raw=character:GetAttribute("killercarry")
    local id=raw and tostring(raw):match("(%d+)$")
    local hum=character:FindFirstChildOfClass("Humanoid")
    local animator=hum and hum:FindFirstChildOfClass("Animator")
    if not id or not animator then return false end
    for index,track in ipairs(animator:GetPlayingAnimationTracks()) do
        if index>16 then break end
        if track.IsPlaying and track.Looped~=true and number(track.Speed) and track.Speed>0 and track.Animation
            and tostring(track.Animation.AnimationId):match("(%d+)$")==id then
            local remaining=number(track.Length) and track.Length>0 and number(track.TimePosition)
                and track.TimePosition>=0 and track.TimePosition<=track.Length
                and (track.Length-track.TimePosition)/track.Speed or nil
            return true,remaining
        end
    end
    return false
end
-- Compare two observed/local clocks, never invent a shorter server stun gate.
-- The margin covers our measured one-way ping plus a small observation budget;
-- it is not the killer's unknown latency or a guaranteed release window.
function ShieldGuide.pickupWindow(remaining,age,arrival,ping)
    if not number(remaining) or remaining<0 or remaining>10 then return "UNKNOWN",nil,nil end
    age=number(age) and age>=0 and age<37 and age or 0
    local ready=math.max(0,3-age)
    local contact=number(arrival) and arrival>=0 and arrival<=10 and arrival or 0
    local margin=.12+(number(ping) and math.clamp(ping,0,.45) or .06)
    local available=math.max(0,remaining-margin)
    local impact=math.max(ready,contact)
    if impact>available then
        return "PRECHARGE NEEDED",impact-available,ready
    end
    return contact>0 and "CONTACT WINDOW ESTIMATE" or "READY WINDOW ESTIMATE",available-impact,ready
end
-- Before a carry weld exists, associate only a real playing pickup beside one
-- unique downed body. Two nearby bodies are deliberately ambiguous.
function ShieldGuide.nearbyPickup(body,killers,bodies)
    local found,left
    for _,killer in ipairs(killers) do
        local delta=killer.root.Position-body.root.Position
        if flat(delta).Magnitude<=7 and math.abs(delta.Y)<=3.5 then
            local seen,remaining=ShieldGuide.pickup(killer.character)
            if seen and number(remaining) and remaining>0 then
                for _,other in ipairs(bodies) do
                    if other~=body and other.kind=="BODY"
                        and (other.root.Position-killer.root.Position).Magnitude<=7 then return nil end
                end
                if found then return nil end
                found,left=killer,remaining
            end
        end
    end
    return found,left
end
-- Three-second run-up is a placement heuristic, not an early stun.
-- Using the captured 10 -> 17 studs/s native client speed profile:
-- 4s ramp -> ~37.875 studs by 3s, 3s -> 40.5, 2s -> 44.
-- These are ideal local straight-line integrals, not server acceptance.
function ShieldGuide.rampTravel(seconds,ramp)
    if not number(seconds) or seconds<0 or seconds>35 then return nil end
    ramp=number(ramp) and math.clamp(ramp,1.5,4) or 4
    local active=math.min(seconds,ramp)
    return 10*active+7*active*active/(2*ramp)
        +math.max(0,seconds-ramp)*17
end
function ShieldGuide.estimate(origin,target,relativeVelocity,blocked)
    local delta=target-origin
    local distance=flat(delta).Magnitude
    if not number(distance) or not number(delta.Y) then return "PATH UNKNOWN" end
    if math.abs(delta.Y)>3.5 then return "HEIGHT MISMATCH",nil,distance,delta.Y end
    if blocked==nil then return "PATH UNKNOWN",nil,distance,delta.Y end
    if blocked then return "ROUTE BLOCKED",nil,distance,delta.Y end
    local closing=distance>.1 and flat(relativeVelocity):Dot(flat(delta)/distance) or 0
    local eta=number(closing) and closing>1 and closing<=65 and distance/closing<=10 and distance/closing or nil
    return "STRAIGHT-LINE ESTIMATE",eta,distance,delta.Y
end
-- Integrate the remaining normal ramp, calibrated to measured movement.
-- No assumed percentage buff, unrequested boost or four-second burst.
-- The target's radial movement and bounded turn time remain estimates.
function ShieldGuide.arrival(distance,awaySpeed,age,ramp,physical,headingDot,turnRate)
    if not number(distance) or distance<0 or distance>120 or not number(awaySpeed)
        or not number(age) or age<0 or not number(ramp) then return nil end
    ramp=math.clamp(ramp,1.5,4)
    local initial=10+7*math.clamp(age/ramp,0,1)
    local ratio=number(physical) and physical>=3 and math.clamp(physical/initial,.35,1.07) or 1
    local charged=number(physical) and physical>=20 and physical<=24
    local turn=number(headingDot) and math.acos(math.clamp(headingDot,-1,1))
        /math.rad(number(turnRate) and math.clamp(turnRate,80,240) or 160) or 0
    local left=math.max(0,distance-3)
    if left==0 then return 0 end
    for step=1,120 do
        local t=step*.05
        local speed=charged and physical or (10+7*math.clamp((age+t)/ramp,0,1))*ratio
        local alignment=turn>0 and math.clamp(t/turn,0,1) or 1
        local closing=speed*alignment-math.clamp(awaySpeed,-24,24)
        left-=closing*.05
        if left<=0 then return t end
    end
    return nil
end
function ShieldGuide.mount(hub)
    local scope,S=hub.scope:child(),hub.S
    local self={next=0,nextLog=0,stage="waiting-shield",target=nil,scope=scope,config=nil,serverConfirmed=false,
        runupReference=ShieldGuide.rampTravel(3,4)}
    local params=RaycastParams.new()
    params.FilterType,params.IgnoreWater,params.RespectCanCollide=Enum.RaycastFilterType.Exclude,true,true
    function self:mountModule() self.config=hub:module("Killers.KillerConfig") end
    function self:clear(stage)
        if self.gui then self.gui:Destroy() self.gui,self.label=nil,nil end
        self.stage,self.target,self.targetKind,self.route,self.eta,self.readiness=stage,nil,nil,nil,nil,nil
        self.nativeRushAge,self.stockReferenceRemaining,self.localCueReady=nil,nil,nil
        self.pickupRemaining,self.arrivalBasis=nil,nil
    end
    function self:status()
        return {stage=self.stage,targetKind=self.targetKind,route=self.route,eta=self.eta,
            readiness=self.readiness,runupReference=self.runupReference,serverConfirmed=false,
            nativeRushAge=self.nativeRushAge,stockReferenceRemaining=self.stockReferenceRemaining,
            localCueReady=self.localCueReady,
            pickupRemaining=self.pickupRemaining,arrivalBasis=self.arrivalBasis,
            advice="Pre-charge at least three seconds before impact; early server stun unverified"}
    end
    function self:pickupWindow(remaining,arrival,now)
        local rush=hub.shieldCharge and hub.shieldCharge.rush
        local character=hub.player.Character
        local age
        if rush and rush.character==character and rush.ackAt and not rush.ended then
            age=math.max(0,now-rush.ackAt)
            if type(hub.shieldCharge.readNativeTiming)=="function" then
                local ok,state=pcall(hub.shieldCharge.readNativeTiming,hub.shieldCharge,rush,now)
                if ok and type(state)=="table" and number(state.rushAge) and state.rushAge>=0 and state.rushAge<37 then
                    age=state.rushAge
                end
            end
        end
        local ok,ping=pcall(hub.player.GetNetworkPing,hub.player)
        local state,slack,ready=ShieldGuide.pickupWindow(remaining,age,arrival,ok and ping or nil)
        return state,slack,ready,age
    end
    function self:step(now)
        if not scope.alive or now<self.next then return end
        self.next=now+.2 -- Five Hz; one selected route, no workspace/NPC scan.
        local character=hub.player.Character
        local root=character and character:FindFirstChild("HumanoidRootPart")
        local shield=character and character:FindFirstChild("Riot Shield")
        if not hub.cfg.assist.shieldGuide then self:clear("disabled") return end
        if not root or not shield or not hub:roundActive() or Rules.role(hub.player)~="survivors" then
            self:clear("waiting-shield") return
        end
        local rush=hub.shieldCharge and hub.shieldCharge.rush
        local locked=rush and rush.character==character and rush.ackAt and not rush.ended
            and now>=rush.ackAt and now-rush.ackAt<=37
        local candidates,killers={},{}
        local threshold=self.config and self.config.SURVIVOR_HEALTH_THRESHOLD
        for _,player in ipairs(S.Players:GetPlayers()) do
            local c=player.Character
            if player~=hub.player and c and c.Parent and not player:GetAttribute("IsDead")
                and not player:GetAttribute("HasEscaped") then
                local role=Rules.role(player)
                if role=="survivors" then
                    local kind,anchor=ShieldGuide.bodyState(c,threshold)
                    if kind and (anchor.Position-root.Position).Magnitude<=120 then
                        candidates[#candidates+1]={character=c,root=anchor,kind=kind}
                    end
                elseif role=="killer" then
                    local anchor=c:FindFirstChild("HumanoidRootPart")
                    if anchor then killers[#killers+1]={character=c,root=anchor} end
                end
            end
        end
        local selected,nearest=nil,math.huge
        for _,candidate in ipairs(candidates) do
            if candidate.character==self.target then selected=candidate break end
            local distance=(candidate.root.Position-root.Position).Magnitude
            if (not locked or not self.target) and distance<nearest then selected,nearest=candidate,distance end
        end
        if not selected then
            local previous=self.target
            self:clear(locked and previous and "target-lost" or "waiting-body")
            if locked then self.target=previous end -- Never jump bodies mid-rush.
            return
        end
        self.target=selected.character
        local carrier=selected.kind=="CARRIED" and ShieldGuide.carrier(selected.character,killers) or nil
        local anchor=carrier and carrier.root or selected.root
        local pickupSeen,pickupRemaining=false,nil
        if carrier then pickupSeen,pickupRemaining=ShieldGuide.pickup(carrier.character) end
        if not carrier and selected.kind=="BODY" then
            local pickupKiller,left=ShieldGuide.nearbyPickup(selected,killers,candidates)
            if pickupKiller then carrier,pickupSeen,pickupRemaining=pickupKiller,true,left anchor=carrier.root end
        end
        self.targetKind=pickupSeen and "PICKUP OBSERVED" or selected.kind
        self.pickupRemaining=pickupRemaining
        self.stage=self.targetKind=="BODY" and "body" or self.targetKind=="CARRIED" and "carried" or "pickup-observed"
        params.FilterDescendantsInstances={character,selected.character,carrier and carrier.character or selected.character}
        local delta=flat(anchor.Position-root.Position)
        local ok,hit=pcall(S.Workspace.Raycast,S.Workspace,root.Position,delta,params)
        local blocked=ok and hit~=nil or not ok and nil
        self.route,self.eta,self.distance,self.height=ShieldGuide.estimate(root.Position,anchor.Position,
            root.AssemblyLinearVelocity-anchor.AssemblyLinearVelocity,blocked)
        local selectedRamp=hub.cfg.assist.shieldFastRamp
            and (hub.cfg.assist.shieldRampSeconds or 2) or 4
        self.runupReference=ShieldGuide.rampTravel(3,selectedRamp)
        self.readiness="3s native reference; server stun unverified"
        self.nativeRushAge,self.stockReferenceRemaining,self.localCueReady=nil,nil,nil
        if hub.shieldCharge and hub.shieldCharge.profileVerified then
            -- Use the exact live client rush start when its native controller
            -- can be read. RushResult arrival is ~80-110ms later in the
            -- recorded rc40 match, so ACK age is only a fallback estimate.
            -- Neither clock is a measured authoritative server stun timer.
            local native
            if locked and type(hub.shieldCharge.readNativeTiming)=="function" then
                local ok,state=pcall(hub.shieldCharge.readNativeTiming,hub.shieldCharge,rush,now)
                if ok and type(state)=="table" and number(state.rushAge)
                    and state.rushAge>=0 and state.rushAge<37 then native=state end
            end
            local age=locked and (native and native.rushAge
                or math.max(0,now-rush.ackAt)) or nil
            if self.route=="STRAIGHT-LINE ESTIMATE" and delta.Magnitude>.1
                and root.CFrame and root.CFrame.LookVector then
                local physical=flat(root.AssemblyLinearVelocity).Magnitude
                local away=flat(anchor.AssemblyLinearVelocity):Dot(delta.Unit)
                local look=flat(root.CFrame.LookVector)
                local facing=look.Magnitude>.1 and look.Unit:Dot(delta.Unit) or nil
                self.eta=ShieldGuide.arrival(delta.Magnitude,away,age or 0,selectedRamp,
                    locked and physical or nil,facing,hub.cfg.assist.shieldHomingTurnRate)
                self.arrivalBasis=locked and physical>=3 and "observed-speed-and-native-ramp"
                    or "planned-native-ramp"
            else self.arrivalBasis=nil end
            local localTarget=locked and number(rush.target)
                and math.clamp(rush.target,1,3) or 3
            local remaining=age and math.max(0,3-age) or 3
            self.nativeRushAge=native and native.rushAge or nil
            self.stockReferenceRemaining=age and remaining or nil
            self.localCueReady=age and age>=localTarget or nil
            if age then
                if remaining<=0 then
                    self.readiness="3s native reference elapsed; stun unverified"
                elseif self.localCueReady and localTarget<3 then
                    self.readiness=string.format("BOOST INPUT %.1fs local; STUN REF 3s in ~%.1fs",
                        localTarget,remaining)
                elseif self.eta and self.eta+.15<remaining then
                    self.readiness=string.format("3s native reference ~%.1fs; contact may be early",
                        remaining)
                else
                    self.readiness=string.format("3s native reference ~%.1fs (estimate)",remaining)
                end
            elseif self.targetKind=="PICKUP OBSERVED" then
                self.readiness="Pickup seen; 3s rush reference needs earlier start"
            else
                self.readiness=string.format("3s native reference; ~%.0f-stud run-up; stun unverified",
                    self.runupReference)
            end
        end
        local parent=hub.player:FindFirstChildOfClass("PlayerGui")
        if not parent then return end
        if not self.gui then
            local gui,label=Instance.new("BillboardGui"),Instance.new("TextLabel")
            gui.Name,gui.AlwaysOnTop,gui.LightInfluence,gui.MaxDistance="VD_ShieldSaveGuide",true,0,120
            gui.Size,gui.StudsOffsetWorldSpace=UDim2.fromOffset(360,64),Vector3.new(0,3.5,0)
            label.Size,label.BackgroundTransparency,label.BorderSizePixel=UDim2.fromScale(1,1),1,0
            label.Font,label.TextSize,label.TextStrokeTransparency=Enum.Font.GothamMedium,12,.35
            label.TextColor3=Color3.fromRGB(242,204,132)
            label.Parent,gui.Parent=gui,parent
            self.gui,self.label=gui,label
        end
        self.gui.Adornee=anchor
        local eta=self.eta and string.format(" | ~%.1fs approach",self.eta) or ""
        local pickupNote=self.pickupRemaining and string.format(" | pickup ~%.1fs",self.pickupRemaining) or ""
        if self.pickupRemaining and self.eta and self.eta>self.pickupRemaining then
            pickupNote..="; may finish first"
        end
        local carry=self.targetKind=="CARRIED" and not carrier and " (carrier unknown)" or ""
        if pickupSeen then
            local state,slack=self:pickupWindow(pickupRemaining,self.eta,now)
            if state=="PRECHARGE NEEDED" then
                self.readiness=string.format("PICKUP MAY FINISH FIRST | ~%.1fs earlier charge needed",slack)
            elseif state~="UNKNOWN" then self.readiness=state.." | 3s reference; drop can cancel save" end
        elseif selected.kind=="BODY" and not locked and self.route=="STRAIGHT-LINE ESTIMATE" then
            for _,killer in ipairs(killers) do
                if (killer.root.Position-selected.root.Position).Magnitude<=10 then
                    self.readiness="PRE-CHARGE | killer near body; stun unverified"
                    break
                end
            end
        end
        self.label.Text=self.targetKind..carry..string.format(" | %.0f studs",self.distance or 0)
            .."\n"..self.route..eta..pickupNote.."\n"..self.readiness
        local key=self.stage..":"..self.route
        if key~=self.lastLog and now>=self.nextLog then
            self.lastLog,self.nextLog=key,now+1
            hub:record("shield.guide",{state=self.stage,route=self.route,distance=self.distance,height=self.height,
                approachEstimate=self.eta,carrierLinked=carrier~=nil,serverConfirmed=false,
                nativeRushAge=self.nativeRushAge,stockReferenceRemaining=self.stockReferenceRemaining,
                localCueReady=self.localCueReady,
                pickupRemaining=self.pickupRemaining,arrivalBasis=self.arrivalBasis,
                note="3s original stun reference is not a proven server timer"},false)
        end
        hub:cover("shieldGuide",self.stage)
    end
    scope:connect(hub.player.CharacterRemoving,function() self:clear("waiting-shield") end)
    scope:add(function() self:clear("disabled") end)
    return self
end
return ShieldGuide

end)()

local ShieldPickup = (function()
-- Passive pickup warning from the killer's real, matching playing track.
-- No carrying flag is required: that flag can arrive after pickup starts.
local ShieldPickup={}
local function finite(n) return type(n)=="number" and n==n and math.abs(n)<math.huge end
function ShieldPickup.trackInfo(character,track)
    local raw=character and character:GetAttribute("killercarry")
    local id=raw and tostring(raw):match("(%d+)$")
    if not id or not track or not track.IsPlaying or track.Looped==true
        or not finite(track.Speed) or track.Speed<=0 or not track.Animation
        or tostring(track.Animation.AnimationId):match("(%d+)$")~=id then return nil end
    local left=finite(track.Length) and track.Length>0 and finite(track.TimePosition)
        and track.TimePosition>=0 and track.TimePosition<=track.Length
        and (track.Length-track.TimePosition)/track.Speed or nil
    return {remaining=left,time=finite(track.TimePosition) and track.TimePosition or nil}
end
function ShieldPickup.mount(hub)
    local scope,S=hub.scope:child(),hub.S
    local self={scope=scope,next=0,nextBindings=0,bindings={},active={},state="WAITING",count=0}
    local function eligible()
        local character=hub.player.Character
        local humanoid=character and character:FindFirstChildOfClass("Humanoid")
        local root=character and character:FindFirstChild("HumanoidRootPart")
        return hub.active and hub.cfg.assist.shieldGuide and hub:roundActive()
            and Rules.role(hub.player)=="survivors" and humanoid and humanoid.Health>0
            and not hub.player:GetAttribute("IsDead") and not hub.player:GetAttribute("HasEscaped")
            and not character:GetAttribute("IsCarried") and not character:GetAttribute("IsHooked")
            and not character:GetAttribute("IsDowned") and not character:GetAttribute("Dying")
            and character:FindFirstChild("Riot Shield") and root and root:IsA("BasePart") and root or nil
    end
    local function valid(player,character,animator)
        local humanoid=character and character:FindFirstChildOfClass("Humanoid")
        local root=character and character:FindFirstChild("HumanoidRootPart")
        return player~=hub.player and Rules.role(player)=="killer"
            and player.Character==character and character and character.Parent
            and not player:GetAttribute("IsDead") and not player:GetAttribute("HasEscaped")
            and not character:GetAttribute("IsDead") and humanoid and humanoid.Health>0
            and humanoid:FindFirstChildOfClass("Animator")==animator
            and root and root:IsA("BasePart") and root
    end
    function self:clear(why)
        self.selected,self.remaining,self.distance=nil,nil,nil
        self.state=why or "WAITING"
        if self.gui then self.gui.Enabled=false end
    end
    local function endPickup(player,entry,reason)
        if self.active[player]~=entry then return end
        self.active[player]=nil entry.scope:destroy()
        if reason=="native-track-stopped" or reason=="pickup-observation-timeout" or reason=="new-matching-track" then
            entry.binding.retired[entry.track]=true
        end
        hub:record("shield.pickup-ended",{reason=reason,observedSeconds=math.max(0,os.clock()-entry.at),
            authoritativePickupTime=false},false)
        if self.selected==entry then self:clear("PICKUP ENDED") end
    end
    local function observe(binding,track,source,now)
        local ownRoot=eligible()
        local root=valid(binding.player,binding.character,binding.animator)
        local info=root and ShieldPickup.trackInfo(binding.character,track)
        if not ownRoot or not info or (root.Position-ownRoot.Position).Magnitude>300 then return end
        if source=="native-animation-played" then binding.retired[track]=nil
        elseif binding.retired[track] then return end
        local current=self.active[binding.player]
        if current and current.track==track then return end
        if current and source=="playing-track-backfill" and ShieldPickup.trackInfo(binding.character,current.track) then return end
        if current then endPickup(binding.player,current,"new-matching-track") end
        local entry={player=binding.player,character=binding.character,animator=binding.animator,
            root=root,track=track,at=now,scope=binding.scope:child(),source=source,binding=binding}
        self.active[binding.player]=entry self.count+=1
        binding.pickupAt=now binding.lastCarrying=binding.character:GetAttribute("IsCarrying")==true
        if track.Stopped then entry.scope:connect(track.Stopped,function()
            endPickup(binding.player,entry,"native-track-stopped")
        end) end
        hub:record("shield.pickup-started",{source=source,remaining=info.remaining,
            trackLength=track.Length,playbackSpeed=track.Speed,
            carrying=binding.character:GetAttribute("IsCarrying")==true,
            distance=math.floor((root.Position-ownRoot.Position).Magnitude),
            authoritativePickupTime=false,automaticRush=false},true)
        self.next=0
    end
    local function dropBinding(player,why)
        local binding=self.bindings[player]
        if not binding then return end
        if self.active[player] then endPickup(player,self.active[player],why) end
        binding.scope:destroy() self.bindings[player]=nil
    end
    function self:bindingsStep(now)
        if now<self.nextBindings then return end self.nextBindings=now+.25
        for player,binding in pairs(self.bindings) do
            if not valid(player,binding.character,binding.animator) then dropBinding(player,"character-or-role-ended") end
        end
        local bound=0
        for index,player in ipairs(S.Players:GetPlayers()) do
            if index>64 or bound>=8 then break end
            local character=player.Character
            local humanoid=character and character:FindFirstChildOfClass("Humanoid")
            local animator=humanoid and humanoid:FindFirstChildOfClass("Animator")
            if animator and valid(player,character,animator) then
                bound+=1
                if not self.bindings[player] then
                    local binding={player=player,character=character,animator=animator,scope=scope:child(),
                        retired=setmetatable({},{__mode="k"})}
                    self.bindings[player]=binding
                    if animator.AnimationPlayed then binding.scope:connect(animator.AnimationPlayed,function(track)
                        observe(binding,track,"native-animation-played",os.clock())
                    end) end
                    if type(character.GetAttributeChangedSignal)=="function" then
                        binding.scope:connect(character:GetAttributeChangedSignal("killercarry"),function()
                            self.next=0
                        end)
                    end
                end
            end
        end
    end
    local function draw(entry,info,distance)
        local parent=hub.player:FindFirstChildOfClass("PlayerGui")
        if not parent then return end
        if not self.gui then
            local gui=Instance.new("ScreenGui")
            gui.Name,gui.ResetOnSpawn,gui.IgnoreGuiInset,gui.DisplayOrder="VD_ShieldPickupCue",false,true,26
            local label=Instance.new("TextLabel")
            label.Name="PickupWarning"
            label.AnchorPoint=Vector2.new(.5,0)
            label.Position,label.Size=UDim2.new(.5,0,0,82),UDim2.fromOffset(360,72)
            label.BackgroundColor3=Color3.fromRGB(25,28,34)
            label.BackgroundTransparency,label.BorderSizePixel=.15,0
            label.Font,label.TextSize=Enum.Font.GothamMedium,13
            label.TextColor3,label.TextStrokeTransparency=Color3.fromRGB(242,204,132),.65
            local corner=Instance.new("UICorner") corner.CornerRadius=UDim.new(0,8) corner.Parent=label
            label.Parent,gui.Parent=gui,parent
            self.gui,self.label=gui,label
        end
        local left=info.remaining and string.format("~%.1fs animation left",info.remaining) or "Pickup animation observed"
        local advice="Pre-charge before pickup; 3s stun reference"
        if hub.shieldGuide and type(hub.shieldGuide.pickupWindow)=="function" then
            local state,slack=hub.shieldGuide:pickupWindow(info.remaining,nil,os.clock())
            if state=="PRECHARGE NEEDED" then advice=string.format("PICKUP MAY FINISH FIRST | need ~%.1fs earlier charge",slack)
            elseif state~="UNKNOWN" then advice="3s reference elapsed in time; contact still required" end
        end
        self.label.Text=string.format("KILLER PICKING UP\n%s  |  %.0f studs\n%s",left,distance,advice)
        self.gui.Enabled=hub:isFocused()
    end
    function self:step(now)
        if not scope.alive or now<self.next then return end self.next=now+.1
        local ownRoot=eligible()
        if not ownRoot then
            for player in pairs(self.bindings) do dropBinding(player,"helper-unavailable") end
            self:clear("WAITING") return
        end
        self:bindingsStep(now)
        for _,binding in pairs(self.bindings) do
            local carrying=binding.character:GetAttribute("IsCarrying")==true
            if binding.pickupAt and carrying~=binding.lastCarrying and now-binding.pickupAt<=10 then
                local active=self.active[binding.player]
                local info=active and ShieldPickup.trackInfo(binding.character,active.track)
                local _,_,ready,age
                if hub.shieldGuide and type(hub.shieldGuide.pickupWindow)=="function" then
                    _,_,ready,age=hub.shieldGuide:pickupWindow(info and info.remaining or 0,nil,now)
                end
                hub:record("shield.pickup-carry-transition",{carrying=carrying,
                    secondsSincePickupObserved=now-binding.pickupAt,pickupTrackPlaying=info~=nil,
                    nativeRushAge=age,threeSecondReferenceRemaining=ready,saveConfirmed=false},true)
            end
            binding.lastCarrying=carrying
            local ok,tracks=pcall(binding.animator.GetPlayingAnimationTracks,binding.animator)
            if ok then for index,track in ipairs(tracks) do
                if index>16 then break end observe(binding,track,"playing-track-backfill",now)
            end end
        end
        local chosen,chosenInfo,distance=nil,nil,math.huge
        local limit=math.clamp(hub.cfg.assist.shieldHomingRange or 160,40,300)
        for player,entry in pairs(self.active) do
            local root=valid(player,entry.character,entry.animator)
            local info=root and ShieldPickup.trackInfo(entry.character,entry.track)
            if not info or now-entry.at>8 then
                endPickup(player,entry,now-entry.at>8 and "pickup-observation-timeout" or "native-pickup-unavailable")
            else
                local d=(root.Position-ownRoot.Position).Magnitude
                if d<=limit and (not chosen or entry==self.selected or chosen~=self.selected and d<distance) then
                    chosen,chosenInfo,distance=entry,info,d
                end
            end
        end
        if not chosen then self:clear("WAITING") return end
        self.selected,self.remaining,self.distance=chosen,chosenInfo.remaining,distance
        self.state="PICKUP OBSERVED"
        draw(chosen,chosenInfo,distance)
    end
    function self:status()
        return {state=self.state,remaining=self.remaining,distance=self.distance,observations=self.count,
            source=self.selected and self.selected.source,serverSaveConfirmed=false}
    end
    scope:add(function()
        for player in pairs(self.bindings) do dropBinding(player,"unloaded") end
        if self.gui then self.gui:Destroy() self.gui,self.label=nil,nil end
    end)
    return self
end
return ShieldPickup

end)()

local AutoCrouch = (function()
-- VD rc47 - Abysswalker-only Dark Severance crouch with shared input ownership.
-- Research provenance: validated VD v11007 client capture observed animation
-- 100014992013740 -> SlashHitAt ~0.79s later and SlashPalletBreakAt ~0.78s.
-- This code does not change Roblox hitboxes, player attributes, or server logic.
local M={}
M.version="1.2.1-rc47"
local ANIM_ID="100014992013740"
local ARM_PHASE=.24       -- Before recorded 0.78-0.79s slash impact.
local NEAR_PHASE=.08      -- Faster reaction when the killer is already very close.
local RELEASE_PHASE=1.50  -- Conservative candidate; last server damage frame is unexposed.
local MIN_HOLD=.90
local MARKER_QUIET=.40
local STOP_QUIET=.35
local TOO_LATE_PHASE=1.01
local DANGER_RADIUS=54
local KEY="LeftControl"   -- User crouch binding: Left Ctrl (not C).

local function finite(value)
    return type(value)=="number" and value==value and math.abs(value)<math.huge
end
local function attackId(track)
    if typeof(track)~="Instance" then return nil end
    local ok,id=pcall(function() return track.Animation and track.Animation.AnimationId end)
    return ok and type(id)=="string" and id:match("(%d+)$") or nil
end
local function crouched(char)
    if not char then return false end
    return char:GetAttribute("Crouching")==true or char:GetAttribute("Crouchingserver")==true
end
local function horizontal(vector)
    return Vector3.new(vector.X,0,vector.Z)
end
local function eligibleKiller(player)
    if not player then return false end
    local team=player.Team and player.Team.Name
    return team=="Killer" or (not team and player:GetAttribute("RankedRole")=="Killer")
end

-- Pure deterministic rules, exported for offline fixture testing.
function M.attackIsDarkSeverance(morph,assetId)
    return morph=="Abysswalker" and assetId==ANIM_ID
end
function M.shouldDuck(morph,assetId,phase,distance,forward,activeRound)
    if not activeRound or not M.attackIsDarkSeverance(morph,assetId)
        or not finite(phase) or phase<0 or phase>TOO_LATE_PHASE
        or not finite(distance) or distance<0 or distance>DANGER_RADIUS then return false end
    if distance<=13 then return phase>=NEAR_PHASE end
    if phase<ARM_PHASE or not finite(forward) or forward<.16 then return false end
    -- Known Dark Severance dash ceiling is ~38.5 studs/s in late-2026 notes.
    -- Bound the reachable threat area rather than crouch at a distant
    -- Abysswalker who happens to attack somebody else.
    local projected=13+math.max(0,.95-phase)*38.5+5
    return distance<=projected
end
function M.safeToStand(phase,interrupted,markerAgo)
    if not finite(phase) or phase<RELEASE_PHASE then return false end
    if finite(markerAgo) and markerAgo<MARKER_QUIET then return false end
    return true
end
function M.mount(hub)
    local S,ownerScope=hub.S,hub.scope:child()
    local self={
        next=0,nextDiscover=0,target=nil,killer=nil,targetScope=nil,
        track=nil,trackStartedAt=nil,trackStoppedAt=nil,serverHitAt=nil,
        animator=nil,healthScope=nil,nextAnimationScan=0,
        ownPress=false,ownAck=false,startedByHub=false,releaseAt=nil,
        cleanupAt=nil,resetPulseAt=nil,lastPhase=nil,startAt=nil,
        inputMode="unavailable",pressInput=nil,releaseInput=nil,
        lastLog="",lastDecision="waiting",lastAttemptAt=-100,
        scope=ownerScope,moduleVersion=M.version,retired=setmetatable({},{__mode="k"}),
        stats={detected=0,attempted=0,crouched=0,released=0,ackDelayed=0,
            late=0,manual=0,unsupported=0,damageWhileCrouched=0,
            interrupted=0,keyRetries=0,otherKillersSkipped=0}
    }
    local input=S.Input
    local function record(name,data,important)
        hub:record("abyss.crouch."..name,data,important)
    end
    local function getLocal()
        local character=hub.player.Character
        local human=character and character:FindFirstChildOfClass("Humanoid")
        local root=character and character:FindFirstChild("HumanoidRootPart")
        return character,human,root
    end
    local function canAct()
        if not ownerScope.alive or not hub.active or not hub.cfg.assist.abyssCrouch
            or not hub:roundActive() or hub.cfg.menuVisible or hub.inputBlocked or not hub:isFocused() then return false end
        if hub.actionOwner and hub.actionOwner.untilAt>os.clock() and hub.actionOwner~=self.actionLease then return false end
        if hub.cursor and hub.cursor.nativeMenu and hub.cursor.nativeMenu() then return false end
        if input:GetFocusedTextBox() or hub.player.Team and hub.player.Team.Name=="Killer" then return false end
        local character,human,root=getLocal()
        if not character or not human or human.Health<=0 or not root
            or character:GetAttribute("IsDowned") or character:GetAttribute("Dying")
            or character:GetAttribute("IsCarried") or character:GetAttribute("IsHooked")
            or character:GetAttribute("Rooted") or character:GetAttribute("Trapped")
            or character:GetAttribute("IsInteracting") or character:GetAttribute("DoingAction")
            or character:GetAttribute("Repairing") or root.Anchored or root:HasTag("doing action") then return false end
        local ctx=character:FindFirstChild("CheckInterractable")
        if ctx then
            for _,name in ipairs({"isRepairing","isHealing","isUnhooking","isExiting","isVaulting","isSliding","isDroppingPallet"}) do
                if ctx:GetAttribute(name) then return false end
            end
        end
        return true
    end
    local function chooseBackend()
        self.inputMode=hub.inputs and "shared-owned-LeftCtrl" or "unsupported"
        return hub.inputs~=nil
    end
    local function send(kind)
        if not chooseBackend() then return false end
        if kind=="press" then
            self.inputToken=hub.inputs:acquire("abyssCrouch",KEY)
            return self.inputToken~=nil
        end
        local token=self.inputToken self.inputToken=nil
        return token~=nil and hub.inputs:release("abyssCrouch",KEY,token)
    end
    local function physicalDown()
        local ok,down=pcall(input.IsKeyDown,input,Enum.KeyCode.LeftControl)
        return ok and down==true
    end
    local function clearKey()
        if self.ownPress then
            send("release")
            self.ownPress=false
        end
    end
    function self:finish(reason)
        local now=os.clock()
        clearKey()
        if hub.actionOwner==self.actionLease then hub.actionOwner=nil end
        self.actionLease=nil
        if self.startedByHub then
            local duration=self.startAt and now-self.startAt or 0
            record("release",{reason=reason,after=duration,verified=self.ownAck,
                phase=self.lastPhase,input=self.inputMode,
                sinceCue=self.cueOriginAt and now-self.cueOriginAt,
                sinceTrackStop=self.trackStoppedAt and now-self.trackStoppedAt,
                sinceHit=self.serverHitAt and now-self.serverHitAt,moduleVersion=M.version},true)
            self.stats.released+=1
            if self.ownAck and (reason=="slash-phase-complete" or reason=="attack-interrupted" or reason=="native-recovery-complete" or reason=="strike-window-complete") then
                -- Only a completed owned duck may request a toggle-mode reset.
                self.resetPulseAt=now+.26
                self.resetPulseCharacter=self.crouchCharacter
            else self.resetPulseAt=nil self.resetPulseCharacter=nil end
        end
        self.startedByHub,self.ownAck=false,false
        if self.track and (reason=="native-recovery-complete" or reason=="strike-window-complete" or reason=="failsafe-timeout") then self.retired[self.track]=true end
        self.startAt=nil
        self.cleanupAt=nil
        self.holdUntil,self.ackDeadline,self.ackDelayed=nil,nil,nil
        self.lastPhase=nil
        self.lastDecision=reason or "idle"
        self.lastAttemptAt=now
    end
    local function attachAttack(track,played)
        if not track or not M.attackIsDarkSeverance("Abysswalker",attackId(track)) then return end
        if played then self.retired[track]=nil elseif self.retired[track] then return end
        if self.track==track and not self.trackStoppedAt and not played then return end
        self.track=track
        self.trackStartedAt=os.clock()
        local phase=finite(track.TimePosition) and math.max(0,track.TimePosition) or 0
        local speed=finite(track.Speed) and track.Speed>0 and track.Speed or 1
        self.cueOriginAt=self.trackStartedAt-math.min(.5,phase/math.clamp(speed,.25,4))
        self.cueClockReliable=played==true or phase<=.1
        self.trackStoppedAt=nil
        self.serverHitAt=nil
        if self.startedByHub then
            self.holdUntil=math.max(self.holdUntil or 0,self.cueOriginAt+RELEASE_PHASE+(self.holdGrace or .08))
            self.cleanupAt=math.min((self.startAt or self.trackStartedAt)+6,self.trackStartedAt+4)
            if self.actionLease then self.actionLease.untilAt=self.cleanupAt end
        end
        self.stats.detected+=1
        self.lastDecision="native Dark Severance animation detected"
        record("cue",{source="replicated-AnimationTrack",
            id=ANIM_ID,phase=track.TimePosition,version=game.PlaceVersion},true)
        if self.trackScope then self.trackScope:destroy() end
        local watch=ownerScope:child()
        self.trackScope=watch
        watch:connect(track.Stopped,function()
            if self.track==track then
                self.trackStoppedAt=os.clock()
                self.retired[track]=true
                if self.startedByHub then
                    self.holdUntil=math.max(self.holdUntil or 0,self.trackStoppedAt+STOP_QUIET+(self.ping or 0))
                end
                self.stats.interrupted+=1
                record("track-stop",{phase=track.TimePosition},false)
            end
        end)
    end
    function self:clearTarget(reason)
        if self.startedByHub or self.ownPress then self:finish(reason or "target-lost") end
        if self.trackScope then self.trackScope:destroy() self.trackScope=nil end
        if self.targetScope then self.targetScope:destroy() self.targetScope=nil end
        self.target,self.killer,self.track,self.animator=nil,nil,nil,nil
        self.trackStartedAt,self.trackStoppedAt,self.serverHitAt,self.cueOriginAt=nil,nil,nil,nil
    end
    local function locateKiller()
        for _,player in ipairs(S.Players:GetPlayers()) do
            if player~=hub.player and eligibleKiller(player) then
                local character=player.Character
                if character and character.Parent
                    and character:GetAttribute("MorphedKiller")=="Abysswalker" then
                    return player,character
                end
            end
        end
        return nil,nil
    end
    local function bindTarget(player,character)
        if character==self.target and player==self.killer then return end
        self:clearTarget("killer-changed")
        self.killer,self.target=player,character
        if not character then return end
        local watcher=ownerScope:child()
        self.targetScope=watcher
        watcher:connect(character:GetAttributeChangedSignal("MorphedKiller"),function()
            if character:GetAttribute("MorphedKiller")~="Abysswalker" then
                self:clearTarget("morph-changed")
            end
        end)
        local function hitFlag()
            if self.target~=character then return end
            self.serverHitAt=os.clock()
            if self.startedByHub then
                self.holdUntil=math.max(self.holdUntil or 0,self.serverHitAt+MARKER_QUIET+(self.ping or 0))
            end
            record("slash-hit",{source="replicated-SlashHitAt",
                crouched=self.startedByHub and self.ownAck,phase=self.lastPhase},true)
        end
        watcher:connect(character:GetAttributeChangedSignal("SlashHitAt"),hitFlag)
        local humanoid=character:FindFirstChildOfClass("Humanoid")
        local animator=humanoid and humanoid:FindFirstChildOfClass("Animator")
        if not animator then
            -- Animator may replicate after the character; retry via step().
            return
        end
        self.animator=animator
        watcher:connect(animator.AnimationPlayed,function(track) attachAttack(track,true) end)
        local ok,active=pcall(animator.GetPlayingAnimationTracks,animator)
        if ok and type(active)=="table" then
            for _,track in ipairs(active) do
                if attackId(track)==ANIM_ID and track.IsPlaying then
                    attachAttack(track)
                end
            end
        end
        self.lastDecision="Abysswalker-only listener armed"
    end
    local function strikeRisk()
        local t=self.target
        local char,_,ownRoot=getLocal()
        local killerRoot=t and t:FindFirstChild("HumanoidRootPart")
        local track=self.track
        if not t or not char or not ownRoot or not killerRoot or not track then return nil end
        if t:GetAttribute("MorphedKiller")~="Abysswalker" then return nil end
        if self.retired[track] or self.trackStoppedAt or track.IsPlaying==false or (finite(track.Speed) and track.Speed<=0) then return nil end
        local age=track.TimePosition
        if not finite(age) then return nil end
        local offset=ownRoot.Position-killerRoot.Position
        if not finite(offset.Y) or math.abs(offset.Y)>6 then return nil end
        local delta=horizontal(offset)
        local distance=delta.Magnitude
        local facing=-1
        local look=horizontal(killerRoot.CFrame.LookVector)
        if not finite(look.Magnitude) or look.Magnitude<.01 then return nil end
        if distance>.01 then facing=look.Unit:Dot(delta.Unit) end
        return {phase=age,distance=distance,facing=facing,track=track}
    end
    local function begin(reason,data)
        local now=os.clock()
        if now-self.lastAttemptAt<.75 then return end
        local char=getLocal()
        if crouched(char) or physicalDown() then
            self.stats.manual+=1
            self.lastDecision="already manually crouching"
            self.lastAttemptAt=now
            return
        end
        if not chooseBackend() or not send("press") then
            self.stats.unsupported+=1
            self.lastDecision="input backend failed"
            self.lastAttemptAt=now
            record("input-unavailable",{backend=self.inputMode},true)
            return
        end
        self.resetPulseAt=nil
        self.ownPress,self.startedByHub,self.ownAck=true,true,false
        self.actionLease={kind="abyssCrouch",untilAt=now+4}
        hub.actionOwner=self.actionLease
        self.startAt=now
        local ok,ping=pcall(hub.player.GetNetworkPing,hub.player)
        self.ping=ok and finite(ping) and math.clamp(ping,0,.25) or .06
        self.holdGrace=.08+math.min(.4,self.ping*2)
        self.holdUntil=math.max(now+MIN_HOLD,self.cueOriginAt and self.cueOriginAt+RELEASE_PHASE+self.holdGrace or now+RELEASE_PHASE)
        self.ackDeadline=now+.65+math.min(.35,self.ping*2)
        self.ackDelayed=false
        self.crouchCharacter=char
        self.lastPhase=data.phase
        self.cleanupAt=now+4
        self.stats.attempted+=1
        self.lastDecision="native crouch requested"
        record("start",{source=reason,phase=data.phase,distance=data.distance,
            facing=data.facing,backend=self.inputMode},true)
    end
    function self:step(now)
        if now<self.next then return end
        self.next=now+.025
        if self.resetPulseAt and now>=self.resetPulseAt then
            self.resetPulseAt=nil
            local char=getLocal()
            if self.startedByHub==false and char and char==self.resetPulseCharacter
                and char:GetAttribute("Crouchingserver")==true and char:GetAttribute("Crouching")==true
                and not physicalDown() and canAct() then
                if send("press") then
                    self.stats.keyRetries+=1
                    self.ownPress=true
                    self.cleanupAt=now+.06
                    self.actionLease={kind="abyssCrouch",untilAt=now+.12}
                    hub.actionOwner=self.actionLease
                    self.lastDecision="native toggle-crouch reset requested"
                    record("toggle-reset",{reason="crouch-still-active-after-keyup"},true)
                end
            end
        end
        if self.ownPress and not self.startedByHub and self.cleanupAt and now>=self.cleanupAt then
            clearKey()
            self.cleanupAt=nil
            if hub.actionOwner==self.actionLease then hub.actionOwner=nil end
            self.actionLease=nil
        end
        if not hub.cfg.assist.abyssCrouch or not canAct() then
            if self.startedByHub or self.ownPress then self:finish("inactive-or-unsafe") end
            return
        end
        if now>=(self.nextDiscover or 0) then
            self.nextDiscover=now+.28
            local killer,character=locateKiller()
            if character~=self.target or killer~=self.killer then bindTarget(killer,character)
            elseif self.target and not self.targetScope then bindTarget(killer,character) end
        end
        if not self.target then return end
        if self.startedByHub and self.track and not self.trackStoppedAt and self.track.IsPlaying==false then
            self.trackStoppedAt=now self.retired[self.track]=true
            self.holdUntil=math.max(self.holdUntil or 0,now+STOP_QUIET+(self.ping or 0))
            record("track-stop",{phase=self.track.TimePosition,source="playing-state-backfill"},false)
        end
        if not self.animator and self.target then
            local human=self.target:FindFirstChildOfClass("Humanoid")
            local animator=human and human:FindFirstChildOfClass("Animator")
            if animator then
                -- Bind as soon as the animator actually replicates.
                local p,c=self.killer,self.target
                self.target=nil
                bindTarget(p,c)
            end
        end
        if self.animator and not self.startedByHub and now>=self.nextAnimationScan then
            self.nextAnimationScan=now+.16
            local ok,playing=pcall(self.animator.GetPlayingAnimationTracks,self.animator)
            if ok and type(playing)=="table" then
                for _,track in ipairs(playing) do
                    if track.IsPlaying and attackId(track)==ANIM_ID
                        and (self.track~=track or self.trackStoppedAt) then
                        attachAttack(track)
                    end
                end
            end
        end
        local risk=strikeRisk()
        if self.startedByHub then
            local char=getLocal()
            if char==self.crouchCharacter and char:GetAttribute("Crouchingserver")==true and not self.ownAck then
                self.ownAck=true
                self.stats.crouched+=1
                self.lastDecision="server crouch state observed"
                record("ack",{delay=now-self.startAt,phase=risk and risk.phase,source="Crouchingserver"},true)
            end
            if not self.ownAck and not self.ackDelayed and now>=(self.ackDeadline or now+1) then
                self.ackDelayed=true self.stats.ackDelayed+=1
                record("ack-delayed",{after=now-(self.startAt or now),phase=risk and risk.phase,
                    holdingThroughSafetyWindow=true},true)
            end
            if risk then self.lastPhase=risk.phase end
            local phase=risk and risk.phase or self.lastPhase
            if self.trackStoppedAt and self.cueOriginAt then
                -- Stopped is not a server cancellation receipt. Continue the
                -- real-time safety window even if the track resets to zero.
                phase=math.max(finite(phase) and phase or 0,now-self.cueOriginAt)
            end
            local markerAgo=self.serverHitAt and now-self.serverHitAt or nil
            local interrupted=self.trackStoppedAt~=nil
            -- Captured native client: .8s windup, slash request, .2s wait,
            -- then a separate recovery loop. Its last server damage frame
            -- remains unexposed. A reliable cue can use the bounded strike
            -- estimate; a late/uncertain cue waits for native recovery instead.
            local strikeEstimate=risk and (self.cueClockReliable or self.serverHitAt~=nil)
            if (interrupted or strikeEstimate) and M.safeToStand(phase,interrupted,markerAgo)
                and now>=(self.holdUntil or math.huge) then
                self:finish(interrupted and "native-recovery-complete" or "strike-window-complete")
                return
            end
            if self.cleanupAt and now>=self.cleanupAt then
                self:finish("failsafe-timeout")
                return
            end
        elseif risk and M.shouldDuck("Abysswalker",attackId(risk.track),
            risk.phase,risk.distance,risk.facing,hub:roundActive()) then
            begin("Dark-Severance-native-track",risk)
        end
    end
    local function changeHealth(hp)
        local previous=self.lastHealth
        self.lastHealth=hp
        if not self.startedByHub then return end
        if finite(previous) and finite(hp) and hp<previous then
            self.stats.damageWhileCrouched+=1
            record("damage",{loss=previous-hp,phase=self.lastPhase,
                crouchConfirmed=self.ownAck},true)
        end
    end
    local function watchHealth(char)
        if self.healthScope then self.healthScope:destroy() end
        self.healthScope=ownerScope:child()
        self.lastHealth=nil
        local human
        local function bind(candidate)
            if human or not candidate:IsA("Humanoid") then return end
            human=candidate self.lastHealth=human.Health
            self.healthScope:connect(human.HealthChanged,changeHealth)
        end
        if char then
            local existing=char:FindFirstChildOfClass("Humanoid")
            if existing then bind(existing) end
            self.healthScope:connect(char.ChildAdded,bind)
        end
    end
    ownerScope:connect(hub.player.CharacterRemoving,function()
        self.resetPulseAt,self.resetPulseCharacter=nil,nil
        if self.startedByHub or self.ownPress then self:finish("character-removing") end
        self:clearTarget("character-removing")
    end)
    ownerScope:connect(hub.player.CharacterAdded,function(char)
        self.resetPulseAt,self.resetPulseCharacter=nil,nil
        if self.startedByHub or self.ownPress then self:finish("respawn") end
        watchHealth(char)
    end)
    watchHealth(hub.player.Character)
    ownerScope:connect(input.WindowFocusReleased,function()
        if self.startedByHub or self.ownPress then self:finish("focus-lost") end
    end)
    function self:status()
        return {
            enabled=hub.cfg.assist.abyssCrouch==true,active=self.startedByHub,
            killerOnly="Abysswalker",correctMorph=self.target~=nil,
            cue="replicated animation "..ANIM_ID,
            mode=self.inputMode,phase=self.lastPhase,
            state=self.lastDecision,crouchAcknowledged=self.ownAck,stats=self.stats,
            releaseAfterPhase=RELEASE_PHASE,
            moduleVersion=M.version,minimumHoldSeconds=MIN_HOLD,
            releasePolicy="strike estimate when cue is reliable; native-recovery fallback otherwise",
            cueClockReliable=self.cueClockReliable==true,stopRecoverySeconds=STOP_QUIET,maximumHoldSeconds=4,
            holdRemaining=self.holdUntil and math.max(0,self.holdUntil-os.clock()) or 0,
            caveat="Server-exact end of damage frames remains unverified"
        }
    end
    ownerScope:add(function()
        if self.startedByHub or self.ownPress then self:finish("unload") end
        self:clearTarget("unload")
    end)
    return self
end
return M

end)()

local Ui = (function()
-- VEXED VD / Lattice compact interface - rc.29
-- Lightweight low-chrome survivor workspace. Small default footprint,
-- legible type, one stable ScreenGui, no blur or per-frame layout rebuilding.
local Ui = {}
function Ui.geometry(viewportX,viewportY,size,position)
    local w=math.clamp(size.w,610,980)
    local h=math.clamp(size.h,465,740)
    local factor=math.max(.1,math.min(1,(viewportX-18)/w,(viewportY-18)/h))
    local halfW,halfH=w*factor*.5,h*factor*.5
    return {width=w,height=h,scale=factor,
        x=math.clamp(position.x*viewportX,halfW+8,math.max(halfW+8,viewportX-halfW-8)),
        y=math.clamp(position.y*viewportY,halfH+8,math.max(halfH+8,viewportY-halfH-8)),
        contentWidth=w-182,contentHeight=h-150}
end
function Ui.number(raw,low,high,step)
    local value=type(raw)=="number" and raw or type(raw)=="string" and
        (tonumber(raw) or tonumber((raw:gsub("[^%d%.%-]","")))) or nil
    if type(value)~="number" or value~=value or math.abs(value)==math.huge then return nil end
    return math.clamp(math.floor(value/step+.5)*step,low,high)
end
function Ui.assistState(hub,path)
    if hub:get(path)~=true then return "OFF",false end
    if path[1]~="assist" then return "ON",true end
    local key=path[2]
    local caps=hub.assist and hub.assist.capabilities or {}
    if (key=="shieldMotion" or key=="shieldCharge" or key=="shieldFastRamp" or key=="shieldBoostAfterRamp")
        and not hub.shieldCharge
        or key=="shieldGuide" and not hub.shieldGuide
        or key=="abyssCrouch" and not hub.abyssCrouch
        or key=="parry" and not (hub.parry and hub.parry.capable)
        or key=="shieldHoming" and not hub.shieldHoming
        or hub:roundActive() and ((key=="gun" and not caps.gun)
            or (key=="flashlight" and not caps.flashFacing)
            or ((key=="haste" or key=="noFall") and not caps.haste)
            or key=="fastVault" and not caps.fastVault) then return "WAIT",false end
    if key=="shieldMotion" or key=="shieldCharge" or key=="shieldFastRamp"
        or key=="shieldBoostAfterRamp" or key=="haste" or key=="noFall"
        or key=="abyssCrouch" or key=="shieldSteer" or key=="shieldHoming" then return "TEST",false end
    return "ON",true
end
function Ui.mount(hub,Config)
    local S,scope=hub.S,hub.scope:child()
    local self={scope=scope,layouts={},rows={},navItems={},lastLive=0,
        pageScope=nil,width=465,slider=nil,dragging=nil,resizing=nil,capturing=false}
    local NAV_W,CONTENT_LEFT,CONTENT_TOP,FOOTER_H=152,168,96,44
    local function Y(value) return math.floor(value*.82+.5) end
    local C={
        bg=Color3.fromRGB(12,17,23),nav=Color3.fromRGB(17,23,30),
        head=Color3.fromRGB(13,19,26),panel=Color3.fromRGB(21,29,37),
        raised=Color3.fromRGB(27,38,47),line=Color3.fromRGB(48,63,74),
        accent=Color3.fromRGB(131,218,201),glow=Color3.fromRGB(70,146,135),
        text=Color3.fromRGB(231,240,245),dim=Color3.fromRGB(155,170,181),
        faint=Color3.fromRGB(106,125,137),mint=Color3.fromRGB(129,222,184),
        red=Color3.fromRGB(238,138,146),off=Color3.fromRGB(31,43,53)}
    local pages={"Overview","Visuals","Combat","Movement","Shield","Camera","Theme"}
    local titles={
        Overview={"Overview","Session status and quick access"},
        Visuals={"Visuals","Players, objectives and world markers"},
        Combat={"Combat","Defence, timing and equipment"},
        Movement={"Movement","Chase decisions and mobility"},
        Shield={"Riot shield","Rush state and save assistance"},
        Camera={"Camera","View settings and native aiming"},
        Theme={"Appearance","Colours, outlines and labels"}}
    local colorNames={killer="Killer",survivors="Survivors",generators="Generators",
        pallets="Pallets",windows="Windows",hooks="Hooks",exits="Exit gates",
        traps="Traps",zombies="Zombies",carrying="Carry cue"}
    local icons={"O","V","C","M","S","F","T"}
    local function make(class,props,parent)
        local item=Instance.new(class)
        for key,value in pairs(props or {}) do item[key]=value end
        item.Parent=parent
        return item
    end
    local function round(frame,r)
        make("UICorner",{CornerRadius=UDim.new(0,r or 10)},frame)
        return frame
    end
    local function stroke(frame,col,alpha,size)
        return make("UIStroke",{Name="Border",Color=col or C.line,
            Transparency=alpha or 0,Thickness=size or 1,
            ApplyStrokeMode=Enum.ApplyStrokeMode.Border},frame)
    end
    local function grad(frame,a,b,rotation)
        return make("UIGradient",{
            Color=ColorSequence.new({ColorSequenceKeypoint.new(0,a),ColorSequenceKeypoint.new(1,b)}),
            Rotation=rotation or 0},frame)
    end
    local function text(parent,txt,x,y,w,h,size,color,bold)
        local item=make("TextLabel",{Text=txt or "",Position=UDim2.fromOffset(x,y),
            Size=UDim2.fromOffset(w,h),BackgroundTransparency=1,BorderSizePixel=0,
            Font=bold and Enum.Font.GothamBold or Enum.Font.Gotham,
            TextSize=size or 12,TextColor3=color or C.text,
            TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Center,
            TextTruncate=Enum.TextTruncate.AtEnd},parent)
        return item
    end
    local function btn(parent,txt,x,y,w,h,color)
        local b=make("TextButton",{Text=txt or "",Position=UDim2.fromOffset(x,y),
            Size=UDim2.fromOffset(w,h),BackgroundColor3=color or C.panel,
            BorderSizePixel=0,AutoButtonColor=false,Font=Enum.Font.GothamBold,
            TextSize=11,TextColor3=C.text,Modal=false},parent)
        return round(b,7)
    end
    local function rule(parent,x,y,w,h,col)
        return make("Frame",{Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),
            BorderSizePixel=0,BackgroundColor3=col or C.line},parent)
    end
    local function dot(parent,x,y,c,size)
        return round(make("Frame",{Position=UDim2.fromOffset(x,y),
            Size=UDim2.fromOffset(size or 6,size or 6),
            BorderSizePixel=0,BackgroundColor3=c or C.mint},parent),10)
    end
    local function fmt(v,n)
        return type(v)=="number" and string.format(n or "%.1f",v) or "--"
    end
    local host
    local getUI=hub:api("gethui")
    if getUI then local ok,v=pcall(getUI) if ok and typeof(v)=="Instance" then host=v end end
    if not host then
        local ok,v=pcall(game.GetService,game,"CoreGui")
        if ok then host=v end
    end
    assert(host and not host:IsA("PlayerGui"),"VD premium UI: protected host unavailable")
    self.host=host
    local gui=make("ScreenGui",{Name="VexedVD_Hub",ResetOnSpawn=false,
        IgnoreGuiInset=true,DisplayOrder=475,ZIndexBehavior=Enum.ZIndexBehavior.Sibling},host)
    self.gui=gui
    scope:add(function() gui:Destroy() end)
    local shadow=round(make("Frame",{Name="Shadow",AnchorPoint=Vector2.new(.5,.5),
        BackgroundColor3=Color3.fromRGB(0,0,0),BackgroundTransparency=.68,
        BorderSizePixel=0,Active=false,Visible=hub.cfg.menuVisible},gui),15)
    local window=round(make("Frame",{Name="Window",AnchorPoint=Vector2.new(.5,.5),
        BackgroundColor3=C.bg,BorderSizePixel=0,Active=true,
        ClipsDescendants=true,Visible=hub.cfg.menuVisible},gui),13)
    self.window=window
    stroke(window,C.line,.43,1)
    local scale=make("UIScale",{},window)
    local nav=make("Frame",{Name="Navigation",Position=UDim2.fromOffset(0,0),
        BackgroundColor3=C.nav,BorderSizePixel=0,Active=true},window)
    grad(nav,Color3.fromRGB(17,23,30),Color3.fromRGB(15,21,29),90)
    local navEdge=rule(window,NAV_W-1,0,1,600,C.line)
    navEdge.BackgroundTransparency=.5
    local header=make("Frame",{Name="Header",Position=UDim2.fromOffset(NAV_W,0),
        BackgroundColor3=C.head,BorderSizePixel=0,Active=false},window)
    local headerRule=rule(window,NAV_W,85,800,1,C.line)
    headerRule.BackgroundTransparency=.55
    local sideLight=rule(nav,0,0,2,67,C.accent)
    sideLight.BackgroundTransparency=.12
    local logo=round(make("Frame",{Name="BrandMark",Position=UDim2.fromOffset(14,17),
        Size=UDim2.fromOffset(30,30),BackgroundColor3=C.raised,BorderSizePixel=0},nav),8)
    stroke(logo,C.glow,.5)
    text(logo,"V",9,1,16,27,17,C.accent,true)
    local brand=text(nav,"VEXED",53,13,86,26,17,C.text,true)
    brand.TextXAlignment=Enum.TextXAlignment.Left
    text(nav,"VD  /  CONTROL",54,36,92,12,8,C.faint,true)
    local brandRule=rule(nav,14,66,124,1,C.line)
    brandRule.BackgroundTransparency=.55
    local menuLabel=text(nav,"PAGES",16,75,118,14,9,C.faint,true)
    local navButtons={}
    local draw
    for i,page in ipairs(pages) do
        local b=round(make("TextButton",{Name="Page_"..page,
            Text="",Position=UDim2.fromOffset(8,95+(i-1)*38),
            Size=UDim2.fromOffset(136,33),BackgroundColor3=C.nav,
            BorderSizePixel=0,AutoButtonColor=false},nav),7)
        local strip=round(make("Frame",{Position=UDim2.fromOffset(0,8),
            Size=UDim2.fromOffset(2,17),BackgroundColor3=C.accent,
            BorderSizePixel=0,Visible=false},b),3)
        local glyph=round(make("Frame",{Name="Glyph",Position=UDim2.fromOffset(10,6),
            Size=UDim2.fromOffset(22,21),BorderSizePixel=0,
            BackgroundColor3=C.off},b),6)
        local index=text(glyph,icons[i],7,0,12,21,10,C.faint,true)
        local label=text(b,page,42,0,89,33,11,C.dim,true)
        local item={button=b,bar=strip,glyph=glyph,index=index,label=label,page=page,hover=false}
        navButtons[page]=item
        scope:connect(b.Activated,function()
            if self.cameraLooking then return end
            if self.capturing then return end
            hub:set({"page"},page)
            if draw then draw() end
        end)
        scope:connect(b.MouseEnter,function()
            item.hover=true
            if hub.cfg.page~=page then b.BackgroundColor3=C.panel end
        end)
        scope:connect(b.MouseLeave,function()
            item.hover=false
            if hub.cfg.page~=page then b.BackgroundColor3=C.nav end
        end)
    end
    self.navItems=navButtons
    local navStatus=round(make("Frame",{Name="RuntimeIndicator",
        BackgroundColor3=C.panel,BorderSizePixel=0,Position=UDim2.fromOffset(10,0),
        Size=UDim2.fromOffset(132,39)},nav),8)
    stroke(navStatus,C.line,.67)
    local navDot=dot(navStatus,10,12,C.mint,6)
    local navStatusText=text(navStatus,"READY",23,4,103,17,9,C.text,true)
    local navStatusSmall=text(navStatus,"VD sessions only",23,21,102,12,8,C.faint)
    local eyebrow=text(header,"VIOLENCE DISTRICT  /  HUB",18,9,306,14,9,C.accent,true)
    local headline=text(header,"Overview",18,23,342,29,20,C.text,true)
    local summary=text(header,"Session status and quick access",19,51,348,15,10,C.dim)
    local liveChip=round(make("Frame",{BackgroundColor3=C.panel,BorderSizePixel=0},header),7)
    stroke(liveChip,C.line,.67)
    local liveDot=dot(liveChip,8,10,C.mint,6)
    local liveLabel=text(liveChip,"LIVE",20,0,60,26,9,C.mint,true)
    local version=text(header,"",19,68,350,12,8,C.faint,true)
    self.versionLabel=version
    local body=make("ScrollingFrame",{Name="Content",BackgroundTransparency=1,
        BorderSizePixel=0,ScrollingDirection=Enum.ScrollingDirection.Y,
        ScrollBarThickness=3,ScrollBarImageColor3=C.accent,
        CanvasSize=UDim2.fromOffset(0,0),ScrollBarImageTransparency=.25},window)
    self.body=body
    local footer=make("Frame",{Name="Footer",AnchorPoint=Vector2.new(0,1),
        Position=UDim2.fromScale(0,1),Size=UDim2.new(1,0,0,44),
        BackgroundColor3=C.nav,BorderSizePixel=0},window)
    local footerRule=rule(footer,0,0,1200,1,C.line)
    footerRule.BackgroundTransparency=.55
    local keyBtn=btn(footer,"R SHIFT",10,9,81,26,C.raised)
    stroke(keyBtn,C.line,.6)
    local hint=text(footer,"TOGGLE",99,0,83,44,9,C.faint,true)
    local saveBtn=btn(footer,"SAVED",0,9,127,26,C.panel)
    saveBtn.TextColor3=C.mint
    stroke(saveBtn,C.line,.67)
    local unloadBtn=btn(footer,"UNLOAD",0,9,80,26,C.panel)
    unloadBtn.TextColor3=C.dim
    stroke(unloadBtn,C.line,.67)
    -- Minimal in-match Left Alt pursuit indicator independent of the menu's scroll
    -- redraw. Only visible while the physical key is held in an active round.
    local qHud=round(make("Frame",{Name="ShieldAltStatusHud",
        AnchorPoint=Vector2.new(.5,1),Position=UDim2.new(.5,0,1,-147),
        Size=UDim2.fromOffset(306,34),BackgroundColor3=C.bg,
        BackgroundTransparency=.13,BorderSizePixel=0,Visible=false,
        Active=false,ZIndex=65},gui),9)
    stroke(qHud,C.glow,.28)
    local qHudMark=dot(qHud,12,13,C.accent,7)
    qHudMark.ZIndex=66
    local qHudText=text(qHud,"LEFT ALT  /  SHIELD PURSUIT",27,0,267,34,10,C.text,true)
    qHudText.ZIndex=66
    self.homingHud,self.homingHudStatus=qHud,qHudText
    function self:updateHomingHud()
        local status=hub.shieldHoming and hub.shieldHoming:status()
        local rush=hub.shieldCharge and hub.shieldCharge.rush
        local inRush=rush and rush.ackAt and not rush.ended
            and hub.shieldSteer and hub.shieldSteer.active
        local visible=hub.active and hub.cfg.assist.shieldHoming==true
            and status and status.held and inRush and not window.Visible and hub:roundActive()
        qHud.Visible=visible==true
        if not visible then return end
        if status.tracking then
            local carrying=status.carrying==true
            qHudText.Text=string.format("LEFT ALT  /  %s  %s  %.0f studs",
                carrying and "CARRY" or "LOCK",
                tostring(status.target or "KILLER"):sub(1,13),status.distance or 0)
            qHudMark.BackgroundColor3=carrying and Color3.fromRGB(255,194,101) or C.mint
        else
            qHudText.Text="LEFT ALT  /  "..tostring(status.state or "ACQUIRING")
            qHudMark.BackgroundColor3=C.accent
        end
    end
    -- The captured stock 3s reference stays visible alongside the local
    -- Charge gate / phase request. Neither bar establishes server stun eligibility.
    local timingHud=round(make("Frame",{Name="ShieldTimingTestHud",
        AnchorPoint=Vector2.new(.5,1),Position=UDim2.new(.5,0,1,-212),
        Size=UDim2.fromOffset(318,63),BackgroundColor3=C.bg,
        BackgroundTransparency=.08,BorderSizePixel=0,Visible=false,
        Active=false,ZIndex=65},gui),9)
    stroke(timingHud,C.line,.26)
    local timingTitle=text(timingHud,"SHIELD  /  STOCK 3.0s REF",11,3,293,19,10,C.text,true)
    timingTitle.ZIndex=66
    local nativeTrack=round(make("Frame",{Name="NativeReferenceTrack",
        Position=UDim2.fromOffset(11,26),Size=UDim2.fromOffset(296,5),
        BackgroundColor3=C.off,BorderSizePixel=0,ZIndex=66},timingHud),4)
    local nativeFill=round(make("Frame",{Name="NativeReferenceFill",
        Size=UDim2.fromScale(0,1),BackgroundColor3=C.faint,
        BorderSizePixel=0,ZIndex=67},nativeTrack),4)
    local localTrack=round(make("Frame",{Name="LocalRequestTrack",
        Position=UDim2.fromOffset(11,37),Size=UDim2.fromOffset(296,5),
        BackgroundColor3=C.off,BorderSizePixel=0,ZIndex=66},timingHud),4)
    local localFill=round(make("Frame",{Name="LocalRequestFill",
        Size=UDim2.fromScale(0,1),BackgroundColor3=C.accent,
        BorderSizePixel=0,ZIndex=67},localTrack),4)
    local timingCaption=text(timingHud,"TOP: STOCK 3.0s  /  BELOW: LOCAL INPUT GATE",
        11,44,294,15,8,C.dim)
    timingCaption.ZIndex=66
    self.timingHud,self.timingTitle,self.timingCaption=timingHud,timingTitle,timingCaption
    self.timingNativeFill,self.timingLocalFill=nativeFill,localFill
    function self:updateTimingHud()
        local module=hub.shieldCharge
        local a=module and module.rush
        local live=a and a.ackAt and not a.ended and a.character==hub.player.Character
        local wanted=hub.cfg.assist.shieldCharge==true or hub.cfg.assist.shieldMotion==true
            or hub.cfg.assist.shieldFastRamp==true
        local show=hub.active and wanted and live and not window.Visible and hub:roundActive()
        timingHud.Visible=show==true
        if not show then return end
        local report=module:status()
        if not report then return end
        local nativeBurstAge=report.observedNativeChargeAge
        local nativeRushAge=report.observedNativeRushAge
        local burst=hub.cfg.assist.shieldMotion==true and
            (nativeBurstAge or report.activeBurstAge)~=nil
        local actualClock=burst and type(nativeBurstAge)=="number"
            or not burst and type(nativeRushAge)=="number"
        local age=burst and (nativeBurstAge or report.activeBurstAge)
            or (nativeRushAge or report.stunReferenceAge)
        if type(age)~="number" or age~=age then age=0 end
        local localTarget=burst and (report.currentNativeBurstSeconds or 4)
            or (report.currentNativeReadySeconds or report.selectedSeconds or 3)
        localFill.Size=UDim2.fromScale(math.clamp(age/localTarget,0,1),1)
        nativeFill.Size=UDim2.fromScale(math.clamp(age/3,0,1),1)
        if burst then
            timingTitle.Text=string.format("CHARGED BURST  /  %.2fs %s",age,
                actualClock and "elapsed" or "request age")
            timingCaption.Text=string.format("STOCK 3s / LOCAL %.1fs PHASE%s",localTarget,
                actualClock and " / ACTIVE CLOCK" or " / UNVERIFIED")
        else
            local targetRamp=report.normalRampTarget or 4
            local speedMatched=type(report.observedNativeRampSeconds)=="number"
                and math.abs(report.observedNativeRampSeconds-targetRamp)<.01
            local fullRamp=hub.cfg.assist.shieldFastRamp
                and speedMatched and age>=targetRamp
                and type(report.observedPhysicalSpeed)=="number"
                and report.observedPhysicalSpeed>=16.5
            timingTitle.Text=string.format("SHIELD / %.2fs %s / %s",age,
                actualClock and "native" or "request age",
                hub.cfg.assist.shieldFastRamp and
                    (fullRamp and "RAMP FULL" or speedMatched and "ACCELERATING"
                        or "RAMP UNVERIFIED") or "STOCK RAMP")
            local gateSynced=actualClock and report.nativeGateClockMatched
                and type(report.currentNativeReadySeconds)=="number"
                and math.abs(report.currentNativeReadySeconds-(report.selectedSeconds or 3))<.001
            timingCaption.Text=hub.cfg.assist.shieldFastRamp
                and string.format("RAMP %.1fs / STUN CUE 3s / BOOST %.1fs %s",
                    targetRamp,localTarget,gateSynced and "LOCAL" or "PENDING")
                or string.format("STUN CUE 3s / BOOST INPUT %.1fs %s",
                    localTarget,gateSynced and "LOCAL" or "PENDING")
        end
    end
    local toast=round(make("TextLabel",{Name="Toast",Text="",
        BackgroundColor3=C.raised,BorderSizePixel=0,Font=Enum.Font.GothamMedium,
        TextSize=11,TextColor3=C.accent,TextXAlignment=Enum.TextXAlignment.Left,
        TextTruncate=Enum.TextTruncate.AtEnd,ZIndex=50,Visible=false},window),9)
    stroke(toast,C.accent,.6)
    self.toast=function(message)
        if not scope.alive then return end
        toast.Text="     "..tostring(message)
        toast.Visible=true
        local stamp=os.clock()
        self.toastAt=stamp
        task.delay(3.8,function()
            if scope.alive and self.toastAt==stamp then toast.Visible=false end
        end)
    end
    function self:setSaveState(message,failed)
        self.saveFailed=failed
        saveBtn.Text=failed and "SAVE FAILED / RETRY" or
            message=="Saved" and "SAVED" or
            message=="Saving…" and "SAVING..." or tostring(message)
        saveBtn.TextColor3=failed and C.red or C.mint
    end
    scope:connect(saveBtn.Activated,function() if self.saveFailed then hub:save() end end)
    scope:connect(unloadBtn.Activated,function()
        if not self.cameraLooking then hub:Destroy() end
    end)
    scope:connect(keyBtn.Activated,function()
        if not self.cameraLooking then self.capturing=true self:refresh() end
    end)
    local function bindLayout(fn)
        self.layouts[#self.layouts+1]=fn
        fn(self.width)
    end
    local function heading(y,title,detail)
        local at=Y(y)
        local over=text(body,title:upper(),1,at,450,15,9,C.accent,true)
        local sub=text(body,detail or "",1,at+17,510,15,10,C.dim)
        bindLayout(function(w)
            over.Size=UDim2.fromOffset(w-8,15)
            sub.Size=UDim2.fromOffset(w-8,16)
        end)
    end
    local function section(y,value)
        local at=Y(y)
        local l=text(body,value:upper(),2,at,420,16,9,C.faint,true)
        local r=rule(body,0,at+18,400,1,C.line)
        r.BackgroundTransparency=.55
        bindLayout(function(w) l.Size=UDim2.fromOffset(w,16) r.Size=UDim2.fromOffset(w-10,1) end)
    end
    local function selectedButton(b,active)
        b.BackgroundColor3=active and C.accent or C.off
        b.TextColor3=active and C.bg or C.dim
        local edge=b:FindFirstChild("Border")
        if edge then edge.Color=active and C.accent or C.line end
    end
    local function addToggle(y,title,detail,path,major)
        local height=detail and 51 or 43
        local row=round(make("TextButton",{Name="Toggle_"..path[#path],
            Text="",BackgroundColor3=C.panel,BorderSizePixel=0,AutoButtonColor=false,
            Position=UDim2.fromOffset(0,Y(y)),Size=UDim2.fromOffset(465,height)},body),8)
        stroke(row,C.line,.7)
        local bar=round(make("Frame",{Position=UDim2.fromOffset(0,10),
            Size=UDim2.fromOffset(2,height-20),BackgroundColor3=major and C.accent or C.line,
            BorderSizePixel=0},row),3)
        local name=text(row,title,12,detail and 6 or 8,360,21,12,C.text,true)
        local desc=detail and text(row,detail,13,27,380,21,10,C.dim) or nil
        if desc then desc.TextWrapped=true desc.TextTruncate=Enum.TextTruncate.None end
        local badge=round(make("Frame",{Size=UDim2.fromOffset(57,24),
            BackgroundColor3=C.off,BorderSizePixel=0},row),7)
        local bd=dot(badge,9,9,C.faint,6)
        local status=text(badge,"OFF",21,0,33,24,9,C.dim,true)
        bindLayout(function(w)
            row.Size=UDim2.fromOffset(w-5,height)
            name.Size=UDim2.fromOffset(w-96,21)
            if desc then desc.Size=UDim2.fromOffset(w-96,22) end
            badge.Position=UDim2.fromOffset(w-71,(height-24)/2)
        end)
        local function refresh()
            local on=hub:get(path)==true
            local words,ready=Ui.assistState(hub,path)
            local tint=ready and C.mint or on and C.accent or C.dim
            badge.BackgroundColor3=ready and Color3.fromRGB(24,60,53) or C.off
            bd.BackgroundColor3=tint
            status.Text,status.TextColor3=words,tint
            row.BackgroundColor3=on and C.raised or C.panel
            bar.BackgroundColor3=on and tint or C.line
        end
        self.rows[#self.rows+1]=refresh
        self.pageScope:connect(row.Activated,function()
            if self.cameraLooking then return end
            local v=not hub:get(path)
            local ok,reason=hub:canEnable(path,v)
            if not ok then self.toast(reason) return end
            hub:set(path,v)
        end)
        return row
    end
    local function addCard(y,title,detail,path,column,columns,height)
        local b=round(make("TextButton",{Name="Card_"..path[#path],Text="",
            BackgroundColor3=C.panel,BorderSizePixel=0,
            AutoButtonColor=false},body),8)
        stroke(b,C.line,.7)
        local light=round(make("Frame",{Position=UDim2.fromOffset(12,12),
            Size=UDim2.fromOffset(19,19),BackgroundColor3=C.off,
            BorderSizePixel=0},b),6)
        local glyph=text(light,column==1 and "·" or "·",6,0,12,19,13,C.accent,true)
        local name=text(b,title,37,10,170,21,12,C.text,true)
        local desc=text(b,detail or "",12,38,230,36,10,C.dim)
        desc.TextWrapped=true desc.TextTruncate=Enum.TextTruncate.None
        desc.TextYAlignment=Enum.TextYAlignment.Top
        local sw=round(make("Frame",{BackgroundColor3=C.off,BorderSizePixel=0},b),7)
        local state=text(sw,"OFF",0,0,49,22,9,C.dim,true)
        state.TextXAlignment=Enum.TextXAlignment.Center
        bindLayout(function(w)
            local cw=(w-5-(columns-1)*8)/columns
            local hh=math.floor(height*.82+.5)
            b.Position,b.Size=UDim2.fromOffset((column-1)*(cw+8),Y(y)),UDim2.fromOffset(cw,hh)
            name.Size=UDim2.fromOffset(cw-103,21)
            desc.Size=UDim2.fromOffset(cw-26,math.max(28,hh-41))
            sw.Position,sw.Size=UDim2.fromOffset(cw-59,10),UDim2.fromOffset(47,22)
            state.Size=UDim2.fromOffset(47,22)
        end)
        self.rows[#self.rows+1]=function()
            local on=hub:get(path)==true
            b.BackgroundColor3=on and C.raised or C.panel
            local words,ready=Ui.assistState(hub,path)
            sw.BackgroundColor3=ready and Color3.fromRGB(23,60,52) or C.off
            state.Text=words
            state.TextColor3=ready and C.mint or on and C.accent or C.dim
        end
        self.pageScope:connect(b.Activated,function()
            if self.cameraLooking then return end
            local desired=not hub:get(path)
            local ok,reason=hub:canEnable(path,desired)
            if not ok then self.toast(reason) return end
            hub:set(path,desired)
        end)
    end
    local function slider(y,title,path,low,high,step,suffix,logScale,column,columns)
        local frame=round(make("Frame",{Position=UDim2.fromOffset(0,Y(y)),
            BackgroundColor3=C.panel,BorderSizePixel=0},body),8)
        stroke(frame,C.line,.7)
        local name=text(frame,title,12,7,280,21,11,C.text,true)
        local numeric=round(make("TextBox",{Text="",BackgroundColor3=C.off,
            BorderSizePixel=0,ClearTextOnFocus=false,TextColor3=C.accent,
            Font=Enum.Font.GothamBold,TextSize=11,TextXAlignment=Enum.TextXAlignment.Center,
            Size=UDim2.fromOffset(94,25)},frame),7)
        local hit=make("Frame",{Name="SliderHitArea",Position=UDim2.fromOffset(12,32),
            BackgroundTransparency=1,Size=UDim2.new(1,-24,0,23),Active=true},frame)
        local track=round(make("Frame",{Position=UDim2.fromOffset(4,9),
            Size=UDim2.new(1,-8,0,4),BackgroundColor3=C.off,
            BorderSizePixel=0},hit),4)
        local fill=round(make("Frame",{Size=UDim2.fromScale(.5,1),
            BackgroundColor3=C.accent,BorderSizePixel=0},track),4)
        grad(fill,C.glow,C.accent,0)
        local handle=round(make("Frame",{AnchorPoint=Vector2.new(.5,.5),
            Size=UDim2.fromOffset(11,11),Position=UDim2.fromScale(.5,.5),
            BackgroundColor3=C.text,BorderSizePixel=0},track),8)
        bindLayout(function(w)
            local count=columns or 1
            local cw=(w-5-(count-1)*8)/count
            local compact=count>1
            frame.Position=UDim2.fromOffset(((column or 1)-1)*(cw+8),Y(y))
            frame.Size=UDim2.fromOffset(cw,61)
            name.Size=UDim2.fromOffset(cw-(compact and 84 or 114),21)
            numeric.Size=UDim2.fromOffset(compact and 70 or 94,25)
            numeric.Position=UDim2.fromOffset(cw-(compact and 80 or 106),6)
        end)
        local function refresh()
            local value=hub:get(path)
            local ratio=logScale and math.log(value/low)/math.log(high/low) or (value-low)/(high-low)
            ratio=math.clamp(ratio,0,1)
            fill.Size=UDim2.fromScale(ratio,1)
            handle.Position=UDim2.fromScale(ratio,.5)
            if not numeric:IsFocused() then
                numeric.Text=string.format(step<.1 and "%.2f" or step<1 and "%.1f" or "%.0f",value)..(suffix or "")
            end
        end
        self.rows[#self.rows+1]=refresh
        local function change(x)
            local ratio=math.clamp((x-track.AbsolutePosition.X)/math.max(track.AbsoluteSize.X,1),0,1)
            local value=logScale and low*(high/low)^ratio or low+(high-low)*ratio
            value=math.clamp(math.floor(value/step+.5)*step,low,high)
            hub:set(path,value,true)
        end
        self.pageScope:connect(hit.InputBegan,function(input)
            if not self.cameraLooking and (input.UserInputType==Enum.UserInputType.MouseButton1
                or input.UserInputType==Enum.UserInputType.Touch) then
                self.slider=change
                change(input.Position.X)
            end
        end)
        self.pageScope:connect(numeric.FocusLost,function()
            local v=Ui.number(numeric.Text,low,high,step)
            if v then hub:set(path,v)
            else refresh() end
        end)
    end
    local function note(y,heading,detail,color)
        local panel=round(make("Frame",{Position=UDim2.fromOffset(0,Y(y)),
            Size=UDim2.fromOffset(465,50),BackgroundColor3=C.panel,BorderSizePixel=0},body),8)
        stroke(panel,C.line,.7)
        dot(panel,12,10,color or C.accent,6)
        local h=text(panel,heading,24,3,390,20,10,C.text,true)
        local d=text(panel,detail,12,24,430,23,10,C.dim)
        d.TextWrapped=true d.TextTruncate=Enum.TextTruncate.None
        bindLayout(function(w)
            panel.Size=UDim2.fromOffset(w-5,50)
            h.Size=UDim2.fromOffset(w-40,20)
            d.Size=UDim2.fromOffset(w-29,23)
        end)
        return panel
    end
    local function metric(y,col,count,title,value,desc)
        local box=round(make("Frame",{Name="Metric_"..title,
            BackgroundColor3=C.panel,BorderSizePixel=0},body),8)
        stroke(box,C.line,.72)
        local top=text(box,title:upper(),11,6,155,18,9,C.faint,true)
        local number=text(box,value,11,23,140,30,19,C.text,true)
        local caption=text(box,desc or "",11,55,147,16,9,C.dim)
        bindLayout(function(w)
            local cw=(w-5-(count-1)*8)/count
            box.Position,box.Size=UDim2.fromOffset((col-1)*(cw+8),Y(y)),
                UDim2.fromOffset(cw,78)
            top.Size=UDim2.fromOffset(cw-18,18)
            number.Size=UDim2.fromOffset(cw-19,30)
            caption.Size=UDim2.fromOffset(cw-19,16)
        end)
        return {value=number,desc=caption,box=box}
    end
    local function setCanvas(h) body.CanvasSize=UDim2.fromOffset(0,Y(h)) end
    local function modalPalette(category,swatch,hexbox)
        if self.paletteScope then self.paletteScope:destroy() self.paletteScope=nil end
        local ps=self.pageScope:child()
        self.paletteScope=ps
        local panel=round(make("Frame",{Name="Palette",Size=UDim2.fromOffset(312,132),
            AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),
            BackgroundColor3=C.raised,BorderSizePixel=0,ZIndex=35},window),12)
        stroke(panel,C.accent,.3)
        ps:add(function() panel:Destroy() end)
        local caption=text(panel,"CHOOSE "..(colorNames[category] or category):upper().." COLOUR",14,10,278,20,11,C.accent,true)
        local variants={"FF687D","70BDFF","E9C95E","B69B46","83E9C1",
            "B3D378","F2F5FA","FF9369","F4CD69","C5ABF5"}
        for i,hex in ipairs(variants) do
            local b=round(make("TextButton",{Name="Swatch_"..hex,Text="",
                Position=UDim2.fromOffset(14+(i-1)%5*59,44+math.floor((i-1)/5)*37),
                Size=UDim2.fromOffset(48,27),BackgroundColor3=Color3.fromHex(hex),
                BorderSizePixel=0,AutoButtonColor=false,ZIndex=36},panel),8)
            stroke(b,C.line,.3)
            ps:connect(b.Activated,function()
                hub:set({"colours",category},hex)
                swatch.BackgroundColor3=Color3.fromHex(hex)
                hexbox.Text="#"..hex
                self:closePalette()
            end)
        end
        local close=btn(panel,"X",280,6,23,23,C.panel)
        close.ZIndex=36
        ps:connect(close.Activated,function() self:closePalette() end)
    end
    function self:closePalette()
        if self.paletteScope then self.paletteScope:destroy() self.paletteScope=nil end
    end
    local function makeColour(y,category,col)
        local tile=round(make("Frame",{Name="Colour_"..category,
            BackgroundColor3=C.panel,BorderSizePixel=0},body),8)
        stroke(tile,C.line,.7)
        local swatch=btn(tile,"",11,12,22,22,Color3.fromHex(hub.cfg.colours[category]))
        stroke(swatch,C.line,.45)
        local name=text(tile,colorNames[category],41,4,150,19,10,C.text,true)
        local hex=round(make("TextBox",{Text="#"..hub.cfg.colours[category],
            ClearTextOnFocus=false,BackgroundColor3=C.off,BorderSizePixel=0,
            TextColor3=C.accent,Font=Enum.Font.GothamBold,TextSize=9,
            TextXAlignment=Enum.TextXAlignment.Center,Size=UDim2.fromOffset(84,20)},tile),6)
        bindLayout(function(w)
            local cw=(w-13)/2
            local left=(col-1)*(cw+8)
            tile.Position,tile.Size=UDim2.fromOffset(left,Y(y)),UDim2.fromOffset(cw,46)
            name.Size=UDim2.fromOffset(cw-55,19)
            hex.Position=UDim2.fromOffset(cw-94,23)
            hex.Size=UDim2.fromOffset(84,20)
        end)
        self.rows[#self.rows+1]=function()
            swatch.BackgroundColor3=Color3.fromHex(hub.cfg.colours[category])
            if not hex:IsFocused() then hex.Text="#"..hub.cfg.colours[category] end
        end
        self.pageScope:connect(swatch.Activated,function()
            if not self.cameraLooking then modalPalette(category,swatch,hex) end
        end)
        self.pageScope:connect(hex.FocusLost,function()
            local v=hex.Text:gsub("^#",""):upper()
            if #v==6 and v:match("^%x+$") then hub:set({"colours",category},v) end
            hex.Text="#"..hub.cfg.colours[category]
        end)
    end
    local function makeMode(y,category,col)
        local tile=round(make("Frame",{Name="Mode_"..category,
            BackgroundColor3=C.panel,BorderSizePixel=0},body),8)
        stroke(tile,C.line,.7)
        local swatch=round(make("Frame",{Position=UDim2.fromOffset(12,8),
            Size=UDim2.fromOffset(15,15),BackgroundColor3=Color3.fromHex(hub.cfg.colours[category]),
            BorderSizePixel=0},tile),5)
        local title=text(tile,colorNames[category],36,5,200,20,11,C.text,true)
        local modeArea=round(make("Frame",{BackgroundColor3=C.off,BorderSizePixel=0},tile),6)
        local choices={}
        for i,words in ipairs({"OFF","AURA","+ TAG"}) do
            local b=btn(modeArea,words,0,1,55,21,C.off)
            b.Name="Mode_"..category.."_"..(i-1)
            b.TextSize=9
            choices[i]=b
            self.pageScope:connect(b.Activated,function()
                if not self.cameraLooking then hub:set({"modes",category},i-1) end
            end)
        end
        bindLayout(function(w)
            local cw=(w-13)/2
            tile.Position,tile.Size=UDim2.fromOffset((col-1)*(cw+8),Y(y)),
                UDim2.fromOffset(cw,58)
            title.Size=UDim2.fromOffset(cw-52,20)
            modeArea.Position,modeArea.Size=UDim2.fromOffset(11,30),
                UDim2.fromOffset(cw-22,24)
            local sw=(cw-26)/3
            for i,b in ipairs(choices) do
                b.Position,b.Size=UDim2.fromOffset(2+(i-1)*sw,1),
                    UDim2.fromOffset(sw-2,21)
            end
        end)
        self.rows[#self.rows+1]=function()
            local mode=hub.cfg.modes[category]
            for i,b in ipairs(choices) do
                local active=mode==i-1
                b.BackgroundColor3=active and C.accent or C.off
                b.TextColor3=active and C.bg or C.dim
            end
            swatch.BackgroundColor3=Color3.fromHex(hub.cfg.colours[category])
        end
    end
    local function overview()
        heading(0,"AT A GLANCE","Your current VD session, without leaving the match")
        self.liveMetrics={
            match=metric(45,1,3,"Match","LOBBY","Current round"),
            features=metric(45,2,3,"Configured","--","Assistance toggles"),
            errors=metric(45,3,3,"Errors","0","Hub runtime")}
        section(156,"Quick actions")
        addToggle(192,"Auto pallet","Hold left mouse to arm. Native drop with early attack anticipation.",
            {"assist","pallet"},true)
        addToggle(261,"Auto skill checks","Perfect-timing attempts on supported checks.",
            {"assist","skillCheck"},false)
        addToggle(330,"Abysswalker counter","Dark Severance only. Uses Left Ctrl; other killers ignored.",
            {"assist","abyssCrouch"},false)
        self.abyssStatusLabel=text(body,"Crouch status: waiting for target",4,Y(405),510,18,10,C.dim)
        bindLayout(function(w) self.abyssStatusLabel.Size=UDim2.fromOffset(w-10,18) end)
        setCanvas(435)
    end
    local function visuals()
        heading(0,"TARGET DISPLAY","OFF hides it. AURA is outline-only. + TAG adds a small label.")
        local list=Config.categories
        for i,c in ipairs(list) do
            local col=(i-1)%2+1
            local row=math.floor((i-1)/2)
            makeMode(46+row*80,c,col)
        end
        setCanvas(462)
    end
    local function combat()
        heading(0,"CHASE PROTECTION","Precise and deliberate; your movement remains yours")
        section(49,"Defence & timing")
        addToggle(81,"Auto pallet","Hold left mouse near pallets; committed attacks trigger earlier.",
            {"assist","pallet"},true)
        addToggle(150,"Auto parry","Parrying Dagger only; inactive without the dagger.",
            {"assist","parry"},true)
        addToggle(219,"Auto skill checks","Generators, healing and supported unique checks.",
            {"assist","skillCheck"},false)
        addToggle(288,"Auto-crouch / Abysswalker","Dark Severance only. Uses Left Ctrl and native crouch acknowledgement.",
            {"assist","abyssCrouch"},true)
        self.abyssStatusLabel=text(body,"Abysswalker: waiting for native attack cue",5,Y(354),505,20,10,C.dim)
        bindLayout(function(w) self.abyssStatusLabel.Size=UDim2.fromOffset(w-10,20) end)
        section(390,"Aim & equipment")
        addCard(427,"Twist of Fate","Aim correction and hit receipt monitoring.",
            {"assist","gun"},1,2,103)
        addCard(427,"Magic flashlight","Front/side auto-aim. Rear angles excluded.",
            {"assist","flashlight"},2,2,103)
        setCanvas(547)
    end
    local function movement()
        heading(0,"MOTION & CONTROL","Low-overhead quality-of-life and careful handling")
        addCard(46,"Fast sprint vault","Shift sprint vaults; normal slow vaults preserved.",
            {"assist","fastVault"},1,2,105)
        addCard(46,"No fall slowdown","Experimental; native server behaviour applies.",
            {"assist","noFall"},2,2,105)
        addCard(161,"2% haste","A small movement correction; server acceptance varies.",
            {"assist","haste"},1,2,105)
        addCard(161,"Shield steering +","Modest manual turn and speed assist, with stall guard.",
            {"assist","shieldSteer"},2,2,105)
        note(280,"LEFT ALT PURSUIT IN SHIELD TAB","Hold Left Alt during a real shield rush to track the killer.",C.mint)
        slider(359,"Gun selection radius",{"assist","radius"},30,2000,1," px")
        note(449,"SHIELD STATUS","See the Riot Shield tab for wall cleanup and genuine server feedback.",C.accent)
        setCanvas(514)
    end
    local function shield()
        local advanced=self.shieldAdvanced==true
        heading(0,advanced and "SHIELD TIMING" or "RIOT SHIELD",
            advanced and "Accelerate early travel; burst and stun readiness stay separate"
                or "Hold Left Alt during an active rush to steer toward the killer")
        self.liveMetrics={
            cooldown=metric(43,1,3,"Cooldown","--","Server receipt"),
            ramp=metric(43,2,3,"Ramp","4s","Native reference"),
            burst=metric(43,3,3,"Burst","3s","Native reference")}
        if not advanced then
            addToggle(145,"Hold Left Alt / Killer pursuit","Real rush only; targets killers whether carrying or not.",
                {"assist","shieldHoming"},true)
            self.shieldHomingLabel=text(body,"LEFT ALT: ARMED - hold during a native shield rush",
                5,Y(212),505,19,10,C.mint,true)
            addToggle(240,"Responsive shield steering","Stronger turns; WASD stays relative to the shield when looking back.",
                {"assist","shieldSteer"},true)
            addToggle(308,"Pickup alert + save guide","Warns when the pickup animation starts; follows the downed body.",
                {"assist","shieldGuide"},false)
            slider(380,"Left Alt target range",{"assist","shieldHomingRange"},40,300,5,"",false,1,2)
            slider(380,"Left Alt turn rate",{"assist","shieldHomingTurnRate"},80,240,5,"",false,2,2)
            section(465,"Native rush / stun receipts")
            self.shieldStatusLabel=text(body,"Rush: awaiting server acceptance",5,Y(489),505,18,10,C.accent,true)
            self.shieldRequestLabel=text(body,"Charge input: stock three-second reference",5,Y(513),505,18,10,C.dim)
            self.shieldEvidenceLabel=text(body,"Server stuns: no current-session receipt",5,Y(537),505,18,10,C.dim)
            self.shieldMotionLabel=text(body,"Last stop: waiting",5,Y(561),505,18,10,C.dim)
            self.shieldCooldownLabel=text(body,"Cooldown: awaiting native server reply",5,Y(585),505,18,10,C.dim)
            self.shieldImpactLabel=text(body,"Carry release: none observed",5,Y(609),505,18,10,C.dim)
            bindLayout(function(w)
                self.shieldHomingLabel.Size=UDim2.fromOffset(w-10,19)
                for _,v in ipairs({self.shieldStatusLabel,self.shieldRequestLabel,self.shieldEvidenceLabel,
                    self.shieldMotionLabel,self.shieldCooldownLabel,self.shieldImpactLabel}) do
                    v.Size=UDim2.fromOffset(w-10,v.Size.Y.Offset)
                end
            end)
        else
            note(124,"STUN INDICATOR FIXED AT 3.0 SECONDS",
                "Only native acceleration and manual boost input are adjustable.",C.mint)
            addToggle(179,"Shorter wind-up / faster ramp","2s normal speed target plus subtle native startup animation speed.",
                {"assist","shieldFastRamp"},true)
            slider(242,"Time to normal max speed",{"assist","shieldRampSeconds"},1.5,4,.1," s")
            addToggle(310,"Boost as soon as ramp finishes","Native manual boost gate targets end of wind-up; server unverified.",
                {"assist","shieldBoostAfterRamp"},true)
            addToggle(377,"4-second charged burst","Experimental charged-phase timer; native stops remain authoritative.",
                {"assist","shieldMotion"},false)
            addToggle(444,"Custom early boost gate","Only used if ramp-linked boost is OFF; local input, not stun.",
                {"assist","shieldCharge"},false)
            slider(507,"Custom boost input timing",{"assist","shieldChargeSeconds"},1,3,.1," s")
            note(580,"NO FAKE STUN READINESS",
                "The game's original stun cue and ready animation stay at 3s.",C.accent)
        end
        local switch=btn(body,advanced and "BACK TO SHIELD PURSUIT" or "ADVANCED STUN / BURST SETTINGS",
            0,Y(659),self.width-5,30,C.raised)
        stroke(switch,C.accent,.63)
        switch.TextColor3=C.accent
        bindLayout(function(w) switch.Size=UDim2.fromOffset(w-5,30) end)
        self.pageScope:connect(switch.Activated,function()
            if self.cameraLooking then return end
            self.shieldAdvanced=not advanced
            if draw then draw() end
        end)
        setCanvas(706) -- no scrolling in 740px compact layout; advanced stays accessible
    end
    local function camera()
        heading(0,"YOUR CAMERA","All changes are local and revert on unload")
        addToggle(46,"Zoom unlocker","Increase the camera's maximum permitted distance.",
            {"camera","zoom"},true)
        slider(120,"Maximum zoom",{"camera","zoomDistance"},8,1000000,1," studs",true)
        addToggle(213,"Field of view","Use a personally adjustable field of view.",
            {"camera","fov"},true)
        slider(287,"Field of view",{"camera","fovValue"},40,120,1," deg")
        addToggle(379,"Preserve native item aiming","Temporarily respect normal ADS zoom and aiming behaviour.",
            {"camera","preserveAim"},false)
        setCanvas(454)
    end
    local function theme()
        heading(0,"TINT & CLARITY","Hollow outlines, compact labels and your saved palette")
        for i,c in ipairs({"killer","survivors","generators","pallets","windows",
            "hooks","exits","traps","zombies","carrying"}) do
            makeColour(46+math.floor((i-1)/2)*60,c,(i-1)%2+1)
        end
        addCard(357,"Objective colours","Live state colours; completed generators disappear.",
            {"style","states"},1,2,103)
        addCard(357,"Killer carry cue","Carry state changes the killer outline colour.",
            {"style","carryCue"},2,2,103)
        addToggle(470,"Player health colours","Injured players turn gold or red; carry cue takes priority.",
            {"style","health"},false)
        slider(546,"Outline strength",{"style","strength"},.05,1,.01,"",false,1,2)
        slider(546,"Label size",{"style","tagSize"},10,24,1," px",false,2,2)
        slider(626,"Object range",{"style","distance"},50,1000000,1,"",true,1,2)
        slider(626,"Player range",{"style","playerDistance"},50,1000000,1,"",true,2,2)
        setCanvas(710)
    end
    local drawers={Overview=overview,Visuals=visuals,Combat=combat,
        Movement=movement,Shield=shield,Camera=camera,Theme=theme}
    draw=function()
        -- A pointer callback must never retain controls from a destroyed page.
        self.slider,self.dragging,self.resizing=nil,nil,nil
        local focused=S.Input:GetFocusedTextBox()
        if focused and focused:IsDescendantOf(gui) then pcall(focused.ReleaseFocus,focused) end
        self:closePalette()
        if self.pageScope then self.pageScope:destroy() end
        self.pageScope=scope:child()
        table.clear(self.layouts)
        table.clear(self.rows)
        self.shieldStatusLabel,self.shieldEvidenceLabel,self.shieldRequestLabel=nil,nil,nil
        self.shieldMotionLabel,self.shieldCooldownLabel,self.shieldImpactLabel,self.abyssStatusLabel=nil,nil,nil
        self.shieldHomingLabel=nil
        self.liveMetrics=nil
        for _,child in ipairs(body:GetChildren()) do child:Destroy() end
        body.CanvasPosition=Vector2.zero
        local page=hub.cfg.page
        if not drawers[page] then page="Overview" end
        local title=titles[page] or titles.Overview
        headline.Text=title[1]
        summary.Text=title[2]
        drawers[page]()
        self:refresh()
        self:fit()
    end
    local function navRefresh()
        for page,item in pairs(navButtons) do
            local active=hub.cfg.page==page
            item.button.BackgroundColor3=active and C.raised or item.hover and C.panel or C.nav
            item.bar.Visible=active
            item.label.TextColor3=active and C.text or C.dim
            item.glyph.BackgroundColor3=active and C.panel or C.off
            item.index.TextColor3=active and C.accent or C.faint
        end
    end
    function self:updateLive()
        if not scope.alive then return end
        local roundActive=hub:roundActive()
        navDot.BackgroundColor3=roundActive and C.mint or C.accent
        navStatusText.Text=roundActive and "MATCH ACTIVE" or "LOBBY / IDLE"
        navStatusSmall.Text=roundActive and "Monitoring this round" or "Waiting for a round"
        liveDot.BackgroundColor3=roundActive and C.mint or C.accent
        liveLabel.Text=roundActive and "IN MATCH" or "LOBBY"
        liveLabel.TextColor3=roundActive and C.mint or C.accent
        local report=hub.shieldCharge and hub.shieldCharge:status()
        if self.shieldHomingLabel then
            local homing=hub.shieldHoming and hub.shieldHoming:status()
            if not hub.cfg.assist.shieldHoming then
                self.shieldHomingLabel.Text="LEFT ALT: OFF - enable killer pursuit above"
                self.shieldHomingLabel.TextColor3=C.dim
            elseif homing and homing.tracking then
                self.shieldHomingLabel.Text=string.format("LEFT ALT: LOCKED / %s%s / %.0f studs",
                    tostring(homing.target or "killer"):sub(1,22),
                    homing.carrying and " [CARRYING]" or "",
                    homing.distance or 0)
                self.shieldHomingLabel.TextColor3=C.mint
            elseif homing and homing.held then
                self.shieldHomingLabel.Text="LEFT ALT: "..tostring(homing.state)
                self.shieldHomingLabel.TextColor3=C.accent
            else
                self.shieldHomingLabel.Text="LEFT ALT: ARMED - hold during any native Riot Shield rush"
                self.shieldHomingLabel.TextColor3=C.dim
            end
        end
        if self.shieldStatusLabel then
            self.shieldStatusLabel.Text=report and ("Rush: "..tostring(report.lifecycleState or "observing")..
                "  |  last stop: "..tostring(report.lastStopReason or "none")) or "Shield module unavailable"
            local gateSynced=report and report.nativeGateClockMatched
                and report.currentNativeReadySeconds
                and math.abs(report.currentNativeReadySeconds-(report.selectedSeconds or 3))<.001
            local nativeCue=report and report.activeIndicatorLaunchMatched==true
            self.shieldRequestLabel.Text=string.format(
                "STUN CUE 3s %s / manual BOOST %.1fs: gate %s",
                nativeCue and "MATCH" or "UNVERIFIED",
                report and report.selectedSeconds or 3,
                gateSynced and "LOCAL MATCH" or "PENDING")
            local count=report and report.serverStunCount or 0
            self.shieldEvidenceLabel.Text="Server stuns: "..tostring(count)..
                " | under 3s: "..tostring(report and report.underThreeStunReceipts or 0)..
                " | target window: "..tostring(report and report.selectedTargetStunReceipts or 0)
            local observed=report and report.observedBurstSeconds
            self.shieldMotionLabel.Text=report and report.lastStopReason
                and ("Last stop: "..tostring(report.lastStopReason)..
                    (observed and string.format(" | charged %.3fs",observed) or ""))
                or "Last stop: awaiting matched native server event"
            local cooldown=report and report.serverCooldownValue
            self.shieldCooldownLabel.Text=type(cooldown)=="number"
                and string.format("Cooldown: %.0fs native server reply",cooldown)
                or "Cooldown: awaiting native server result"
            local carry=report and report.lastCarryOutcome
            self.shieldImpactLabel.Text=carry and string.format(
                "Carry: %d drop flag, %d cleared / %d tracked | %s",
                carry.released or 0,carry.clearedFlag or 0,carry.tracked or 0,
                tostring(carry.stopReason))
                or "Carry check: no verified post-stop transition yet"
        end
        if self.abyssStatusLabel then
            local crouch=hub.abyssCrouch and hub.abyssCrouch:status()
            self.abyssStatusLabel.Text=not crouch and "Auto-crouch module unavailable" or not crouch.enabled and "Auto-crouch: OFF"
                or crouch.correctMorph and ("Abysswalker: "..tostring(crouch.state):sub(1,43)..
                    " | native crouches: "..tostring(crouch.stats and crouch.stats.crouched or 0))
                or "Auto-crouch waiting: no Abysswalker killer"
        end
        for _,fn in ipairs(self.rows) do fn() end
        if not self.liveMetrics then return end
        local m=self.liveMetrics
        if m.match then
            m.match.value.Text=roundActive and "LIVE" or "IDLE"
            m.match.value.TextColor3=roundActive and C.mint or C.text
        end
        if m.features then
            local count=0
            for _,value in pairs(hub.cfg.assist) do
                if type(value)=="boolean" and value then count+=1 end
            end
            m.features.value.Text=tostring(count)
            m.features.desc.Text="Assists configured ON"
        end
        if m.errors then
            local count=0
            for _,value in pairs(hub.errors or {}) do count+=value end
            m.errors.value.Text=tostring(count)
            m.errors.value.TextColor3=count>0 and C.red or C.mint
            m.errors.desc.Text=count==0 and "No recorded errors" or "Review diagnostics"
        end
        if m.cooldown then
            local cd=report and report.serverCooldownValue
            m.cooldown.value.Text=type(cd)=="number" and fmt(cd,"%.0fs") or "--"
            m.cooldown.desc.Text=type(cd)=="number" and "Current server response" or "Awaiting response"
        end
        if m.burst then
            m.burst.value.Text=hub.cfg.assist.shieldMotion and "4s" or "3s"
            m.burst.value.TextColor3=hub.cfg.assist.shieldMotion and C.accent or C.text
            m.burst.desc.Text=hub.cfg.assist.shieldMotion and "Local phase target" or "Stock reference"
        end
        if m.ramp then
            m.ramp.value.Text=hub.cfg.assist.shieldFastRamp
                and string.format("%.1fs?",hub.cfg.assist.shieldRampSeconds or 2) or "4s"
            m.ramp.desc.Text=hub.cfg.assist.shieldFastRamp
                and "Native local target" or "Stock reference"
        end
    end
    function self:refresh()
        if not scope.alive then return end
        version.Text="VERSION  "..hub.version:upper().." / "..tostring(hub.build):upper()
        keyBtn.Text=self.capturing and "PRESS A KEY" or
            hub.cfg.menuKey=="RightShift" and "R SHIFT" or hub.cfg.menuKey:upper()
        navRefresh()
        self:updateLive()
        self:updateScrolling()
    end
    function self:updateScrolling()
        local content=body.CanvasSize.Y.Offset
        local visible=body.Size.Y.Offset
        local needed=content>visible+1
        body.ScrollingEnabled=needed
        body.ScrollBarThickness=needed and 3 or 0
        if not needed then body.CanvasPosition=Vector2.zero
        elseif body.CanvasPosition.Y>content-visible then
            body.CanvasPosition=Vector2.new(0,math.max(0,content-visible))
        end
    end
    function self:fit()
        local camera=S.Workspace.CurrentCamera
        local viewport=camera and camera.ViewportSize or Vector2.new(1280,720)
        local geometry=Ui.geometry(viewport.X,viewport.Y,hub.cfg.size,hub.cfg.position)
        local w,h,factor,x,y=geometry.width,geometry.height,geometry.scale,geometry.x,geometry.y
        scale.Scale=factor
        window.Size=UDim2.fromOffset(w,h)
        window.Position=UDim2.fromOffset(x,y)
        shadow.Position=UDim2.fromOffset(x,y+5*factor)
        shadow.Size=UDim2.fromOffset((w+15)*factor,(h+15)*factor)
        nav.Size=UDim2.fromOffset(NAV_W,h-FOOTER_H)
        navEdge.Size=UDim2.fromOffset(1,h-FOOTER_H)
        navStatus.Position=UDim2.fromOffset(10,h-91)
        header.Size=UDim2.fromOffset(w-NAV_W,86)
        headerRule.Size=UDim2.fromOffset(w-NAV_W,1)
        liveChip.Position=UDim2.fromOffset(w-NAV_W-99,13)
        liveChip.Size=UDim2.fromOffset(81,26)
        eyebrow.Size=UDim2.fromOffset(w-NAV_W-135,14)
        headline.Size=UDim2.fromOffset(w-NAV_W-142,29)
        summary.Size=UDim2.fromOffset(w-NAV_W-40,15)
        body.Position=UDim2.fromOffset(CONTENT_LEFT,CONTENT_TOP)
        body.Size=UDim2.fromOffset(w-CONTENT_LEFT-14,h-CONTENT_TOP-FOOTER_H-10)
        footer.Size=UDim2.new(1,0,0,FOOTER_H)
        saveBtn.Position=UDim2.fromOffset(w-224,9)
        unloadBtn.Position=UDim2.fromOffset(w-89,9)
        hint.Visible=w>=610
        version.Size=UDim2.fromOffset(w-NAV_W-39,12)
        self.width=w-CONTENT_LEFT-15
        for _,fn in ipairs(self.layouts) do fn(self.width) end
        self:updateScrolling()
        toast.Position=UDim2.fromOffset(CONTENT_LEFT,h-FOOTER_H-42)
        toast.Size=UDim2.fromOffset(w-CONTENT_LEFT-14,32)
    end
    function self:finishInteractions()
        self.slider=nil
        self.dragging=nil
        self.resizing=nil
        self.capturing=false
        self:closePalette()
        for _,item in pairs(navButtons) do item.hover=false end
        local focused=S.Input:GetFocusedTextBox()
        if focused and focused:IsDescendantOf(gui) then pcall(focused.ReleaseFocus,focused) end
        if hub.dirty then hub:save() end
        self:refresh()
    end
    local mouseShield=make("Frame",{Name="MouseLookShield",Size=UDim2.fromScale(1,1),
        BackgroundTransparency=1,Active=true,Visible=false,ZIndex=42},window)
    function self:setCameraLooking(value)
        if self.cameraLooking==value then return end
        if value then self:finishInteractions() end
        self.cameraLooking=value
        mouseShield.Visible=value
        summary.Text=value and "Release right mouse to edit the hub." or
            (titles[hub.cfg.page] or titles.Overview)[2]
    end
    function self:updateMouse()
        if hub.cursor then hub.cursor:step() end
    end
    function self:setVisible(value)
        if not value then self:finishInteractions() end
        window.Visible,shadow.Visible=value,value
        self:updateMouse()
        hub:set({"menuVisible"},value)
    end
    local function pointer(input)
        return Vector2.new(input.Position.X,input.Position.Y)
    end
    local function startResize(input,dx,dy)
        if input.UserInputType~=Enum.UserInputType.MouseButton1
            and input.UserInputType~=Enum.UserInputType.Touch then return end
        if self.cameraLooking then return end
        self:closePalette()
        self.resizing={at=pointer(input),w=window.Size.X.Offset,
            h=window.Size.Y.Offset,x=window.Position.X.Offset,
            y=window.Position.Y.Offset,dx=dx,dy=dy,factor=scale.Scale}
        self.dragging=nil
    end
    for _,edge in ipairs({{-1,0},{1,0},{0,-1},{0,1},{-1,-1},{1,-1},{-1,1},{1,1}}) do
        local dx,dy=edge[1],edge[2]
        local grip=make("Frame",{Name="Resize_"..dx.."_"..dy,
            BackgroundTransparency=1,BorderSizePixel=0,Active=true,ZIndex=6,
            AnchorPoint=Vector2.new(dx==1 and 1 or 0,dy==1 and 1 or 0),
            Position=UDim2.new(dx==1 and 1 or 0,0,dy==1 and 1 or 0,0),
            Size=UDim2.new(dx==0 and 1 or 0,dx==0 and -20 or (dy==0 and 7 or 13),
                dy==0 and 1 or 0,dy==0 and -20 or (dx==0 and 7 or 13))},window)
        scope:connect(grip.InputBegan,function(input) startResize(input,dx,dy) end)
    end
    scope:connect(window.InputBegan,function(input)
        if input.UserInputType~=Enum.UserInputType.MouseButton1
            and input.UserInputType~=Enum.UserInputType.Touch then return end
        local point=pointer(input)
        local offset=(point-window.AbsolutePosition)/scale.Scale
        if self.cameraLooking or self.resizing or offset.Y<5 or offset.Y>80
            or offset.X<NAV_W+6 or offset.X>window.Size.X.Offset-106 then return end
        self.dragging={at=point,x=window.Position.X.Offset,y=window.Position.Y.Offset}
    end)
    scope:connect(S.Input.InputChanged,function(input)
        if input.UserInputType~=Enum.UserInputType.MouseMovement
            and input.UserInputType~=Enum.UserInputType.Touch then return end
        local camera=S.Workspace.CurrentCamera
        local viewport=camera and camera.ViewportSize or Vector2.new(1280,720)
        if self.slider then self.slider(input.Position.X)
        elseif self.resizing then
            local r=self.resizing
            local delta=(pointer(input)-r.at)/r.factor
            local w=math.clamp(r.w+delta.X*r.dx,610,math.max(610,math.min(980,viewport.X-24)))
            local h=math.clamp(r.h+delta.Y*r.dy,465,math.max(465,math.min(740,viewport.Y-24)))
            hub:set({"size"},{w=w,h=h},true)
            hub:set({"position"},{x=(r.x+(w-r.w)*r.dx*r.factor*.5)/viewport.X,
                y=(r.y+(h-r.h)*r.dy*r.factor*.5)/viewport.Y},true)
            self:fit()
        elseif self.dragging then
            local delta=pointer(input)-self.dragging.at
            hub:set({"position"},{x=(self.dragging.x+delta.X)/viewport.X,
                y=(self.dragging.y+delta.Y)/viewport.Y},true)
            self:fit()
        end
    end)
    scope:connect(S.Input.InputEnded,function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1
            or input.UserInputType==Enum.UserInputType.Touch then
            if self.slider or self.dragging or self.resizing then
                self:finishInteractions()
            end
        end
    end)
    self:fit()
    draw()
    return self
end
return Ui

end)()

if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 6739698191 then return end
local env = type(getgenv) == "function" and getgenv() or _G
local globals = getfenv(0)
local previous = env.VEXED_VD_HUB
if type(previous) == "table" and type(previous.Destroy) == "function" then pcall(previous.Destroy, previous, "reexecute") end
local S = {Players = game:GetService("Players"), Replicated = game:GetService("ReplicatedStorage"),
    Workspace = game:GetService("Workspace"), Run = game:GetService("RunService"), Tags = game:GetService("CollectionService"),
    Input = game:GetService("UserInputService"), Http = game:GetService("HttpService"), Actions = game:GetService("ContextActionService")}
pcall(function() S.Gui = game:GetService("GuiService") end)
pcall(function() S.VirtualInput = game:GetService("VirtualInputManager") end)
local player = S.Players.LocalPlayer
if not player then return end
local hub = {version = "2.0.0-rc.50", build="20261223-rc50.1", active = true, S = S, player = player, env = env, scope = Scope.new(),coverage={},inputBlocked=false,
    errors = {}, errorMessages = {}, modules = {}, owned = {}, nextMaintenance = 0, lastViewport = nil, focused = false, dirty = false}
hub.metrics=Metrics.new()
env.VEXED_VD_HUB = hub
local boot = env.VEXED_VD_BOOT
if type(boot) ~= "table" or boot.job ~= game.JobId then boot = {job = game.JobId} env.VEXED_VD_BOOT = boot end
boot.unloaded, boot.hub = false, hub
function hub:record(kind,data,important)
    if self.recorder then
        local ok = pcall(self.recorder.record,self.recorder,kind,data,important)
        if not ok then self.errors.recorder = (self.errors.recorder or 0)+1 end
    end
end
function hub:api(name)
    local value = self.env[name] or globals[name]
    return type(value) == "function" and value or nil
end
function hub:cover(feature,stage,data)
    local state=self.coverage[feature]
    if not state then state={counts={}} self.coverage[feature]=state end
    state.counts[stage]=(state.counts[stage] or 0)+1
    local now=os.clock() local reason=type(data)=="table" and data.reason or nil
    if stage~=state.last or reason~=state.reason or now>=(state.next or 0) then
        state.last,state.reason,state.next=stage,reason,now+10
        self:record("feature."..feature,{stage=stage,detail=data},false)
    end
end
function hub:guard(key,fn,...)
    local began=os.clock()
    local ok,err=pcall(fn,...)
    self.metrics:observe(key,os.clock()-began)
    if not ok then self:report(key,err) end
    return ok
end
local io = {read = hub:api("readfile"), write = hub:api("writefile"),
    encode = function(value) return S.Http:JSONEncode(value) end,
    decode = function(value) return S.Http:JSONDecode(value) end}
hub.cfg, hub.configSource = Config.load(io)
function hub:report(key, message)
    self.errors[key] = (self.errors[key] or 0) + 1
    self.errorMessages[key] = tostring(message):sub(1,1500)
    if self.errors[key] <= 3 then
        warn("[VD HUB] " .. tostring(key) .. ": " .. tostring(message))
        self:record("hub.error",{key=tostring(key),message=self.errorMessages[key]:sub(1,512),stack={self.errorMessages[key]:sub(1,500),self.errorMessages[key]:sub(501,1000),self.errorMessages[key]:sub(1001,1500)},count=self.errors[key]},true)
    end
end
function hub:save()
    self.saveDue = nil
    local ok, reason = Config.save(io, self.cfg)
    self.dirty = not ok
    local changed = self.saveState ~= ok
    self.saveState = ok
    if self.ui then self.ui:setSaveState(ok and "Saved" or "Not saved · retry", not ok) end
    if not ok then
        self:report("settings", reason)
        if changed and self.ui then self.ui.toast("Settings could not be saved. Click the save indicator to retry.") end
    end
    return ok
end
function hub:get(keys)
    local value = self.cfg
    for _, key in ipairs(keys) do value = value[key] end
    return value
end
function hub:set(keys, value, deferred)
    local cursor = self.cfg
    for i = 1, #keys - 1 do cursor = cursor[keys[i]] end
    cursor[keys[#keys]] = value
    self.cfg = Config.sanitize(self.cfg)
    if self.inputs and (keys[1]=="menuVisible" or keys[1]=="assist") then
        if keys[1]=="menuVisible" then
            if self.shieldHoming and value==true then self.shieldHoming:release("MENU OPEN") end
            self.inputs:releaseAll("menu-transition")
        elseif value==false then self.inputs:releaseOwner(keys[2]) end
    end
    if keys[1]=="assist" and keys[2]=="shieldHoming" and value==false and self.shieldHoming then
        self.shieldHoming:release("DISABLED")
    end
    if not deferred then self:record("setting",{path = table.concat(keys,"."),value = value},false) end
    self.dirty = true
    if deferred then
        self.saveDue = os.clock() + .3
        if self.ui then self.ui:setSaveState("Saving…", false) end
    else self:save() end
    if self.ui then self.ui:refresh() end
    if self.visuals then self.visuals.next = 0 end
end
function hub:isFocused()
    local probe = self:api("isrbxactive") or self:api("isgameactive")
    if probe then
        local ok, value = pcall(probe)
        if ok and type(value) == "boolean" then return value end
    end
    return self.focused
end
function hub:roundActive()
    local character=self.player.Character
    if not character or not character.Parent or self.player:GetAttribute("spectate") or self.player:GetAttribute("IsDead")
        or self.player:GetAttribute("HasEscaped") or self.player:GetAttribute("RankedFinishOrder") then return false end
    local humanoid=character:FindFirstChildOfClass("Humanoid")
    if not humanoid or humanoid.Health<=0 then return false end
    if not Rules.role(self.player) then return false end
    if S.Replicated:GetAttribute("RoundInProgress") == false then return false end
    return character:GetAttribute("RoundScriptsActive") == true or character:HasTag("PlayingRound")
end
function hub:module(names,root)
    local object = root or S.Replicated:FindFirstChild("Modules")
    for name in names:gmatch("[^.]+") do object = object and object:FindFirstChild(name) end
    if not self.active or not object or not object:IsA("ModuleScript") then return nil end
    local record = self.modules[names]
    if record and record.object == object then return record.value end
    local ok, value = pcall(require, object)
    if not self.active then return nil end
    if ok and type(value) == "table" then self.modules[names] = {object = object, value = value} return value end
    self:report("module:" .. names, ok and "Unexpected module value" or value)
end
function hub:canEnable(keys, wanted)
    if not wanted or keys[1] ~= "assist" then return true end
    if not self.assist then return false, "Assistance is preparing. Try again in a moment." end
    local name, cap = keys[2], self.assist.capabilities
    if name == "gun" or name == "noFall" then
        if not self:roundActive() then return true end
        return name=="gun" and cap.gun==true or name=="noFall" and cap.haste==true, "Native item / movement support is still preparing."
    end
    if name == "flashlight" then
        -- Users can preconfigure flashlight assistance before the match has
        -- loaded native item modules. Live availability is still checked
        -- below when a round is active; this only saves their preference.
        if not self:roundActive() then return true end
        return cap.flashFacing == true, "Flashlight support is unavailable or still preparing."
    end
    if name == "haste" or name == "fastVault" then
        if not self:roundActive() then return true end
        return cap[name] == true, "Movement support is unavailable or still preparing."
    end
    if name == "pallet" and not self:roundActive() then return true end
    if name == "pallet" then return self.pallet and self.pallet.capable == true, "Pallet support is unavailable or still preparing." end
    if name=="parry" then return true end -- Item-aware support waits quietly for the dagger.
    if name == "skillCheck" then
        local supported = S.VirtualInput ~= nil or (self:api("keypress") and self:api("keyrelease"))
        return not not supported, "This executor needs a working keyboard input API."
    end
    return true
end
function hub:writeOwned(object, key, value)
    local fields = self.owned[object]
    if not fields then fields = {} self.owned[object] = fields end
    local record = fields[key]
    if not record then record = {original = object[key]} fields[key] = record end
    if object[key] ~= value then object[key] = value end
    record.last = value
end
function hub:restoreOwned(object, key)
    local fields = self.owned[object]
    local record = fields and fields[key]
    if not record then return end
    pcall(function() if object[key] == record.last then object[key] = record.original end end)
    fields[key] = nil
    if not next(fields) then self.owned[object] = nil end
end
function hub:cameraStep()
    local camera = S.Workspace.CurrentCamera
    if not camera then return end
    if self.lastOwnedCamera and self.lastOwnedCamera ~= camera then self:restoreOwned(self.lastOwnedCamera, "FieldOfView") end
    self.lastOwnedCamera = camera
    if not self:roundActive() or camera.CameraType == Enum.CameraType.Scriptable or not self.camera or not self.camera:canApply() then
        self:restoreOwned(player,"CameraMaxZoomDistance")
        self:restoreOwned(camera,"FieldOfView")
        return
    end
    if self.cfg.camera.zoom then self:writeOwned(player, "CameraMaxZoomDistance", math.max(player.CameraMinZoomDistance, self.cfg.camera.zoomDistance)) self:cover("camera.zoom","applied",{maximum=player.CameraMaxZoomDistance})
    else self:restoreOwned(player, "CameraMaxZoomDistance") end
    local native, modules = self.assist and self.assist.native, self.assist and self.assist.modules
    local fovModule = modules and modules.fov
    local override = native and native.override and native.override(fovModule)
    local tweening = native and native.tween and native.tween(fovModule)
    local aiming = player:GetAttribute("TofAimZoom") == true or (self.assist and self.assist.flashPart ~= nil) or override
    if self.cfg.camera.fov then
        if not self.cfg.camera.preserveAim or (not aiming and not tweening) then
            self:writeOwned(camera, "FieldOfView", self.cfg.camera.fovValue)
            self:cover("camera.fov","applied",{fov=camera.FieldOfView})
        else self:restoreOwned(camera,"FieldOfView") end
    else self:restoreOwned(camera, "FieldOfView") end
end
function hub:queueTeleport()
    if self.teleportQueued or boot.unloaded then return end
    local queue = self:api("queue_on_teleport") or self:api("queueonteleport")
    if not queue and type(env.syn) == "table" then queue = env.syn.queue_on_teleport end
    if not queue then return end
    local source=Bootstrap.make(env.VEXED_VD_RELEASE)
    if not source then self:record("bootstrap.teleport-unavailable",{reason="immutable-release-metadata-missing"},true) return end
    local ok = pcall(queue, source)
    if ok then self.teleportQueued = true end
end
local menuAction, captureAction = "VexedVD_MenuKey", "VexedVD_CaptureKey"
function hub:bindMenuKey()
    S.Actions:UnbindAction(menuAction)
    local ok, key = pcall(function() return Enum.KeyCode[self.cfg.menuKey] end)
    if not ok or not key or key == Enum.KeyCode.Unknown or key==Enum.KeyCode.LeftControl or key==Enum.KeyCode.LeftAlt then
        key = Enum.KeyCode.RightShift
        self:set({"menuKey"}, "RightShift")
    end
    S.Actions:BindActionAtPriority(menuAction, function(_, state)
        if not self.active or not self.ui or self.ui.capturing or S.Input:GetFocusedTextBox() then return Enum.ContextActionResult.Pass end
        if state == Enum.UserInputState.Begin then self.ui:setVisible(not self.ui.window.Visible) end
        return Enum.ContextActionResult.Sink
    end, false, 4000, key)
end
function hub:GetReport()
    return {version = self.version, build=self.build, running = self.active, settings_source = self.configSource,
        capabilities = self.assist and self.assist.capabilities, actions = self.assist and self.assist.stats,
        highlights = self.visuals and self.visuals.highlightCount, errors = self.errors, errorMessages = self.errorMessages,
        parry=self.parry and self.parry.stats,shieldSteer=self.shieldSteer and self.shieldSteer.stats,
        shieldHoming=self.shieldHoming and self.shieldHoming:status(),
        shieldCharge=self.shieldCharge and self.shieldCharge:status(),
        shieldGuide=self.shieldGuide and self.shieldGuide:status(),
        shieldPickup=self.shieldPickup and self.shieldPickup:status(),
        abyssCrouch=self.abyssCrouch and self.abyssCrouch:status(),
        coverage=self.coverage,
        performance=self.metrics:snapshot(),input=self.inputs and self.inputs.stats,
        pallet = self.pallet and self.pallet.stats, palletSupported = self.pallet and self.pallet.capable == true, cameraInputSupported = self.camera and self.camera.ready == true, roundActive = self:roundActive(), uiHost = self.ui and self.ui.host.ClassName, diagnostic = self.recorder and {manifest = self.recorder.manifest,bytes = self.recorder.bytes,storage = self.recorder.storage,dropped = self.recorder.dropped,failures = self.recorder.failures,
            backoff = self.recorder.backoff,events = self.recorder.events,queue = #self.recorder.queue,
            stepSeconds = self.recorder.cpu,recordSeconds = self.recorder.recordCpu,flushSeconds = self.recorder.flushSeconds,
            maxStepSeconds = self.recorder.maxCpu,maxFlushSeconds = self.recorder.maxFlushSeconds}}
end
function hub:Destroy(reason)
    if not self.active then return end
    self.active=false
    reason=reason or "unload"
    if reason~="reexecute" then boot.unloaded=true end
    if self.inputs then self.inputs:releaseAll(reason) end
    if self.ui then pcall(self.ui.finishInteractions,self.ui) end
    pcall(self.save,self)
    if self.pallet then pcall(self.pallet.finishAttempt,self.pallet,reason) end
    self.scope:destroy()
    local objects={}
    for object in pairs(self.owned) do objects[#objects+1]=object end
    for _,object in ipairs(objects) do
        local keys={}
        for key in pairs(self.owned[object]) do keys[#keys+1]=key end
        for _,key in ipairs(keys) do self:restoreOwned(object,key) end
    end
    if self.recorder then
        self:record("performance.final",self.metrics:snapshot(),true)
        pcall(self.recorder.finish,self.recorder,reason)
    end
    table.clear(self.modules)
    self.ui,self.visuals,self.assist=nil,nil,nil
end
hub.scope:add(function() S.Actions:UnbindAction(menuAction) S.Actions:UnbindAction(captureAction) end)
local ok, failure = xpcall(function()
    hub.recorder = Recorder.mount(hub)
    hub.inputs=Inputs.mount(hub)
    hub.ui = Ui.mount(hub,Config)
    hub.cursor = Cursor.mount(hub)
    hub.cursor:step()
    hub.camera = Camera.mount(hub)
    hub.visuals = Visuals.mount(hub)
    hub.assist = Assist.mount(hub)
    hub.pallet = Pallet.mount(hub)
    hub.evidence=Evidence.mount(hub)
    hub.parry=Parry.mount(hub)
    hub.shieldSteer=ShieldSteer.mount(hub)
    hub.shieldHoming=ShieldHoming.mount(hub)
    -- Helpers share this compiled release and lifecycle; no runtime source downloads.
    hub.shieldCharge=ShieldMotion.mount(hub)
    hub.shieldGuide=ShieldGuide.mount(hub)
    hub.shieldPickup=ShieldPickup.mount(hub)
    hub.abyssCrouch=AutoCrouch.mount(hub)
    for name,on in pairs(hub.cfg.assist) do if type(on)=="boolean" then hub:cover(name,on and "not-yet-observed" or "disabled") end end
    for name,on in pairs(hub.cfg.camera) do if type(on)=="boolean" then hub:cover("camera."..name,on and "configured" or "disabled") end end
    hub.scope:connect(S.Input.WindowFocused, function() hub.focused = true end)
    hub.scope:connect(S.Input.WindowFocusReleased, function()
        hub.focused = false
        hub.assist:release()
        hub.ui:finishInteractions()
        if hub.dirty then hub:save() end
    end)
    hub.scope:connect(S.Input.InputBegan, function() hub.focused = true end)
    hub:bindMenuKey()
    S.Actions:BindActionAtPriority(captureAction, function(_, state, input)
        if not hub.active or not hub.ui.capturing then return Enum.ContextActionResult.Pass end
        if state == Enum.UserInputState.Begin then
            hub.ui.capturing = false
            if input.KeyCode==Enum.KeyCode.LeftControl then
                hub.ui.toast("Left Ctrl is reserved for crouch. The menu key is unchanged.")
            elseif input.KeyCode==Enum.KeyCode.LeftAlt then
                hub.ui.toast("Left Alt is reserved for shield pursuit. The menu key is unchanged.")
            elseif input.KeyCode ~= Enum.KeyCode.Unknown and input.KeyCode ~= Enum.KeyCode.Escape then
                hub:set({"menuKey"}, input.KeyCode.Name) hub:bindMenuKey()
            end
            hub.ui:refresh()
        end
        return Enum.ContextActionResult.Sink
    end, false, 4500, Enum.UserInputType.Keyboard)
    local renderName = "VexedVD_Render"
    local function prepareModules()
        if not hub:roundActive() then return end
        if hub.assist.moduleTask or (hub.assist.modulesReady and hub.pallet.capable and hub.camera.ready and hub.shieldGuide.config) then return end
        hub.assist.moduleTask = true
        local owner,camera,pallet,parry,guide=hub.assist,hub.camera,hub.pallet,hub.parry,hub.shieldGuide
        task.spawn(function()
            if not hub.active or not hub.scope.alive then owner.moduleTask=false return end
            hub:guard("assistance-modules",owner.mountModules,owner)
            if not hub.active then owner.moduleTask=false return end
            hub:guard("camera-input",camera.mountModule,camera)
            if not hub.active then owner.moduleTask=false return end
            hub:guard("pallet-modules",pallet.mountModules,pallet)
            if hub.active then hub:guard("parry-modules",parry.mountModule,parry) end
            if hub.active then hub:guard("shield-guide-module",guide.mountModule,guide) end
            owner.moduleTask=false
        end)
    end
    S.Run:BindToRenderStep(renderName, Enum.RenderPriority.Last.Value + 5, function(delta)
        if not hub.active then return end
        local now=os.clock()
        hub:guard("menu-cursor",hub.ui.updateMouse,hub.ui)
        hub:guard("camera",hub.cameraStep,hub)
        if hub.ui and now>=(hub.nextQHudDraw or 0) then
            hub.nextQHudDraw=now+.08
            hub:guard("shield-q-hud",hub.ui.updateHomingHud,hub.ui)
            hub:guard("shield-timing-hud",hub.ui.updateTimingHud,hub.ui)
        end
        -- Tight controls stay frame-synchronous. Text/status redraw is throttled.
        if hub.shieldCharge and now>=(hub.nextShieldDraw or 0) then
            hub.nextShieldDraw=now+.05
            hub:guard("shield-gui",hub.shieldCharge.draw,hub.shieldCharge,now)
        end
        hub:guard("skill",hub.assist.skill,hub.assist,delta,now)
        hub:guard("flashlight",hub.assist.flashlightStep,hub.assist)
    end)
    hub.scope:add(function() S.Run:UnbindFromRenderStep(renderName) end)
    hub.scope:connect(S.Run.Heartbeat, function(delta)
        local now = os.clock()
        hub.metrics:frame(delta)
        if hub.inputs then
            hub.inputs:retryPending(now)
            if (hub.inputBlocked or hub.cfg.menuVisible or not hub:isFocused() or not hub:roundActive()) and next(hub.inputs.slots) then
                hub.inputs:releaseAll("input-unavailable",false)
            end
        end
        if hub.dirty and hub.saveDue and now >= hub.saveDue then hub:save() end
        hub:guard("visuals",hub.visuals.step,hub.visuals,now)
        hub:guard("aim-outcome",hub.assist.observeOutcome,hub.assist,now)
        hub:guard("evidence",hub.evidence.step,hub.evidence,now)
        hub:guard("pallet",hub.pallet.step,hub.pallet,now)
        hub:guard("parry",hub.parry.step,hub.parry,now)
        hub:guard("shieldSteer",hub.shieldSteer.step,hub.shieldSteer,now)
        if hub.shieldCharge then hub:guard("shieldCharge",hub.shieldCharge.step,hub.shieldCharge,now) end
        if hub.shieldGuide then hub:guard("shieldGuide",hub.shieldGuide.step,hub.shieldGuide,now) end
        if hub.shieldPickup then hub:guard("shieldPickup",hub.shieldPickup.step,hub.shieldPickup,now) end
        if hub.abyssCrouch then hub:guard("abyssCrouch",hub.abyssCrouch.step,hub.abyssCrouch,now) end
        hub:guard("recorder",hub.recorder.step,hub.recorder,now,delta)
        if hub.ui and hub.ui.window.Visible and now>=(hub.ui.lastLive or 0) then
            hub.ui.lastLive=now+.25
            hub:guard("ui-live",hub.ui.updateLive,hub.ui)
        end
        if now >= hub.nextMaintenance then
            hub.nextMaintenance = now + 1
            hub:guard("aim-remotes",hub.assist.refreshRemotes,hub.assist)
            hub:guard("aim-network",hub.assist.mountNetwork,hub.assist)
            hub:guard("pallet-remotes",hub.pallet.refreshRemotes,hub.pallet)
            hub:guard("slow-events",hub.evidence.observeSlows,hub.evidence)
            hub:guard("parry-remotes",hub.parry.remotes,hub.parry)
            if now>=(hub.nextPerformance or 0) then
                hub.nextPerformance=now+15
                hub:record("performance.summary",hub.metrics:snapshot(),false)
            end
            if not hub.parry.capable then hub:guard("parry-modules",hub.parry.mountModule,hub.parry) end
            prepareModules()
            local camera = S.Workspace.CurrentCamera
            if camera and camera.ViewportSize ~= hub.lastViewport then hub.lastViewport = camera.ViewportSize hub.ui:fit() end
        end
    end)
    hub.scope:connect(player.OnTeleport, function(state)
        if hub.inputs then hub.inputs:releaseAll("teleport") end
        hub:save()
        hub:record("teleport",{state = tostring(state)},true)
        hub.recorder:flush("teleport-checkpoint")
        if state == Enum.TeleportState.Started or state == Enum.TeleportState.InProgress then hub:queueTeleport() end
    end)
    hub:queueTeleport()
    prepareModules()
end, function(err) return tostring(err) .. "\n" .. debug.traceback() end)
if not ok then
    hub:report("startup", failure)
    hub:Destroy("startup-failed")
    return hub
end
print("[VD HUB] " .. hub.version .. " ready. " .. hub.cfg.menuKey .. " opens the menu. Settings save automatically.")
return hub

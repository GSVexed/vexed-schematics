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
local function vkey(name)
    if type(name) ~= "string" then return nil end
    if #name == 1 then return string.byte(name:upper()) end
    local f = name:match("^F(%d+)$")
    if f then return 111 + tonumber(f) end
    return ({Space = 32, LeftShift = 160, RightShift = 161, LeftControl = 162, RightControl = 163,
        LeftAlt = 164, RightAlt = 165, Return = 13, Tab = 9, Backspace = 8,
        Zero = 48, One = 49, Two = 50, Three = 51, Four = 52, Five = 53, Six = 54, Seven = 55, Eight = 56, Nine = 57,
        Minus = 189, Equals = 187, LeftBracket = 219, RightBracket = 221, BackSlash = 220,
        Semicolon = 186, Quote = 222, Comma = 188, Period = 190, Slash = 191, Backquote = 192})[name]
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
            local found, elapsed
            for i = #self.gunShots, 1, -1 do
                local candidate = self.gunShots[i]
                local age = os.clock() - candidate.at
                if candidate.item == item and age >= 0 and age <= 5 and not candidate.hitReceipt then
                    found, elapsed = candidate, age
                    candidate.hitReceipt = true
                    break
                end
            end
            hub:record("aim.gun-hit-receipt",{attribute = "tofHitAt",value = value,
                correlated = found ~= nil, elapsed = elapsed,
                target = found and found.details.target or nil,
                charge = found and found.details.charge or nil},true)
        end)
    end
    function self:newGunShot(item, charge)
        self:watchGun(item)
        local shot = {item = item, at = os.clock(), details = {charge = charge,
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
    function self:target(kind, fresh)
        local camera, own = S.Workspace.CurrentCamera, validCharacter()
        local ownRoot = own and own:FindFirstChild("HumanoidRootPart")
        self.targetAudit = {reason = "no-eligible-killer",seen = 0,screen = 0,radius = 0,range = 0,
            blocked = 0,clear = 0,examined = 0,blocker = nil}
        if not camera or not ownRoot then
            self.targetAudit.reason = "missing-camera-or-character"
            return nil
        end
        local cached = self.targetCache[kind]
        if not fresh and kind == "flashlight" and cached and os.clock() - cached.at < .025 and cached.own == own
            and cached.radius == hub.cfg.assist.radius and cached.part.Parent and cached.player.Character == cached.character
            and Rules.role(cached.player) == "killer" and not cached.player:GetAttribute("IsDead")
            and cached.humanoid.Health > 0 then
            local origin = self.flashPart and self.flashPart.Parent and self.flashPart.Position
            if origin then
                local delta = cached.part.Position - origin
                if delta.Magnitude > .01 then return {part = cached.part,character = cached.character,direction = delta.Unit} end
            end
        end
        local audit, best, bestScore = self.targetAudit, nil, nil
        for _, player in ipairs(S.Players:GetPlayers()) do
            if player ~= hub.player and Rules.role(player) == "killer" and not player:GetAttribute("IsDead") then
                local character = player.Character
                local humanoid = character and character:FindFirstChildOfClass("Humanoid")
                if character and humanoid and humanoid.Health > 0 and character:IsDescendantOf(S.Workspace) then
                    audit.seen += 1
                    -- Prefer the large central hurtbox. If it is covered by map
                    -- geometry, try other real body parts instead of silently
                    -- giving up or shooting through the obstacle.
                    local candidates = kind == "gun" and {"UpperTorso","Torso","HumanoidRootPart","Head"}
                        or {"Head","UpperTorso","Torso","HumanoidRootPart"}
                    for priority, partName in ipairs(candidates) do
                        local aim = character:FindFirstChild(partName)
                        if aim and aim:IsA("BasePart") then
                            audit.examined += 1
                            local point, onScreen = camera:WorldToViewportPoint(aim.Position)
                            local centre = camera.ViewportSize * .5
                            local score = (Vector2.new(point.X, point.Y) - centre).Magnitude
                            local origin = kind == "flashlight" and self.flashPart and self.flashPart.Position
                                or (ownRoot.CFrame * CFrame.new(.7, 1.373, -2.5)).Position
                            local delta = aim.Position - origin
                            local range = kind == "flashlight" and 80 or 1000
                            if not onScreen or point.Z <= 0 then audit.screen += 1
                            elseif score > hub.cfg.assist.radius then audit.radius += 1
                            elseif delta.Magnitude <= .01 or delta.Magnitude > range then audit.range += 1
                            else
                                local params = RaycastParams.new()
                                params.FilterType, params.IgnoreWater = Enum.RaycastFilterType.Exclude, true
                                local ignore = {own}
                                if kind ~= "gun" then
                                    for _, other in ipairs(S.Players:GetPlayers()) do
                                        if other ~= player and other.Character then ignore[#ignore + 1] = other.Character end
                                    end
                                end
                                params.FilterDescendantsInstances = ignore
                                local hit = S.Workspace:Raycast(origin, delta, params)
                                if hit and not hit.Instance:IsDescendantOf(character) then
                                    audit.blocked += 1
                                    audit.blocker = hit.Instance.ClassName
                                    for _, other in ipairs(S.Players:GetPlayers()) do
                                        if other ~= player and other.Character and hit.Instance:IsDescendantOf(other.Character) then
                                            audit.blocker = "another-player"
                                            break
                                        end
                                    end
                                else
                                    audit.clear += 1
                                    local weightedScore = score + (kind == "gun" and (priority-1)*12 or 0)
                                    if not bestScore or weightedScore < bestScore then
                                        best, bestScore = {part = aim,character = character,player = player,
                                            humanoid = humanoid,direction = delta.Unit,origin = origin,
                                            distance = delta.Magnitude,chosenPart = partName,
                                            selectedScore = score,usedFallback = kind == "gun" and priority > 2},weightedScore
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
            elseif remote==self.remotes.shieldCharge then hub.shieldCharge:onOutgoing("charge",args) end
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
            if typeof(args[1]) == "Instance" and character and args[1]:IsDescendantOf(character) then
                self.flashPart = args[2] == true and args[1] or nil
            end
        elseif remote == self.remotes.gunFire and enabled("gun") and not hub.cfg.menuVisible then
            local character = validCharacter()
            -- Track every physical firing attempt, including unassisted ones,
            -- using the game's own weapon hit-marker attribute.
            local validGun = character and typeof(args[1]) == "Instance"
                and args[1]:IsDescendantOf(character) and typeof(args[2]) == "Vector3"
            local gunShot = validGun and self:newGunShot(args[1],args[3]) or nil
            if validGun then
                local target = self:target("gun")
                if target then
                    local direction = target.direction
                    local camera = S.Workspace.CurrentCamera
                    -- Call the captured ORIGINAL native direction function. The
                    -- patched function reselects a target; invoking it during
                    -- FireServer could silently change the target a second time.
                    local originalAim = self.native.aim
                    if type(originalAim) == "function" and camera then
                        local ok, result = pcall(originalAim, character, CFrame.lookAt(camera.CFrame.Position, target.part.Position))
                        if ok and typeof(result) == "Vector3" and result.Magnitude > .001
                            and result.Magnitude < math.huge then direction = result.Unit end
                    end
                    -- Recheck the exact native direction, not only the
                    -- preliminary origin-to-part line. Native compensation can
                    -- change the real flight path enough to strike nearby cover.
                    local params = RaycastParams.new()
                    params.FilterType, params.IgnoreWater = Enum.RaycastFilterType.Exclude, true
                    params.FilterDescendantsInstances = {character}
                    local actualHit = S.Workspace:Raycast(target.origin, direction * (target.distance + 3), params)
                    if actualHit and not actualHit.Instance:IsDescendantOf(target.character) then
                        hub:record("aim.shot-unassisted",{reason = "native-direction-blocked",
                            blocker = actualHit.Instance.ClassName,part = target.part.Name,
                            distance = target.distance,charge = args[3]},true)
                        return false,false
                    end
                    args[2] = direction self.stats.gun = self.stats.gun + 1
                    self.observedTarget = {object = target.character,untilAt = os.clock()+5,nextAt = 0,kind = "gun"}
                    local details = {target = target.character,part = target.part.Name,charge = args[3],
                        direction = direction,origin = target.origin,distance = target.distance,
                        targetPosition = target.part.Position,targetVelocity = target.part.AssemblyLinearVelocity,
                        carrying = target.character:GetAttribute("IsCarrying"),
                        targetSize = target.part.Size,usedFallback = target.usedFallback == true,
                        estimatedOrigin = target.origin,selectedScore = target.selectedScore,
                        route = "visible-bodypart-and-native-direction-verified"}
                    gunShot.details = details
                    hub:record("aim.shot-submission",details,true)
                    return false, true
                end
                local audit = self.targetAudit or {}
                hub:record("aim.shot-unassisted",{reason = audit.reason or "no-visible-unblocked-killer",
                    charge = args[3],seen = audit.seen,examined = audit.examined,offscreen = audit.screen,
                    outsideRadius = audit.radius,outsideRange = audit.range,blocked = audit.blocked,
                    blocker = audit.blocker},true)
            else
                hub:record("aim.shot-unassisted",{reason = "invalid-weapon-or-character"},true)
            end
        elseif remote == self.remotes.look and enabled("flashlight") and self.flashPart and self.flashPart.Parent then
            if (self.flashPart:GetAttribute("remaining") or 0) > 0 and typeof(args[6]) == "Vector3" then
                local target = self:target("flashlight", true)
                if target then
                    args[6] = target.direction
                    self.observedTarget = self.observedTarget or {object = target.character,untilAt = os.clock()+5,nextAt = 0,kind = "flashlight"}
                    self.observedTarget.untilAt = os.clock()+2
                    local _, pose = self:flashlightPose(target.direction)
                    if pose and typeof(args[5]) == "CFrame" then args[5] = pose end
                    self.stats.flashlight = self.stats.flashlight + 1
                    if os.clock() >= (self.nextFlashLog or 0) then
                        self.nextFlashLog = os.clock()+.5
                        hub:record("aim.beam-submission",{target = target.character,direction = target.direction},false)
                    end
                    return false, true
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
        shieldRush="Items.Riot Shield.Rush", shieldCharge="Items.Riot Shield.Charge"}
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
                    local shot = self.lastGunShot
                    local age = shot and (os.clock() - shot.at) or nil
                    local associated = shot and age >= 0 and age <= 2
                    if associated then shot.fireAcknowledged = true end
                    hub:record("aim.gun-feedback",{arguments=table.pack(...),
                        relatedShot = associated and {target = shot.details.target,
                            part = shot.details.part,charge = shot.details.charge,elapsed = age} or nil,
                        note = "Shoot acknowledges firing, not a confirmed hit"},true)
                end)
                elseif key == "gunVisualize" then observer:connect(remote.OnClientEvent,
                    function(startPos,endPos,speed,visualType,gunInstance)
                        local character = hub.player.Character
                        if typeof(gunInstance) ~= "Instance" or not character
                            or not gunInstance:IsDescendantOf(character)
                            or typeof(startPos) ~= "Vector3" or typeof(endPos) ~= "Vector3" then return end
                        local shot = self.lastGunShot
                        local age = shot and os.clock() - shot.at or nil
                        local associated = shot and age >= 0 and age <= 2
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
                if enabled("gun") and not hub.cfg.menuVisible and not hub.inputBlocked and character==validCharacter() then
                    local ok,target=pcall(self.target,self,"gun",true)
                    if ok and target then
                        local aimed=CFrame.lookAt(cameraFrame.Position,target.part.Position)
                        local direction=original(character,aimed,...)
                        hub:cover("gun","direction-produced",{target=target.character,route="native-aim"})
                        self.observedTarget={object=target.character,untilAt=os.clock()+5,nextAt=0,kind="gun"}
                        return direction
                    end
                end
                return original(character,cameraFrame,...)
            end
        end)
        self.capabilities.haste = patch(animations, "_getSpeedBoost", function(original)
            return function(controller, ...)
                local amount = original(controller, ...)
                self:observeController(controller)
                if enabled("haste") and controller.character == validCharacter() then return amount * 1.02 end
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
                if enabled("fastVault") and validCharacter() and type(snapshot) == "table" and snapshot.sprinting==true and not snapshot.blocked then
                    return true, "ready", 4
                end
                return original(samples, snapshot, ...)
            end
        end)
        local action = patch(animations, "_onVaultAnimation", function(original)
            return function(controller, point, sprinting, ...)
                hub:record("vault.native-action",{point=point,sprinting=sprinting},true)
                hub:cover("fastVault","native-action-observed",{sprinting=sprinting})
                return original(controller, point, sprinting, ...)
            end
        end)
        self.capabilities.fastVault = validator and action
        self.capabilities.flashFacing = patch(facing, "request", function(original)
            return function(root, direction, ...)
                if enabled("flashlight") and self.flashPart and self.flashPart.Parent then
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
        for _, shot in ipairs(self.gunShots) do
            if not shot.outcomeLogged and now - shot.at >= 5 then
                shot.outcomeLogged = true
                hub:record("aim.shot-outcome",{charge=shot.details.charge,
                    target=shot.details.target,route=shot.details.route,
                    fireAcknowledged=shot.fireAcknowledged,
                    bulletVisualized=shot.bulletVisualized,
                    hitReceipt=shot.hitReceipt,
                    meaning="tofHitAt marks native hit feedback; no marker does not prove a miss"},true)
            end
        end
        local target = self.observedTarget
        if not target then return end
        if not target.object.Parent or now > target.untilAt then self.observedTarget = nil return end
        if now < target.nextAt then return end target.nextAt = now+.1
        local object = target.object
        local carrying,blind,stun,speed = object:GetAttribute("IsCarrying"),object:GetAttribute("Blindness"),object:GetAttribute("IsStunned"),object:GetAttribute("speedboost")
        if not target.sampled or carrying ~= target.carrying or blind ~= target.blind or stun ~= target.stun or speed ~= target.speed then
            target.sampled,target.carrying,target.blind,target.stun,target.speed = true,carrying,blind,stun,speed
            hub:record("aim.observed-state",{kind = target.kind,target = object,carrying = carrying,blindness = blind,stunned = stun,speedboost = speed},true)
        end
    end
    function self:flashlightStep()
        local target = enabled("flashlight") and self.flashPart and self.flashPart.Parent
            and (self.flashPart:GetAttribute("remaining") or 0) > 0 and self:target("flashlight")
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
    function self:release()
        for key, release in pairs(self.pressed) do pcall(release) self.pressed[key] = nil end
    end
    scope:add(function() self:release() self.challenge, self.flashPart = nil, nil end)
    function self:pulse(key)
        if not hub:isFocused() or self.pressed[key] or down(S.Input, key) then return false end
        local backends = {}
        local function backend(press, release)
            if press and release then backends[#backends + 1] = {press, release} end
        end
        if key == "MouseButton1" or key == "MouseButton2" then
            local prefix = key == "MouseButton1" and "mouse1" or "mouse2"
            backend(hub:api(prefix .. "press"), hub:api(prefix .. "release"))
        else
            local vk, kp, kr = vkey(key), hub:api("keypress"), hub:api("keyrelease")
            if vk and kp and kr then backend(function() kp(vk) end, function() kr(vk) end) end
            if S.VirtualInput then
                local ok, enum = pcall(function() return Enum.KeyCode[key] end)
                if ok and enum and enum ~= Enum.KeyCode.Unknown then
                    backend(function() S.VirtualInput:SendKeyEvent(true, enum, false, game) end,
                        function() S.VirtualInput:SendKeyEvent(false, enum, false, game) end)
                end
            end
        end
        for _, pair in ipairs(backends) do
            local press, release = pair[1], pair[2]
            local ok, result = pcall(press)
            if ok and result ~= false then
                self.pressed[key] = release
                task.delay(.035, function()
                    if self.pressed[key] == release then pcall(release) self.pressed[key] = nil end
                end)
                return true
            end
            pcall(release)
        end
        return false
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
        if not enabled("skillCheck") then self:release() return end
        if hub.cfg.menuVisible or (hub.cursor and hub.cursor.nativeMenu()) then return end
        if not hub:isFocused() then self:release() return end
        local character = validCharacter()
        if not character or S.Input:GetFocusedTextBox() then return end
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
        if current then current.started = true end
        local kind = healing and "healing" or (repairing and current and current.kind == "special" and "special")
            or (repairing and "generator")
        if not kind then return end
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
    scope:connect(hub.player.CharacterRemoving, function() self:release() self.challenge, self.flashPart, self.lastGui = nil, nil, nil end)
    return self
end
return Assist

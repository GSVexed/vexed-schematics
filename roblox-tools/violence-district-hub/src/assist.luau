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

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

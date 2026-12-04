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

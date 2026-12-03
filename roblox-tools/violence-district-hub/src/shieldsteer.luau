-- Bounded player-led correction of one native constraint per accepted rush.
-- A matched stop permanently revokes this attempt. Never adopt native coast.
-- No generated input/remote, targeting, teleport or contact-volume changes.
local ShieldSteer={}
local function flat(v) return Vector3.new(v.X,0,v.Z) end
-- Theoretical local curvature is not a measured, server-authorised turn.
function ShieldSteer.turnRadius(speed,rateDegrees)
    if type(speed)~="number" or type(rateDegrees)~="number"
        or speed~=speed or rateDegrees~=rateDegrees or math.abs(speed)==math.huge
        or math.abs(rateDegrees)==math.huge or speed<=0 or rateDegrees<=0 then return nil end
    return speed/math.rad(rateDegrees)
end
-- Physical collision detection is game-owned. No anticipatory wall raycast:
-- forward speed and bounded manual turning remain available in corridors,
-- next to walls, and until a matched native stop closes the rush.
function ShieldSteer.mount(hub)
    local S,scope=hub.S,hub.scope:child()
    local self={scope=scope,next=0,nextSearch=0,nextLog=0,nextRemote=0,nextChargeUi=0,root=nil,velocity=nil,rushSince=nil,
        bound=setmetatable({},{__mode="k"}),lastApplied=nil,nativeSpeed=nil,charge=false,
        serverStopped=false,serverStopAt=nil,stallSince=nil,stallLogged=false,lastTurnSign=1,
        turnPrevious=nil,turnNextLog=0,
        active=false,ownerAttempt=nil,
        stats={rushes=0,turnCorrections=0,speedCorrections=0,failedWrites=0,signals=0,
            serverStopGuards=0,collisionGuards=0,postStopWrites=0,coastSuppressed=0,
            barObservations=0,barFound=0,lastAge=0,lastBarScale=0,
            lastErrorDegrees=0,lastBaseSpeed=0,lastRequestedSpeed=0,
            stalledMovementObservations=0,preCollisionSpeedSuppression=0,
            emergencyTurnCorrections=0,
            turnSamples={native={count=0,rate=nil,radius=nil},
                manual={count=0,rate=nil,radius=nil},
                q={count=0,rate=nil,radius=nil}}}}

    -- Sample *observed physical yaw*, not the rate we asked the constraint
    -- to use. True vanilla samples require both steering modes disabled.
    -- Assisted samples are separated from native-only samples so the
    -- comparison never mislabels a calculated turn as an achieved turn.
    function self:samplePhysicalTurn(root,now,mode)
        local speedVector=flat(root.AssemblyLinearVelocity)
        local speed=speedVector.Magnitude
        if speed<7 or speed>32 then self.turnPrevious=nil return end
        local prior=self.turnPrevious
        self.turnPrevious={t=now,v=speedVector,mode=mode}
        if not prior or prior.mode~=mode then return end
        local elapsed=now-prior.t
        if elapsed<.015 or elapsed>.13 then return end
        local dot=math.clamp(speedVector.Unit:Dot(prior.v.Unit),-1,1)
        local angle=math.deg(math.acos(dot))
        local rate=angle/elapsed
        if angle<.8 or rate>280 then return end
        local radius=ShieldSteer.turnRadius((speed+prior.v.Magnitude)*.5,rate)
        if not radius or radius>400 or radius<.25 then return end
        local bucket=self.stats.turnSamples[mode]
        bucket.count+=1
        local blend=bucket.count<=10 and (1/bucket.count) or .18
        bucket.rate=bucket.rate and bucket.rate*(1-blend)+rate*blend or rate
        bucket.radius=bucket.radius and bucket.radius*(1-blend)+radius*blend or radius
        if now>=self.turnNextLog then
            self.turnNextLog=now+2.5
            hub:record("shield.turn-physical-observed",{
                mode=mode,rateDegPerSec=bucket.rate,radiusStuds=bucket.radius,
                samples=bucket.count,physicalSpeed=speed,
                nativeBaseline=mode=="native",source="AssemblyLinearVelocity"},false)
        end
    end
    -- Restore the original speed magnitude only when our last write is still
    -- the current vector. Never overwrite newer native velocity updates.
    local function clearCorrection(restore)
        local constraint=self.velocity
        local a=self.ownerAttempt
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
        self.turnPrevious=nil
        self.active=false
    end
    function self:onAccepted(attempt,now)
        if attempt==self.ownerAttempt then return end
        finish("new-server-accepted-attempt",false)
        self.ownerAttempt=attempt
        self.serverStopped,self.serverStopAt=false,nil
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
            if not found or not found:IsA("LinearVelocity")
                or found.RelativeTo~=Enum.ActuatorRelativeTo.World
                or found.VelocityConstraintMode~=Enum.VelocityConstraintMode.Vector then
                hub:cover("shieldSteer","waiting-for-native-rush") return
            end
            a.constraint=found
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
        local qHeld=hub.shieldHoming and hub.shieldHoming.held and hub.cfg.assist.shieldHoming
        if not hub.cfg.assist.shieldSteer and not qHeld then
            self:samplePhysicalTurn(root,now,"native")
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
        if observedSpeed<9 or observedSpeed>25 then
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
        -- No WASD input must preserve the current rush direction. Steering
        -- toward a merely rotated camera would unexpectedly redirect a rush.
        local desired=flat(humanoid.MoveDirection)
        if desired.Magnitude<.2 then desired=horizontal end
        local guided=hub.shieldHoming and hub.shieldHoming:direction(root,now,baseSpeed)
        if guided then desired=guided end
        self:samplePhysicalTurn(root,now,guided and "q" or "manual")
        local current,target=horizontal.Unit,desired.Unit
        local dot=math.clamp(current:Dot(target),-1,1)
        local yaw=math.acos(dot)
        -- Keep manual turning active even for 90-180 degree escape input.
        -- Bounded rotational velocity avoids instantaneous reversals and
        -- never uses physical wall proximity to reduce steering.
        local emergency=yaw>=math.rad(32)
        local autoRate=hub.cfg.assist.shieldHomingTurnRate or 160
        if guided and hub.shieldHoming and type(hub.shieldHoming.distance)=="number" then
            local distance=hub.shieldHoming.distance
            if distance<18 then autoRate=math.min(240,autoRate*1.25)
            elseif distance>70 then autoRate=autoRate*.85 end
        end
        -- A 32 degree/s emergency correction was too slow for 90 degree
        -- corridor escapes. User-adjustable manual turns preserve bounded
        -- per-frame yaw rather than forcing an instantaneous reversal.
        local manualNominal=math.clamp(hub.cfg.assist.shieldManualTurnRate or 90,45,165)
        local manualRate=math.min(220,manualNominal*(emergency and 1.4 or 1)
            *(charged and 1.10 or 1))
        local rate=math.rad(guided and autoRate or manualRate)
        local heading=current
        local turned=false
        if yaw>=math.rad(.75) and dt>0 then
            local crossY=current.Z*target.X-current.X*target.Z
            if math.abs(crossY)>.0001 then
                self.lastTurnSign=crossY>0 and 1 or -1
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
                if emergency then self.stats.emergencyTurnCorrections+=1 end
            end
        end

        -- Conservative +4% normal / +3% charged, capped by phase. The
        -- server may reject or reconcile this local-only movement request.
        local maxSpeed=charged and 23 or 18.2
        local rampCorrectedSpeed
        local boosted=hub.cfg.assist.shieldSteer
            and math.min(baseSpeed*(charged and 1.03 or 1.04),maxSpeed)
            or baseSpeed
        -- rc21: request the native 10 -> 17 stud/s normal rush ramp over
        -- 3 seconds, with the existing conservative 4% handling correction.
        -- This affects a local RushVelocity constraint, not server ownership.
        if hub.cfg.assist.shieldSteer and hub.cfg.assist.shieldMotion and not charged then
            local activeRush=hub.shieldCharge and hub.shieldCharge.rush
            -- A recovery/coast constraint can also be called RushVelocity.
            -- Do not accelerate it: only an acknowledged, ongoing native rush
            -- can receive the 3-second ramp request.
            local accepted=activeRush and activeRush.character==character
                and activeRush.ackAt and not activeRush.ended
            local age=accepted and math.max(0,now-activeRush.ackAt) or nil
            if age and age<=4.25 then
                rampCorrectedSpeed=10+7*math.clamp(age/3,0,1)
                boosted=math.min(math.max(baseSpeed,rampCorrectedSpeed)*1.04,maxSpeed)
            end
        end
        -- Preserve the +4% normal / +3% charged forward correction all the
        -- way to impact while native rush ownership remains valid.
        -- onServerStop irrevocably revokes both corrections; a separate,
        -- attempt-owned cleanup handles any stale post-stop native velocity.
        if not turned and math.abs(boosted-observedSpeed)<.025 then return end
        local proposed=heading*boosted+Vector3.new(0,native.Y,0)
        -- Revalidate at the final write site. A stopped attempt never writes,
        -- including restoration paths and delayed constraint discovery.
        if a.ended or self.serverStopped or self.ownerAttempt~=a or a.constraint~=constraint then return end
        local ok=pcall(function() constraint.VectorVelocity=proposed end)
        if not ok then
            self.stats.failedWrites+=1
            clearCorrection(false)
            hub:cover("shieldSteer","write-unavailable")
            return
        end
        self.lastApplied=proposed
        if turned then self.stats.turnCorrections+=1 end
        if math.abs(boosted-observedSpeed)>.025 then self.stats.speedCorrections+=1 end
        self.stats.lastErrorDegrees,self.stats.lastBaseSpeed,self.stats.lastRequestedSpeed=math.deg(yaw),baseSpeed,boosted
        hub:cover("shieldSteer",guided and "q-homing-killer" or "manual-course-adjustment")
        if now>=self.nextLog then
            self.nextLog=now+1.75
            hub:record("shield.manual-turn",{nativeSpeed=baseSpeed,requestedSpeed=boosted,
                errorDegrees=math.deg(yaw),addedDegrees=math.deg(math.min(yaw,rate*dt)),
                physicalSpeed=flat(root.AssemblyLinearVelocity).Magnitude,
                requestedTurnDegrees=math.deg(rate),
                theoreticalRadius=ShieldSteer.turnRadius(boosted,math.deg(rate)),
                physicalTurnMode=guided and "q" or "manual",
                charged=charged,qHoming=guided~=nil,
                lockTarget=guided and hub.shieldHoming.targetName or nil,
                rampTarget=hub.cfg.assist.shieldMotion and 3 or 4,
                rampCorrectedSpeed=rampCorrectedSpeed,source="native-RushVelocity"},false)
        end
    end
    scope:add(function() finish("unload",true) self.ownerAttempt=nil end)
    return self
end
return ShieldSteer

-- Bounded player-led correction of one native constraint per accepted rush.
-- A matched stop permanently revokes this attempt. Never adopt native coast.
-- No generated input/remote, targeting, teleport or contact-volume changes.
local ShieldSteer={}
local function flat(v) return Vector3.new(v.X,0,v.Z) end
-- Never turn a local physics correction into an apparent registered bash.
-- The current server RushStop remains authoritative over every movement hint.
function ShieldSteer.wallAhead(workspace,character,root,heading,speed)
    if not workspace or type(workspace.Raycast)~="function" or not root or not heading
        or not speed or speed<1 then return nil end
    local direction=flat(heading)
    if direction.Magnitude<.1 then return nil end
    local params=RaycastParams.new()
    params.FilterType=Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances={character}
    params.IgnoreWater=true
    params.RespectCanCollide=true
    local origin=root.Position+Vector3.new(0,1.1,0)
    local distance=math.clamp(speed*.17,2.3,4.5)
    local ok,hit=pcall(workspace.Raycast,workspace,origin,direction.Unit*distance,params)
    if not ok then return nil end
    return hit~=nil,hit and hit.Distance or distance
end
function ShieldSteer.mount(hub)
    local S,scope=hub.S,hub.scope:child()
    local self={scope=scope,next=0,nextSearch=0,nextLog=0,nextRemote=0,nextChargeUi=0,root=nil,velocity=nil,rushSince=nil,
        bound=setmetatable({},{__mode="k"}),lastApplied=nil,nativeSpeed=nil,charge=false,
        serverStopped=false,serverStopAt=nil,stallSince=nil,collisionHold=false,nextWallProbe=0,wallProbe=nil,
        active=false,ownerAttempt=nil,
        stats={rushes=0,turnCorrections=0,speedCorrections=0,failedWrites=0,signals=0,
            serverStopGuards=0,collisionGuards=0,postStopWrites=0,coastSuppressed=0,
            barObservations=0,barFound=0,lastAge=0,lastBarScale=0,
            lastErrorDegrees=0,lastBaseSpeed=0,lastRequestedSpeed=0,
             wallProbes=0,wallYield=0,postStopWrites=0}}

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
        self.stallSince,self.collisionHold=nil,false
        self.wallProbe,self.nextWallProbe=nil,0
        self.active=false
    end
    function self:onAccepted(attempt,now)
        if attempt==self.ownerAttempt then return end
        finish("new-server-accepted-attempt",false)
        self.ownerAttempt=attempt
        self.serverStopped,self.serverStopAt=false,nil
        self.nextSearch,self.lastStep=0,now
    end
    function self:onServerStop(attempt,reason,now)
        if self.ownerAttempt~=attempt then return end
        self.serverStopped,self.serverStopAt=true,now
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
            -- Each accepted attempt can own only the first native constraint.
            -- The subsequent same-name endlag/coast constraint is not a new rush.
            if a.constraint then
                hub:cover("shieldSteer","native-coast-unmodified") return
            end
            if now<self.nextSearch then return end
            self.nextSearch=now+.06
            local found=root:FindFirstChild("RushVelocity")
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
            self.stallSince,self.collisionHold=nil,false
            clearCorrection(false)
            hub:record("shield.rush-observed",{attempt=a.id,native="RiotShieldClient.RushVelocity",
                source="server-accepted-attempt",stunReadyTime="server-unverified"},true)
        end
        self:observeChargeUi(now)
        if not hub.cfg.assist.shieldSteer then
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
        -- Collision/stall guard: do not keep asking for 17-23 studs/s
        -- while the avatar moves under 3.25 studs/s against a body/wall.
        -- Return motion control to native, never teleport or fake a hit.
        local physicalSpeed=flat(root.AssemblyLinearVelocity).Magnitude
        if self.rushSince and now-self.rushSince>.55
            and observedSpeed>=10.5 and physicalSpeed<3.25 then
            self.stallSince=self.stallSince or now
            if not self.collisionHold and now-self.stallSince>=.12 then
                self.collisionHold=true
                self.stats.collisionGuards+=1
                hub:record("shield.collision-guard",{
                    physicalSpeed=physicalSpeed,nativeDesiredSpeed=observedSpeed,
                    rushAge=now-self.rushSince,serverStopSeen=self.serverStopped},true)
                clearCorrection(true)
            end
        else
            self.stallSince=nil
        end
        if self.collisionHold then
            hub:cover("shieldSteer","collision-hold-native-control-restored")
            return
        end
        -- Guard the *approaching wall*, not only the stall after impact.
        -- This is advisory and bounded to <= 12.5 queries/sec during an
        -- acknowledged native rush. Physical collision remains game-owned.
        if now>=self.nextWallProbe then
            self.nextWallProbe=now+.08
            local ahead,distance=ShieldSteer.wallAhead(S.Workspace,character,root,horizontal,observedSpeed)
            self.wallProbe=ahead
            if ahead~=nil then self.stats.wallProbes+=1 end
            if ahead then
                self.collisionHold=true
                self.stats.wallYield+=1
                self.stats.collisionGuards+=1
                hub:record("shield.wall-ahead-yield",{attempt=a.id,rushAge=now-a.ackAt,
                    distance=distance,observedSpeed=observedSpeed,
                    note="native RushVelocity corrections disabled; server decides collision"},true)
                clearCorrection(false)
            end
        end
        if self.collisionHold then
            hub:cover("shieldSteer","wall-ahead-native-control")
            return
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
        local desired=flat(humanoid.MoveDirection)
        if desired.Magnitude<.2 then
            local camera=S.Workspace.CurrentCamera
            if camera and camera.CameraType~=Enum.CameraType.Scriptable then
                desired=flat(camera.CFrame.LookVector)
            end
        end
        if desired.Magnitude<.05 then desired=horizontal end
        local current,target=horizontal.Unit,desired.Unit
        local dot=math.clamp(current:Dot(target),-1,1)
        if dot<.2 then
            hub:cover("shieldSteer","sharp-turn-suppressed") return
        end

        local yaw=math.acos(dot)
        -- 14 degrees/s normal / 18 degrees/s charged, vs rc15's 10/14.
        local rate=math.rad(charged and 18 or 14)
        local heading=current
        local turned=false
        if yaw>=math.rad(.75) and dt>0 then
            local alpha=math.min(1,rate*dt/yaw)
            local blended=current:Lerp(target,alpha)
            if blended.Magnitude>.1 then
                heading=blended.Unit
                turned=true
            end
        end

        -- Conservative +4% normal / +3% charged, capped by phase. The
        -- server may reject or reconcile this local-only movement request.
        local maxSpeed=charged and 23 or 18.2
        local rampCorrectedSpeed
        local boosted=math.min(baseSpeed*(charged and 1.03 or 1.04),maxSpeed)
        -- rc21: request the native 10 -> 17 stud/s normal rush ramp over
        -- 3 seconds, with the existing conservative 4% handling correction.
        -- This affects a local RushVelocity constraint, not server ownership.
        if hub.cfg.assist.shieldMotion and not charged then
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
        -- Do not amplify the last few studs before a wall or enemy body
        -- based on a local client-only hitbox. Acknowledged stun is a separate
        -- server signal, and overspeed near impact can worsen desync.
        if self.wallProbe==true then return end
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
        hub:cover("shieldSteer","manual-course-adjustment")
        if now>=self.nextLog then
            self.nextLog=now+1.75
            hub:record("shield.manual-turn",{nativeSpeed=baseSpeed,requestedSpeed=boosted,
                errorDegrees=math.deg(yaw),addedDegrees=math.deg(math.min(yaw,rate*dt)),
                physicalSpeed=flat(root.AssemblyLinearVelocity).Magnitude,
                charged=charged,rampTarget=hub.cfg.assist.shieldMotion and 3 or 4,
                rampCorrectedSpeed=rampCorrectedSpeed,source="native-RushVelocity"},false)
        end
    end
    scope:add(function() finish("unload",true) self.ownerAttempt=nil end)
    return self
end
return ShieldSteer

-- Small, bounded changes to native RiotShieldClient's *local* rush vector.
-- Player-led turning only. No targeting, teleport, stun/cooldown, remote,
-- hitbox, animation, camera-rotation or velocity-force changes.
local ShieldSteer={}
local function flat(v) return Vector3.new(v.X,0,v.Z) end
function ShieldSteer.mount(hub)
    local S,scope=hub.S,hub.scope:child()
    local self={scope=scope,next=0,nextSearch=0,nextLog=0,nextRemote=0,nextChargeUi=0,root=nil,velocity=nil,rushSince=nil,
        bound=setmetatable({},{__mode="k"}),lastApplied=nil,nativeSpeed=nil,charge=false,
        serverStopped=false,serverStopAt=nil,stallSince=nil,collisionHold=false,
        stats={rushes=0,turnCorrections=0,speedCorrections=0,failedWrites=0,signals=0,
            serverStopGuards=0,collisionGuards=0,
            barObservations=0,barFound=0,lastAge=0,lastBarScale=0,
            lastErrorDegrees=0,lastBaseSpeed=0,lastRequestedSpeed=0}}

    -- Restore the original speed magnitude only when our last write is still
    -- the current vector. Never overwrite newer native velocity updates.
    local function clearCorrection(restore)
        local constraint=self.velocity
        if restore and constraint and constraint.Parent and self.lastApplied and self.nativeSpeed then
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
    local function finish(reason)
        if self.velocity then
            clearCorrection(true)
            hub:record("shield.rush-ended",{reason=reason,age=self.rushSince and os.clock()-self.rushSince},true)
        end
        self.velocity,self.rushSince=nil,nil
        self.stallSince,self.collisionHold=nil,false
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
    function self:observeRemotes(now)
        if now<self.nextRemote then return end
        self.nextRemote=now+2
        local r=S.Replicated:FindFirstChild("Remotes")
        local items=r and r:FindFirstChild("Items")
        local group=items and items:FindFirstChild("Riot Shield")
        if not group then return end
        for _,name in ipairs({"RushResult","RushStop","Charge"}) do
            local remote=group:FindFirstChild(name)
            if remote and remote:IsA("RemoteEvent") and not self.bound[remote] then
                self.bound[remote]=true
                scope:connect(remote.OnClientEvent,function(...)
                    self.stats.signals+=1
                    local received=table.pack(...)
                    if name=="RushStop" and received[2]==hub.player.Character then
                        -- The rc23 server stop preceded removal of the native
                        -- rush constraint by ~2.57s. Do not keep correcting it.
                        self.serverStopped=true
                        self.serverStopAt=os.clock()
                        self.stats.serverStopGuards+=1
                        clearCorrection(true)
                        local physical=self.root and flat(self.root.AssemblyLinearVelocity).Magnitude or nil
                        hub:record("shield.server-stop-guard",{
                            reason=type(received[1])=="string" and received[1] or "unknown",
                            physicalSpeed=physical,nativeConstraintPresent=self.velocity~=nil,
                            elapsedSinceObserved=self.rushSince and os.clock()-self.rushSince},true)
                    elseif name=="RushResult" and received[1]==true
                        and received[3]==hub.player.Character then
                        -- Only genuine server acceptance releases the previous
                        -- stop guard, never a leftover RushVelocity object.
                        self.serverStopped,self.serverStopAt=false,nil
                        self.stallSince,self.collisionHold=nil,false
                    end
                    local args={}
                    for i=1,math.min(select("#",...),3) do
                        local value=select(i,...)
                        if type(value)=="boolean" or type(value)=="number" or type(value)=="string" then
                            args[tostring(i)]=value
                        end
                    end
                    hub:record("shield.server-signal",{name=name,
                        age=self.rushSince and os.clock()-self.rushSince,
                        args=args},true)
                end)
            end
        end
    end
    function self:step(now)
        if now<self.next then return end
        local dt=math.clamp(now-(self.lastStep or now),0,.06)
        self.lastStep,self.next=now,now+1/45
        self:observeRemotes(now)
        local character=hub.player.Character
        local root=character and character:FindFirstChild("HumanoidRootPart")
        if not root or not hub:roundActive() then
            finish("round-ended") self.root=nil
            hub:cover("shieldSteer","waiting-for-round") return
        end
        if root~=self.root then finish("character-changed") self.root=root end
        local constraint=self.velocity
        if not constraint or not constraint:IsDescendantOf(character) then
            if constraint then finish("rush-ended") end
            if now<self.nextSearch then return end
            self.nextSearch=now+.12
            local found=character:FindFirstChild("RushVelocity",true)
            if not found or not found:IsA("LinearVelocity")
                or found.RelativeTo~=Enum.ActuatorRelativeTo.World
                or found.VelocityConstraintMode~=Enum.VelocityConstraintMode.Vector then
                hub:cover("shieldSteer","waiting-for-native-rush") return
            end
            self.velocity=found constraint=found self.stats.rushes+=1
            self.rushSince=now
            self.nextChargeUi=0
            self.stats.barObservations=0
            self.stallSince,self.collisionHold=nil,false
            clearCorrection(false)
            hub:record("shield.rush-observed",{native="RiotShieldClient.RushVelocity",
                source="actual-native-constraint",stunReadyTime="unverified-3s-client-reference"},true)
        end
        self:observeChargeUi(now)
        local nativeRush=hub.shieldCharge and hub.shieldCharge.rush
        if self.serverStopped or (nativeRush and nativeRush.character==character and nativeRush.ended) then
            if not self.serverStopped then
                self.serverStopped,self.serverStopAt=true,now
                self.stats.serverStopGuards+=1
                hub:record("shield.server-stop-guard",{
                    reason="charge-module-end",nativeConstraintPresent=constraint~=nil,
                    elapsedSinceObserved=self.rushSince and now-self.rushSince},true)
            end
            clearCorrection(true)
            hub:cover("shieldSteer","server-ended-native-constraint-lingering")
            return
        end
        if not hub.cfg.assist.shieldSteer then
            clearCorrection(true)
            hub:cover("shieldSteer","disabled") return
        end
        if hub.cfg.menuVisible or hub.inputBlocked or not hub:isFocused()
            or S.Input:GetFocusedTextBox() or (hub.actionOwner and hub.actionOwner.untilAt>now) then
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
        if not turned and math.abs(boosted-observedSpeed)<.025 then return end
        local proposed=heading*boosted+Vector3.new(0,native.Y,0)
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
    scope:add(function() finish("unload") end)
    return self
end
return ShieldSteer

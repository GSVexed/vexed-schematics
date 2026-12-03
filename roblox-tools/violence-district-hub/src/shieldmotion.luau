-- rc.27 native shield timing and attempt ownership. All outcomes require the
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
function M.burstEvidence(elapsed)
    if not validNumber(elapsed) or elapsed<0 then return "unverified" end
    if elapsed<3.8 then return "server-stop-too-early" end
    -- Receive time includes transit delay. Without a server timestamp, even
    -- >=3.8 seconds is an observed interval, not proof of a four-second server timer.
    return "extended-client-duration-observed"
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
        and validNumber(u[8]) and (refs.sequence==nil or (u[8]==refs.sequence and u[1]==true)) then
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
        and validNumber(u[8]) and u[8]>=3 and u[8]<=4
        and validNumber(u[12]) and u[12]>=3 and u[12]<=4 then
        return {{kind="ramp",index=8,original=4},{kind="burst",index=12,original=3}}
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
        constraintRetests=0,urgentSlices=0,cachedNativeChecks=0,
        acceptedRushes=0,stoppedRushes=0,staleSignals=0,nativeCleanupCalls=0,
        eligibleEarlyStunReceipts=0,extendedBurstCandidates=0,
        lastTimingOutcome=nil,lastBurstPatchReady=false,
         staleVelocityRemoved=0,staleVelocityRemovalFailures=0,earlyCarryDropsObserved=0,
         carryOutcomeSummary=nil,serverStunCount=0,
         postStopSlowReports=0,independentVelocityObservations=0,
        nativeHeadingBindings=0,nativeHeadingWrites=0,nativeHeadingFailures=0,
        bound=setmetatable({},{__mode="k"}),lastStopReason=nil,scanMaxSeconds=0,
        nativePatches=setmetatable({},{__mode="k"}),
        burstConstants=setmetatable({},{__mode="k"}),
        nativeBurstConstantPatches=0,nativeBurstConstantCandidates=0,
        burstConstantAPIAvailable=false,introspectionError=nil}
    local function settings()
        return hub.cfg.assist.shieldCharge==true, math.clamp(hub.cfg.assist.shieldChargeSeconds or 1.5,1,3)
    end
    local function motionEnabled()
        return hub.cfg.assist.shieldMotion==true
    end
    local function effectiveSettings()
        local a=o.rush
        if M.canApply(a,hub.player.Character,os.clock()) then
            return a.readyEnabled,a.target,a.motion
        end
        local enabled,target=settings()
        return enabled,target,motionEnabled()
    end
    local tween=S.Tween
    if not tween then pcall(function() tween=game:GetService("TweenService") end) end
    local function shieldRemotes()
        local r=S.Replicated:FindFirstChild("Remotes")
        local i=r and r:FindFirstChild("Items")
        return i and i:FindFirstChild("Riot Shield")
    end
    function o:restore()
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
    end
    function o:patch(now)
        if now<self.nextModule then return end
        self.nextModule=now+.65
        local on,seconds,movement=effectiveSettings()
        if not on and not movement then self:restore() end
        local modules=S.Replicated:FindFirstChild("Modules")
        local items=modules and modules:FindFirstChild("Items")
        local riot=items and items:FindFirstChild("RiotShield")
        local hitbox=riot and riot:FindFirstChild("RiotShieldHitbox")
        if not hitbox or not hitbox:IsA("ModuleScript") then self.stage="waiting for RiotShieldHitbox" return end
        local ok,cfg=pcall(require,hitbox)
        if not ok or type(cfg)~="table" then self.stage="native table unavailable" return end
        self.hitbox=cfg
        if not on and not movement then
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
            STUN_READY_TIME=on and seconds or self.original.STUN_READY_TIME,
            RAMP_TIME=movement and 3 or self.original.RAMP_TIME,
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
        self.configPatched=on and seconds<3 and applied.STUN_READY_TIME==true
        self.motionTablePatched=movement and applied.RAMP_TIME==true and applied.CHARGE_TIME==true
        if (on and seconds<3 and not self.configPatched) or (movement and not self.motionTablePatched) then
            self.stage="native config patch incomplete"
        elseif movement and self.liveRampCount>0 and self.liveBurstCount>0 then
            self.stage="Native timing patched; server duration unverified"
        elseif on and seconds<3 and self.liveGuardCount>0 then
            self.stage="Native Charge gate patched; early server stun unverified"
        else
            self.stage="Client timing configured; active native values unverified"
        end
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
        local root=character and character:FindFirstChild("HumanoidRootPart")
        -- A pre-existing controller is not automatically owned by a new rush.
        local existing=source=="outgoing" and root and root:FindFirstChild("RushVelocity") or nil
        return {id=self.epoch,character=character,sequence=sequence,requestAt=now,
            ackAt=nil,ended=false,source=source,target=enabled and target or 3,
            readyEnabled=enabled,motion=motionEnabled(),burstTarget=motionEnabled() and 4 or 3,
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
    function o:onOutgoing(kind,args)
        local character=hub.player.Character
        if not character or args[1]~=character then return end
        local now,sequence=os.clock(),basic(args[2])
        if sequence==nil then return end
        if kind=="rush" then
            if M.matches(self.rush,character,sequence) and not self.rush.ended then return end
            -- A new native rush can follow a UI-toggle / item spawn faster
            -- than the normal 650ms configuration sampling interval.
            -- Do one bounded module-table read immediately, never await it
            -- or delay the game's original outgoing Rush request.
            if hub.cfg.assist.shieldCharge or hub.cfg.assist.shieldMotion then
                self.nextModule=0
                self:patch(now)
            end
            -- Request native timing inspection immediately without delaying
            -- or replacing the game's actual outgoing Rush call.
            if hub.cfg.assist.shieldCharge or hub.cfg.assist.shieldMotion then
                self.scanRequested=true
                self.nextGc=now
                self.nextSlice=now
            end
            local a=self:newAttempt(character,sequence,now,"outgoing")
            if M.canApply(self.rush,character,now) then self.pending=a else self.rush=a end
            self.last="Native rush requested; awaiting server"
            hub:record("shield.early-rush-request",{attempt=a.id,sequenceKnown=true,
                configured=a.target},true)
        elseif kind=="charge" then
            local a=self.rush
            local matched=M.matches(a,character,sequence) and M.canApply(a,character,now)
            if matched and not a.burstRequestedAt then
                a.burstRequestedAt=now
                a.burstPatchWasReady=a.burstPatched==true
                    and a.burstPatchAt and a.burstPatchAt<=now or false
                self:captureContact(a,"native-charge",now,true)
            end
            hub:record("shield.early-native-charge",{attempt=a and a.id,sameSequence=matched,
                ageFromRequest=a and a.requestAt and now-a.requestAt or nil,
                ageFromAck=a and a.ackAt and now-a.ackAt or nil,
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
        local candidate=reason=="killerstun" and elapsed~=nil and elapsed<2.90
        -- This latch is synchronous and permanent for this accepted attempt.
        -- No constraint discovery, coast or delayed callback can reopen it.
        a.ended,a.endAt,a.endReason,a.serverStopped=true,now,reason,true
        self.lastStopReason=reason
        self.stoppedRushes+=1
        if reason=="killerstun" then self.serverStunCount+=1 end
        if hub.shieldSteer and hub.shieldSteer.onServerStop then
            hub.shieldSteer:onServerStop(a,reason,now)
        end
        self:captureContact(a,"server-stop",now,true)
        if reason=="charged" and a.burstRequestedAt then
            self.burstFinishedAge=now-a.burstRequestedAt
            self.lastBurstAttempt=a.id
            self.lastBurstPatchReady=a.burstPatchWasReady==true
            if self.lastBurstPatchReady and self.burstFinishedAge>=3.8
                and self.burstFinishedAge<=6 then
                self.extendedBurstCandidates+=1
            end
            hub:record("shield.burst-stop-feedback",{attempt=a.id,sinceNativeCharge=self.burstFinishedAge,
                requestedDuration=a.burstTarget,sequenceMatched=true,
                localBurstTimerPatched=a.burstPatched==true,
                burstPatchBeforeNativeCharge=a.burstPatchWasReady==true,
                evidence=M.burstEvidence(self.burstFinishedAge),
                note="Matched native server stop receipt; elapsed includes transit latency"},true)
        end
        if candidate then self.serverEarlyReceipt=true end
        -- A real, matched early killerstun is the only acceptable candidate
        -- for evidence of an earlier server window. A successful local
        -- upvalue write *alone* never qualifies, and a late patch cannot
        -- explain an early stun.
        local timelyReady=candidate and a.readyEnabled and a.target<3
            and a.readyPatched==true and a.readyPatchAt and a.requestAt
            and a.readyPatchAt<=now
            and (a.readyPatchAt-a.requestAt)<=a.target
        if timelyReady then self.eligibleEarlyStunReceipts+=1 end
        self.lastTimingOutcome={
            attempt=a.id,earlyMatchedStun=candidate==true,
            patchedBeforeTarget=timelyReady==true,
            evidenceCount=self.eligibleEarlyStunReceipts,
            sinceNativeRush=elapsed,stopReason=reason,
            serverTimerProven=false
        }
        hub:record("shield.early-stun-evidence",self.lastTimingOutcome,true)
        self.lastAge=elapsed or (now-a.ackAt)
        self.last=reason=="killerstun" and "Server killerstun received; rescue is separate"
            or ("Server stop: "..reason)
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

    -- A heap snapshot is requested on controller/setting changes and acceptance,
    -- never at 1Hz for the entire round. Inspection is sliced into small budgets.
    -- Timer slots must match the disassembled layout and live native identities.
    function o:patchNativeClosures(now)
        local enabled,selected,motion=effectiveSettings()
        local character=hub.player.Character
        local root=character and character:FindFirstChild("HumanoidRootPart")
        local r=shieldRemotes()
        local d=debug
        local settingKey=tostring(enabled)..":"..tostring(selected)..":"..tostring(motion)
        if self.scanCharacter~=character or self.scanSettings~=settingKey then
            self.scanCharacter,self.scanSettings=character,settingKey
            self.scanHeap,self.scanIndex=nil,0
            self.scanPriority,self.scanPriorityIndex=nil,0
            self.scanRequested,self.nextGc=true,now
        end
        -- Restore only values this instance still owns, even while disabled.
        for fn,entries in pairs(self.nativePatches) do
            for index,entry in pairs(entries) do
                local keep=self.profileVerified and entry.character==character and
                    ((entry.kind=="guard" or entry.kind=="cue") and enabled and selected<3
                    or (entry.kind=="ramp" or entry.kind=="burst") and motion)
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
            or eligible and not a.nativeController)
        self.nextSlice=now+(urgent and .014 or .032)
        if urgent then self.urgentSlices+=1 end
        local refs={character=character,root=root,constraint=a and a.constraint,
            humanoid=character:FindFirstChildOfClass("Humanoid"),
            charge=r:FindFirstChild("Charge"),wallContact=r:FindFirstChild("WallContact"),tween=tween,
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
                        if slots then
                            self.scanCandidates+=1
                            if eligible and M.selectNativeHeading(constants,source,ups,refs) then
                                if not a.nativeController or a.nativeController.fn~=fn then
                                    a.nativeController={fn=fn,character=character,root=root,
                                        constraint=refs.constraint,sequence=a.sequence,humanoid=refs.humanoid}
                                    self.nativeHeadingBindings+=1
                                    hub:record("shield.native-heading-bound",{attempt=a.id,
                                        slot=17,source="native-facing-velocity-and-collision-heading",
                                        timersEnabled=enabled or motion},false)
                                end
                            end
                            if slots[1].kind=="ramp" and type(ups[3])=="function"
                                and M.canApply(a,character,now) then
                                -- The active renderer directly captures its own
                                -- stop function. Do not choose a stale same-character
                                -- controller merely because its name matches.
                                local stopFn=ups[3]
                                local si,infoStop=pcall(d.getinfo,stopFn)
                                local sc,constantsStop=pcall(d.getconstants,stopFn)
                                local su,upvaluesStop=pcall(d.getupvalues,stopFn)
                                local sourceStop=si and type(infoStop)=="table"
                                    and tostring(infoStop.source or infoStop.short_src or "") or ""
                                if sc and su and M.selectNativeStop(constantsStop,sourceStop,upvaluesStop,refs) then
                                    a.nativeStop={fn=stopFn,character=character,root=root}
                                    self.nativeStop=a.nativeStop
                                end
                            end
                            for _,rule in ipairs(slots) do
                                local requested=(rule.kind=="guard" or rule.kind=="cue")
                                    and (enabled and selected or 3) or (rule.kind=="ramp" and (motion and 3 or 4)
                                    or (motion and 4 or 3))
                                local shouldPatch=(rule.kind=="guard" or rule.kind=="cue")
                                    and enabled and selected<3 or (rule.kind=="ramp" or rule.kind=="burst") and motion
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
                                                source="v11007 exact layout + current native identities"},true)
                                        end
                                        if a and a.character==character and not a.ended
                                            and a.sequence~=nil then
                                            if rule.kind=="burst" and M.canApply(a,character,now) then
                                                a.burstPatched=true
                                                a.burstPatchAt=a.burstPatchAt or now
                                            elseif rule.kind=="guard" then
                                                a.readyPatched=true
                                                a.readyPatchAt=a.readyPatchAt or now
                                            end
                                        end
                                    else
                                        self.introspectionError="Native timer write failed readback"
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
                if entry.character==character then counts[entry.kind]+=1 end
            end
        end
        self.liveGuardCount,self.liveCueCount,self.liveRampCount,self.liveBurstCount=counts.guard,counts.cue,counts.ramp,counts.burst
        if (self.scanPriorityIndex<=0 and self.scanIndex<=0) or self.scanChecked>=60500 then
            self.scanHeap,self.scanIndex=nil,0
            self.scanPriority,self.scanPriorityIndex=nil,0
            hub:record("shield.native-timing-scan",{guard=counts.guard,cue=counts.cue,ramp=counts.ramp,
                burst=counts.burst,candidates=self.scanCandidates,scanned=self.scanChecked,
                maxSliceSeconds=self.scanMaxSeconds,constantWrites=0},false)
        end
    end
    -- Two-phase, attempt-owned cleanup. First offer the exact native stop
    -- closure a .25s grace interval. If the *same* constraint still exists
    -- after .65s, remove only that stale local constraint. Never clear a
    -- replacement object, active new rush or unrelated physics controller.
    function o:cleanupStopped(now)
        local a=self.rush
        if not a or not a.ended or not a.serverStopped or not a.ackAt or not a.endAt
            or a.character~=hub.player.Character or now-a.endAt<.25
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
        if a.staleCleanupChecked or now-a.endAt<.65 or not originalStillPresent() then return end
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
            a.ended,a.endAt,a.endReason=true,now,"character-changed"
            if hub.shieldSteer and hub.shieldSteer.onServerStop then
                hub.shieldSteer:onServerStop(a,"character-changed",now)
            end
            self.rush,self.pending=nil,nil
        elseif a and not a.ended and (not hub:roundActive() or (a.ackAt and now-a.ackAt>37)
            or (not a.ackAt and a.requestAt and now-a.requestAt>2)) then
            a.ended,a.endAt,a.endReason=true,now,hub:roundActive() and "observation-timeout" or "round-ended"
            if hub.shieldSteer and hub.shieldSteer.onServerStop then
                hub.shieldSteer:onServerStop(a,a.endReason,now)
            end
        end
        if now>=self.next then
            self.next=now+.1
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
            if M.canApply(self.rush,hub.player.Character,now) then
                self:captureContact(self.rush,"near-contact",now,false)
            end
        end
        self:patchNativeClosures(now)
    end
    -- Writes the real shield readiness UIGradient (NOT the item recharge bar).
    -- Active native Tween can still compete; this is deliberately a client test.
    function o:draw(now)
        local enabled,seconds=settings()
        -- Until the server actually acknowledges an early killerstun
        -- in this session, never accelerate the native progress gradient
        -- to suggest an unverified 1.5-second stun is available.
        -- Two independent matched early killerstun receipts with a verified,
        -- timely native readiness patch are required before changing the
        -- actual native indicator. Even then the client/server rule itself
        -- remains unproven; the HUD still labels a local request.
        if self.eligibleEarlyStunReceipts<2 then return end
        if not enabled or seconds>=3 or not self.configPatched or self.liveGuardCount==0 then return end
        local a=self.rush
        if not a or not a.ackAt or a.ended or a.character~=hub.player.Character then return end
        if not a.readyPatched then return end
        local root=a.character:FindFirstChild("HumanoidRootPart")
        if not root then return end
        if now>=(a.nextGuiSearch or 0) then
            a.nextGuiSearch=now+.15
            a.gradient=nil
            for _,gui in ipairs(root:GetChildren()) do
                if gui:IsA("BillboardGui") then
                    local frame=gui:FindFirstChild("Frame")
                    local element=frame and frame:FindFirstChild("element")
                    local grad=element and element:FindFirstChildOfClass("UIGradient")
                    if grad then a.gradient=grad break end
                end
            end
        end
        if not a.gradient or not a.gradient.Parent then return end
        local t=a.target or seconds
        if now<(a.nextDraw or 0) then return end
        a.nextDraw=now+1/30
        local progress=math.clamp((now-a.ackAt)/t,0,1)
        local y=.95-.9*progress
        if pcall(function() a.gradient.Offset=Vector2.new(0,y) end) then self.uiWrites+=1 end
    end
    function o:status()
        local enabled,seconds=settings()
        local a=self.rush
        local age=M.referenceAge(a,os.clock())
        local burstAge=a and a.burstRequestedAt and not a.ended
            and math.max(0,os.clock()-a.burstRequestedAt) or nil
        return {enabled=enabled,selectedSeconds=seconds,stage=self.stage,
            clientModulePatched=self.configPatched,
            activeNativeGatePatched=if a and not a.ended then a.readyPatched==true else self.liveGuardCount>0,
            nativeProfileVerified=self.profileVerified,
            nativeHeadingBindings=self.nativeHeadingBindings,nativeHeadingWrites=self.nativeHeadingWrites,
            nativeHeadingFailures=self.nativeHeadingFailures,
            activeNativeHeadingBound=a~=nil and not a.ended and a.nativeController~=nil,
            nativeCuePatches=self.liveCueCount,
            motionConfigured=motionEnabled(),motionModulePatched=self.motionTablePatched,
            normalRampTarget=motionEnabled() and 3 or 4,
            burstDurationTarget=motionEnabled() and 4 or 3,
            requestedBurstSeconds=motionEnabled() and 4 or 3,requestedReadySeconds=seconds,
            nativeStunReferenceSeconds=3,stunReferenceAge=age,
            eligibleEarlyStunReceipts=self.eligibleEarlyStunReceipts,
            nativeEarlyGradientEnabled=self.eligibleEarlyStunReceipts>=2,
            extendedBurstCandidates=self.extendedBurstCandidates,
            lastBurstPatchReady=self.lastBurstPatchReady,
            lastTimingOutcome=self.lastTimingOutcome,
            stunReferenceProgress=age and math.clamp(age/3,0,1) or nil,
            stunReferenceReached=age~=nil and age>=3 or false,
            activeBurstAge=burstAge,
            lastBurstPatchBeforeCharge=a and a.burstPatchWasReady==true or nil,
            lastReadyPatchWithinTarget=a and a.readyPatched and a.readyPatchAt
                and a.requestAt and a.readyPatchAt-a.requestAt<=a.target or false,
            nativeBurstPatched=if a and not a.ended then a.burstPatched==true else self.liveBurstCount>0,
            nativeReadyPatched=if a and not a.ended then a.readyPatched==true else self.liveGuardCount>0,
            observedBurstSeconds=self.burstFinishedAge,burstServerObservedSeconds=self.burstFinishedAge,
            burstEvidence=M.burstEvidence(self.burstFinishedAge),burstVerifiedByServer=false,
            readyPatchElapsedFromAck=a and a.readyPatchAt and a.ackAt and a.readyPatchAt-a.ackAt or nil,
            burstPatchElapsedFromAck=a and a.burstPatchAt and a.ackAt and a.burstPatchAt-a.ackAt or nil,
            lastStopReason=self.lastStopReason,
            lifecycleState=not a and "idle" or a.ended and "stopped" or a.ackAt and "accepted" or "requested",
            acceptedRushes=self.acceptedRushes,stoppedRushes=self.stoppedRushes,staleSignals=self.staleSignals,
            nativeCleanupCalls=self.nativeCleanupCalls,staleVelocityRemoved=self.staleVelocityRemoved,
             staleVelocityRemovalFailures=self.staleVelocityRemovalFailures,
             serverStunCount=self.serverStunCount,earlyCarryDropsObserved=self.earlyCarryDropsObserved,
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
            lastBurstFeedbackAge=self.burstFinishedAge,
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
        if o.rush and not o.rush.ended then o.rush.ended=true o.rush.endReason="unload" end
        o.scanHeap,o.scanPriority=nil,nil
        o:restore()
    end)
    return o
end
return M

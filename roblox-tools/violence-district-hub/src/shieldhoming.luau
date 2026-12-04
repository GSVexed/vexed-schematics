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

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

-- rc.35 native shield timing and attempt ownership. All outcomes require the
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
function M.burstEvidence(elapsed,activeAge,localExpiryAge,localExpiryDuration)
    if validNumber(activeAge) and activeAge>=3.8 then return "active-burst-near-four-observed" end
    if localExpiryDuration==4 and validNumber(localExpiryAge)
        and localExpiryAge>=3.95 and localExpiryAge<=4.5 then
        return "local-four-second-phase-expiry-observed"
    end
    if not validNumber(elapsed) or elapsed<0 then return "unverified" end
    if elapsed<3.8 then return "receipt-before-requested-window" end
    return "receipt-interval-only"
end
function M.readinessEvidence(age,target,patchTimely)
    local underThree=validNumber(age) and age>=0 and age<3
    local selected=underThree and validNumber(target) and target>=1 and target<3
        and age<=target+.2 and patchTimely==true
    return {underThree=underThree==true,withinSelectedWindow=selected==true,
        receiptAllowance=.2,classification=selected and "selected-window-receipt-observed"
            or underThree and "under-three-only" or "outside-early-window"}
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
        and validNumber(u[8]) and ((refs.sequence==nil and u[1]==false) or (u[8]==refs.sequence and u[1]==true
            and validNumber(refs.rushStartedAt) and u[4]==refs.rushStartedAt)) then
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
        and validNumber(u[8]) and u[8]>=1.5 and u[8]<=4
        and validNumber(u[12]) and u[12]>=3 and u[12]<=4 then
        return {{kind="ramp",index=8,original=4},{kind="burst",index=12,original=3}}
    end
    return nil
end
-- Captured immutable numbers are copied into each new renderer. Patching the
-- module table or an old renderer cannot repair this existing native factory.
-- These slots are from proto74/36/40 in both identical captured client builds.
function M.selectNativeCaptures(constants,source,u,refs)
    if type(constants)~="table" or type(source)~="string"
        or not source:find("RiotShieldClient",1,true) or type(u)~="table"
        or type(refs)~="table" or not refs.character or not refs.root then return nil end
    local f=flagsOf(constants)
    local function ready(v) return validNumber(v) and v>=1 and v<=3 end
    if refs.linkedKind=="start-anims" then
        if f.startup and f.transition and f.loop and f.GetNetworkPing and f.delay
            and f.Play and f.Stop and not f.FireServer and not f.Raycast
            and u[2]==refs.tracks and u[4]==refs.specs and u[6]==refs.player
            and type(u[7])=="function" and u[7]==refs.onStunReady and ready(u[5]) then
            return {{kind="animation-ready",index=5,original=3}}
        end
        return nil
    elseif refs.linkedKind=="resume-anims" then
        if f.clock and f.delay and f.loop and f.charge and f.Set and f.GetAttribute
            and not f.FireServer and not f.Raycast and u[12]==refs.character
            and u[2]==refs.tracks and u[6]==refs.fov and u[13]==refs.specs
            and u[14]==refs.onStunReady and ready(u[8])
            and validNumber(u[7]) and (refs.rushStartedAt==nil or u[7]==refs.rushStartedAt) then
            return {{kind="resume-ready",index=8,original=3}}
        end
        return nil
    end
    if f.resetImpactPrediction and f.RiotShieldWallProbe and f.COLLISION_SIZE
        and f.collisionCFrame and f.RushVelocity and f.RushAttachment and f.BindToRenderStep
        and f.AutoRotate and f.delay and f.overridelookscript and not f.charged and not f.FireServer
        and refs.humanoid and u[17]==refs.humanoid and u[8]==refs.character and u[19]==refs.root
        and refs.hitbox and u[20]==refs.hitbox and refs.wallContact and u[25]==refs.wallContact
        and refs.run and u[27]==refs.run and refs.tween and u[33]==refs.tween
        and type(u[1])=="boolean" and validNumber(u[2]) and validNumber(u[26])
        and (refs.sequence==nil or u[26]==refs.sequence)
        and type(u[9])=="function" and type(u[16])=="function"
        and type(u[28])=="function" and type(u[29])=="function"
        and type(u[36])=="table" and type(u[37])=="table" and type(u[13])=="table"
        and u[30]==10 and u[31]==17 and u[35]==22 and u[34]==.5
        and validNumber(u[10]) and u[10]>=1.5 and u[10]<=4 and ready(u[14])
        and validNumber(u[32]) and u[32]>=3 and u[32]<=4 then
        return {{kind="factory-ramp",index=10,original=4},
            {kind="factory-ready",index=14,original=3},{kind="factory-burst",index=32,original=3}}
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
        knownFactories=setmetatable({},{__mode="k"}),
        constraintRetests=0,urgentSlices=0,cachedNativeChecks=0,
        acceptedRushes=0,stoppedRushes=0,staleSignals=0,nativeCleanupCalls=0,
        eligibleEarlyStunReceipts=0,extendedBurstCandidates=0,underThreeStunReceipts=0,
        targetReceipts={},capturePatchCounts={},startPreparations=0,disposed=false,
        stopObservers=setmetatable({},{__mode="k"}),
        lastTimingOutcome=nil,lastBurstPatchReady=false,
         staleVelocityRemoved=0,staleVelocityRemovalFailures=0,earlyCarryDropsObserved=0,
         carryOutcomeSummary=nil,serverStunCount=0,
         postStopSlowReports=0,independentVelocityObservations=0,
        nativeHeadingBindings=0,nativeHeadingWrites=0,nativeHeadingFailures=0,
        bound=setmetatable({},{__mode="k"}),lastStopReason=nil,scanMaxSeconds=0,
        nativePatches=setmetatable({},{__mode="k"}),
        -- One owner per exact native factory's indicator closure; restores
        -- only our own slot on unload/disable. No synthetic indicator GUI.
        indicatorFactories=setmetatable({},{__mode="k"}),
        nativeIndicatorInvocations=0,nativeIndicatorPrepared=0,
        nativeIndicatorSamples=0,nativeIndicatorGradientSamples=0,
        nativeIndicatorLaunchMismatches=0,
        burstConstants=setmetatable({},{__mode="k"}),
        nativeBurstConstantPatches=0,nativeBurstConstantCandidates=0,
        burstConstantAPIAvailable=false,introspectionError=nil}
    local function rampEnabled()
        return hub.cfg.assist.shieldFastRamp==true
    end
    local function rampSeconds()
        local v=hub.cfg.assist.shieldRampSeconds
        return validNumber(v) and math.clamp(v,1.5,4) or 2
    end
    local function settings()
        -- The real native stun-ready indicator remains three seconds. Only
        -- the separate manual Charge/boost gate can become locally available
        -- when normal acceleration finishes; no generated remote is sent.
        local linked=hub.cfg.assist.shieldBoostAfterRamp==true and rampEnabled()
        local manual=hub.cfg.assist.shieldCharge==true
        local target=linked and math.clamp(rampSeconds(),1.5,3)
            or manual and math.clamp(hub.cfg.assist.shieldChargeSeconds or 1.5,1,3) or 3
        return linked or manual,target
    end
    local function motionEnabled()
        return hub.cfg.assist.shieldMotion==true
    end
    local function readyKind(kind)
        -- Never accelerate cue, animation-ready or factory-ready timers.
        -- Those belong to the actual 3-second stun readiness indicator.
        return kind=="guard"
    end
    local function rampKind(kind) return kind=="ramp" or kind=="factory-ramp" end
    local function burstKind(kind) return kind=="burst" or kind=="factory-burst" end
    local function effectiveSettings()
        local a=o.rush
        if M.canApply(a,hub.player.Character,os.clock()) then
            return a.readyEnabled,a.target,a.motion,a.fastRamp,a.rampTarget
        end
        local enabled,target=settings()
        return enabled,target,motionEnabled(),rampEnabled(),rampSeconds()
    end
    local tween=S.Tween
    if not tween then pcall(function() tween=game:GetService("TweenService") end) end
    local function shieldRemotes()
        local r=S.Replicated:FindFirstChild("Remotes")
        local i=r and r:FindFirstChild("Items")
        return i and i:FindFirstChild("Riot Shield")
    end
    function o:restoreStartupTracks(a,reason)
        if not a or not a.startupTrackEdits then return end
        for track,entry in pairs(a.startupTrackEdits) do
            -- Restore only exact owned speed; never clobber another writer.
            local ok,speed=pcall(function() return track.Speed end)
            if ok and validNumber(speed) and math.abs(speed-entry.applied)<.015 then
                local restored=pcall(function() track:AdjustSpeed(entry.original) end)
                if restored then
                    hub:record("shield.startup-animation-restored",{
                        attempt=a.id,track=entry.kind,reason=reason},false)
                end
            end
            a.startupTrackEdits[track]=nil
        end
    end
    function o:observeStartupTracks(now)
        local a=self.rush
        if not M.canApply(a,hub.player.Character,now) or not a.fastRamp
            or not a.nativeStartupTracks or a.burstRequestedAt then return end
        local state=self:readNativeTiming(a,now)
        local age=state and state.rushAge or now-a.ackAt
        if not validNumber(age) or age>a.rampTarget+.25 then
            if not a.startupTrackSummaryLogged then
                a.startupTrackSummaryLogged=true
                hub:record("shield.startup-animation-summary",{
                    attempt=a.id,edited=a.startupTrackEditCount or 0,
                    noRecognizedPlayingTrack=(a.startupTrackEditCount or 0)==0,
                    nativeRushAge=age,
                    note="local track speed does not establish server phase completion"},false)
            end
            return
        end
        local tracks=a.nativeStartupTracks
        -- Playback state is distinct from the hitbox acceleration clock.
        -- Inspect exact native-linked tracks at most 11 times per rush; no
        -- camera capture, unrelated animator scan or per-frame recorder spam.
        if now>=(a.nextStartupProgress or 0)
            and (a.startupProgressSamples or 0)<11 then
            a.nextStartupProgress=now+.23
            a.startupProgressSamples=(a.startupProgressSamples or 0)+1
            local frames={}
            for _,kind in ipairs({"startup","transition"}) do
                local track=tracks[kind]
                if track then
                    local ok,playing,speed,timePos,length=pcall(function()
                        return track.IsPlaying,track.Speed,track.TimePosition,track.Length
                    end)
                    if ok then
                        frames[kind]={
                            playing=playing==true,speed=validNumber(speed) and speed or nil,
                            timePosition=validNumber(timePos) and timePos or nil,
                            length=validNumber(length) and length or nil}
                        a.lastStartupPlaying=a.lastStartupPlaying or {}
                        if a.lastStartupPlaying[kind]==true and not playing
                            and not (a.startupTransitionLogged and a.startupTransitionLogged[kind]) then
                            a.startupTransitionLogged=a.startupTransitionLogged or {}
                            a.startupTransitionLogged[kind]=true
                            hub:record("shield.startup-track-ended",{
                                attempt=a.id,track=kind,nativeRushAge=age,
                                localPlaybackTime=timePos,originalStunCueSeconds=3,
                                note="client track completed; server stun state remains unverified"},true)
                        end
                        a.lastStartupPlaying[kind]=playing==true
                    end
                end
            end
            hub:record("shield.startup-animation-progress",{
                attempt=a.id,nativeRushAge=age,
                activeRampTargetSeconds=a.rampTarget,
                stockStunCueSeconds=3,tracks=frames,
                nativeTrackTableVerified=true,
                note="original animation tracks only; no server phase assumption"},false)
        end
        for _,kind in ipairs({"startup","transition"}) do
            local track=tracks[kind]
            if track and not (a.startupTrackEdits and a.startupTrackEdits[track]) then
                local ok,valid,playing,speed=pcall(function()
                    return track:IsA("AnimationTrack"),track.IsPlaying,track.Speed
                end)
                if ok and valid and playing and validNumber(speed)
                    and math.abs(speed-1)<.035 and type(track.AdjustSpeed)=="function" then
                    local applied=1.12
                    local wrote=pcall(function() track:AdjustSpeed(applied) end)
                    local verified,readback=pcall(function() return track.Speed end)
                    if wrote and verified and validNumber(readback)
                        and math.abs(readback-applied)<.015 then
                        a.startupTrackEdits=a.startupTrackEdits or {}
                        a.startupTrackEdits[track]={kind=kind,original=speed,applied=applied}
                        a.startupTrackEditCount=(a.startupTrackEditCount or 0)+1
                        hub:record("shield.startup-animation-speed",{
                            attempt=a.id,track=kind,from=speed,to=readback,
                            nativeRushAge=age,source="exact-native-linked-animation-table",
                            note="visual startup 12% faster; native 3s stun cue unchanged"},true)
                    end
                end
            end
        end
    end
    function o:restore()
        self:restoreStartupTracks(self.rush,"hub-restore")
        if self.pending~=self.rush then self:restoreStartupTracks(self.pending,"hub-restore") end
        self:restoreStartPreparation()
        -- Restore the exact native factory slot before restoring the cue's
        -- captured duration. Never replace a foreign or new factory writer.
        for factory,owned in pairs(self.indicatorFactories) do
            local d=debug
            if d and type(d.getupvalue)=="function" and type(d.setupvalue)=="function" then
                local ok,current=pcall(d.getupvalue,factory,9)
                if ok and current==owned.wrapper then
                    pcall(d.setupvalue,factory,9,owned.original)
                end
            end
            self.indicatorFactories[factory]=nil
        end
        for a in pairs(self.stopObservers) do self:restoreStopObserver(a) end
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
        self.capturePatchCounts={}
    end
    function o:patch(now)
        if now<self.nextModule then return end
        self.nextModule=now+.65
        local on,seconds,movement,fastRamp,rampTarget=effectiveSettings()
        if not on and not movement and not fastRamp then self:restore() end
        local modules=S.Replicated:FindFirstChild("Modules")
        local items=modules and modules:FindFirstChild("Items")
        local riot=items and items:FindFirstChild("RiotShield")
        local hitbox=riot and riot:FindFirstChild("RiotShieldHitbox")
        if not hitbox or not hitbox:IsA("ModuleScript") then self.stage="waiting for RiotShieldHitbox" return end
        local ok,cfg=pcall(require,hitbox)
        if not ok or type(cfg)~="table" then self.stage="native table unavailable" return end
        self.hitbox=cfg
        if not on and not movement and not fastRamp then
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
            STUN_READY_TIME=self.original.STUN_READY_TIME, -- immutable 3s stun cue
            RAMP_TIME=fastRamp and rampTarget or self.original.RAMP_TIME,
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
        -- The native STUN_READY_TIME table remains stock 3s. Only a
        -- verified Charge guard can have an earlier local boost input.
        self.configPatched=false
        self.rampTablePatched=fastRamp and applied.RAMP_TIME==true
        self.motionTablePatched=movement and applied.CHARGE_TIME==true
        if (fastRamp and not self.rampTablePatched)
            or (movement and not self.motionTablePatched) then
            self.stage="native config patch incomplete"
        elseif fastRamp and self.liveRampCount>0 then
            self.stage="Native fast startup ramp patched; server movement unverified"
        elseif movement and self.liveBurstCount>0 then
            self.stage="Native charged timer patched; server duration unverified"
        elseif on and seconds<3 and self.liveGuardCount>0 then
            self.stage="Native Charge gate patched; early server stun unverified"
        else
            self.stage="Client manual boost and ramp configured; native readbacks pending"
        end
        if self.profileVerified then self:prepareStart(riot,cfg,now) end
    end
    -- Preparation is only installed on the already-loaded, exact native module.
    -- No require of an uninitialised client, no replacement controller, no RPC.
    function o:restoreStartPreparation()
        local owned=self.startPreparation
        if not owned then return true end
        local read,current=pcall(function() return owned.module.start end)
        if not read then owned.restorePending=true return false end
        if current==owned.wrapper then
            pcall(function() owned.module.start=owned.original end)
            local verified,value=pcall(function() return owned.module.start end)
            if not verified or value==owned.wrapper then owned.restorePending=true return false end
        end
        self.startPreparation=nil
        return true
    end
    function o:prepareStart(riot,cfg,now)
        if self.startPreparation or self.disposed or now<(self.nextStartProbe or 0) then return end
        self.nextStartProbe=now+2
        local client=riot and riot:FindFirstChild("RiotShieldClient")
        local loaded=hub:api("getloadedmodules")
        local d=debug
        if not client or not client:IsA("ModuleScript") or type(loaded)~="function"
            or not d or type(d.getinfo)~="function" or type(d.getconstants)~="function"
            or type(d.getupvalues)~="function" then return end
        local listed,modules=pcall(loaded)
        if not listed or type(modules)~="table" then return end
        local found=false
        for i,module in ipairs(modules) do
            if i>4096 then break end
            if module==client then found=true break end
        end
        if not found then return end
        local ok,module=pcall(require,client)
        if not ok or type(module)~="table" or type(module.start)~="function" then return end
        local original=module.start
        local si,info=pcall(d.getinfo,original)
        local sc,constants=pcall(d.getconstants,original)
        local su,u=pcall(d.getupvalues,original)
        local source=si and type(info)=="table" and tostring(info.source or info.short_src or "") or ""
        if not sc or not su or type(constants)~="table" or type(u)~="table"
            or not source:find("RiotShieldClient",1,true) then return end
        local f,r=flagsOf(constants),shieldRemotes()
        if not r or not f.STUN_READY_TIME or not f.RAMP_TIME or not f.CHARGE_TIME
            or not f.CHARGE_EASE_TIME or not f.CharacterAdded or not f.Silenced
            or not f.Trapped or not f.GetPropertyChangedSignal or not f["Riot Shield"]
            or u[2]~=S.Players or u[3]~=cfg or u[10]~=tween or u[13]~=S.Run
            or u[14]~=r:FindFirstChild("WallContact") or u[15]~=r:FindFirstChild("Charge") then return end
        local descriptor={module=module,original=original,config=cfg}
        descriptor.wrapper=function(...)
            -- Every preparatory operation is protected; the native call itself
            -- remains outside pcall so its returns, yield and error are unchanged.
            pcall(function()
                if self.startPreparation==descriptor and (self.disposed or descriptor.restorePending) then
                    self:restoreStartPreparation()
                end
                if not self.disposed and self.startPreparation==descriptor
                    and module.start==descriptor.wrapper and self.config==cfg and self.profileVerified then
                    self.nextModule=0
                    self:patch(os.clock())
                    self.startPreparations+=1
                    self.scanRequested,self.nextGc,self.nextSlice=true,os.clock(),0
                end
            end)
            return original(...)
        end
        self.startPreparation=descriptor
        local wrote=pcall(function() module.start=descriptor.wrapper end)
        local verified,current=pcall(function() return module.start end)
        if wrote and verified and current==descriptor.wrapper then
            hub:record("shield.native-start-prepared",{source="exact-loaded-native-start",remoteCalls=0},false)
        else self:restoreStartPreparation() end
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
            -- Only the latest bounded geometry classification is retained;
            -- it can distinguish "killer overlap seen / server wall stop"
            -- from an actual server-confirmed killerstun. No new hit request.
            a.lastContact={
                observedAt=now,stage=stage,killerContact=data.killerContact==true,
                wallContact=data.wallContact==true,
                distance=data.distance,carrying=data.targetState
                    and data.targetState.IsCarrying==true or false,
                geometryAvailable=data.geometryAvailable==true}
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
        local fastRamp=rampEnabled()
        local targetRamp=rampSeconds()
        local root=character and character:FindFirstChild("HumanoidRootPart")
        -- A pre-existing controller is not automatically owned by a new rush.
        local existing=source=="outgoing" and root and root:FindFirstChild("RushVelocity") or nil
        local ping
        local ok,v=pcall(function() return hub.player:GetNetworkPing() end)
        if ok and validNumber(v) and v>=0 and v<5 then ping=v end
        return {id=self.epoch,character=character,sequence=sequence,requestAt=now,
            requestNetworkPing=ping,diagnosticSchema="VD_SHIELD_WINDUP_V2",
            ackAt=nil,ended=false,source=source,target=enabled and target or 3,
            readyEnabled=enabled,motion=motionEnabled(),burstTarget=motionEnabled() and 4 or 3,
            boostLinkedToRamp=hub.cfg.assist.shieldBoostAfterRamp==true and fastRamp,
            nativeStunReadySeconds=3,
            fastRamp=fastRamp,rampTarget=fastRamp and targetRamp or 4,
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
    function o:readNativeTiming(a,now)
        local controller=a and a.nativeController
        local d=debug
        if not a or not self.profileVerified or self.rush~=a or not a.ackAt or a.character~=hub.player.Character
            or not controller or controller.character~=a.character
            or controller.sequence~=a.sequence or controller.constraint~=a.constraint
            or not d or type(d.getupvalues)~="function" then return nil end
        local root=a.character:FindFirstChild("HumanoidRootPart")
        if root~=controller.root or not root or root.Parent~=a.character then return nil end
        local ok,u=pcall(d.getupvalues,controller.fn)
        if not ok or type(u)~="table" or type(u[1])~="boolean" or u[2]~=root
            or u[5]~=a.constraint or u[16]~=controller.humanoid
            or u[29]~=a.character or u[30]~=a.sequence
            or u[9]~=10 or u[10]~=17 or u[15]~=22
            or not validNumber(u[7]) or u[7]<0 or now-u[7]<-.05 or now-u[7]>40
            or not validNumber(u[8]) or u[8]<1.5 or u[8]>4
            or not validNumber(u[12]) or u[12]<3 or u[12]>4
            or (u[4]~=nil and not validNumber(u[4]))
            or (u[11]~=nil and (not validNumber(u[11]) or u[11]<u[7]
                or now-u[11]<-.05 or now-u[11]>40)) then return nil end
        local attached=a.constraint~=nil and a.constraint.Parent==root
            and root:FindFirstChild("RushVelocity")==a.constraint
        local velocity=root.AssemblyLinearVelocity
        local speed=velocity and validNumber(velocity.X) and validNumber(velocity.Z)
            and math.sqrt(velocity.X*velocity.X+velocity.Z*velocity.Z) or nil
        local state={at=now,active=u[1],paused=u[4]~=nil,constraintAttached=attached,
            rushStartedAt=u[7],rushAge=math.max(0,now-u[7]),chargeStartedAt=u[11],
            chargeAge=u[11] and math.max(0,now-u[11]) or nil,
            rampSeconds=u[8],burstSeconds=u[12],physicalSpeed=speed,gateClockMatched=false}
        local gate=a.nativeGate
        if gate and gate.character==a.character and gate.sequence==a.sequence then
            local gr,g=pcall(d.getupvalues,gate.fn)
            if gr and type(g)=="table" and g[7]==a.character and g[8]==a.sequence
                and g[6]==gate.remote and g[4]==u[7] and g[2]==u[11]
                and g[1]==u[1] and validNumber(g[5]) and g[5]>=1 and g[5]<=3 then
                state.gateClockMatched=true
                state.readySeconds=g[5]
            end
        end
        a.nativeRushStartedAt=u[7]
        if u[11] then a.nativeChargeStartedAt=u[11] end
        a.lastNativeReadback=state
        return state
    end
    function o:restoreStopObserver(a)
        local entry=a and a.stopObserver
        if not entry then return true end
        local d=debug
        if not d or type(d.getupvalue)~="function" or type(d.setupvalue)~="function" then
            entry.restorePending=true return false
        end
        local ok,current=pcall(d.getupvalue,entry.renderer,3)
        if not ok then entry.restorePending=true return false end
        if current==entry.wrapper then
            pcall(d.setupvalue,entry.renderer,3,entry.original)
            local verified,value=pcall(d.getupvalue,entry.renderer,3)
            if not verified or value==entry.wrapper then entry.restorePending=true return false end
        end
        -- A successfully read foreign replacement is never overwritten.
        a.stopObserver=nil
        self.stopObservers[a]=nil
        if not self.disposed and not a.ended and a.nativeController
            and a.nativeController.fn~=entry.renderer then
            self.scanRequested,self.nextGc,self.nextSlice=true,os.clock(),0
        end
        return true
    end
    function o:bindStopObserver(a,renderer,original)
        if a.stopObserver or self.disposed or not a.nativeStop or a.nativeStop.fn~=original then return end
        local d=debug
        if not d or type(d.getupvalue)~="function" or type(d.setupvalue)~="function" then return end
        local ok,current=pcall(d.getupvalue,renderer,3)
        if not ok or current~=original then return end
        local entry={renderer=renderer,original=original}
        entry.wrapper=function(...)
            local reason,localExpiry=...
            -- Observation cannot suppress a native stop, change its arguments,
            -- manufacture a return, or swallow an error from the original.
            pcall(function()
                if self.disposed and a.stopObserver==entry then self:restoreStopObserver(a) end
                if self.disposed or self.rush~=a or a.ended or a.stopObserver~=entry
                    or not a.nativeController or a.nativeController.fn~=renderer then return end
                local owned,value=pcall(d.getupvalue,renderer,3)
                if not owned or value~=entry.wrapper then return end
                local now=os.clock()
                local state=self:readNativeTiming(a,now)
                if not state or not state.active then return end
                if reason=="charged" and localExpiry==true and not a.localChargedExpiryAt then
                    a.localChargedExpiryAt=now
                    a.localChargedExpiryAge=state.chargeAge
                    a.localExpiryReadback=state
                end
                if not a.nativeLocalStopObserved then
                    a.nativeLocalStopObserved=true
                    hub:record("shield.native-local-stop",{attempt=a.id,reason=M.stopReason(reason),
                        localDurationExpiry=reason=="charged" and localExpiry==true,
                        nativeRushAge=state.rushAge,nativeChargeAge=state.chargeAge,
                        currentBurstSeconds=state.burstSeconds,constraintAttached=state.constraintAttached,
                        physicalSpeed=state.physicalSpeed,origin="owned-renderer-stop-call"},true)
                end
            end)
            return original(...)
        end
        -- Keep ownership even if an executor writes successfully and then its
        -- readback errors. Failed rollback remains tracked for a bounded retry.
        a.stopObserver=entry
        self.stopObservers[a]=true
        local wrote=pcall(d.setupvalue,renderer,3,entry.wrapper)
        local read,value=pcall(d.getupvalue,renderer,3)
        if not wrote or not read or value~=entry.wrapper then self:restoreStopObserver(a) end
    end
    function o:observeNativeTiming(now)
        local a=self.rush
        if not M.canApply(a,hub.player.Character,now) or now<(a.nextNativeReadback or 0) then return end
        a.nextNativeReadback=now+.05
        local state=self:readNativeTiming(a,now)
        if not state then return end
        if state.active and state.constraintAttached and not state.paused and state.rushAge<=3.75
            and not state.chargeAge and now>=(a.nextRampSample or 0)
            and (a.rampSamples or 0)<16 then
            a.nextRampSample=now+.21
            a.rampSamples=(a.rampSamples or 0)+1
            local root=a.character:FindFirstChild("HumanoidRootPart")
            local pos=root and root.Position
            local lastPos=a.lastRampPos
            local sampleGap=a.lastRampSampleAt and now-a.lastRampSampleAt or nil
            a.lastRampSampleAt=now
            if pos and not a.firstRampPos then a.firstRampPos=pos end
            if lastPos and pos then
                local dx,dz=pos.X-lastPos.X,pos.Z-lastPos.Z
                local distance=math.sqrt(dx*dx+dz*dz)
                if distance<15 and (not sampleGap or sampleGap<.7) then
                    a.rampTravelObserved=(a.rampTravelObserved or 0)+distance
                else
                    a.rampPathGaps=(a.rampPathGaps or 0)+1
                end
            end
            a.lastRampPos=pos
            local first=a.firstRampPos
            local displacement
            if first and pos then
                local dx,dz=pos.X-first.X,pos.Z-first.Z
                displacement=math.sqrt(dx*dx+dz*dz)
            end
            local commanded
            if a.constraint and state.constraintAttached then
                local vel=a.constraint.VectorVelocity
                if vel and validNumber(vel.X) and validNumber(vel.Z) then
                    commanded=math.sqrt(vel.X*vel.X+vel.Z*vel.Z)
                end
            end
            if state.physicalSpeed and state.physicalSpeed>=16.5 and not a.firstPhysical17Age then
                a.firstPhysical17Age=state.rushAge
            end
            a.rampNetDisplacement=displacement
            local desired=10+7*math.clamp(state.rushAge/math.max(a.rampTarget or 4,1.5),0,1)
            a.rampPhysicalPeak=math.max(a.rampPhysicalPeak or 0,state.physicalSpeed or 0)
            a.lastRampReadback=state.rampSeconds
            hub:record("shield.ramp-speed-sample",{
                attempt=a.id,rushAge=state.rushAge,sampleNumber=a.rampSamples,
                sampleGapSeconds=sampleGap,networkPingSeconds=a.requestNetworkPing,
                targetRampSeconds=a.rampTarget,
                nativeRampReadback=state.rampSeconds,
                nativeRampMatched=state.rampSeconds==a.rampTarget,
                theoreticalNativeSpeed=desired,
                physicalSpeed=state.physicalSpeed,nativeCommandedSpeed=commanded,
                physicalMinusNativeRequest=commanded and state.physicalSpeed
                    and state.physicalSpeed-commanded or nil,
                sampledNetDisplacement=displacement,
                samplePathGapCount=a.rampPathGaps or 0,
                firstPhysical17Age=a.firstPhysical17Age,
                measuredPathDistance=a.rampTravelObserved or 0,
                serverSpeedAcceptance="unknown",
                source="exact-native-RushVelocity-and-physical-assembly"},false)
            if state.rushAge>=a.rampTarget and not a.rampFinishLogged then
                a.rampFinishLogged=true
                hub:record("shield.ramp-target-reached",{
                    attempt=a.id,rushAge=state.rushAge,target=a.rampTarget,
                    nativeRampMatched=state.rampSeconds==a.rampTarget,
                    physicalSpeed=state.physicalSpeed,
                    firstPhysical17Age=a.firstPhysical17Age,
                    sampledPathDistance=a.rampTravelObserved or 0,
                    speed17Reached=(state.physicalSpeed or 0)>=16.5,
                    note="actual client physics; not independent server acceptance"},true)
            end
        end
        if not a.stockStun3Observed and state.rushAge>=3 and state.rushAge<=3.6 then
            a.stockStun3Observed=true
            hub:record("shield.stock-stun-cue-boundary",{
                attempt=a.id,nativeRushAge=state.rushAge,
                originalStunIndicatorDuration=a.indicatorLaunchSeconds,
                nativeIndicatorLaunchMatched=a.indicatorLaunchMatched==true,
                earlyBoostRequested=a.burstRequestedAt~=nil,
                chargedNativeAge=state.chargeAge,
                physicalSpeed=state.physicalSpeed,
                nativeRampSeconds=state.rampSeconds,
                stockReferenceSeconds=3,
                serverStunAccepted=false,
                note="locally elapsed original 3s; not evidence of a server stun"},true)
        end
        if a.burstRequestedAt and not a.ended
            and now-a.burstRequestedAt>=0 and now-a.burstRequestedAt<=1
            and now>=(a.nextBoostSample or 0) and (a.boostSamples or 0)<5 then
            a.boostSamples=(a.boostSamples or 0)+1
            a.nextBoostSample=now+.2
            hub:record("shield.early-boost-physical",{
                attempt=a.id,chargeAge=state.chargeAge,
                rushAge=state.rushAge,atOrAfterRamp=state.rushAge>=a.rampTarget,
                insideStockStunWindow=state.rushAge<3,
                nativeChargeFlagSeen=state.chargeAge~=nil,
                measuredSpeed=state.physicalSpeed,
                speed20Reached=(state.physicalSpeed or 0)>=20,
                chargedPhysicalMovementObserved=(state.physicalSpeed or 0)>=20
                    and state.chargeAge~=nil and state.constraintAttached,
                nativeControllerActive=state.active,
                constraintAttached=state.constraintAttached,
                nativePaused=state.paused,
                networkPingSeconds=a.requestNetworkPing,
                nativeRampSeconds=state.rampSeconds,
                chargedDurationReadback=state.burstSeconds,
                serverChargeAcknowledgement="not-exposed",
                note="client physical boost is not an accepted server stun"},false)
        end
        if state.active and state.constraintAttached and not state.paused and state.chargeAge
            and state.physicalSpeed and state.physicalSpeed>=20 then
            a.activeBurstObservedSeconds=math.max(a.activeBurstObservedSeconds or 0,state.chargeAge)
            if state.chargeAge>=3 and state.chargeAge<=4.2
                and now>=(a.nextBurstSample or 0) and (a.activeBurstSamplesPast3 or 0)<14 then
                a.nextBurstSample=now+.1
                a.activeBurstSamplesPast3=(a.activeBurstSamplesPast3 or 0)+1
                hub:record("shield.active-burst-sample",{attempt=a.id,nativeChargeAge=state.chargeAge,
                    physicalSpeed=state.physicalSpeed,currentBurstSeconds=state.burstSeconds,
                    nativeActive=true,constraintAttached=true,paused=false},false)
            end
        end
    end
    function o:onOutgoing(kind,args)
        local character=hub.player.Character
        local characterIndex=kind=="wall" and 2 or 1
        if not character or args[characterIndex]~=character then return end
        local now,sequence=os.clock(),basic(args[characterIndex+1])
        if sequence==nil then return end
        if kind=="wall" then
            local a=self.rush
            if not M.matches(a,character,sequence) or not M.canApply(a,character,now) then return end
            a.wallContactCount=(a.wallContactCount or 0)+1
            a.wallContactAt=now
            if a.wallContactCount<=4 then
                local state=self:readNativeTiming(a,now)
                hub:record("shield.native-wall-contact",{attempt=a.id,sequenceMatched=true,
                    nativeRushAge=state and state.rushAge,nativeChargeAge=state and state.chargeAge,
                    constraintAttached=state and state.constraintAttached,
                    source="observed-original-WallContact"},true)
            end
        elseif kind=="rush" then
            if M.matches(self.rush,character,sequence) and not self.rush.ended then return end
            -- A new native rush can follow a UI-toggle / item spawn faster
            -- than the normal 650ms configuration sampling interval.
            -- Do one bounded module-table read immediately, never await it
            -- or delay the game's original outgoing Rush request.
            if hub.cfg.assist.shieldCharge or hub.cfg.assist.shieldMotion
                or hub.cfg.assist.shieldFastRamp then
                self.nextModule=0
                self:patch(now)
            end
            -- Request native timing inspection immediately without delaying
            -- or replacing the game's actual outgoing Rush call.
            if hub.cfg.assist.shieldCharge or hub.cfg.assist.shieldMotion
                or hub.cfg.assist.shieldFastRamp then
                self.scanRequested=true
                self.nextGc=now
                self.nextSlice=now
            end
            local a=self:newAttempt(character,sequence,now,"outgoing")
            if M.canApply(self.rush,character,now) then self.pending=a else self.rush=a end
            self.last="Native rush requested; awaiting server"
            hub:record("shield.early-rush-request",{attempt=a.id,sequenceKnown=true,
                configured=a.target,diagnosticSchema=a.diagnosticSchema,
                nativeStartupRampSeconds=a.rampTarget,fastRampEnabled=a.fastRamp,
                manualBoostGateSeconds=a.target,boostLinkedToRamp=a.boostLinkedToRamp,
                chargedPhaseTargetSeconds=a.burstTarget,
                stockStunCueSeconds=3,networkPingSeconds=a.requestNetworkPing,
                manualPursuitKey="LeftAlt",qSteeringEnabled=hub.cfg.assist.shieldSteer==true,
                hasteEnabled=hub.cfg.assist.haste==true,
                hasteSuppressedDuringShield=true,
                source="native-remote-request",
                note="speed, manual boost, and original three-second stun are independently observed"},true)
        elseif kind=="charge" then
            local a=self.rush
            local matched=M.matches(a,character,sequence) and M.canApply(a,character,now)
            local state=matched and self:readNativeTiming(a,now) or nil
            if matched and not a.burstRequestedAt then
                a.burstRequestedAt=now
                a.burstAtChargeReadback=state
                a.burstPatchWasReady=state~=nil and state.active and state.constraintAttached
                    and not state.paused and state.burstSeconds==a.burstTarget
                    and state.chargeAge~=nil and state.chargeAge<=.25
                self:captureContact(a,"native-charge",now,true)
            end
            hub:record("shield.early-native-charge",{attempt=a and a.id,sameSequence=matched,
                nativeIndicatorLaunchSeen=a and a.indicatorLaunchAt~=nil,
                nativeIndicatorCueSeconds=a and a.indicatorLaunchSeconds,
                stockStunIndicatorSeconds=3,
                nativeBoostReadinessSeconds=a and a.target,
                nativeIndicatorLaunchMatched=a and a.indicatorLaunchMatched==true,
                nativeIndicatorVisualSamples=a and a.indicatorGradientSamples or 0,
                nativeIndicatorPreAck=a and a.indicatorLaunchPreAck==true,
                ageFromRequest=a and a.requestAt and now-a.requestAt or nil,
                ageFromAck=a and a.ackAt and now-a.ackAt or nil,
                currentBurstSeconds=state and state.burstSeconds,nativeChargeAge=state and state.chargeAge,
                nativeRushAge=state and state.rushAge,gateClockMatched=state and state.gateClockMatched or false,
                currentReadySeconds=state and state.readySeconds,constraintAttached=state and state.constraintAttached,
                currentReadbackVerified=a and a.burstPatchWasReady==true or false,
                rampTarget=a and a.rampTarget,
                observedNativeRampSeconds=state and state.rampSeconds,
                boostPressedAfterFastRamp=state and a and state.rushAge>=a.rampTarget or false,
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
        else
            -- A factory visited before ACK was not eligible to bind this
            -- attempt's tracks/gate. Recheck cached native functions first,
            -- without taking another heap snapshot or finishing 60k entries.
            local priority={}
            local added={}
            for fn,owner in pairs(self.knownFactories) do
                if owner==character then priority[#priority+1]=fn added[fn]=true end
                if #priority>=64 then break end
            end
            for fn in pairs(self.knownNative) do
                if not added[fn] then priority[#priority+1]=fn end
                if #priority>=128 then break end
            end
            -- The queue is popped from its end: exact factories first.
            local ordered={}
            for index=#priority,1,-1 do ordered[#ordered+1]=priority[index] end
            priority=ordered
            self.scanPriority,self.scanPriorityIndex=priority,#priority
            a.cachedFunctionsPrioritized=#priority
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
        local state=self:readNativeTiming(a,now)
        a.stopReadback=state
        a.stopOrigin=a.localChargedExpiryAt and a.localChargedExpiryAt<=now
            and "observed-local-expiry-before-inbound" or "inbound-without-observed-local-expiry"
        local candidate=reason=="killerstun" and validNumber(elapsed) and elapsed>=0 and elapsed<3
        -- This latch is synchronous and permanent for this accepted attempt.
        -- No constraint discovery, coast or delayed callback can reopen it.
        a.ended,a.endAt,a.endReason,a.serverStopped=true,now,reason,true
        self:restoreStartupTracks(a,"server-"..reason)
        if reason=="wall" then
            self.wallStopCount=(self.wallStopCount or 0)+1
            a.nextWallSample=now+.2
            a.wallSamples=0
            hub:record("shield.wall-stop",{attempt=a.id,
                nativeWallContactCount=a.wallContactCount or 0,
                fromRequest=elapsed,
                nativeConstraintMatched=state and state.constraintAttached or false,
                physicalSpeedAtStop=state and state.physicalSpeed,
                outcome="server-stop-wall-received-not-a-measured-self-stun"},true)
        end
        self:restoreStopObserver(a)
        self.lastStopReason=reason
        self.stoppedRushes+=1
        if reason=="killerstun" then self.serverStunCount+=1 end
        if hub.shieldSteer and hub.shieldSteer.onServerStop then
            hub.shieldSteer:onServerStop(a,reason,now)
        end
        self:captureContact(a,"server-stop",now,true)
        hub:record("shield.ramp-outcome",{
            attempt=a.id,configuredRamp=a.rampTarget,
            lastNativeRampReadback=state and state.rampSeconds or a.lastRampReadback,
            samples=a.rampSamples or 0,physicalPeak=a.rampPhysicalPeak,
            firstPhysical17Age=a.firstPhysical17Age,
            networkPingSeconds=a.requestNetworkPing,
            sampledPathGaps=a.rampPathGaps or 0,
            sampledNetDisplacement=a.rampNetDisplacement,
            startupTracksLocated=a.nativeStartupTracks~=nil,
            startupTrackSpeedEdits=a.startupTrackEditCount or 0,
            startupProgressSamples=a.startupProgressSamples or 0,
            observedPathDistance=a.rampTravelObserved or 0,
            nativeRushAge=state and state.rushAge,
            requestedCharge=a.burstRequestedAt~=nil,
            chargeAtRushAge=a.burstAtChargeReadback and a.burstAtChargeReadback.rushAge,
            actualEarlyBoostSamples=a.boostSamples or 0,
            serverStopReason=reason,serverStunReceipt=reason=="killerstun",
            note="native physics/readback and exact stop; server movement acceptance unproven"},true)
        if reason=="wall" and a.lastContact and a.lastContact.geometryAvailable
            and (state and state.rushAge and state.rushAge<3
                 or elapsed and elapsed<3) then
            hub:record("shield.early-contact-stop-classification",{
                attempt=a.id,serverReason="wall",
                nativeRushAge=state and state.rushAge,
                sinceRequest=elapsed,
                nativeChargeSeen=a.burstRequestedAt~=nil,
                killerGeometryObserved=a.lastContact.killerContact,
                wallGeometryObserved=a.lastContact.wallContact,
                killerDistance=a.lastContact.distance,
                carrierNearby=a.lastContact.carrying,
                note="client-local overlap does not prove a killer hit or stun"},true)
        end
        if reason=="charged" and a.burstRequestedAt then
            self.burstFinishedAge=now-a.burstRequestedAt
            self.lastBurstAttempt=a.id
            self.lastBurstPatchReady=a.burstPatchWasReady==true
            if self.lastBurstPatchReady and (a.activeBurstObservedSeconds or 0)>=3.8 then
                self.extendedBurstCandidates+=1
            end
            hub:record("shield.burst-stop-feedback",{attempt=a.id,sinceNativeCharge=self.burstFinishedAge,
                requestedDuration=a.burstTarget,sequenceMatched=true,
                localBurstTimerPatched=a.burstPatched==true,
                burstPatchBeforeNativeCharge=a.burstPatchWasReady==true,
                evidence=M.burstEvidence(self.burstFinishedAge,a.activeBurstObservedSeconds,a.localChargedExpiryAge,
                    a.localExpiryReadback and a.localExpiryReadback.burstSeconds),
                stopOrigin=a.stopOrigin,localChargedExpiryObserved=a.localChargedExpiryAt~=nil,
                localChargedExpiryAge=a.localChargedExpiryAge,activeBurstObservedSeconds=a.activeBurstObservedSeconds,
                activeBurstSamplesPast3=a.activeBurstSamplesPast3 or 0,
                nativeActiveAtReceipt=state and state.active,
                constraintAttachedAtReceipt=state and state.constraintAttached,
                currentBurstSeconds=state and state.burstSeconds,
                wallContactCount=a.wallContactCount or 0,
                note="Inbound receipt interval is not an independent server timer or active-speed duration"},true)
        end
        if candidate then self.serverEarlyReceipt=true end
        -- A real, matched early killerstun is the only acceptable candidate
        -- for evidence of an earlier server window. A successful local
        -- upvalue write *alone* never qualifies, and a late patch cannot
        -- explain an early stun.
        local timelyReady=candidate and a.readyEnabled and a.target<3
            and state~=nil and state.gateClockMatched and state.readySeconds==a.target
            and a.readyPatchAt~=nil and a.readyPatchAt<=now
            and a.readyPatchAt-state.rushStartedAt<=a.target
        local evidence=M.readinessEvidence(reason=="killerstun" and elapsed or nil,a.target,timelyReady)
        if evidence.underThree then self.underThreeStunReceipts+=1 end
        if evidence.withinSelectedWindow then
            local key=tostring(a.target)
            self.targetReceipts[key]=(self.targetReceipts[key] or 0)+1
        end
        local _,selected=settings()
        self.eligibleEarlyStunReceipts=self.targetReceipts[tostring(selected)] or 0
        self.lastTimingOutcome={
            attempt=a.id,earlyMatchedStun=candidate==true,
            patchedBeforeTarget=timelyReady==true,
            evidenceCount=self.eligibleEarlyStunReceipts,
            selectedWindowObserved=evidence.withinSelectedWindow,
            underThreeObserved=evidence.underThree,classification=evidence.classification,
            selectedSeconds=a.target,receiptAllowance=evidence.receiptAllowance,
            sinceNativeRush=state and state.rushAge,sinceOutgoingRush=elapsed,stopReason=reason,
            stopOrigin=a.stopOrigin,
            serverTimerProven=false
        }
        hub:record("shield.early-stun-evidence",self.lastTimingOutcome,true)
        self.lastAge=elapsed or (now-a.ackAt)
        self.last=reason=="killerstun" and "Server killerstun received; rescue is separate"
            or ("Server stop: "..reason)
        hub:record("shield.native-indicator-outcome",{
            attempt=a.id,selectedSeconds=a.target,
            indicatorNativeFunctionLocated=a.indicatorOriginal~=nil,
            indicatorLaunched=a.indicatorLaunchAt~=nil,
            indicatorCueSeconds=a.indicatorLaunchSeconds,
            stockStunIndicatorSeconds=3,boostInputTargetSeconds=a.target,
            indicatorLaunchMatched=a.indicatorLaunchMatched==true,
            indicatorVisualSamples=a.indicatorSamples or 0,
            nativeUIGradientFound=(a.indicatorGradientSamples or 0)>0,
            indicatorGradientSamples=a.indicatorGradientSamples or 0,
            nativeChargeRequested=a.burstRequestedAt~=nil,
            nativeGateReadbackSeconds=state and state.readySeconds,
            nativeGateClockMatched=state and state.gateClockMatched or false,
            nativeRushElapsed=state and state.rushAge,
            nativeChargeElapsed=state and state.chargeAge,
            chargedPhaseElapsed=a.burstRequestedAt and now-a.burstRequestedAt or nil,
            indicatorLaunchPreAck=a.indicatorLaunchPreAck==true,
            sinceOutboundRequest=elapsed,serverStopReason=reason,
            serverStunReceipt=reason=="killerstun",
            selectedWindowReceipt=evidence.withinSelectedWindow,
            stopOrigin=a.stopOrigin,
            note="local UI duration is distinct from actual server stun eligibility"},true)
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

    function o:applyNativeRules(fn,ups,slots,character,now,enabled,selected,motion,a,fastRamp,rampTarget)
        local d=debug
        for _,rule in ipairs(slots) do
            local requested=readyKind(rule.kind) and selected or rampKind(rule.kind) and rampTarget or 4
            local shouldPatch=readyKind(rule.kind) and enabled and selected<3
                or rampKind(rule.kind) and fastRamp and rampTarget<4
                or burstKind(rule.kind) and motion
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
                            valueChanged=current~=requested,alreadyDesired=current==requested,
                            source="v11007 exact layout + current native identities"},true)
                    end
                    if M.canApply(a,character,now) and a.sequence~=nil then
                        if rule.kind=="burst" then
                            a.burstPatched=true
                            a.burstPatchAt=a.burstPatchAt or now
                        elseif rule.kind=="guard" then
                            a.readyPatched=true
                            a.readyPatchAt=a.readyPatchAt or now
                        elseif rampKind(rule.kind) then
                            a.rampPatched=true
                            a.rampPatchAt=a.rampPatchAt or now
                        end
                    end
                else self.introspectionError="Native timer write failed readback" end
            end
        end
    end
    -- Native RiotShieldClient's exact linked factory invokes its UIGradient
    -- indicator function as soon as a rush starts. Updating only a captured
    -- duration after that invocation cannot reschedule its existing tween.
    -- This attempt-owned wrapper adjusts the ORIGINAL native cue's duration
    -- immediately BEFORE that native function constructs its indicator.
    -- It never creates GUI objects, sends remotes or fabricates stun receipts.
    function o:prepareIndicatorFactory(factory,original,character)
        local existing=self.indicatorFactories[factory]
        if existing then return existing.original==original end
        local d=debug
        if not d or type(d.setupvalue)~="function" or type(d.getupvalue)~="function"
            or type(original)~="function" then return false end
        local owner={factory=factory,original=original,character=character}
        owner.wrapper=function(...)
            local now=os.clock()
            local on,selected,motion,fastRamp,rampTarget=effectiveSettings()
            -- The native indicator typically launches just BEFORE
            -- RushResult (~80-100ms in the rc40 live capture). An acknowledged
            -- rush is therefore not a valid prerequisite for correlating
            -- this callback. Prefer an active current request; if an old rush
            -- is still active, never borrow its indicator for a new pending
            -- request. The actual native call remains untouched.
            local a=self.rush
            if not a or a.ended then a=self.pending end
            local trusted=self.profileVerified and not self.disposed
                and self.indicatorFactories[factory]==owner
                and owner.character==hub.player.Character
            -- Observe the exact original UIGradient callback, never write its
            -- duration. A green 3-second native indicator must stay truthful.
            local readback
            local read,value=pcall(d.getupvalue,original,5)
            if read and validNumber(value) then readback=value end
            local synchronized=trusted and readback==3
            self.nativeIndicatorInvocations+=1
            if trusted and not synchronized then self.nativeIndicatorLaunchMismatches+=1 end
            local attemptOwned=a and a.character==character and not a.ended
                and a.sequence~=nil and validNumber(a.requestAt)
                and now>=a.requestAt and now-a.requestAt<=2.5
            if attemptOwned then
                a.indicatorLaunchAt=now
                a.indicatorOriginal=original
                a.indicatorLaunchSeconds=readback
                a.indicatorLaunchMatched=synchronized==true
                a.indicatorLaunchPreAck=a.ackAt==nil
                a.indicatorLaunchSource="exact-native-linked-factory"
            end
            hub:record("shield.native-indicator-launched",{
                attempt=attemptOwned and a.id or nil,
                beforeServerAck=attemptOwned and a.indicatorLaunchPreAck or nil,
                attemptOwned=attemptOwned==true,
                boostInputSeconds=on and selected or 3,stockStunIndicatorSeconds=3,
                nativeCueSeconds=readback,matched=synchronized==true,
                factoryOwned=self.indicatorFactories[factory]==owner,
                source="exact-native-RiotShieldClient-UIGradient",
                note="client native UI tween duration, not server stun eligibility"},true)
            return original(...)
        end
        local wrote=pcall(d.setupvalue,factory,9,owner.wrapper)
        local read,current=pcall(d.getupvalue,factory,9)
        if not wrote or not read or current~=owner.wrapper then
            -- Best-effort restore if the slot remains ours. Never clobber a
            -- replacement callback introduced by the game.
            if read and current==owner.wrapper then pcall(d.setupvalue,factory,9,original) end
            return false
        end
        self.indicatorFactories[factory]=owner
        self.nativeIndicatorPrepared+=1
        hub:record("shield.native-indicator-factory-prepared",{
            sequenceKnown=self.rush and self.rush.sequence~=nil or false,
            source="verified-native-factory-slot-9",initialDuration=3},false)
        return true
    end
    -- Passive, bounded inspection of the native UIGradient captured by its
    -- OWN indicator function. Avoid unrelated PlayerGui scans or arbitrary
    -- gradients: only objects reachable from exact native cue upvalues count.
    local function indicatorVisualSnapshot(original)
        local d=debug
        if not original or not d or type(d.getupvalues)~="function" then
            return nil,"native-cue-not-known" end
        local ok,ups=pcall(d.getupvalues,original)
        if not ok or type(ups)~="table" then return nil,"cue-upvalues-unavailable" end
        local checked=0
        local function visit(value)
            if checked>=48 or typeof(value)~="Instance" then return nil end
            checked+=1
            if value:IsA("UIGradient") then
                local parent=value.Parent
                local visible=nil
                if parent and parent:IsA("GuiObject") then visible=parent.Visible end
                local offset=value.Offset
                return {offsetX=offset.X,offsetY=offset.Y,
                    enabled=value.Enabled,parentClass=parent and parent.ClassName,
                    parentVisible=visible}
            end
            if not value:IsA("GuiObject") and not value:IsA("BillboardGui")
                and not value:IsA("ScreenGui") then return nil end
            local all=value:GetDescendants()
            for i=1,math.min(#all,24) do
                local candidate=visit(all[i])
                if candidate then return candidate end
            end
            return nil
        end
        for index=1,3 do
            local value=ups[index]
            local found=visit(value)
            if found then return found,"exact-native-cue-upvalue" end
            if type(value)=="table" then
                local n=0
                for _,child in pairs(value) do
                    n+=1 if n>8 then break end
                    local sub=visit(child)
                    if sub then return sub,"exact-native-cue-table" end
                end
            end
        end
        return nil,"native-indicator-gradient-not-exposed"
    end
    function o:observeNativeIndicator(now)
        local a=self.rush
        if not M.canApply(a,hub.player.Character,now) or not a.readyEnabled
            or a.target>=3 or a.burstRequestedAt
            or (a.indicatorSamples or 0)>=22 then return end
        local state=self:readNativeTiming(a,now)
        local age=state and state.rushAge
            or a.ackAt and now-a.ackAt or 0
        if age>4.15 or now<(a.nextIndicatorSample or 0) then return end
        a.nextIndicatorSample=now+.16
        a.indicatorSamples=(a.indicatorSamples or 0)+1
        self.nativeIndicatorSamples+=1
        local visual,source=indicatorVisualSnapshot(a.indicatorOriginal)
        if visual then
            self.nativeIndicatorGradientSamples+=1
            a.indicatorGradientSamples=(a.indicatorGradientSamples or 0)+1
        end
        local gateSeconds=state and state.readySeconds or nil
        local matchingGate=state and state.gateClockMatched and gateSeconds==a.target or false
        local launched=a.indicatorLaunchAt~=nil
        local nativeCueMatched=a.indicatorLaunchMatched==true
        local reached=age>=3
        if reached and not a.indicatorTargetLogged then
            a.indicatorTargetLogged=true
            hub:record("shield.native-indicator-selected-boundary",{
                attempt=a.id,age=age,target=3,boostInputTarget=a.target,
                actualNativeCueLaunch=launched,
                nativeCueMatched=nativeCueMatched,
                nativeGateMatched=matchingGate,
                visualObservable=visual~=nil,source=source,
                note="selected client boundary; NOT a server killer-stun receipt"},true)
        end
        hub:record("shield.native-indicator-visual-sample",{
            attempt=a.id,age=age,target=3,boostInputTarget=a.target,
            exactFactoryReady=self.nativeIndicatorPrepared>0,
            launchSeen=launched,launchDuration=a.indicatorLaunchSeconds,
            launchMatched=nativeCueMatched,
            gateReadySeconds=gateSeconds,gateClockMatched=matchingGate,
            nativeGui=visual,source=source,
            note="passive gradient readback; pixel drawing and server stun unverified"},false)
    end
    -- A heap snapshot is requested on controller/setting changes and acceptance,
    -- never at 1Hz for the entire round. Inspection is sliced into small budgets.
    -- Timer slots must match the disassembled layout and live native identities.
    function o:patchNativeClosures(now)
        local enabled,selected,motion,fastRamp,rampTarget=effectiveSettings()
        local character=hub.player.Character
        local root=character and character:FindFirstChild("HumanoidRootPart")
        local r=shieldRemotes()
        local d=debug
        local settingKey=tostring(enabled)..":"..tostring(selected)..":"..tostring(motion)
            ..":"..tostring(fastRamp)..":"..tostring(rampTarget)
        if self.scanCharacter~=character or self.scanSettings~=settingKey then
            self.scanCharacter,self.scanSettings=character,settingKey
            self.scanHeap,self.scanIndex=nil,0
            self.scanPriority,self.scanPriorityIndex=nil,0
            self.scanRequested,self.nextGc=true,now
        end
        -- Restore the exact original native indicator callback on a changed
        -- character or disabled early timing, even if shield motion remains
        -- enabled. This prevents stale visual-timing ownership.
        if not enabled or selected>=3 or not self.profileVerified then
            for factory,owned in pairs(self.indicatorFactories) do
                local ok,current=pcall(d.getupvalue,factory,9)
                if ok and current==owned.wrapper then
                    pcall(d.setupvalue,factory,9,owned.original)
                end
                self.indicatorFactories[factory]=nil
            end
        else
            for factory,owned in pairs(self.indicatorFactories) do
                if owned.character~=character then
                    local ok,current=pcall(d.getupvalue,factory,9)
                    if ok and current==owned.wrapper then
                        pcall(d.setupvalue,factory,9,owned.original)
                    end
                    self.indicatorFactories[factory]=nil
                end
            end
        end
        -- Restore only values this instance still owns, even while disabled.
        for fn,entries in pairs(self.nativePatches) do
            for index,entry in pairs(entries) do
                local keep=self.profileVerified and entry.character==character and
                    (readyKind(entry.kind) and enabled and selected<3
                        or rampKind(entry.kind) and fastRamp and rampTarget<4
                        or burstKind(entry.kind) and motion)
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
            or eligible and fastRamp and rampTarget<4 and not a.rampPatched
            or eligible and not a.nativeController
            or eligible and fastRamp and not a.nativeStartupTracks
                and now-a.ackAt<rampTarget+.25)
        self.nextSlice=now+(urgent and .014 or .032)
        if urgent then self.urgentSlices+=1 end
        local refs={character=character,root=root,constraint=a and a.constraint,
            humanoid=character:FindFirstChildOfClass("Humanoid"),
            charge=r:FindFirstChild("Charge"),wallContact=r:FindFirstChild("WallContact"),tween=tween,
            run=S.Run,hitbox=self.hitbox,player=hub.player,
            rushStartedAt=eligible and a.nativeRushStartedAt or nil,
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
                            or M.selectNativeCaptures(constants,source,ups,refs)
                        if slots then
                            self.scanCandidates+=1
                            if eligible and M.selectNativeHeading(constants,source,ups,refs) then
                                if not a.nativeController or a.nativeController.fn~=fn then
                                    self:restoreStopObserver(a)
                                    a.nativeController={fn=fn,character=character,root=root,
                                        constraint=refs.constraint,sequence=a.sequence,humanoid=refs.humanoid}
                                    -- A guard visited before this renderer must be
                                    -- revisited with the actual native start clock.
                                    self.scanRequested,self.nextGc=true,now
                                    self.nativeHeadingBindings+=1
                                    hub:record("shield.native-heading-bound",{attempt=a.id,
                                        slot=17,source="native-facing-velocity-and-collision-heading",
                                        timersEnabled=enabled or motion or fastRamp},false)
                                end
                                if validNumber(ups[7]) then
                                    a.nativeRushStartedAt=ups[7]
                                    refs.rushStartedAt=ups[7]
                                end
                            end
                            if eligible and slots[1].kind=="guard" then
                                a.nativeGate={fn=fn,character=character,sequence=a.sequence,remote=refs.charge}
                            end
                            if slots[1].kind=="ramp" and type(ups[3])=="function"
                                and M.canApply(a,character,now) then
                                -- The active renderer directly captures its own
                                -- stop function. Do not choose a stale same-character
                                -- controller merely because its name matches.
                                local stopFn=ups[3]
                                if a.stopObserver and stopFn==a.stopObserver.wrapper then
                                    stopFn=a.stopObserver.original
                                end
                                local si,infoStop=pcall(d.getinfo,stopFn)
                                local sc,constantsStop=pcall(d.getconstants,stopFn)
                                local su,upvaluesStop=pcall(d.getupvalues,stopFn)
                                local sourceStop=si and type(infoStop)=="table"
                                    and tostring(infoStop.source or infoStop.short_src or "") or ""
                                if sc and su and M.selectNativeStop(constantsStop,sourceStop,upvaluesStop,refs) then
                                    a.nativeStop={fn=stopFn,character=character,root=root}
                                    self.nativeStop=a.nativeStop
                                    self:bindStopObserver(a,fn,stopFn)
                                end
                            end
                            self:applyNativeRules(fn,ups,slots,character,now,enabled,selected,motion,a,fastRamp,rampTarget)
                            if slots[1].kind=="factory-ramp" then
                                self.knownFactories[fn]=character
                                -- Follow only the exact native factory's own children;
                                -- a same-character stale animation closure is not enough.
                                local startFn,resumeFn=ups[16],ups[29]
                                local sr,startUps=pcall(d.getupvalues,startFn)
                                local rr,resumeUps=pcall(d.getupvalues,resumeFn)
                                if sr and rr and type(startUps)=="table" and type(resumeUps)=="table"
                                    and type(startUps[7])=="function" and startUps[7]==resumeUps[14] then
                                    local verifiedStart,verifiedResume=false,false
                                    for _,linked in ipairs({{startFn,"start-anims",startUps},{resumeFn,"resume-anims",resumeUps},
                                        {ups[9],"indicator"}}) do
                                        local li,infoChild=pcall(d.getinfo,linked[1])
                                        local lc,constantsChild=pcall(d.getconstants,linked[1])
                                        local lu,childUps=true,linked[3]
                                        if not childUps then lu,childUps=pcall(d.getupvalues,linked[1]) end
                                        local childSource=li and type(infoChild)=="table"
                                            and tostring(infoChild.source or infoChild.short_src or "") or ""
                                        if lc and lu and type(childUps)=="table" then
                                            local childRefs={character=character,root=root,tween=tween,
                                                linkedKind=linked[2],tracks=ups[36],specs=ups[37],player=hub.player,
                                                fov=ups[13],onStunReady=startUps[7],rushStartedAt=ups[2]}
                                            local childSlots=linked[2]=="indicator"
                                                and M.selectNativeSlots(constantsChild,childSource,childUps,childRefs)
                                                or M.selectNativeCaptures(constantsChild,childSource,childUps,childRefs)
                                            if childSlots then
                                                if linked[2]=="start-anims" then verifiedStart=true end
                                                if linked[2]=="resume-anims" then verifiedResume=true end
                                                self:applyNativeRules(linked[1],childUps,childSlots,character,now,enabled,selected,motion,a,fastRamp,rampTarget)
                                                if linked[2]=="indicator" and childSlots[1].kind=="cue" then
                                                    if eligible and a and a.character==character
                                                        and not a.indicatorOriginal then
                                                        -- An already-launched first rush cannot be
                                                        -- retimed retroactively. Retain its exact
                                                        -- native callback for post-match diagnosis.
                                                        a.indicatorOriginal=linked[1]
                                                        a.indicatorDiscoveredAfterLaunch=true
                                                    end
                                                    if enabled and selected<3 then
                                                        self:prepareIndicatorFactory(fn,linked[1],character)
                                                    end
                                                end
                                            end
                                        end
                                    end
                                    if eligible and a and a.fastRamp and verifiedStart and verifiedResume
                                        and startUps[2]==ups[36] and resumeUps[2]==ups[36]
                                        and a.nativeStartupTracks~=ups[36] then
                                        a.nativeStartupTracks=ups[36]
                                        hub:record("shield.native-startup-tracks-bound",{
                                            attempt=a.id,sinceAck=now-a.ackAt,
                                            exactFactoryAndBothChildren=true,
                                            cachedFunctionsPrioritized=a.cachedFunctionsPrioritized or 0},false)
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
                if entry.character==character then counts[entry.kind]=(counts[entry.kind] or 0)+1 end
            end
        end
        self.liveGuardCount,self.liveCueCount,self.liveRampCount,self.liveBurstCount=counts.guard,counts.cue,counts.ramp,counts.burst
        self.capturePatchCounts=counts
        if (self.scanPriorityIndex<=0 and self.scanIndex<=0) or self.scanChecked>=60500 then
            self.scanHeap,self.scanIndex=nil,0
            self.scanPriority,self.scanPriorityIndex=nil,0
            hub:record("shield.native-timing-scan",{guard=counts.guard,cue=counts.cue,ramp=counts.ramp,
                burst=counts.burst,candidates=self.scanCandidates,scanned=self.scanChecked,
                maxSliceSeconds=self.scanMaxSeconds,constantWrites=0},false)
        end
    end
    -- Two-phase, attempt-owned cleanup. First offer the exact native stop
    -- closure .25s normally (.18s after an accepted wall stop). If the
    -- exact old controller remains .65s normally (.50s for a wall), remove
    -- only that stale local constraint. Preserve native stun/slow locks.
    function o:cleanupStopped(now)
        local a=self.rush
        local wallGrace=a and a.endReason=="wall"
        local nativeGrace=wallGrace and .18 or .25
        if not a or not a.ended or not a.serverStopped or not a.ackAt or not a.endAt
            or a.character~=hub.player.Character or now-a.endAt<nativeGrace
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
        local staleGrace=wallGrace and .50 or .65
        if a.staleCleanupChecked or now-a.endAt<staleGrace or not originalStillPresent() then return end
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
        if a and a.ended and a.serverStopped and a.endReason=="wall"
            and a.character==hub.player.Character and a.endAt
            and now>=(a.nextWallSample or math.huge)
            and (a.wallSamples or 0)<7 and now-a.endAt<=2 then
            a.wallSamples=(a.wallSamples or 0)+1
            a.nextWallSample=now+.23
            local root=a.character:FindFirstChild("HumanoidRootPart")
            local hum=a.character:FindFirstChildOfClass("Humanoid")
            local actions=a.character:FindFirstChild("CheckInterractable")
            local controller=hub.assist and hub.assist.controller
            local physical=root and root.AssemblyLinearVelocity
            hub:record("shield.wall-recovery-sample",{
                attempt=a.id,afterStop=now-a.endAt,
                nativeConstraintAttached=root and root:FindFirstChild("RushVelocity")~=nil,
                physicalSpeed=physical and
                    Vector3.new(physical.X,0,physical.Z).Magnitude or nil,
                walkSpeed=hum and hum.WalkSpeed or nil,
                moving=hum and hum.MoveDirection.Magnitude>.35 or false,
                rootAnchored=root and root.Anchored or false,
                hitAnimation=controller and controller.isHitAnimating or false,
                movementLocked=controller and controller.cantupdatespeed or false,
                actionBusy=actions and (actions:GetAttribute("isDroppingPallet")
                    or actions:GetAttribute("isVaulting")) or false,
                explicitSlow=a.character:GetAttribute("Slow") or
                    a.character:GetAttribute("Slowserver"),
                note="passive-post-wall-observation-no-server-stun-timer-inference"},false)
        end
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
            self:restoreStopObserver(a)
            self:restoreStartupTracks(a,"character-changed")
            a.ended,a.endAt,a.endReason=true,now,"character-changed"
            if hub.shieldSteer and hub.shieldSteer.onServerStop then
                hub.shieldSteer:onServerStop(a,"character-changed",now)
            end
            self.rush,self.pending=nil,nil
        elseif a and not a.ended and (not hub:roundActive() or (a.ackAt and now-a.ackAt>37)
            or (not a.ackAt and a.requestAt and now-a.requestAt>2)) then
            self:restoreStopObserver(a)
            self:restoreStartupTracks(a,"observation-ended")
            a.ended,a.endAt,a.endReason=true,now,hub:roundActive() and "observation-timeout" or "round-ended"
            if hub.shieldSteer and hub.shieldSteer.onServerStop then
                hub.shieldSteer:onServerStop(a,a.endReason,now)
            end
        end
        if now>=self.next then
            self.next=now+.1
            if self.startPreparation and self.startPreparation.restorePending then self:restoreStartPreparation() end
            for attempt in pairs(self.stopObservers) do
                local entry=attempt.stopObserver
                if entry and (entry.restorePending or attempt.ended or attempt.character~=hub.player.Character) then
                    self:restoreStopObserver(attempt)
                end
            end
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
            self:observeNativeIndicator(now)
            self:observeStartupTracks(now)
            if M.canApply(self.rush,hub.player.Character,now) then
                self:captureContact(self.rush,"near-contact",now,false)
            end
        end
        self:patchNativeClosures(now)
        self:observeNativeTiming(now)
    end
    -- The native indicator follows its captured local input gate. Never run a
    -- competing gradient writer or turn receipt evidence into a visual promise.
    function o:draw(_now) end
    function o:status()
        local enabled,seconds=settings()
        local a=self.rush
        local now=os.clock()
        local age=M.referenceAge(a,now)
        local state=M.canApply(a,hub.player.Character,now) and self:readNativeTiming(a,now) or nil
        -- A prior attempt's receipt cannot be paired with the current stop reason.
        local receiptAge=a and a.id==self.lastBurstAttempt and self.burstFinishedAge or nil
        local selectedReceipts=self.targetReceipts[tostring(seconds)] or 0
        local phase=not a and "idle" or a.ended and "stopped" or not a.ackAt and "awaiting-acceptance"
            or not state and "unverified" or not state.active and "local-ended"
            or state.paused and "paused" or state.chargeAge~=nil and "charged"
            or state.readySeconds~=nil and state.rushAge>=state.readySeconds and "ready" or "rushing"
        local burstAge=a and a.burstRequestedAt and not a.ended
            and math.max(0,now-a.burstRequestedAt) or nil
        return {enabled=enabled,selectedSeconds=seconds,stage=self.stage,
            clientModulePatched=self.configPatched,
            activeNativeGatePatched=state~=nil and state.gateClockMatched and state.readySeconds==a.target,
            timingPhase=phase,observedNativeRushAge=state and state.active and state.rushAge or nil,
            observedNativeChargeAge=state and state.active and state.chargeAge or nil,
            currentNativeReadySeconds=state and state.readySeconds or nil,
            currentNativeBurstSeconds=state and state.burstSeconds or nil,
            nativeTimingReadAt=state and state.at or nil,nativeGateClockMatched=state and state.gateClockMatched or false,
            nativeConstraintAttached=state and state.constraintAttached or false,
            nativeReadinessCue=self.liveCueCount>0 and "local-gate-timing" or "native-or-unverified",
            currentCapturePatchCounts=self.capturePatchCounts,
            startPreparationInstalled=self.startPreparation~=nil
                and self.startPreparation.module.start==self.startPreparation.wrapper,
            startPreparations=self.startPreparations,
            localChargedExpiryObserved=a~=nil and a.localChargedExpiryAt~=nil,
            localChargedExpiryAge=a and a.localChargedExpiryAge or nil,
            stopOrigin=a and a.stopOrigin or nil,
            activeBurstObservedSeconds=a and a.activeBurstObservedSeconds or nil,
            activeBurstSamplesPast3=a and a.activeBurstSamplesPast3 or 0,
            selectedTargetStunReceipts=selectedReceipts,underThreeStunReceipts=self.underThreeStunReceipts,
            nativeProfileVerified=self.profileVerified,
            nativeHeadingBindings=self.nativeHeadingBindings,nativeHeadingWrites=self.nativeHeadingWrites,
            nativeHeadingFailures=self.nativeHeadingFailures,
            activeNativeHeadingBound=a~=nil and not a.ended and a.nativeController~=nil,
            nativeCuePatches=self.liveCueCount,
            nativeIndicatorFactoriesPrepared=self.nativeIndicatorPrepared,
            nativeIndicatorLaunches=self.nativeIndicatorInvocations,
            nativeIndicatorLaunchMismatches=self.nativeIndicatorLaunchMismatches,
            nativeIndicatorSamples=self.nativeIndicatorSamples,
            nativeIndicatorGradientSamples=self.nativeIndicatorGradientSamples,
            activeIndicatorLaunchMatched=a and a.indicatorLaunchMatched==true or false,
            activeIndicatorLaunchSeconds=a and a.indicatorLaunchSeconds or nil,
            activeIndicatorDiscoveredLate=a and a.indicatorDiscoveredAfterLaunch==true or false,
            activeIndicatorGradientSamples=a and a.indicatorGradientSamples or 0,
            motionConfigured=motionEnabled(),motionModulePatched=self.motionTablePatched,
            fastRampConfigured=rampEnabled(),rampModulePatched=self.rampTablePatched,
            normalRampTarget=a and not a.ended and a.rampTarget
                or rampEnabled() and rampSeconds() or 4,
            observedNativeRampSeconds=state and state.rampSeconds,
            observedPhysicalSpeed=state and state.physicalSpeed,
            rampObservedSamples=a and a.rampSamples or 0,
            rampPhysicalPeak=a and a.rampPhysicalPeak or nil,
            boostPhysicalSamples=a and a.boostSamples or 0,
            stockStunIndicatorSeconds=3,
            nativeBoostTargetSeconds=a and a.target or 3,
            boostLinkedToRamp=a and a.boostLinkedToRamp or false,
            startupAnimationSpeedUpApplied=a and (a.startupTrackEditCount or 0)>0 or false,
            burstDurationTarget=motionEnabled() and 4 or 3,
            requestedBurstSeconds=motionEnabled() and 4 or 3,requestedReadySeconds=seconds,
            nativeStunReferenceSeconds=3,stunReferenceAge=age,
            eligibleEarlyStunReceipts=selectedReceipts,
            nativeEarlyGradientEnabled=false,
            extendedBurstCandidates=self.extendedBurstCandidates,
            lastBurstPatchReady=receiptAge~=nil and self.lastBurstPatchReady or false,
            lastTimingOutcome=self.lastTimingOutcome,
            stunReferenceProgress=age and math.clamp(age/3,0,1) or nil,
            stunReferenceReached=age~=nil and age>=3 or false,
            activeBurstAge=burstAge,
            lastBurstPatchBeforeCharge=a and a.burstPatchWasReady==true or nil,
            lastReadyPatchWithinTarget=a and a.readyPatched and a.readyPatchAt
                and a.requestAt and a.readyPatchAt-a.requestAt<=a.target or false,
            nativeBurstPatched=if a and not a.ended then a.burstPatched==true else self.liveBurstCount>0,
            nativeReadyPatched=if a and not a.ended then a.readyPatched==true else self.liveGuardCount>0,
            observedBurstSeconds=receiptAge,
            burstServerObservedSeconds=receiptAge, -- legacy name: client receipt interval, not server clock
            burstReceiptAttempt=receiptAge~=nil and self.lastBurstAttempt or nil,
            burstEvidence=M.burstEvidence(receiptAge,a and a.activeBurstObservedSeconds,
                a and a.localChargedExpiryAge,a and a.localExpiryReadback and a.localExpiryReadback.burstSeconds),
            burstVerifiedByServer=false,
            readyPatchElapsedFromAck=a and a.readyPatchAt and a.ackAt and a.readyPatchAt-a.ackAt or nil,
            burstPatchElapsedFromAck=a and a.burstPatchAt and a.ackAt and a.burstPatchAt-a.ackAt or nil,
            lastStopReason=self.lastStopReason,
            lifecycleState=not a and "idle" or a.ended and "stopped" or a.ackAt and "accepted" or "requested",
            acceptedRushes=self.acceptedRushes,stoppedRushes=self.stoppedRushes,staleSignals=self.staleSignals,
            nativeCleanupCalls=self.nativeCleanupCalls,staleVelocityRemoved=self.staleVelocityRemoved,
             staleVelocityRemovalFailures=self.staleVelocityRemovalFailures,
             serverStunCount=self.serverStunCount,wallStopCount=self.wallStopCount or 0,
            earlyCarryDropsObserved=self.earlyCarryDropsObserved,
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
            lastBurstFeedbackAge=receiptAge,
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
        o.disposed=true
        if o.rush and not o.rush.ended then o.rush.ended=true o.rush.endReason="unload" end
        o.scanHeap,o.scanPriority=nil,nil
        o:restore()
    end)
    return o
end
return M

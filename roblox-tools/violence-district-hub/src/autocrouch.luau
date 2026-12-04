-- VD rc47 - Abysswalker-only Dark Severance crouch with shared input ownership.
-- Research provenance: validated VD v11007 client capture observed animation
-- 100014992013740 -> SlashHitAt ~0.79s later and SlashPalletBreakAt ~0.78s.
-- This code does not change Roblox hitboxes, player attributes, or server logic.
local M={}
M.version="1.2.1-rc47"
local ANIM_ID="100014992013740"
local ARM_PHASE=.24       -- Before recorded 0.78-0.79s slash impact.
local NEAR_PHASE=.08      -- Faster reaction when the killer is already very close.
local RELEASE_PHASE=1.50  -- Conservative candidate; last server damage frame is unexposed.
local MIN_HOLD=.90
local MARKER_QUIET=.40
local STOP_QUIET=.35
local TOO_LATE_PHASE=1.01
local DANGER_RADIUS=54
local KEY="LeftControl"   -- User crouch binding: Left Ctrl (not C).

local function finite(value)
    return type(value)=="number" and value==value and math.abs(value)<math.huge
end
local function attackId(track)
    if typeof(track)~="Instance" then return nil end
    local ok,id=pcall(function() return track.Animation and track.Animation.AnimationId end)
    return ok and type(id)=="string" and id:match("(%d+)$") or nil
end
local function crouched(char)
    if not char then return false end
    return char:GetAttribute("Crouching")==true or char:GetAttribute("Crouchingserver")==true
end
local function horizontal(vector)
    return Vector3.new(vector.X,0,vector.Z)
end
local function eligibleKiller(player)
    if not player then return false end
    local team=player.Team and player.Team.Name
    return team=="Killer" or (not team and player:GetAttribute("RankedRole")=="Killer")
end

-- Pure deterministic rules, exported for offline fixture testing.
function M.attackIsDarkSeverance(morph,assetId)
    return morph=="Abysswalker" and assetId==ANIM_ID
end
function M.shouldDuck(morph,assetId,phase,distance,forward,activeRound)
    if not activeRound or not M.attackIsDarkSeverance(morph,assetId)
        or not finite(phase) or phase<0 or phase>TOO_LATE_PHASE
        or not finite(distance) or distance<0 or distance>DANGER_RADIUS then return false end
    if distance<=13 then return phase>=NEAR_PHASE end
    if phase<ARM_PHASE or not finite(forward) or forward<.16 then return false end
    -- Known Dark Severance dash ceiling is ~38.5 studs/s in late-2026 notes.
    -- Bound the reachable threat area rather than crouch at a distant
    -- Abysswalker who happens to attack somebody else.
    local projected=13+math.max(0,.95-phase)*38.5+5
    return distance<=projected
end
function M.safeToStand(phase,interrupted,markerAgo)
    if not finite(phase) or phase<RELEASE_PHASE then return false end
    if finite(markerAgo) and markerAgo<MARKER_QUIET then return false end
    return true
end
function M.mount(hub)
    local S,ownerScope=hub.S,hub.scope:child()
    local self={
        next=0,nextDiscover=0,target=nil,killer=nil,targetScope=nil,
        track=nil,trackStartedAt=nil,trackStoppedAt=nil,serverHitAt=nil,
        animator=nil,healthScope=nil,nextAnimationScan=0,
        ownPress=false,ownAck=false,startedByHub=false,releaseAt=nil,
        cleanupAt=nil,resetPulseAt=nil,lastPhase=nil,startAt=nil,
        inputMode="unavailable",pressInput=nil,releaseInput=nil,
        lastLog="",lastDecision="waiting",lastAttemptAt=-100,
        scope=ownerScope,moduleVersion=M.version,retired=setmetatable({},{__mode="k"}),
        stats={detected=0,attempted=0,crouched=0,released=0,ackDelayed=0,
            late=0,manual=0,unsupported=0,damageWhileCrouched=0,
            interrupted=0,keyRetries=0,otherKillersSkipped=0}
    }
    local input=S.Input
    local function record(name,data,important)
        hub:record("abyss.crouch."..name,data,important)
    end
    local function getLocal()
        local character=hub.player.Character
        local human=character and character:FindFirstChildOfClass("Humanoid")
        local root=character and character:FindFirstChild("HumanoidRootPart")
        return character,human,root
    end
    local function canAct()
        if not ownerScope.alive or not hub.active or not hub.cfg.assist.abyssCrouch
            or not hub:roundActive() or hub.cfg.menuVisible or hub.inputBlocked or not hub:isFocused() then return false end
        if hub.actionOwner and hub.actionOwner.untilAt>os.clock() and hub.actionOwner~=self.actionLease then return false end
        if hub.cursor and hub.cursor.nativeMenu and hub.cursor.nativeMenu() then return false end
        if input:GetFocusedTextBox() or hub.player.Team and hub.player.Team.Name=="Killer" then return false end
        local character,human,root=getLocal()
        if not character or not human or human.Health<=0 or not root
            or character:GetAttribute("IsDowned") or character:GetAttribute("Dying")
            or character:GetAttribute("IsCarried") or character:GetAttribute("IsHooked")
            or character:GetAttribute("Rooted") or character:GetAttribute("Trapped")
            or character:GetAttribute("IsInteracting") or character:GetAttribute("DoingAction")
            or character:GetAttribute("Repairing") or root.Anchored or root:HasTag("doing action") then return false end
        local ctx=character:FindFirstChild("CheckInterractable")
        if ctx then
            for _,name in ipairs({"isRepairing","isHealing","isUnhooking","isExiting","isVaulting","isSliding","isDroppingPallet"}) do
                if ctx:GetAttribute(name) then return false end
            end
        end
        return true
    end
    local function chooseBackend()
        self.inputMode=hub.inputs and "shared-owned-LeftCtrl" or "unsupported"
        return hub.inputs~=nil
    end
    local function send(kind)
        if not chooseBackend() then return false end
        if kind=="press" then
            self.inputToken=hub.inputs:acquire("abyssCrouch",KEY)
            return self.inputToken~=nil
        end
        local token=self.inputToken self.inputToken=nil
        return token~=nil and hub.inputs:release("abyssCrouch",KEY,token)
    end
    local function physicalDown()
        local ok,down=pcall(input.IsKeyDown,input,Enum.KeyCode.LeftControl)
        return ok and down==true
    end
    local function clearKey()
        if self.ownPress then
            send("release")
            self.ownPress=false
        end
    end
    function self:finish(reason)
        local now=os.clock()
        clearKey()
        if hub.actionOwner==self.actionLease then hub.actionOwner=nil end
        self.actionLease=nil
        if self.startedByHub then
            local duration=self.startAt and now-self.startAt or 0
            record("release",{reason=reason,after=duration,verified=self.ownAck,
                phase=self.lastPhase,input=self.inputMode,
                sinceCue=self.cueOriginAt and now-self.cueOriginAt,
                sinceTrackStop=self.trackStoppedAt and now-self.trackStoppedAt,
                sinceHit=self.serverHitAt and now-self.serverHitAt,moduleVersion=M.version},true)
            self.stats.released+=1
            if self.ownAck and (reason=="slash-phase-complete" or reason=="attack-interrupted" or reason=="native-recovery-complete" or reason=="strike-window-complete") then
                -- Only a completed owned duck may request a toggle-mode reset.
                self.resetPulseAt=now+.26
                self.resetPulseCharacter=self.crouchCharacter
            else self.resetPulseAt=nil self.resetPulseCharacter=nil end
        end
        self.startedByHub,self.ownAck=false,false
        if self.track and (reason=="native-recovery-complete" or reason=="strike-window-complete" or reason=="failsafe-timeout") then self.retired[self.track]=true end
        self.startAt=nil
        self.cleanupAt=nil
        self.holdUntil,self.ackDeadline,self.ackDelayed=nil,nil,nil
        self.lastPhase=nil
        self.lastDecision=reason or "idle"
        self.lastAttemptAt=now
    end
    local function attachAttack(track,played)
        if not track or not M.attackIsDarkSeverance("Abysswalker",attackId(track)) then return end
        if played then self.retired[track]=nil elseif self.retired[track] then return end
        if self.track==track and not self.trackStoppedAt and not played then return end
        self.track=track
        self.trackStartedAt=os.clock()
        local phase=finite(track.TimePosition) and math.max(0,track.TimePosition) or 0
        local speed=finite(track.Speed) and track.Speed>0 and track.Speed or 1
        self.cueOriginAt=self.trackStartedAt-math.min(.5,phase/math.clamp(speed,.25,4))
        self.cueClockReliable=played==true or phase<=.1
        self.trackStoppedAt=nil
        self.serverHitAt=nil
        if self.startedByHub then
            self.holdUntil=math.max(self.holdUntil or 0,self.cueOriginAt+RELEASE_PHASE+(self.holdGrace or .08))
            self.cleanupAt=math.min((self.startAt or self.trackStartedAt)+6,self.trackStartedAt+4)
            if self.actionLease then self.actionLease.untilAt=self.cleanupAt end
        end
        self.stats.detected+=1
        self.lastDecision="native Dark Severance animation detected"
        record("cue",{source="replicated-AnimationTrack",
            id=ANIM_ID,phase=track.TimePosition,version=game.PlaceVersion},true)
        if self.trackScope then self.trackScope:destroy() end
        local watch=ownerScope:child()
        self.trackScope=watch
        watch:connect(track.Stopped,function()
            if self.track==track then
                self.trackStoppedAt=os.clock()
                self.retired[track]=true
                if self.startedByHub then
                    self.holdUntil=math.max(self.holdUntil or 0,self.trackStoppedAt+STOP_QUIET+(self.ping or 0))
                end
                self.stats.interrupted+=1
                record("track-stop",{phase=track.TimePosition},false)
            end
        end)
    end
    function self:clearTarget(reason)
        if self.startedByHub or self.ownPress then self:finish(reason or "target-lost") end
        if self.trackScope then self.trackScope:destroy() self.trackScope=nil end
        if self.targetScope then self.targetScope:destroy() self.targetScope=nil end
        self.target,self.killer,self.track,self.animator=nil,nil,nil,nil
        self.trackStartedAt,self.trackStoppedAt,self.serverHitAt,self.cueOriginAt=nil,nil,nil,nil
    end
    local function locateKiller()
        for _,player in ipairs(S.Players:GetPlayers()) do
            if player~=hub.player and eligibleKiller(player) then
                local character=player.Character
                if character and character.Parent
                    and character:GetAttribute("MorphedKiller")=="Abysswalker" then
                    return player,character
                end
            end
        end
        return nil,nil
    end
    local function bindTarget(player,character)
        if character==self.target and player==self.killer then return end
        self:clearTarget("killer-changed")
        self.killer,self.target=player,character
        if not character then return end
        local watcher=ownerScope:child()
        self.targetScope=watcher
        watcher:connect(character:GetAttributeChangedSignal("MorphedKiller"),function()
            if character:GetAttribute("MorphedKiller")~="Abysswalker" then
                self:clearTarget("morph-changed")
            end
        end)
        local function hitFlag()
            if self.target~=character then return end
            self.serverHitAt=os.clock()
            if self.startedByHub then
                self.holdUntil=math.max(self.holdUntil or 0,self.serverHitAt+MARKER_QUIET+(self.ping or 0))
            end
            record("slash-hit",{source="replicated-SlashHitAt",
                crouched=self.startedByHub and self.ownAck,phase=self.lastPhase},true)
        end
        watcher:connect(character:GetAttributeChangedSignal("SlashHitAt"),hitFlag)
        local humanoid=character:FindFirstChildOfClass("Humanoid")
        local animator=humanoid and humanoid:FindFirstChildOfClass("Animator")
        if not animator then
            -- Animator may replicate after the character; retry via step().
            return
        end
        self.animator=animator
        watcher:connect(animator.AnimationPlayed,function(track) attachAttack(track,true) end)
        local ok,active=pcall(animator.GetPlayingAnimationTracks,animator)
        if ok and type(active)=="table" then
            for _,track in ipairs(active) do
                if attackId(track)==ANIM_ID and track.IsPlaying then
                    attachAttack(track)
                end
            end
        end
        self.lastDecision="Abysswalker-only listener armed"
    end
    local function strikeRisk()
        local t=self.target
        local char,_,ownRoot=getLocal()
        local killerRoot=t and t:FindFirstChild("HumanoidRootPart")
        local track=self.track
        if not t or not char or not ownRoot or not killerRoot or not track then return nil end
        if t:GetAttribute("MorphedKiller")~="Abysswalker" then return nil end
        if self.retired[track] or self.trackStoppedAt or track.IsPlaying==false or (finite(track.Speed) and track.Speed<=0) then return nil end
        local age=track.TimePosition
        if not finite(age) then return nil end
        local offset=ownRoot.Position-killerRoot.Position
        if not finite(offset.Y) or math.abs(offset.Y)>6 then return nil end
        local delta=horizontal(offset)
        local distance=delta.Magnitude
        local facing=-1
        local look=horizontal(killerRoot.CFrame.LookVector)
        if not finite(look.Magnitude) or look.Magnitude<.01 then return nil end
        if distance>.01 then facing=look.Unit:Dot(delta.Unit) end
        return {phase=age,distance=distance,facing=facing,track=track}
    end
    local function begin(reason,data)
        local now=os.clock()
        if now-self.lastAttemptAt<.75 then return end
        local char=getLocal()
        if crouched(char) or physicalDown() then
            self.stats.manual+=1
            self.lastDecision="already manually crouching"
            self.lastAttemptAt=now
            return
        end
        if not chooseBackend() or not send("press") then
            self.stats.unsupported+=1
            self.lastDecision="input backend failed"
            self.lastAttemptAt=now
            record("input-unavailable",{backend=self.inputMode},true)
            return
        end
        self.resetPulseAt=nil
        self.ownPress,self.startedByHub,self.ownAck=true,true,false
        self.actionLease={kind="abyssCrouch",untilAt=now+4}
        hub.actionOwner=self.actionLease
        self.startAt=now
        local ok,ping=pcall(hub.player.GetNetworkPing,hub.player)
        self.ping=ok and finite(ping) and math.clamp(ping,0,.25) or .06
        self.holdGrace=.08+math.min(.4,self.ping*2)
        self.holdUntil=math.max(now+MIN_HOLD,self.cueOriginAt and self.cueOriginAt+RELEASE_PHASE+self.holdGrace or now+RELEASE_PHASE)
        self.ackDeadline=now+.65+math.min(.35,self.ping*2)
        self.ackDelayed=false
        self.crouchCharacter=char
        self.lastPhase=data.phase
        self.cleanupAt=now+4
        self.stats.attempted+=1
        self.lastDecision="native crouch requested"
        record("start",{source=reason,phase=data.phase,distance=data.distance,
            facing=data.facing,backend=self.inputMode},true)
    end
    function self:step(now)
        if now<self.next then return end
        self.next=now+.025
        if self.resetPulseAt and now>=self.resetPulseAt then
            self.resetPulseAt=nil
            local char=getLocal()
            if self.startedByHub==false and char and char==self.resetPulseCharacter
                and char:GetAttribute("Crouchingserver")==true and char:GetAttribute("Crouching")==true
                and not physicalDown() and canAct() then
                if send("press") then
                    self.stats.keyRetries+=1
                    self.ownPress=true
                    self.cleanupAt=now+.06
                    self.actionLease={kind="abyssCrouch",untilAt=now+.12}
                    hub.actionOwner=self.actionLease
                    self.lastDecision="native toggle-crouch reset requested"
                    record("toggle-reset",{reason="crouch-still-active-after-keyup"},true)
                end
            end
        end
        if self.ownPress and not self.startedByHub and self.cleanupAt and now>=self.cleanupAt then
            clearKey()
            self.cleanupAt=nil
            if hub.actionOwner==self.actionLease then hub.actionOwner=nil end
            self.actionLease=nil
        end
        if not hub.cfg.assist.abyssCrouch or not canAct() then
            if self.startedByHub or self.ownPress then self:finish("inactive-or-unsafe") end
            return
        end
        if now>=(self.nextDiscover or 0) then
            self.nextDiscover=now+.28
            local killer,character=locateKiller()
            if character~=self.target or killer~=self.killer then bindTarget(killer,character)
            elseif self.target and not self.targetScope then bindTarget(killer,character) end
        end
        if not self.target then return end
        if self.startedByHub and self.track and not self.trackStoppedAt and self.track.IsPlaying==false then
            self.trackStoppedAt=now self.retired[self.track]=true
            self.holdUntil=math.max(self.holdUntil or 0,now+STOP_QUIET+(self.ping or 0))
            record("track-stop",{phase=self.track.TimePosition,source="playing-state-backfill"},false)
        end
        if not self.animator and self.target then
            local human=self.target:FindFirstChildOfClass("Humanoid")
            local animator=human and human:FindFirstChildOfClass("Animator")
            if animator then
                -- Bind as soon as the animator actually replicates.
                local p,c=self.killer,self.target
                self.target=nil
                bindTarget(p,c)
            end
        end
        if self.animator and not self.startedByHub and now>=self.nextAnimationScan then
            self.nextAnimationScan=now+.16
            local ok,playing=pcall(self.animator.GetPlayingAnimationTracks,self.animator)
            if ok and type(playing)=="table" then
                for _,track in ipairs(playing) do
                    if track.IsPlaying and attackId(track)==ANIM_ID
                        and (self.track~=track or self.trackStoppedAt) then
                        attachAttack(track)
                    end
                end
            end
        end
        local risk=strikeRisk()
        if self.startedByHub then
            local char=getLocal()
            if char==self.crouchCharacter and char:GetAttribute("Crouchingserver")==true and not self.ownAck then
                self.ownAck=true
                self.stats.crouched+=1
                self.lastDecision="server crouch state observed"
                record("ack",{delay=now-self.startAt,phase=risk and risk.phase,source="Crouchingserver"},true)
            end
            if not self.ownAck and not self.ackDelayed and now>=(self.ackDeadline or now+1) then
                self.ackDelayed=true self.stats.ackDelayed+=1
                record("ack-delayed",{after=now-(self.startAt or now),phase=risk and risk.phase,
                    holdingThroughSafetyWindow=true},true)
            end
            if risk then self.lastPhase=risk.phase end
            local phase=risk and risk.phase or self.lastPhase
            if self.trackStoppedAt and self.cueOriginAt then
                -- Stopped is not a server cancellation receipt. Continue the
                -- real-time safety window even if the track resets to zero.
                phase=math.max(finite(phase) and phase or 0,now-self.cueOriginAt)
            end
            local markerAgo=self.serverHitAt and now-self.serverHitAt or nil
            local interrupted=self.trackStoppedAt~=nil
            -- Captured native client: .8s windup, slash request, .2s wait,
            -- then a separate recovery loop. Its last server damage frame
            -- remains unexposed. A reliable cue can use the bounded strike
            -- estimate; a late/uncertain cue waits for native recovery instead.
            local strikeEstimate=risk and (self.cueClockReliable or self.serverHitAt~=nil)
            if (interrupted or strikeEstimate) and M.safeToStand(phase,interrupted,markerAgo)
                and now>=(self.holdUntil or math.huge) then
                self:finish(interrupted and "native-recovery-complete" or "strike-window-complete")
                return
            end
            if self.cleanupAt and now>=self.cleanupAt then
                self:finish("failsafe-timeout")
                return
            end
        elseif risk and M.shouldDuck("Abysswalker",attackId(risk.track),
            risk.phase,risk.distance,risk.facing,hub:roundActive()) then
            begin("Dark-Severance-native-track",risk)
        end
    end
    local function changeHealth(hp)
        local previous=self.lastHealth
        self.lastHealth=hp
        if not self.startedByHub then return end
        if finite(previous) and finite(hp) and hp<previous then
            self.stats.damageWhileCrouched+=1
            record("damage",{loss=previous-hp,phase=self.lastPhase,
                crouchConfirmed=self.ownAck},true)
        end
    end
    local function watchHealth(char)
        if self.healthScope then self.healthScope:destroy() end
        self.healthScope=ownerScope:child()
        self.lastHealth=nil
        local human
        local function bind(candidate)
            if human or not candidate:IsA("Humanoid") then return end
            human=candidate self.lastHealth=human.Health
            self.healthScope:connect(human.HealthChanged,changeHealth)
        end
        if char then
            local existing=char:FindFirstChildOfClass("Humanoid")
            if existing then bind(existing) end
            self.healthScope:connect(char.ChildAdded,bind)
        end
    end
    ownerScope:connect(hub.player.CharacterRemoving,function()
        self.resetPulseAt,self.resetPulseCharacter=nil,nil
        if self.startedByHub or self.ownPress then self:finish("character-removing") end
        self:clearTarget("character-removing")
    end)
    ownerScope:connect(hub.player.CharacterAdded,function(char)
        self.resetPulseAt,self.resetPulseCharacter=nil,nil
        if self.startedByHub or self.ownPress then self:finish("respawn") end
        watchHealth(char)
    end)
    watchHealth(hub.player.Character)
    ownerScope:connect(input.WindowFocusReleased,function()
        if self.startedByHub or self.ownPress then self:finish("focus-lost") end
    end)
    function self:status()
        return {
            enabled=hub.cfg.assist.abyssCrouch==true,active=self.startedByHub,
            killerOnly="Abysswalker",correctMorph=self.target~=nil,
            cue="replicated animation "..ANIM_ID,
            mode=self.inputMode,phase=self.lastPhase,
            state=self.lastDecision,crouchAcknowledged=self.ownAck,stats=self.stats,
            releaseAfterPhase=RELEASE_PHASE,
            moduleVersion=M.version,minimumHoldSeconds=MIN_HOLD,
            releasePolicy="strike estimate when cue is reliable; native-recovery fallback otherwise",
            cueClockReliable=self.cueClockReliable==true,stopRecoverySeconds=STOP_QUIET,maximumHoldSeconds=4,
            holdRemaining=self.holdUntil and math.max(0,self.holdUntil-os.clock()) or 0,
            caveat="Server-exact end of damage frames remains unverified"
        }
    end
    ownerScope:add(function()
        if self.startedByHub or self.ownPress then self:finish("unload") end
        self:clearTarget("unload")
    end)
    return self
end
return M

-- Item-aware defensive helper. Uses observed attack playback, relative motion and local RTT only.
-- rc50: broad live cue recognition, impact-window timing and fast recovery.
local Parry={}
local function finite(n) return type(n)=="number" and n==n and math.abs(n)<math.huge end
local function flat(v) return Vector3.new(v.X,0,v.Z) end
local function vector(v) return typeof(v)=="Vector3" and finite(v.X) and finite(v.Y) and finite(v.Z) end
local function normalize(value)
    return type(value)=="string" and value:lower():gsub("[^%w]","") or ""
end
local attackIds={["101636125032002"]=true,["77081789642514"]=true,["100014992013740"]=true,["136820376940910"]=true}
local attackWords={"basicattack","lightattack","heavyattack","primaryattack","weaponattack","attack","swing","lunge","slash","stab",
    "strike","melee","thrust","cleave","smash","chop","swipe","bite","claw","punch","m1"}
local nonAttackWords={"idle","walk","run","sprint","jog","jump","fall","land","vault","climb","crouch","carry","pickup","grab",
    "hook","stun","recover","intro","spawn","equip","unequip","emote","taunt","inspect","break","destroy","repair","heal"}
local function containsAny(name,words)
    for _,word in ipairs(words) do if name:find(word,1,true) then return true end end
    return false
end
local function actionPriority(track)
    local ok,name=pcall(function() return track.Priority and track.Priority.Name end)
    if ok and type(name)=="string" and name:lower():find("action",1,true) then return true end
    local vok,value=pcall(function() return track.Priority and track.Priority.Value end)
    return vok and finite(value) and value>=2
end
function Parry.classify(track)
    if not track then return nil end
    local animation=track.Animation
    local id=animation and type(animation.AnimationId)=="string" and animation.AnimationId:match("(%d+)$") or nil
    local name=normalize((animation and animation.Name or "").." "..(track.Name or ""))
    if id and attackIds[id] then return "known-id",1,id,name end
    if containsAny(name,attackWords) or name:match("^attack%d*$") or name:match("^basicattack%d*$") then
        return "named-attack",.92,id,name
    end
    if containsAny(name,nonAttackWords) then return nil end
    local length=finite(track.Length) and math.max(0,track.Length) or 0
    local durationOk=length==0 or length>=.12 and length<=3.2
    if track.Looped~=true and durationOk and actionPriority(track) then
        return "action-fallback",.62,id,name
    end
    return nil
end
function Parry.cooldown(value)
    return type(value)=="number" and value==value and value>=0 and value<=600 and value or nil
end
function Parry.cue(character,distance)
    local humanoid=character and character:FindFirstChildOfClass("Humanoid")
    local animator=humanoid and humanoid:FindFirstChildOfClass("Animator")
    local best={attacking=false,stunned=character and character:GetAttribute("IsStunned")==true or false}
    if not animator then return best end
    local ok,tracks=pcall(animator.GetPlayingAnimationTracks,animator)
    if not ok or type(tracks)~="table" then return best end
    local bestRank=-math.huge
    for _,track in ipairs(tracks) do
        local kind,confidence,id,name=Parry.classify(track)
        local speed=finite(track.Speed) and track.Speed or 1
        local weight=finite(track.WeightCurrent) and track.WeightCurrent or 1
        local nearbyFallback=kind~="action-fallback" or not finite(distance) or distance<=12
        if kind and nearbyFallback and track.IsPlaying~=false and speed>0 and weight>.05 then
            local time=finite(track.TimePosition) and math.max(0,track.TimePosition) or 0
            local age=time/math.max(speed,.1)
            local rank=confidence*10-math.min(age,2)*.08+math.min(weight,1)*.05
            if rank>bestRank then
                bestRank=rank
                best={attacking=true,stunned=best.stunned,id=id or name or kind,kind=kind,confidence=confidence,name=name,
                    track=track,animator=animator,time=time,speed=speed,weight=weight,
                    length=finite(track.Length) and math.max(0,track.Length) or 0,age=age}
            end
        end
    end
    return best
end
-- Pure threat gate so timing behavior can be regression-tested without a live client.
function Parry.decide(s)
    if type(s)~="table" or not s.attacking or s.stunned then return false,"no-active-attack" end
    for _,key in ipairs({"distance","height","facingDot","closing","attackAge"}) do
        if not finite(s[key]) then return false,"invalid-threat-data" end
    end
    if s.distance<0 or s.distance>28 or math.abs(s.height)>4.5 then return false,"outside-geometry" end
    local ping=finite(s.ping) and math.clamp(s.ping,.015,.45) or .06
    local jitter=finite(s.jitter) and math.clamp(s.jitter,0,.14) or 0
    local confidence=finite(s.confidence) and math.clamp(s.confidence,0,1) or .45
    local cueConfidence=finite(s.cueConfidence) and math.clamp(s.cueConfidence,0,1) or .8
    local fallback=s.kind=="action-fallback"
    local facingFloor=s.distance<=4.5 and -.35 or s.distance<=7.5 and -.05 or s.distance<=10 and .08 or .20
    if s.facingDot<facingFloor then return false,"attack-facing-away" end
    if s.closing< -7 and s.distance>9 then return false,"threat-separating" end
    local lead=math.clamp(.11+ping*1.55+jitter*2.0+(1-confidence)*.045+(1-cueConfidence)*.035,.18,.48)
    local baseReach=fallback and 7.35 or 8.4
    local gap=math.max(0,s.distance-baseReach)
    local impact=gap<=0 and 0 or (s.closing>.2 and gap/s.closing or math.huge)
    local progress=finite(s.attackProgress) and s.attackProgress or nil
    if progress and progress>.96 then return false,"attack-recovery-phase" end
    local maxAge=fallback and 1.05 or 1.45
    if not progress and s.attackAge>maxAge then return false,"attack-too-late" end
    local armAt=math.max(.018,(fallback and .055 or .035)-ping*.12)
    if s.attackAge<armAt and s.distance>4.25 and s.closing<10 then
        return false,"windup-not-armed",{lead=lead,impact=impact,gap=gap}
    end
    if gap>0 and impact>lead then return false,"impact-not-imminent",{lead=lead,impact=impact,gap=gap} end
    local projectedReach=baseReach+math.max(s.closing,0)*lead+(fallback and .4 or .8)
    if s.distance>projectedReach then return false,"outside-predicted-reach",{lead=lead,impact=impact,gap=gap,reach=projectedReach} end
    local urgency=(impact==math.huge and 1 or impact)*10+s.distance*.02+(1-cueConfidence)*.35
    return true,gap<=0 and "inside-melee-reach" or "predicted-impact",
        {lead=lead,impact=impact,gap=gap,reach=projectedReach,urgency=urgency,facingFloor=facingFloor,armAt=armAt}
end
function Parry.mount(hub)
    local S,scope=hub.S,hub.scope:child()
    local self={next=0,motion={history=setmetatable({},{__mode="k"})},controllers=setmetatable({},{__mode="k"}),
        attempts=setmetatable({},{__mode="k"}),actorScopes=setmetatable({},{__mode="k"}),cueSeen=setmetatable({},{__mode="k"}),
        stats={attempts=0,results=0,success=0,damage=0,cancelled=0,invalidCooldowns=0,predicted=0,fallbackCues=0},
        itemStates=setmetatable({},{__mode="k"}),ping=.06,rawPing=.06,pingJitter=0,nextPing=0,nextPlayers=0}
    local busy={"isVaulting","isSliding","isDroppingPallet","isRepairing","isHealing","isUnhooking","isExiting","vaultYield","interactYield"}
    local blockedStates={"Trapped","Rooted","Immobile","IsStunned","IsCarried","IsHooked","Dying","Aiming"}
    local function item()
        local character=hub.player.Character
        if not character then return nil end
        if self.tool and self.tool.Parent==character then return self.tool end
        for _,object in ipairs(character:GetChildren()) do
            local name=object.Name:lower():gsub("[%s_%-]","")
            if name=="parryingdagger" or object:FindFirstChild("parrying_dagger",true) then return object end
        end
    end
    local function capture(controller)
        if scope.alive and controller and controller.player==hub.player and controller.character==hub.player.Character and controller.tool then
            self.controllers[controller.tool]=controller
        end
    end
    function self:mountModule()
        if not scope.alive or not hub:roundActive() then return end
        local module=hub:module("Items.ParryingDagger.ParryClient")
        if not scope.alive or not module or self.module==module then return end
        if type(module.CanUse)~="function" or type(module.Parry)~="function" then return end
        self.module=module
        local originalCanUse,originalParry=module.CanUse,module.Parry
        self.nativeCanUse,self.nativeParry=originalCanUse,originalParry
        scope:patch(module,"CanUse",function(controller,...)
            capture(controller)
            return originalCanUse(controller,...)
        end)
        scope:patch(module,"Parry",function(controller,...)
            capture(controller)
            return originalParry(controller,...)
        end)
        self.capable=true hub:cover("parry","adapter-available")
    end
    function self:remotes()
        local root=S.Replicated:FindFirstChild("Remotes") local items=root and root:FindFirstChild("Items")
        local folder=items and items:FindFirstChild("Parrying Dagger")
        local remote=folder and folder:FindFirstChild("parryResult")
        if remote==self.boundRemote then return end
        if self.remoteScope then self.remoteScope:destroy() self.remoteScope=nil end
        self.boundRemote=nil
        if not remote or not remote:IsA("RemoteEvent") then return end
        local observer=scope:child() self.remoteScope,self.boundRemote=observer,remote
        observer:connect(remote.OnClientEvent,function(success,cooldown,permanent,reset,character)
            if character~=hub.player.Character or not item() then return end
            local now=os.clock()
            local duration=Parry.cooldown(cooldown)
            local pending=self.pending
            local correlated=pending~=nil and pending.character==character and pending.tool==self.tool
                and now-pending.at<=6 and reset~=true
            self.stats.results+=1
            if success==true and correlated then self.stats.success+=1 end
            if reset==true then
                self.locked=false self.nextReady=0 self.unknownUntil=0
            else
                self.locked=permanent==true
                if duration~=nil then
                    self.nextReady=now+duration self.unknownUntil=0
                elseif not self.locked then
                    self.stats.invalidCooldowns+=1
                    local controller=self.controllers[self.tool]
                    self.unknownUntil=now+(controller and 1.25 or 8)
                end
            end
            hub:record("parry.server-result",{success=success,cooldown=duration,validCooldown=duration~=nil,
                permanent=permanent,reset=reset,pending=correlated,unknownUntil=self.unknownUntil},true)
            if correlated then
                pending.result=success pending.resultAt=now
                self:finish("server-result")
            end
        end)
    end
    function self:finish(reason)
        local a=self.pending if not a then return end self.pending=nil
        local character=a.character local hum=a.humanoid
        local same=hub.player.Character==character
        local lands=same and (character:GetAttribute("ParryLands") or 0)>a.lands or false
        local damage=hum and hum.Health<a.health or false
        if damage then self.stats.damage+=1 end
        if a.track and not a.dispatched then self.attempts[a.track]=nil end
        if reason=="safety-cancelled" or reason=="native-start-cancelled" or reason=="native-readiness-changed" then self.stats.cancelled+=1 end
        hub:record("parry.outcome",{reason=reason,serverSuccess=a.result,lands=lands,damage=damage,
            damagePrevented="unverified-counterfactual",elapsed=os.clock()-a.at,
            target=a.target,impact=a.impact,lead=a.lead},true)
        if hub.inputs then hub.inputs:releaseOwner("parry") end
        if a.owner and hub.actionOwner==a.owner then hub.actionOwner=nil end
    end
    function self:inputSafe(character,tool)
        return scope.alive and hub.active and hub.player.Character==character and self.tool==tool
            and hub:roundActive() and hub.cfg.assist.parry and not hub.cfg.menuVisible and not hub.inputBlocked
            and not S.Input:GetFocusedTextBox() and hub:isFocused()
    end
    function self:watchAnimator(animator)
        if not animator or self.actorScopes[animator] then return end
        local observer=scope:child() self.actorScopes[animator]=observer
        observer:connect(animator.AnimationPlayed,function(track)
            self.attempts[track]=nil self.cueSeen[track]=nil
        end)
    end
    function self:samplePing(now)
        if now<(self.nextPing or 0) then return end
        self.nextPing=now+.35
        local ok,ping=pcall(hub.player.GetNetworkPing,hub.player)
        if ok and finite(ping) and ping>=0 then
            local raw=math.clamp(ping,.015,.45)
            local shift=math.abs(raw-(self.rawPing or raw))
            self.pingJitter=math.clamp((self.pingJitter or 0)*.72+shift*.28,0,.12)
            self.rawPing=raw
            self.ping=math.clamp(raw+self.pingJitter*.75,.015,.45)
        end
    end
    function self:findThreat(root,character,now)
        if not self.playerCache or now>=(self.nextPlayers or 0) then
            self.playerCache=S.Players:GetPlayers() self.nextPlayers=now+.15
        end
        local ownNative=vector(root.AssemblyLinearVelocity) and flat(root.AssemblyLinearVelocity) or Vector3.new()
        local best,bestScore,bestRejected
        for _,player in ipairs(self.playerCache) do
            if player.Parent and player~=hub.player and Rules.role(player)=="killer" and not player:GetAttribute("IsDead") then
                local enemyCharacter=player.Character
                local enemyRoot=enemyCharacter and enemyCharacter:FindFirstChild("HumanoidRootPart")
                local enemyHum=enemyCharacter and enemyCharacter:FindFirstChildOfClass("Humanoid")
                if enemyRoot and enemyHum and enemyHum.Health>0 then
                    local delta=root.Position-enemyRoot.Position
                    local distance=delta.Magnitude
                    if distance<=24 and distance>.01 then
                        local cue=Parry.cue(enemyCharacter,distance)
                        if cue.attacking and not cue.stunned and cue.track then
                            self:watchAnimator(cue.animator)
                            if not self.cueSeen[cue.track] then
                                self.cueSeen[cue.track]=true
                                if cue.kind=="action-fallback" then self.stats.fallbackCues+=1 end
                                hub:record("parry.cue-observed",{cue=cue.id,kind=cue.kind,name=cue.name,
                                    confidence=cue.confidence,length=cue.length,distance=distance},false)
                            end
                            local previous=self.attempts[cue.track]
                            if previous and (cue.time+.005<(previous.time or cue.time) or now-(previous.at or now)>2.2) then
                                self.attempts[cue.track]=nil previous=nil
                            end
                            if not previous then
                                local state=Pallet.motion(self.motion.history[enemyCharacter],enemyRoot.Position,enemyRoot.AssemblyLinearVelocity,now)
                                if state then
                                    self.motion.history[enemyCharacter]=state
                                    local direction=flat(delta)
                                    local look=flat(enemyRoot.CFrame.LookVector)
                                    if direction.Magnitude>.01 and look.Magnitude>.01 then
                                        local unit=direction.Unit
                                        local facing=look.Unit:Dot(unit)
                                        local relativeClosing=(state.velocity-ownNative):Dot(unit)
                                        local progress=cue.length>0 and cue.time/cue.length or nil
                                        local ok,reason,window=Parry.decide({attacking=true,stunned=false,distance=distance,height=delta.Y,
                                            facingDot=facing,closing=relativeClosing,attackAge=cue.age or cue.time/math.max(cue.speed,.1),
                                            attackProgress=progress,ping=self.ping,jitter=self.pingJitter,confidence=state.confidence,
                                            cueConfidence=cue.confidence,kind=cue.kind})
                                        if ok then
                                            self.rayParams=self.rayParams or RaycastParams.new()
                                            local params=self.rayParams
                                            params.FilterType=Enum.RaycastFilterType.Exclude
                                            params.FilterDescendantsInstances={character,enemyCharacter}
                                            params.IgnoreWater=true params.RespectCanCollide=true
                                            local obstructed=S.Workspace:Raycast(root.Position,enemyRoot.Position-root.Position,params)~=nil
                                            if not obstructed then
                                                local score=window.urgency
                                                if not bestScore or score<bestScore then
                                                    bestScore=score
                                                    best={player=player,character=enemyCharacter,root=enemyRoot,humanoid=enemyHum,
                                                        cue=cue,state=state,distance=distance,closing=relativeClosing,facing=facing,
                                                        window=window,reason=reason,score=score}
                                                end
                                            else bestRejected="obstructed" end
                                        else bestRejected=reason end
                                    end
                                end
                            else bestRejected="attack-already-attempted" end
                        elseif cue.stunned then bestRejected="killer-stunned" end
                    end
                end
            end
        end
        return best,bestRejected
    end
    function self:step(now)
        if now<self.next then return end
        self.next=now+(hub.cfg.assist.parry and 1/60 or .2)
        local tool=item()
        if tool~=self.tool then
            self:finish("item-changed")
            if self.tool then
                self.itemStates[self.tool]={nextReady=self.nextReady,locked=self.locked,unknownUntil=self.unknownUntil}
            end
            self.tool=tool
            local saved=tool and self.itemStates[tool]
            self.nextReady=saved and saved.nextReady or 0
            self.locked=saved and saved.locked or false
            self.unknownUntil=saved and saved.unknownUntil or 0
            self.attempts=setmetatable({},{__mode="k"})
            hub:record("parry.item",{equipped=tool~=nil,item=tool},false)
        end
        if self.pending then
            if self.pending.character~=hub.player.Character or not tool then
                self:finish("character-or-item-changed")
            elseif not self:inputSafe(self.pending.character,tool) then
                self:finish("safety-cancelled")
            elseif now-self.pending.at>(self.pending.nativeRunning and 2.5 or 1.5) then
                if self.pending.result==nil then
                    local controller=self.controllers[tool]
                    self.unknownUntil=math.max(self.unknownUntil or 0,now+(controller and 1.25 or 8))
                end
                self:finish("observation-complete")
            end
        end
        local function blocked(reason,data) hub:cover("parry",reason,data) end
        if not hub.cfg.assist.parry then blocked("disabled") return end
        if not tool then blocked("not-equipped") return end
        if not hub:roundActive() or hub.cfg.menuVisible or hub.inputBlocked or S.Input:GetFocusedTextBox() or not hub:isFocused() then blocked("input-or-round-blocked") return end
        if self.pending or self.locked or now<(self.nextReady or 0) then blocked("cooldown-or-resolving") return end
        local controller=self.controllers[tool]
        if (self.unknownUntil or 0)>now then
            local recovered=false
            if controller and self.nativeCanUse then
                local ok,ready=pcall(self.nativeCanUse,controller)
                if ok and ready then
                    self.unknownUntil=0 recovered=true
                    hub:record("parry.cooldown-recovery",{route="native-ready-early"},false)
                end
            end
            if not recovered then blocked("cooldown-uncertain",{remaining=self.unknownUntil-now}) return end
        elseif (self.unknownUntil or 0)>0 then
            self.unknownUntil=0
            hub:record("parry.cooldown-recovery",{route=controller and "native-controller" or "fallback-timeout"},false)
        end
        if hub.actionOwner and hub.actionOwner.untilAt>now then blocked("another-action") return end
        local character=hub.assist.validCharacter()
        local root=character and character:FindFirstChild("HumanoidRootPart")
        local hum=character and character:FindFirstChildOfClass("Humanoid")
        if not root or not hum or root.Anchored or root:HasTag("doing action") or character:HasTag("Silenced") then blocked("character-state") return end
        for _,name in ipairs(blockedStates) do if character:GetAttribute(name) then blocked(name) return end end
        local ragdoll=character:FindFirstChild("RagdollTrigger")
        if ragdoll and ragdoll.Value then blocked("ragdoll") return end
        local context=character:FindFirstChild("CheckInterractable")
        for _,name in ipairs(busy) do if context and context:GetAttribute(name) then blocked(name) return end end
        if controller and self.nativeCanUse then
            local ok,ready=pcall(self.nativeCanUse,controller)
            if not ok or not ready then blocked("native-not-ready") return end
        end
        self:samplePing(now)
        local enemy,rejected=self:findThreat(root,character,now)
        if not enemy then blocked(rejected or "no-imminent-threat") return end
        self.attempts[enemy.cue.track]={at=now,time=enemy.cue.time,character=enemy.character,provisional=true}
        local owner={kind="parry",untilAt=now+1.8}
        hub.actionOwner=owner
        self.pending={at=now,character=character,humanoid=hum,tool=tool,health=hum.Health,
            lands=character:GetAttribute("ParryLands") or 0,owner=owner,target=enemy.character,track=enemy.cue.track,
            impact=enemy.window.impact,lead=enemy.window.lead,threatScore=enemy.score}
        local ok,result
        if controller and self.nativeParry then
            local attempt=self.pending
            attempt.nativeRunning=true
            task.spawn(function()
                if not self:inputSafe(character,tool) or self.pending~=attempt or hub.actionOwner~=owner then
                    if self.pending==attempt then self:finish("native-start-cancelled") end
                    return
                end
                local readyOk,ready=pcall(self.nativeCanUse,controller)
                if not readyOk or not ready then
                    if self.pending==attempt then self:finish("native-readiness-changed") end
                    return
                end
                attempt.dispatched=true
                local good,err=pcall(self.nativeParry,controller)
                attempt.nativeRunning=false
                if not good then
                    hub:report("parry-native",err)
                    if self.pending==attempt then self:finish("native-call-error") end
                end
            end)
            ok,result=true,true
        else
            if not self:inputSafe(character,tool) then self:finish("native-start-cancelled") blocked("input-unavailable") return end
            local key=hub.player:GetAttribute("kb_item") or "MouseButton2"
            ok,result=pcall(hub.assist.pulse,hub.assist,key,"parry")
            if ok and result and self.pending then self.pending.dispatched=true end
        end
        if not ok or not result then
            self.attempts[enemy.cue.track]=nil
            self:finish("input-unavailable") blocked("input-unavailable") return
        end
        self.stats.attempts+=1 self.stats.predicted+=enemy.reason=="predicted-impact" and 1 or 0
        hub:record("parry.attempt",{cue=enemy.cue.id,time=enemy.cue.time,age=enemy.cue.age,distance=enemy.distance,
            closing=enemy.closing,facing=enemy.facing,ping=self.ping,jitter=self.pingJitter,
            impact=enemy.window.impact,lead=enemy.window.lead,reach=enemy.window.reach,score=enemy.score,
            decision=enemy.reason,cueKind=enemy.cue.kind,cueConfidence=enemy.cue.confidence,
            route=controller and "native-controller" or "native-item-input"},true)
    end
    scope:connect(hub.player.CharacterRemoving,function()
        self:finish("character-removing") self.tool=nil
        self.nextReady,self.locked,self.unknownUntil=0,false,0
        table.clear(self.itemStates) table.clear(self.motion.history)
    end)
    self:remotes()
    scope:add(function() self:finish("unload") end)
    return self
end
return Parry

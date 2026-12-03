-- VD experimental seamless Riot Shield charge control; VD only.
-- Normal shield controls and contact remain untouched. No new input or forged remote.
-- Shorter local eligibility and native display are provisional until server proven.
local M={}
local function validNumber(n) return type(n)=="number" and n==n and math.abs(n)<math.huge end
local function basic(v)
    if type(v)=="string" or type(v)=="boolean" or type(v)=="number" then return v end
end
function M.mount(hub)
    local S,scope=hub.S,hub.scope:child()
    local o={scope=scope,next=.0,nextModule=0,nextRemotes=0,config=nil,original=nil,lastWritten=nil,
        rush=nil,resultRemote=nil,stopRemote=nil,uiWrites=0,
        stage="preparing",last="No shield attempt observed",lastAge=nil,
        configPatched=false,motionTablePatched=false,serverEarlyReceipt=false,
        cooldownRaw=nil,cooldownOrigin="not-observed",cooldownReceivedAt=nil,burstFinishedAge=nil,
        nextCooldownSample=0,cooldownSamples=0,lastCooldownBar=nil,firstBarFullAt=nil,barSeenEmpty=false,
        nextGc=0,liveGuardCount=0,liveCueCount=0,liveRampCount=0,liveBurstCount=0,scanCount=0,scanCandidates=0,
        nativePatches=setmetatable({},{__mode="k"}),introspectionError=nil}
    local function settings()
        return hub.cfg.assist.shieldCharge==true, math.clamp(hub.cfg.assist.shieldChargeSeconds or 1.5,1,3)
    end
    local function motionEnabled()
        return hub.cfg.assist.shieldMotion==true
    end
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
        self.liveGuardCount,self.liveCueCount,self.liveRampCount,self.liveBurstCount=0,0,0,0
    end
    function o:patch(now)
        if now<self.nextModule then return end
        self.nextModule=now+.65
        local on,seconds=settings()
        local movement=motionEnabled()
        if not on and not movement then self:restore() self.stage="disabled" return end
        local modules=S.Replicated:FindFirstChild("Modules")
        local items=modules and modules:FindFirstChild("Items")
        local riot=items and items:FindFirstChild("RiotShield")
        local hitbox=riot and riot:FindFirstChild("RiotShieldHitbox")
        if not hitbox or not hitbox:IsA("ModuleScript") then self.stage="waiting for RiotShieldHitbox" return end
        local ok,cfg=pcall(require,hitbox)
        if not ok or type(cfg)~="table" then self.stage="native table unavailable" return end
        local keys={"STUN_READY_TIME","RAMP_TIME","CHARGE_TIME"}
        for _,key in ipairs(keys) do
            if not validNumber(cfg[key]) then
                self.stage="missing native timing key: "..key return
            end
        end
        if cfg~=self.config then
            self:restore()
            self.config=cfg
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
            CHARGE_TIME=movement and 4 or self.original.CHARGE_TIME
        }
        local applied={}
        for key,value in pairs(wanted) do
            local did=pcall(function() cfg[key]=value end)
            applied[key]=did and cfg[key]==value
            if applied[key] then self.lastWritten[key]=value end
        end
        self.configPatched=applied.STUN_READY_TIME==true
        self.motionTablePatched=applied.RAMP_TIME==true and applied.CHARGE_TIME==true
        if not self.configPatched or (movement and not self.motionTablePatched) then
            self.stage="native config patch incomplete"
        elseif self.liveRampCount>0 and self.liveBurstCount>0 then
            self.stage="native motion config + scoped live values patched"
        else
            self.stage="native motion config patched; active closures unverified"
        end
    end
    function o:onOutgoing(kind,args)
        local character=hub.player.Character
        if not character or args[1]~=character then return end
        local now=os.clock()
        if kind=="rush" then
            local enabled,target=settings()
            self.rush={character=character,sequence=basic(args[2]),requestAt=now,
                ackAt=nil,ended=false,source="outgoing",target=enabled and target or 3}
            self.last="Native shield rush started"
            hub:record("shield.early-rush-request",{sequenceKnown=self.rush.sequence~=nil,
                configured=hub.cfg.assist.shieldChargeSeconds},true)
        elseif kind=="charge" then
            local a=self.rush
            local matched=a~=nil and a.sequence==basic(args[2])
            if matched then a.burstRequestedAt=now end
            hub:record("shield.early-native-charge",{sameSequence=matched,
                ageFromRequest=a and a.requestAt and now-a.requestAt or nil,
                ageFromAck=a and a.ackAt and now-a.ackAt or nil,
                intendedBurstSeconds=motionEnabled() and 4 or 3},true)
        end
    end
    local function argsInfo(...)
        local args=table.pack(...)
        local reason,serial
        for i=1,math.min(args.n,6) do
            local v=args[i]
            if v=="killerstun" or v=="killerHit" or v=="charged" or v=="wallHit" then reason=v end
        end
        -- Captured Riot Shield server protocol places the attempt serial in slot 4.
        serial=basic(args[4])
        return args,reason,serial
    end
    function o:bind(now)
        if now<self.nextRemotes then return end
        self.nextRemotes=now+1
        local r=shieldRemotes()
        if not r then return end
-- No artificial Charge remote sends; all actions come from existing game controls.
        local response=r:FindFirstChild("RushResult")
        if response and response:IsA("RemoteEvent") and self.resultRemote~=response then
            self.resultRemote=response
            scope:connect(response.OnClientEvent,function(...)
                local values,_,seq=argsInfo(...)
                local nowAck=os.clock()
                if values[3]~=hub.player.Character then return end
                local accepted=values[1]==true
                if values[1]~=true and values[1]~=false then return end
                local serverValue=values[2]
                if validNumber(serverValue) then
                    self.cooldownRaw=serverValue
                    self.cooldownOrigin="RushResult argument 2"
                    self.cooldownReceivedAt=nowAck
                    self.nextCooldownSample=nowAck
                    self.cooldownSamples=0
                    self.firstBarFullAt=nil
                    self.barSeenEmpty=false
                end
                hub:record("shield.cooldown-server-feedback",{
                    numeric=validNumber(serverValue),
                    value=validNumber(serverValue) and serverValue or nil,
                    likelySeconds=validNumber(serverValue) and serverValue>0 and serverValue<600 or false,
                    accepted=accepted,
                    note="This is the server-supplied cooldown argument, not a locally changed timer"
                },true)
                if not accepted then
                    self.last="Server denied shield rush"
                    hub:record("shield.cooldown-rush-rejected",{
                        value=validNumber(serverValue) and serverValue or nil,
                        note="Native rejection; may indicate cooldown or other gating"},true)
                    return
                end
                local a=self.rush
                if a and seq~=nil and a.sequence~=nil and seq~=a.sequence then
                    hub:record("shield.early-unmatched-rush",{sequenceKnown=true},false) return
                end
                if not a then
                    a={character=hub.player.Character,sequence=seq,source="receipt-only"}
                    self.rush=a
                end
                a.ackAt=nowAck
                if not a.sequence then a.sequence=seq end
                local enabled,target=settings()
                a.target=enabled and target or 3
                self.last=self.liveGuardCount>0
                    and "Normal shield rush; shorter native client gate installed"
                    or "Normal shield rush; early readiness is client-side experimental"
                hub:record("shield.early-rush-accepted",{target=a.target,sequenceKnown=a.sequence~=nil,
                    requestToAck=a.requestAt and nowAck-a.requestAt or nil,
                    tablePatched=self.configPatched,source=a.source},true)
            end)
        end
        local stop=r:FindFirstChild("RushStop")
        if stop and stop:IsA("RemoteEvent") and self.stopRemote~=stop then
            self.stopRemote=stop
            scope:connect(stop.OnClientEvent,function(...)
                local values,reason=argsInfo(...)
                local seq=basic(values[3]) -- RushStop(reason,character,sequence)
                local a=self.rush
                if not a or not a.ackAt then return end
                local nowStop=os.clock()
                local elapsed= a.requestAt and nowStop-a.requestAt
                local seqMatched=seq~=nil and a.sequence~=nil and seq==a.sequence
                local candidate=reason=="killerstun" and seqMatched and elapsed and elapsed<2.90
                if reason=="charged" and a.burstRequestedAt then
                    self.burstFinishedAge=nowStop-a.burstRequestedAt
                    hub:record("shield.burst-stop-feedback",{sinceNativeCharge=self.burstFinishedAge,
                        requestedDuration=motionEnabled() and 4 or 3,
                        note="remote feedback latency included; not authoritative duration"},true)
                end
                if candidate then self.serverEarlyReceipt=true end
                self.lastAge=elapsed or (nowStop-a.ackAt)
                self.last=reason=="killerstun" and
                    (candidate and "EARLY killerstun feedback; verify survivor release"
                    or "killerstun feedback; early timing unverified")
                    or ("Rush stopped: "..tostring(reason or "unknown"))
                hub:record("shield.early-stop",{reason=reason or "unknown",sequenceMatched=seqMatched,
                    sinceRequest=elapsed,sinceAck=nowStop-a.ackAt,nativeControls=true,
                    candidateEarlyServerFeedback=candidate==true,target=a.target},true)
                a.ended=true
                a.endAt=nowStop
            end)
        end
    end

    -- Potassium provides getgc and debug.getupvalues/setupvalue. The native
    -- RiotShieldClient.start snapshots STUN_READY_TIME, so writing just the
    -- RiotShieldHitbox table cannot change an already live controller.
    -- Only exact source-matched closures with a unique numeric 3-second
    -- upvalue and a guard/cue-specific bytecode signature are ever changed.
    -- No generic 'replace every 3' or global engine hook.
    -- Each original timing value is captured by the native item controller.
    -- We modify only exact-source, signature-matched numeric upvalues. The
    -- fallback is the replicated configuration table, not a guessed global hook.
    function o:patchNativeClosures(now)
        if now < self.nextGc then return end
        self.nextGc=now+4.5
        local enabled,selected=settings()
        local motion=motionEnabled()
        local d=debug
        -- Restore only the scoped native closures whose individual options
        -- were disabled; do not leave a stale 3s ramp / 4s burst behind.
        for fn,entries in pairs(self.nativePatches) do
            for idx,entry in pairs(entries) do
                local keep=(entry.kind=="ramp" or entry.kind=="burst") and motion
                    or (entry.kind=="guard" or entry.kind=="cue") and enabled and selected<3
                if not keep then
                    if d and type(d.getupvalue)=="function" and type(d.setupvalue)=="function" then
                        local okNow,current=pcall(d.getupvalue,fn,idx)
                        if okNow and current==entry.last then
                            pcall(d.setupvalue,fn,idx,entry.original)
                        end
                    end
                    entries[idx]=nil
                end
            end
            if not next(entries) then self.nativePatches[fn]=nil end
        end
        if ((not enabled or selected>=3) and not motion) or not hub:roundActive() then
            self.liveGuardCount,self.liveCueCount,self.liveRampCount,self.liveBurstCount=0,0,0,0
            return
        end
        local getGC=hub:api("getgc")
        if not getGC or not d or type(d.getinfo)~="function"
            or type(d.getconstants)~="function"
            or type(d.getupvalues)~="function"
            or type(d.getupvalue)~="function"
            or type(d.setupvalue)~="function" then
            self.introspectionError="Native closure introspection unavailable"
            return
        end
        local ok,heap=pcall(getGC,false)
        if not ok or type(heap)~="table" then self.introspectionError="getgc failed" return end
        local checked,candidates=0,0
        for _,fn in ipairs(heap) do
            if type(fn)=="function" and checked<48000 then
                checked+=1
                local good,info=pcall(d.getinfo,fn)
                if good and type(info)=="table" then
                    local source=tostring(info.source or info.short_src or "")
                    if source:find("RiotShieldClient",1,true) then
                        local got,constants=pcall(d.getconstants,fn)
                        if got and type(constants)=="table" then
                            local flags={}
                            for _,v in pairs(constants) do
                                if type(v)=="string" then flags[v]=true end
                            end
                            local hasClock=flags.clock==true
                            local hasFire=flags.FireServer==true
                            local hasOffset=flags.Offset==true
                            local hasCue=flags.UIGradient==true or flags.element==true
                                or flags.Create==true or flags.TweenInfo==true
                            local hasRush=flags.RushVelocity==true
                            local hasVector=flags.VectorVelocity==true
                            local hasBurst=flags.chargeEndlag==true or flags.charged==true
                                or flags.CHARGE_TIME==true
                            local candidatesFor={}
                            if enabled and selected<3 and hasClock and hasFire and not hasBurst then
                                candidatesFor[#candidatesFor+1]={kind="guard",old=3,new=selected}
                            elseif enabled and selected<3 and hasOffset and hasCue then
                                candidatesFor[#candidatesFor+1]={kind="cue",old=3,new=selected}
                            end
                            if motion and hasRush and (hasVector or hasClock)
                                and not hasBurst and not hasFire then
                                candidatesFor[#candidatesFor+1]={kind="ramp",old=4,new=3}
                            end
                            if motion and hasBurst and hasClock and not hasFire then
                                candidatesFor[#candidatesFor+1]={kind="burst",old=3,new=4}
                            end
                            if #candidatesFor==1 then
                                candidates+=1
                                local rule=candidatesFor[1]
                                local entries=self.nativePatches[fn]
                                if entries then
                                    for idx,entry in pairs(entries) do
                                        local valueOk,v=pcall(d.getupvalue,fn,idx)
                                        if valueOk and v==entry.last and entry.kind==rule.kind then
                                            local target=rule.new
                                            if self.rush and not self.rush.ended and rule.kind=="guard" then
                                                target=self.rush.target or selected
                                            end
                                            if target~=entry.last then
                                                local wrote=pcall(d.setupvalue,fn,idx,target)
                                                local readBack,actual=pcall(d.getupvalue,fn,idx)
                                                if wrote and readBack and actual==target then entry.last=target end
                                            end
                                        end
                                    end
                                else
                                    local upsOk,ups=pcall(d.getupvalues,fn)
                                    if upsOk and type(ups)=="table" then
                                        local matches,idx=0,nil
                                        for n,v in pairs(ups) do
                                            if type(n)=="number" and v==rule.old then matches+=1 idx=n end
                                        end
                                        if matches==1 then
                                            local target=rule.new
                                            local wrote=pcall(d.setupvalue,fn,idx,target)
                                            local readBack,actual=pcall(d.getupvalue,fn,idx)
                                            if wrote and readBack and actual==target then
                                                self.nativePatches[fn]={[idx]={
                                                    original=rule.old,last=target,kind=rule.kind
                                                }}
                                                hub:record("shield.native-timer-upvalue",{
                                                    kind=rule.kind,
                                                    from=rule.old,to=target,
                                                    readbackVerified=true,source="RiotShieldClient"},true)
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        local counts={guard=0,cue=0,ramp=0,burst=0}
        for _,entries in pairs(self.nativePatches) do
            for _,entry in pairs(entries) do counts[entry.kind]+=1 end
        end
        self.liveGuardCount,self.liveCueCount=counts.guard,counts.cue
        self.liveRampCount,self.liveBurstCount=counts.ramp,counts.burst
        self.scanCount+=1 self.scanCandidates=candidates
        hub:record("shield.native-timing-scan",{
            guard=counts.guard,cue=counts.cue,ramp=counts.ramp,burst=counts.burst,
            candidates=candidates,scanned=checked},false)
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
        if now<self.next then return end
        self.next=now+.1
        self:patch(now)
        self:patchNativeClosures(now)
        self:bind(now)
        self:observeCooldown(now)
        local a=self.rush
        if a and (a.character~=hub.player.Character or
            (a.ended and now-a.endAt>1) or (a.ackAt and now-a.ackAt>37)) then self.rush=nil end
    end
    -- Writes the real shield readiness UIGradient (NOT the item recharge bar).
    -- Active native Tween can still compete; this is deliberately a client test.
    function o:draw(now)
        local enabled,seconds=settings()
        if not enabled or seconds>=3 or not self.configPatched then return end
        local a=self.rush
        if not a or not a.ackAt or a.ended or a.character~=hub.player.Character then return end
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
        local progress=math.clamp((now-a.ackAt)/t,0,1)
        local y=.95-.9*progress
        if pcall(function() a.gradient.Offset=Vector2.new(0,y) end) then self.uiWrites+=1 end
    end
    function o:status()
        local enabled,seconds=settings()
        local a=self.rush
        return {enabled=enabled,selectedSeconds=seconds,stage=self.stage,
            clientModulePatched=self.configPatched,activeNativeGatePatched=self.liveGuardCount>0,
            nativeCuePatches=self.liveCueCount,
            motionConfigured=motionEnabled(),motionModulePatched=self.motionTablePatched,
            normalRampTarget=motionEnabled() and 3 or 4,
            burstDurationTarget=motionEnabled() and 4 or 3,
            liveRampPatches=self.liveRampCount,liveBurstPatches=self.liveBurstCount,
            serverCooldownValue=self.cooldownRaw,cooldownSource=self.cooldownOrigin,
            cooldownUiSamples=self.cooldownSamples,lastCooldownBarScale=self.lastCooldownBar,
            cooldownUiFilledAfterAck=self.firstBarFullAt,
            serverEarlyFeedback=self.serverEarlyReceipt,earlyServerFeedback=self.serverEarlyReceipt,
            lastBurstFeedbackAge=self.burstFinishedAge,
            nativeGuiWrites=self.uiWrites,lastOutcome=self.last,lastStunAge=self.lastAge,
            scans=self.scanCount,candidates=self.scanCandidates,
            inspectionError=self.introspectionError,
            current=a and {acknowledged=a.ackAt~=nil,nativeControls=true,
                target=a.target,sequenceKnown=a.sequence~=nil} or nil}
    end
    scope:add(function() o:restore() end)
    return o
end
return M

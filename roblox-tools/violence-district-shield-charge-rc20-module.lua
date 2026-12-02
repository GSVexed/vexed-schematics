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
        configPatched=false,serverEarlyReceipt=false,
        nextGc=0,liveGuardCount=0,liveCueCount=0,scanCount=0,scanCandidates=0,
        nativePatches=setmetatable({},{__mode="k"}),introspectionError=nil}
    local function settings()
        return hub.cfg.assist.shieldCharge==true, math.clamp(hub.cfg.assist.shieldChargeSeconds or 1.5,1,3)
    end
    local function shieldRemotes()
        local r=S.Replicated:FindFirstChild("Remotes")
        local i=r and r:FindFirstChild("Items")
        return i and i:FindFirstChild("Riot Shield")
    end
    function o:restore()
        if self.config and self.original and self.lastWritten
            and self.config.STUN_READY_TIME==self.lastWritten then
            pcall(function() self.config.STUN_READY_TIME=self.original end)
        end
        self.config,self.original,self.lastWritten=nil,nil,nil
        self.configPatched=false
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
        self.liveGuardCount,self.liveCueCount=0,0
    end
    function o:patch(now)
        if now<self.nextModule then return end
        self.nextModule=now+.65
        local enabled,seconds=settings()
        if not enabled then self:restore() self.stage="disabled" return end
        local modules=S.Replicated:FindFirstChild("Modules")
        local items=modules and modules:FindFirstChild("Items")
        local riot=items and items:FindFirstChild("RiotShield")
        local hitbox=riot and riot:FindFirstChild("RiotShieldHitbox")
        if not hitbox or not hitbox:IsA("ModuleScript") then self.stage="waiting for RiotShieldHitbox" return end
        local ok,cfg=pcall(require,hitbox)
        if not ok or type(cfg)~="table" or not validNumber(cfg.STUN_READY_TIME) then
            self.stage="native table unavailable" return
        end
        if cfg~=self.config then
            self:restore()
            self.config,self.original=cfg,cfg.STUN_READY_TIME
        end
        local good=pcall(function() cfg.STUN_READY_TIME=seconds end)
        self.configPatched=good and cfg.STUN_READY_TIME==seconds
        if self.configPatched then
            self.lastWritten=seconds
            self.stage=self.liveGuardCount>0 and "native client gate and config patched" or "client config patched; checking active native gate"
        else self.stage="native table rejected write" end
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
            hub:record("shield.early-native-charge",{sameSequence=a~=nil and a.sequence==basic(args[2]),
                ageFromRequest=a and a.requestAt and now-a.requestAt or nil,
                ageFromAck=a and a.ackAt and now-a.ackAt or nil},true)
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
                if values[1]==false then self.last="Server denied rush" return end
                if values[1]~=true or values[3]~=hub.player.Character then return end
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
    function o:patchNativeClosures(now)
        if now < self.nextGc then return end
        self.nextGc=now+4.5
        local enabled,selected=settings()
        if not enabled or selected>=3 or not hub:roundActive() then return end
        local getGC=hub:api("getgc")
        local d=debug
        if not getGC or not d or type(d.getinfo)~="function"
            or type(d.getconstants)~="function"
            or type(d.getupvalues)~="function"
            or type(d.getupvalue)~="function"
            or type(d.setupvalue)~="function" then
            self.introspectionError="Live native closure APIs unavailable"
            return
        end
        local ok,heap=pcall(getGC,false)
        if not ok or type(heap)~="table" then
            self.introspectionError="getgc failed" return
        end
        local checked,guard,cues,candidates=0,0,0,0
        for _,fn in ipairs(heap) do
            if type(fn)=="function" and checked<48000 then
                checked+=1
                local good,info=pcall(d.getinfo,fn)
                if good and type(info)=="table" then
                    local source=tostring(info.source or info.short_src or "")
                    if source:find("RiotShieldClient",1,true) then
                        local got,constants=pcall(d.getconstants,fn)
                        if got and type(constants)=="table" then
                            local hasClock,hasFire,hasOffset,hasTween,hasGui=false,false,false,false,false
                            for _,v in pairs(constants) do
                                if type(v)=="string" then
                                    if v=="clock" then hasClock=true
                                    elseif v=="FireServer" then hasFire=true
                                    elseif v=="Offset" then hasOffset=true
                                    elseif v=="Create" or v=="TweenInfo" then hasTween=true
                                    elseif v=="UIGradient" or v=="element" then hasGui=true end
                                end
                            end
                            local kind
                            if hasClock and hasFire then kind="guard"
                            elseif hasOffset and (hasTween or hasGui) then kind="cue" end
                            if kind then
                                candidates+=1
                                local upsOk,ups=pcall(d.getupvalues,fn)
                                if upsOk and type(ups)=="table" then
                                    local matching=0
                                    local soleIndex
                                    for index,value in pairs(ups) do
                                        if type(index)=="number" and value==3 then
                                            matching+=1 soleIndex=index
                                        end
                                    end
                                    local oldEntries=self.nativePatches[fn]
                                    if oldEntries then
                                        for idx,entry in pairs(oldEntries) do
                                            local valueOk,value=pcall(d.getupvalue,fn,idx)
                                            if valueOk and value==entry.last then
                                                local desired=self.rush and not self.rush.ended
                                                    and self.rush.target or selected
                                                if desired~=entry.last then
                                                    local wrote=pcall(d.setupvalue,fn,idx,desired)
                                                    local verify,v=pcall(d.getupvalue,fn,idx)
                                                    if wrote and verify and v==desired then entry.last=desired end
                                                end
                                            end
                                        end
                                    elseif matching==1 then
                                        local desired=self.rush and not self.rush.ended
                                            and self.rush.target or selected
                                        local wrote=pcall(d.setupvalue,fn,soleIndex,desired)
                                        local verify,value=pcall(d.getupvalue,fn,soleIndex)
                                        if wrote and verify and value==desired then
                                            self.nativePatches[fn]={[soleIndex]={original=3,last=desired,kind=kind}}
                                            hub:record("shield.native-upvalue-patched",
                                                {kind=kind,readySeconds=desired,
                                                 source="verified-RiotShieldClient",
                                                 verifiedReadback=true},true)
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        for _,entries in pairs(self.nativePatches) do
            for _,entry in pairs(entries) do
                if entry.kind=="guard" then guard+=1 else cues+=1 end
            end
        end
        self.liveGuardCount,self.liveCueCount=guard,cues
        self.scanCount+=1
        self.scanCandidates=candidates
        if guard>0 then
            self.stage="native guard patched (server validation pending)"
        elseif candidates>0 then
            self.stage="matching client closures found; active gate unconfirmed"
        else
            self.stage="native active closure not found; table patch only"
        end
        hub:record("shield.native-closure-scan",{guard=guard,cues=cues,
            candidates=candidates,scanned=checked},false)
    end
    function o:step(now)
        if now<self.next then return end
        self.next=now+.1
        self:patch(now)
        self:patchNativeClosures(now)
        self:bind(now)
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
            serverEarlyFeedback=self.serverEarlyReceipt,earlyServerFeedback=self.serverEarlyReceipt,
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

-- VD experimental Riot Shield charge control, client-only. Never for other universes.
-- Returns a mountable module; the server still decides whether a stun occurs.
local M={}
local function validNumber(n) return type(n)=="number" and n==n and math.abs(n)<math.huge end
local function basic(v)
    if type(v)=="string" or type(v)=="boolean" or type(v)=="number" then return v end
end
function M.mount(hub)
    local S,scope=hub.S,hub.scope:child()
    local o={scope=scope,next=.0,nextModule=0,nextRemotes=0,config=nil,original=nil,lastWritten=nil,
        rush=nil,remote=nil,resultRemote=nil,stopRemote=nil,requests=0,uiWrites=0,
        stage="preparing",last="No attempt observed",lastAge=nil,
        configPatched=false,serverEarlyReceipt=false}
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
            self.stage="config patched (running gate may still be 3s)"
        else self.stage="native table rejected write" end
    end
    function o:onOutgoing(kind,args)
        local character=hub.player.Character
        if not character or args[1]~=character then return end
        local now=os.clock()
        if kind=="rush" then
            self.rush={character=character,sequence=basic(args[2]),requestAt=now,
                ackAt=nil,earlySent=false,ended=false,source="outgoing"}
            self.last="Rush request observed"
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
        local charge=r:FindFirstChild("Charge")
        if charge and charge:IsA("RemoteEvent") then self.remote=charge end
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
                    a={character=hub.player.Character,sequence=seq,source="receipt-only",earlySent=false}
                    self.rush=a
                end
                a.ackAt=nowAck
                if not a.sequence then a.sequence=seq end
                local enabled,target=settings()
                a.target=enabled and target or 3
                self.last="Rush accepted; H requests experimental early charge"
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
                    sinceRequest=elapsed,sinceAck=nowStop-a.ackAt,earlyRequested=a.earlySent,
                    candidateEarlyServerFeedback=candidate==true,target=a.target},true)
                a.ended=true
                a.endAt=nowStop
            end)
        end
    end
    function o:request()
        local enabled,seconds=settings()
        local a=self.rush
        if not enabled or hub.cfg.menuVisible or not hub:roundActive() then return false end
        if not a or not a.ackAt or a.ended or a.earlySent or a.sequence==nil
            or a.character~=hub.player.Character then
            self.last="No accepted shield rush with a matching serial" return false
        end
        local elapsed=os.clock()-a.ackAt
        local target=a.target or seconds
        if elapsed<target then
            self.last=string.format("Charging: %.2f/%.2f seconds",elapsed,target)
            return false
        end
        if elapsed>=3 then self.last="Use normal in-game Charge after 3s" return false end
        if not self.remote or not self.remote:IsDescendantOf(S.Replicated) then
            self.last="Native Charge remote unavailable" return false
        end
        -- Only one user-requested native Charge per native rush. The server
        -- may refuse it; we do not forge a stun outcome or trust a GUI animation.
        a.earlySent=true
        local now=os.clock()
        local ok,err=pcall(function() self.remote:FireServer(a.character,a.sequence) end)
        self.requests+=1
        self.last=ok and "Early Charge sent; server stun NOT YET confirmed" or "Early Charge request failed"
        hub:record("shield.early-manual-charge",{ackAge=elapsed,
            requestAge=a.requestAt and now-a.requestAt or nil,target=target,
            sent=ok,error=ok and nil or tostring(err):sub(1,100)},true)
        return ok
    end
    scope:connect(S.Input.InputBegan,function(input,processed)
        if processed or input.KeyCode~=Enum.KeyCode.H or S.Input:GetFocusedTextBox() then return end
        self:request()
    end)
    function o:step(now)
        if now<self.next then return end
        self.next=now+.1
        self:patch(now)
        self:bind(now)
        local a=self.rush
        if a and (a.character~=hub.player.Character or
            (a.ended and now-a.endAt>1) or (a.ackAt and now-a.ackAt>37)) then self.rush=nil end
    end
    -- Writes the real shield readiness UIGradient (NOT the item recharge bar).
    -- Active native Tween can still compete; this is deliberately a client test.
    function o:draw(now)
        local enabled,seconds=settings()
        if not enabled or seconds>=3 then return end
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
            clientModulePatched=self.configPatched,activeNativeGateVerified=false,
            earlyServerFeedback=self.serverEarlyReceipt,earlyRequests=self.requests,
            nativeGuiWrites=self.uiWrites,lastOutcome=self.last,lastStunAge=self.lastAge,
            current=a and {acknowledged=a.ackAt~=nil,earlySent=a.earlySent,
                target=a.target,sequenceKnown=a.sequence~=nil} or nil}
    end
    scope:add(function() o:restore() end)
    return o
end
return M

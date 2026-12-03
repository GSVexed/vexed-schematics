-- A generation token pairs each synthetic down with its own backend/up.
-- Native held inputs are never acquired; delayed releases cannot lift a newer press.
local Inputs = {}
function Inputs.keyName(key)
    if type(key)=="string" then return key end
    local ok,name=pcall(function() return key.Name end)
    return ok and type(name)=="string" and name or nil
end
function Inputs.new(adapter)
    local self={slots={},serial=0,closed=false,stats={pressed=0,released=0,blocked=0,failed=0}}
    local clock=adapter.clock or os.clock
    local retryInterval,maxReleaseAttempts=.05,4
    local function tryRelease(name,slot,now,force,final)
        if self.slots[name]~=slot or slot.releasing or not slot.release then return false end
        if final then
            if slot.finalRelease then return false end
            slot.finalRelease=true
        elseif (slot.releaseAttempts or 0)>=maxReleaseAttempts
            or (not force and now<(slot.nextReleaseAt or 0)) then return false end
        slot.releasing=true
        slot.releaseAttempts=(slot.releaseAttempts or 0)+1
        local ok,result=pcall(slot.release)
        slot.releasing=false
        -- A nil return is normal for executor/VIM APIs. Only an exception or
        -- explicit false reports failure; preserve that paired backend for retry.
        if ok and result~=false then
            if self.slots[name]==slot then self.slots[name]=nil end
            self.stats.released+=1
            return true
        end
        slot.nextReleaseAt=clock()+retryInterval
        self.stats.failed+=1
        return false
    end
    function self:isOwned(key)
        return self.slots[Inputs.keyName(key)]~=nil
    end
    function self:isHeld(key)
        local name=Inputs.keyName(key)
        if not name then return false end
        local ok,value=pcall(adapter.held,name)
        return not ok or value==true
    end
    function self:acquire(owner,key)
        local name=Inputs.keyName(key)
        if self.closed or type(owner)~="string" or not name or self.slots[name]
            or not adapter.allowed(owner) or self:isHeld(name) then
            self.stats.blocked+=1 return nil
        end
        self.serial+=1
        local token=self.serial
        local slot={owner=owner,token=token}
        self.slots[name]=slot
        local ok,release,accepted=pcall(adapter.press,name)
        if not ok or type(release)~="function" then
            if self.slots[name]==slot then self.slots[name]=nil end
            self.stats.failed+=1 return nil
        end
        slot.release=release
        if accepted~=false then self.stats.pressed+=1 end
        -- A focus/character event can revoke a pending acquisition before its
        -- backend returns the paired up. Keep the slot until that up succeeds.
        if self.closed or slot.releaseRequested or accepted==false then
            slot.releaseRequested=true
            tryRelease(name,slot,clock(),true,self.closed)
            return nil
        end
        return token
    end
    function self:release(owner,key,token)
        local name=Inputs.keyName(key)
        local slot=name and self.slots[name]
        if not slot or slot.owner~=owner or (token and slot.token~=token) then return false end
        slot.releaseRequested=true
        return tryRelease(name,slot,clock(),false,false)
    end
    function self:releaseOwner(owner)
        local keys={}
        for key,slot in pairs(self.slots) do if slot.owner==owner then keys[#keys+1]=key end end
        for _,key in ipairs(keys) do self:release(owner,key) end
    end
    function self:releaseAll(reason,force)
        local keys={}
        for key in pairs(self.slots) do keys[#keys+1]=key end
        for _,key in ipairs(keys) do
            local slot=self.slots[key]
            if slot then
                slot.releaseRequested=true
                tryRelease(key,slot,clock(),force~=false,false)
            end
        end
        self.lastReleaseReason=reason
    end
    function self:retryPending(now)
        if self.closed then return end
        now=now or clock()
        for key,slot in pairs(self.slots) do
            if slot.releaseRequested then tryRelease(key,slot,now,false,false) end
        end
    end
    function self:destroy()
        if self.closed then return end
        self.closed=true
        self.lastReleaseReason="unload"
        -- Reserve one final paired up even after the automatic retry budget is
        -- exhausted. A permanently failing backend remains owned, not reported
        -- as released, and never starts an unbounded background retry loop.
        for key,slot in pairs(self.slots) do
            slot.releaseRequested=true
            tryRelease(key,slot,clock(),true,true)
        end
    end
    return self
end
function Inputs.mount(hub)
    local S=hub.S
    local vk={Space=32,Return=13,Tab=9,Escape=27,Backspace=8,
        LeftControl=162,RightControl=163,LeftShift=160,RightShift=161,
        LeftAlt=164,RightAlt=165,Up=38,Down=40,Left=37,Right=39,
        Zero=48,One=49,Two=50,Three=51,Four=52,Five=53,Six=54,Seven=55,Eight=56,Nine=57,
        Semicolon=186,Equals=187,Comma=188,Minus=189,Period=190,Slash=191,
        Backquote=192,LeftBracket=219,BackSlash=220,RightBracket=221,Quote=222,
        Insert=45,Delete=46,Home=36,End=35,PageUp=33,PageDown=34,CapsLock=20}
    for i=1,12 do vk["F"..i]=111+i end
    local function mouse(key) return key=="MouseButton1" and 0 or key=="MouseButton2" and 1 or nil end
    local function held(key)
        local button=mouse(key)
        if button~=nil then return S.Input:IsMouseButtonPressed(Enum.UserInputType[key]) end
        local code=Enum.KeyCode[key]
        return not code or code==Enum.KeyCode.Unknown or S.Input:IsKeyDown(code)
    end
    local function press(key)
        local button=mouse(key)
        local down,up
        if button~=nil then
            down,up=hub:api(button==0 and "mouse1press" or "mouse2press"),hub:api(button==0 and "mouse1release" or "mouse2release")
        else
            local code=vk[key] or (#key==1 and key:match("^[%a%d]$") and string.byte(key:upper()))
            local kp,kr=hub:api("keypress"),hub:api("keyrelease")
            if code and kp and kr then down=function() return kp(code) end up=function() return kr(code) end end
        end
        if down and up then
            local ok,result=pcall(down)
            if ok and result~=false then return up end
            -- A failing backend may have pressed before throwing; pair its release.
            local cleared,released=pcall(up)
            if not cleared or released==false then return up,false end
        end
        if not S.VirtualInput then return nil end
        if button~=nil then
            local at=S.Input:GetMouseLocation()
            local release=function() return S.VirtualInput:SendMouseButtonEvent(at.X,at.Y,button,false,game,0) end
            local ok,result=pcall(S.VirtualInput.SendMouseButtonEvent,S.VirtualInput,at.X,at.Y,button,true,game,0)
            if not ok or result==false then return release,false end
            return release
        end
        local code=Enum.KeyCode[key]
        if not code or code==Enum.KeyCode.Unknown then return nil end
        local release=function() return S.VirtualInput:SendKeyEvent(false,code,false,game) end
        local ok,result=pcall(S.VirtualInput.SendKeyEvent,S.VirtualInput,true,code,false,game)
        if not ok or result==false then return release,false end
        return release
    end
    local self=Inputs.new({held=held,press=press,allowed=function(owner)
        if hub.actionOwner and hub.actionOwner.untilAt>os.clock() and hub.actionOwner.kind~=owner then return false end
        return hub.active and hub:roundActive() and hub:isFocused() and not hub.cfg.menuVisible
            and not hub.inputBlocked and not S.Input:GetFocusedTextBox()
    end})
    local scope=hub.scope:child()
    scope:connect(S.Input.WindowFocusReleased,function() self:releaseAll("focus-lost") end)
    scope:connect(hub.player.CharacterRemoving,function() self:releaseAll("character-removing") end)
    scope:connect(hub.player.CharacterAdded,function() self:releaseAll("character-added") end)
    scope:add(function() self:destroy() end)
    return self
end
return Inputs

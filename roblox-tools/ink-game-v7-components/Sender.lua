-- Vexed Ink Core 7 module Sender / 7.0.1.
if game.GameId~=7008097940 then return end
return function(deps)
local U=deps.U
local Logic=deps.Logic
local Scope=deps.Scope
local Runtime=deps.Runtime
local Index=deps.Index
local Context=deps.Context
local QTE=deps.QTE
local Cookie=deps.Cookie
local Tug=deps.Tug
local Jump=deps.Jump
local Glass=deps.Glass
local HNS=deps.HNS
local Visuals=deps.Visuals
local Engine=deps.Engine
-- Single bounded input arbiter reused from the verified 6.3.2 native-input contract.
local Sender={}
Sender.__index=Sender
local VK={Q=81,E=69,R=82,F=70,G=71,A=65,D=68,W=87,S=83,Space=32,One=49,Two=50,Three=51,Four=52}
local PADS={ButtonX=true,ButtonY=true,ButtonA=true,ButtonB=true,ButtonR2=true}
local function dispatch(self,tag,fn,...)
    if self.dispatchBusy then return false end
    self.dispatchBusy=true self.injecting=true
    local boundary
    if self.telemetry and type(self.telemetry.beginBoundary)=="function" then
        local marked,value=pcall(self.telemetry.beginBoundary,self.telemetry,tag)
        if marked then boundary=value end
    end
    local ok,reason=pcall(fn,...)
    if not ok then
        local failure={call=tag,error=tostring(reason):sub(1,700),at=os.clock()}
        self.lastNativeFailure=failure
        if self.telemetry and type(self.telemetry.nativeFailure)=="function" then
            pcall(self.telemetry.nativeFailure,self.telemetry,failure)
        end
    end
    if self.telemetry and type(self.telemetry.endBoundary)=="function" then
        pcall(self.telemetry.endBoundary,self.telemetry,boundary,ok)
    end
    self.injecting=false self.dispatchBusy=false
    return ok
end
function Sender.new(env,input,gameObject,telemetry)
    local ok,manager=pcall(function() return gameObject:GetService("VirtualInputManager") end)
    local self=setmetatable({env=env,input=input,game=gameObject,manager=ok and manager or nil,telemetry=telemetry,
        held={},reservations={},blockedUntil={},lastFailure={},running=true,serial=0,mouseOwner=nil,mouseUntil=0,focused=true,focusVerified=false,
        focusProbe=env.isrbxactive or isrbxactive},Sender)
    if type(self.focusProbe)=="function" then
        local success,focused=pcall(self.focusProbe)
        if success and type(focused)=="boolean" then self.focused=focused self.focusVerified=true end
    end
    return self
end
function Sender:reserve(owner,keys,priority,untilTime)
    for _,key in ipairs(keys) do
        local old=self.reservations[key]
        if not old or old.untilTime<os.clock() or old.owner==owner or old.priority<=priority then
            self.reservations[key]={owner=owner,priority=priority,untilTime=untilTime}
        end
    end
end
function Sender:allowed(owner,key)
    if self.dispatchBusy or not self.running or not self.focused or self.paused or
      self.input:GetFocusedTextBox() or type(self.permitted)=="function" and not self.permitted(owner) then return false end
    if self.blockedUntil[key] and self.blockedUntil[key]>os.clock() then return false end
    local lock=self.reservations[key]
    return not lock or lock.untilTime<os.clock() or lock.owner==owner
end
function Sender:_event(key,down,backend)
    if down and backend=="native" and not self.focusVerified then return false end
    if key=="Mouse1" or key=="Mouse2" then
        local second=key=="Mouse2"
        if not second then self.expectedButton={down=down,untilTime=os.clock()+0.15} end
        if backend=="virtual" then
            local p=self.input:GetMouseLocation()
            return dispatch(self,"virtual:"..key..(down and ":down" or ":up"),function() self.manager:SendMouseButtonEvent(p.X,p.Y,second and 1 or 0,down,self.game,0) end)
        end
        local press,release
        if second then press=self.env.mouse2press or mouse2press release=self.env.mouse2release or mouse2release
        else press=self.env.mouse1press or mouse1press release=self.env.mouse1release or mouse1release end
        if down and (type(press)~="function" or type(release)~="function") then return false end
        local fn=down and press or release
        return type(fn)=="function" and dispatch(self,"native:"..key..(down and ":down" or ":up"),fn)
    end
    if backend=="virtual" then return dispatch(self,"virtual:"..key..(down and ":down" or ":up"),function() self.manager:SendKeyEvent(down,Enum.KeyCode[key],false,self.game) end) end
    local press,release=self.env.keypress or keypress,self.env.keyrelease or keyrelease
    if down and (type(press)~="function" or type(release)~="function") then return false end
    local fn=down and press or release
    return type(fn)=="function" and VK[key] and dispatch(self,"native:"..key..(down and ":down" or ":up"),fn,VK[key])
end
function Sender:cleanupLater()
    if self.cleanupQueued or not next(self.held) then return end
    self.cleanupQueued=true
    self.cleanupUntil=self.cleanupUntil or os.clock()+1.5
    task.delay(0.05,function()
        self.cleanupQueued=false
        self:tick()
        if not next(self.held) then self.cleanupUntil=nil
        elseif os.clock()<self.cleanupUntil then self:cleanupLater()
        elseif not self.cleanupWarned then
            self.cleanupWarned=true
            warn("[INK] Native input release remains pending")
        end
    end)
end
function Sender:release(key)
    local row=self.held[key]
    if not row then return true end
    local ok=self:_event(key,false,row.backend)
    if ok then
        if row.releasePending and self.telemetry then self.telemetry:record(row.owner,"release_recovered",{key=key,retries=row.retries or 0}) end
        self.held[key]=nil
        if self.lastError=="Input release pending" then
            local pending=false for _,other in pairs(self.held) do if other.releasePending then pending=true end end
            if not pending then self.lastError=nil end
        end
    else
        row.releasePending=true row.retries=(row.retries or 0)+1 row.expires=os.clock()+0.05
        self.lastError="Input release pending"
        if self.telemetry and row.retries==1 then self.telemetry:record(row.owner,"release_failed",{key=key}) end
        self:cleanupLater()
    end
    return ok==true
end
function Sender:releaseOwner(owner)
    local keys={}
    for key,row in pairs(self.held) do if row.owner==owner then keys[#keys+1]=key end end
    for _,key in ipairs(keys) do self:release(key) end
    for key,row in pairs(self.reservations) do if row.owner==owner then self.reservations[key]=nil end end
    if self.mouseOwner==owner then self.mouseOwner=nil end
end
function Sender:down(owner,key,lease)
    if not self:allowed(owner,key) or not (VK[key] or PADS[key] or key=="Mouse1" or key=="Mouse2") then return false end
    local old=self.held[key]
    if old then
        if old.owner~=owner or old.releasePending then return false end
        old.expires=os.clock()+(lease or 0.12) return true
    end
    if key=="Mouse1" or key=="Mouse2" then
        local button=key=="Mouse2" and Enum.UserInputType.MouseButton2 or Enum.UserInputType.MouseButton1
        if self.input:IsMouseButtonPressed(button) then return false end
    elseif self.input:IsKeyDown(Enum.KeyCode[key]) then return false end
    local backend=self.manager and "virtual" or "native"
    local ok=self:_event(key,true,backend)
    if not ok and backend=="virtual" and (VK[key] or key=="Mouse1" or key=="Mouse2") then backend="native" ok=self:_event(key,true,backend) end
    if not ok then
        self.lastError="Input backend unavailable" self.blockedUntil[key]=os.clock()+0.15
        if self.telemetry and os.clock()-(self.lastFailure[owner] or -10)>2 then
            self.lastFailure[owner]=os.clock() self.telemetry:record(owner,"input_unavailable",{key=key})
        end
        return false
    end
    self.serial+=1
    self.held[key]={owner=owner,backend=backend,expires=os.clock()+(lease or 0.12),serial=self.serial}
    -- A native call can return after focus loss, pause or End. Register its
    -- key-down before immediately releasing it; otherwise it escapes cleanup.
    if not self:allowed(owner,key) then
        self:release(key)
        return false
    end
    self.lastError=nil
    return true
end
function Sender:pulse(owner,key)
    if self.held[key] then return false end
    if not self:down(owner,key,0.035) then return false end
    local serial=self.held[key].serial
    task.delay(0.035,function()
        local row=self.held[key]
        if row and row.serial==serial then self:release(key) end
    end)
    return true
end
function Sender:observe(event,phase)
    if self.injecting then return end
    local now=os.clock()
    if event.UserInputType==Enum.UserInputType.MouseMovement then
        local expected=self.expectedPointer
        local p=event.Position
        if expected and p and now<=expected.untilTime and math.abs(p.X-expected.x)<=3 and math.abs(p.Y-expected.y)<=3 then return end
    elseif event.UserInputType==Enum.UserInputType.MouseButton1 then
        local expected=self.expectedButton
        if expected and now<=expected.untilTime and expected.down==(phase=="begin") then self.expectedButton=nil return end
        if phase~="begin" then return end
    else return end
    self.pointerPauseUntil=now+0.4 self.manualPointer=true
    if self.held.Mouse1 then self:release("Mouse1") end
    self.mouseOwner=nil
end
function Sender:move(owner,x,y)
    local manual=self.pointerPauseUntil and os.clock()<self.pointerPauseUntil
        or self.input:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) and not self.held.Mouse1
    self.manualPointer=manual==true
    if manual then return false end
    if not self:allowed(owner,"Mouse1") or not U.finite(x) or not U.finite(y) then return false end
    if self.mouseOwner and self.mouseOwner~=owner and self.mouseUntil>os.clock() then return false end
    self.expectedPointer={x=math.floor(x),y=math.floor(y),untilTime=os.clock()+0.2}
    local ok=false
    if self.manager then ok=dispatch(self,"virtual:pointer",function() self.manager:SendMouseMoveEvent(math.floor(x),math.floor(y),self.game) end) end
    if not ok then
        local fn=self.env.mousemoveabs or mousemoveabs
        if type(fn)=="function" and self.focusVerified then ok=dispatch(self,"native:pointer",fn,math.floor(x),math.floor(y)) end
    end
    if ok and not self:allowed(owner,"Mouse1") then return false end
    if ok then self.mouseOwner,self.mouseUntil=owner,os.clock()+0.15 else self.lastError="Pointer movement unavailable" end
    return ok
end
function Sender:tick()
    local now=os.clock()
    local release={}
    for key,row in pairs(self.held) do if row.expires<=now then release[#release+1]=key end end
    for _,key in ipairs(release) do self:release(key) end
    for key,row in pairs(self.reservations) do if row.untilTime<=now then self.reservations[key]=nil end end
    if self.mouseUntil<=now then self.mouseOwner=nil end
end
function Sender:setFocused(value)
    self.focused=value self.focusVerified=true
    if not value then for key in pairs(self.held) do self:release(key) end end
end
function Sender:Destroy()
    self.running=false self.reservations={}
    for key in pairs(self.held) do self:release(key) end
    if next(self.held) then self:cleanupLater() end
end
return Sender
end

-- Vexed Ink V6 module Assists / 6.3.2.
if game.GameId~=7008097940 then return end
return function(deps)
local U=deps.U
local Logic=deps.Logic
local Runtime=deps.Runtime
local Index=deps.Index
local Sender=deps.Sender
local Context=deps.Context
local QTE=deps.QTE
local Cookie=deps.Cookie
local Checks=deps.Checks
local Navigation=deps.Navigation
local Glass=deps.Glass
local Visuals=deps.Visuals
local Engine=deps.Engine
local Assists={}
Assists.__index=Assists
function Assists.new(world,rep,sender,telemetry,actions,recorder)
    return setmetatable({world=world,rep=rep,sender=sender,telemetry=telemetry,actions=actions,
        balance=U.weak(),lastBreath=-10,red=nil,redAt=-10,braking=false,
        brakeHumanoid=nil,originalSpeed=nil,recorder=recorder,status={},lastJump=-10},Assists)
end
function Assists:effect(packet)
    if type(packet)~="table" then return end
    if packet.EffectName=="TrafficLight" then
        if packet.RedLight then self.red=true self.redAt=os.clock() end
        if packet.GreenLight or packet.Over or packet.Setup then self.red=false self.redAt=os.clock() end
    end
    if typeof(packet.Rope)=="Instance" and U.find(packet.Rope,"Yowut") then self.rope=packet.Rope self.previousRope=nil end
end
-- Red Light Brake v6.1.0: reversible local humanoid movement latch with exact native-operation boundaries.
-- Never bind to ContextActionService, swallow shift lock, or call Move
-- continuously at 30 Hz. The prior high-priority CAS input sink was a
-- plausible source of the user's Red Light freeze, not a confirmed cause.
function Assists:brake(value,humanoid)
    -- A native call may still be in flight when focus/unload requests release.
    -- Serialize transitions; cancellation is observed before any further native action.
    if not value then self.brakeGeneration=(self.brakeGeneration or 0)+1 end
    local generation=self.brakeGeneration or 0
    if value and self.brakeMoving then return false end
    if self.brakeBusy then
        if not value then self.brakeCancelled=true end
        return false
    end
    local function permitted()
        if generation~=(self.brakeGeneration or 0) or self.destroyed or self.brakeCancelled
            or self.sender.running==false or self.sender.paused or self.sender.focused==false then return false end
        if type(self.sender.permitted)~="function" then return true end
        local ok,allowed=pcall(self.sender.permitted,"redlight")
        return ok and allowed==true
    end
    if value and not permitted() then return false end
    if value and (not humanoid or U.get(humanoid,"Health")==nil or humanoid.Health<=0) then value=false end
    if self.braking and humanoid and self.brakeHumanoid~=humanoid then
        self:brake(false)
        if self.braking then return false end
        generation=self.brakeGeneration or 0
    end
    if value and self.releasePending then return false end
    if self.braking==value then return self.braking end
    local recorder=self.recorder
    local function mark(step,phase)
        if recorder and type(recorder.checkpoint)=="function" then
            pcall(recorder.checkpoint,"RedLightBrake",step,phase,"RedLightGreenLight")
        end
    end
    local function native(step,fn)
        mark(step,"enter")
        local ok,reason=pcall(fn)
        if not ok then
            local failure={call="RedLightBrake:"..step,error=tostring(reason):sub(1,700),at=os.clock()}
            self.lastNativeFailure=failure
            if self.telemetry and type(self.telemetry.nativeFailure)=="function" then
                pcall(self.telemetry.nativeFailure,self.telemetry,failure)
            end
        end
        mark(step,ok and "ok" or "error")
        return ok,reason
    end
    if value then
        local readOK,speed=native("WalkSpeed_read",function() return humanoid.WalkSpeed end)
        if not readOK then
            self.status.redlight="Native speed unavailable · see Diagnostics"
            return false
        end
        if not permitted() then return false end
        if not U.finite(speed) or speed<=0 then
            self.status.redlight="Native movement already stopped · no override"
            return false
        end
        self.brakeBusy=true
        self.brakeCancelled=false
        -- Own the restoration value before crossing a native boundary, including
        -- backends that mutate a property and then report an error.
        self.brakeHumanoid=humanoid
        self.originalSpeed=speed
        self.braking=true
        mark("engage","enter")
        local speedOK=native("WalkSpeed_zero",function() humanoid.WalkSpeed=0 end)
        if not speedOK then
            self.brakeBusy=false
            self:brake(false)
            mark("engage","error")
            self.status.redlight=self.braking and "Movement restore pending · see Diagnostics"
                or "Brake speed latch failed · native movement retained"
            return false
        end
        if not permitted() then
            self.brakeBusy=false
            self:brake(false)
            return false
        end
        -- A suspended Move must not delay releasing the independent speed lease.
        -- Its generation cannot engage again once release/focus/unload cancels it.
        self.brakeBusy=false
        self.brakeMoving=true
        local moveOK=native("Humanoid_Move_zero",function() humanoid:Move(Vector3.zero,false) end)
        self.brakeMoving=false
        if not moveOK then
            self:brake(false)
            mark("engage","error")
            self.status.redlight=self.braking and "Movement restore pending · see Diagnostics"
                or "Brake movement clear failed · native movement retained"
            return false
        end
        if not permitted() then
            self:brake(false)
            return false
        end
        mark("engage","ok")
        self.telemetry:record("redlight","local_brake_engaged",{})
        return true
    end
    local previous=self.brakeHumanoid
    local restore=self.originalSpeed
    if self.releasePending and os.clock()<(self.releaseRetryAt or 0) then return false end
    self.brakeBusy=true
    if not self.releasePending then mark("release","enter") end
    local ok=true
    if previous and U.get(previous,"Parent") and U.finite(restore) then
        local readOK,current=native("WalkSpeed_release_read",function() return previous.WalkSpeed end)
        ok=readOK
        if readOK and current==0 then
            ok=native("WalkSpeed_restore",function() previous.WalkSpeed=restore end)
        end
    end
    self.brakeBusy=false
    if not ok then
        local first=not self.releasePending
        self.releasePending=true
        self.releaseAttempts=(self.releaseAttempts or 0)+1
        self.releaseRetryAt=os.clock()+0.12
        self.status.redlight="Restoring native movement · retry pending"
        if first then mark("release","error") end
        if self.releaseAttempts<=6 and not self.releaseQueued then
            self.releaseQueued=true
            task.delay(0.12,function()
                self.releaseQueued=false
                if self.releasePending and self.brakeHumanoid==previous then self:brake(false) end
            end)
        end
        return false
    end
    self.braking=false
    self.brakeHumanoid=nil
    self.originalSpeed=nil
    self.releasePending=nil
    self.releaseAttempts=nil
    self.releaseRetryAt=nil
    self.brakeCancelled=nil
    mark("release","ok")
    self.telemetry:record("redlight","local_brake_released",{})
    return false
end
function Assists:manual(key)
    if key==Enum.KeyCode.Q then self.manualBreath=os.clock() end
end
function Assists:step(context,config,qteBusy,cookie,checks)
    self.status.breathing=config.breathing and "Waiting for Dalgona" or "Off"
    self.status.balance=config.balance and "Waiting for Jump Rope" or "Off"
    self.status.jump=config.jump and "Waiting for rope trajectory" or "Off"
    self.status.redlight=config.redlight and "Waiting for traffic signal" or "Off"
    local impact=U.find(context.pg,"ImpactFrames")
    if context.round~=self.previousRound then
        if context.round~="RedLightGreenLight" then self.red=nil self.redAt=-10 end
        self.previousRound=context.round
    end
    if context.round=="RedLightGreenLight" then
        local indicator=U.find(impact,"TrafficLightEmpty")
        local images=U.path(self.rep,"Effects","Images","TrafficLights")
        if indicator and images and U.visible(indicator,context.pg) then
            local red,green=U.find(images,"RedLight"),U.find(images,"GreenLight")
            if red and indicator.Image==red.Image then self.red=true self.redAt=os.clock()
            elseif green and indicator.Image==green.Image then self.red=false self.redAt=os.clock() end
        end
    end
    local stop=config.redlight and context.round=="RedLightGreenLight" and context.alive and not context.guard and context.participant~=false and context.started and self.red==true and os.clock()-self.redAt<12
    self:brake(stop,context.humanoid)
    if stop then
        local velocity=context.root and context.root.AssemblyLinearVelocity
        local moving=velocity and Vector3.new(velocity.X,0,velocity.Z).Magnitude>0.5
        if self.braking then
            self.status.redlight=moving and "Red · locally paused, still coasting" or "Red · movement paused locally"
        elseif not self.status.redlight or not self.status.redlight:find("Native movement",1,true) then
            self.status.redlight="Red · native movement control unavailable"
        end
    end
    if not context.alive or context.guard or context.participant==false or qteBusy then return end
    if context.round=="Dalgona" and config.breathing then
        local breathing=U.path(context.pg,"DalgonaUI","Breathing")
        if breathing and U.visible(breathing,context.pg) then
            local fear=cookie:fear(context)
            if not U.finite(fear) then
                self.status.breathing="Fear value unavailable · use native meter"
                return
            end
            if self.lastFear and fear<self.lastFear-2 then self.lastBreath=os.clock() self.breathPending=nil end
            self.lastFear=fear
            local since=math.max(self.lastBreath,self.manualBreath or -10,self.breathPending or -10)
            if fear>=config.fearTarget and os.clock()-since>=2.08 then
                if self.sender:pulse("breathing","Q") then self.breathPending=os.clock() self.telemetry:record("breathing","input_sent",{fear=fear}) end
            end
            self.status.breathing=("Fear %.0f%% · breath backup"):format(fear)
        end
    end
    local activeBalance=false
    if context.round=="JumpRope" and config.balance and impact and U.find(context.character,"PlayingJumpRope") then
        for indicator in pairs(checks.index.items) do
            if indicator.Name~="Indicator" then continue end
            local panel=indicator.Parent
            if not panel then continue end
            if not indicator or not U.find(panel,"ArrowLeft") or not U.find(panel,"ArrowRight") or not U.visible(panel,context.pg) then continue end
            if checks.balanceActive==false then continue end
            local row=self.balance[panel]
            if not row then row={sign=indicator.Rotation>0 and 1 or -1,last=-10,started=os.clock()} self.balance[panel]=row end
            if checks.balanceEnd and checks.balanceEnd>=row.started then continue end
            activeBalance=true
            self.status.balance="Correcting native balance prompt"
            if indicator.Rotation*row.sign<=0 then continue end
            if os.clock()-row.last>=0.15 then
                if self.sender:pulse("balance",row.sign>0 and "A" or "D") then row.last=os.clock() self.telemetry:record("balance","input_sent",{}) end
            end
        end
    end
    if config.jump and context.round=="JumpRope" and not activeBalance then self:jump(context) end
end
function Assists:jump(context)
    local rope=self.rope
    local part=rope and U.find(rope,"Yowut")
    if not part or not part.Parent or not part:IsA("BasePart") or not context.root then return end
    local now=os.clock() local current=part.CFrame
    local old=self.previousRope
    self.previousRope={cf=current,t=now}
    if not old or now-old.t<0.005 or now-old.t>0.15 then return end
    if not context.character:GetAttribute("JumpRopeZone") or not U.find(context.character,"PlayingJumpRope") or U.find(context.character,"Stun") then return end
    if context.humanoid.FloorMaterial==Enum.Material.Air or now-self.lastJump<0.65 then return end
    local dt=now-old.t
    local axis,angle=old.cf:ToObjectSpace(current):ToAxisAngle()
    if math.abs(angle)/dt>35 then self.status.jump="Rope movement discontinuity" return end
    local velocity=(current.Position-old.cf.Position)/dt
    if velocity.Magnitude<0.3 and math.abs(angle)<0.0001 then return end
    local feet=context.root.Position-Vector3.new(0,context.humanoid.HipHeight+context.root.Size.Y/2,0)
    for _,ahead in ipairs({0.18,0.24,0.3}) do
        local orientation=(current-current.Position)*CFrame.fromAxisAngle(axis,angle*ahead/dt)
        local predicted=orientation+(current.Position+velocity*ahead)
        local point=predicted:PointToObjectSpace(feet+context.root.AssemblyLinearVelocity*ahead)
        local size=part.Size/2
        if math.abs(point.X)<size.X+0.8 and math.abs(point.Z)<size.Z+0.8 and math.abs(point.Y)<size.Y+1 then
            if self.sender:pulse("jump","Space") then
                self.lastJump=now self.status.jump="Jump sent · prediction unverified"
                self.telemetry:record("jump","input_sent",{lead=ahead})
            end
            return
        end
    end
    self.status.jump="Watching native rope trajectory"
end
function Assists:Destroy()
    self.destroyed=true
    self:brake(false)
    for _,owner in ipairs({"breathing","balance","jump"}) do self.sender:releaseOwner(owner) end
end
return Assists
end

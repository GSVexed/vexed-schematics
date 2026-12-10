-- Vexed Ink Core 7 module Jump / 7.0.0.
if game.GameId~=7008097940 then return end
return function(deps)
local U=deps.U
local Logic=deps.Logic
local Scope=deps.Scope
local Runtime=deps.Runtime
local Index=deps.Index
local Sender=deps.Sender
local Context=deps.Context
local QTE=deps.QTE
local Cookie=deps.Cookie
local Tug=deps.Tug
local Glass=deps.Glass
local HNS=deps.HNS
local Visuals=deps.Visuals
local Engine=deps.Engine
local Jump={}
Jump.__index=Jump
function Jump.new(sender,telemetry)
    local self=setmetatable({sender=sender,telemetry=telemetry,states=U.weak(),status="Waiting for Jump Rope",lastJump=-10},Jump)
    self.index=Index.new(function(object) return object.Name=="Indicator" and object:IsA("GuiObject") end,32)
    return self
end
function Jump:effect(packet)
    if type(packet)=="table" and typeof(packet.Rope)=="Instance" and U.find(packet.Rope,"Yowut") then
        self.rope=packet.Rope self.previousRope=nil
    end
end
function Jump:feedback(packet)
    if type(packet)~="table" then return end
    if packet.Action=="BalanceResult" or packet.Action=="CancelBalance" then
        self.balanceEnd=os.clock() self.balanceActive=false
        self.telemetry:record("balance",packet.Action=="CancelBalance" and "cancelled" or packet.Success and "confirmed_success" or "confirmed_failure",{})
    elseif packet.Action=="StartBalance" then
        self.balanceEnd=nil self.balanceActive=true
    end
end
function Jump:prepare(context)
    local impact=U.find(context.pg,"ImpactFrames")
    self.index:setRoots(impact and {impact} or {})
end
function Jump:autoJump(context)
    local rope=self.rope
    local part=rope and U.find(rope,"Yowut")
    if not part or not part.Parent or not part:IsA("BasePart") or not context.root then self.status="Waiting for native rope" return end
    local now=os.clock() local current=part.CFrame
    local old=self.previousRope self.previousRope={cf=current,t=now}
    if not old or now-old.t<0.005 or now-old.t>0.15 then return end
    if not context.character:GetAttribute("JumpRopeZone") or not U.find(context.character,"PlayingJumpRope") or U.find(context.character,"Stun") then return end
    if context.humanoid.FloorMaterial==Enum.Material.Air or now-self.lastJump<0.65 then return end
    local dt=now-old.t
    local axis,angle=old.cf:ToObjectSpace(current):ToAxisAngle()
    if math.abs(angle)/dt>35 then self.status="Rope movement discontinuity" return end
    local velocity=(current.Position-old.cf.Position)/dt
    if velocity.Magnitude<0.3 and math.abs(angle)<0.0001 then return end
    local feet=context.root.Position-Vector3.new(0,context.humanoid.HipHeight+context.root.Size.Y/2,0)
    for _,ahead in ipairs({0.18,0.24,0.30}) do
        local orientation=(current-current.Position)*CFrame.fromAxisAngle(axis,angle*ahead/dt)
        local predicted=orientation+(current.Position+velocity*ahead)
        local point=predicted:PointToObjectSpace(feet+context.root.AssemblyLinearVelocity*ahead)
        local size=part.Size/2
        if math.abs(point.X)<size.X+0.8 and math.abs(point.Z)<size.Z+0.8 and math.abs(point.Y)<size.Y+1 then
            if self.sender:pulse("jump","Space") then
                self.lastJump=now self.status="Jump sent · result unverified"
                self.telemetry:record("jump","input_sent",{lead=ahead})
            end
            return
        end
    end
    self.status="Watching native rope trajectory"
end
function Jump:step(context,config)
    if self.destroyed or context.round~="JumpRope" then return end
    if self.pg~=context.pg or not self.preparedAt or os.clock()-self.preparedAt>=0.75 then
        self.pg=context.pg self.preparedAt=os.clock() self:prepare(context)
    end
    self.index:step(20,0.00015)
    if not context.alive or context.guard or context.participant==false or not U.find(context.character,"PlayingJumpRope") then
        self.status="Waiting for active Jump Rope" return
    end
    local activeBalance=false
    if config.balance then
        for indicator in pairs(self.index.items) do
            local panel=indicator.Parent
            if not panel or not U.find(panel,"ArrowLeft") or not U.find(panel,"ArrowRight") or not U.visible(panel,context.pg) or self.balanceActive==false then continue end
            local state=self.states[panel]
            if not state then state={sign=indicator.Rotation>0 and 1 or -1,last=-10,started=os.clock()} self.states[panel]=state end
            if self.balanceEnd and self.balanceEnd>=state.started then continue end
            activeBalance=true self.status="Correcting native balance prompt"
            if indicator.Rotation*state.sign>0 and os.clock()-state.last>=0.15 and self.sender:pulse("balance",state.sign>0 and "A" or "D") then
                state.last=os.clock() self.telemetry:record("balance","input_sent",{})
            end
        end
    end
    if config.jump and not activeBalance then self:autoJump(context) end
end
function Jump:Destroy()
    if self.destroyed then return end
    self.destroyed=true self.sender:releaseOwner("balance") self.sender:releaseOwner("jump") self.index:Destroy()
end
return Jump
end

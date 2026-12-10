-- Vexed Ink Core 7 module QTE / 7.0.1.
if game.GameId~=7008097940 then return end
return function(deps)
local U=deps.U
local Logic=deps.Logic
local Scope=deps.Scope
local Runtime=deps.Runtime
local Index=deps.Index
local Sender=deps.Sender
local Context=deps.Context
local Cookie=deps.Cookie
local Tug=deps.Tug
local Jump=deps.Jump
local Glass=deps.Glass
local HNS=deps.HNS
local Visuals=deps.Visuals
local Engine=deps.Engine
-- Round-scoped Fight/Brawl GUI adapter. Never requires or modifies the native QTE module.
local QTE={}
QTE.__index=QTE
local PC={E=true,F=true,R=true,Q=true,G=true}
local PAD={X="ButtonX",Y="ButtonY",B="ButtonB",A="ButtonA"}
function QTE.new(sender,telemetry)
    return setmetatable({sender=sender,telemetry=telemetry,history=U.weak(),attempts=U.weak(),inputs=0,passes=0,failures=0},QTE)
end
function QTE:bind(impact)
    if self.destroyed and impact then return end
    if self.impact==impact then return end
    for _,connection in ipairs(self.connections or {}) do connection:Disconnect() end
    self.impact=impact self.connections={} self.holders=U.weak()
    if not impact then return end
    -- Existing prompt can be looked up directly; do not allocate and scan thousands
    -- of unrelated UI descendants on the first QTE tick. New prompts are event-driven.
    local existing=impact:FindFirstChild("QTEHolder")
    if existing then self.holders[existing]=true end
    self.connections[1]=impact.ChildAdded:Connect(function(object) if object.Name=="QTEHolder" then self.holders[object]=true end end)
    self.connections[2]=impact.ChildRemoved:Connect(function(object) self.holders[object]=nil end)
end
function QTE:poll(context,enabled)
    if self.destroyed then return false end
    local impact=U.find(context.pg,"ImpactFrames")
    self.busy=U.find(context.character,"ActiveQTE")~=nil self.status="Waiting for prompt"
    self:bind(impact)
    local now=tick()
    local seen={}
    if impact then for holder in pairs(self.holders) do
        if holder.Name~="QTEHolder" then continue end
        local outers={}
        local children=holder:GetChildren()
        for _,o in ipairs(children) do if o:IsA("GuiObject") and o.Name=="OuterRingTemplate" then outers[o.ZIndex]=o end end
        local latest,ambiguous={},{}
        for _,inner in ipairs(children) do
            local text=U.get(U.path(inner,"QTEMain","Button","Inner","Info"),"Text")
            local key=PC[text] and text or PAD[text]
            local started=inner:GetAttribute("StartedAt")
            if key and U.finite(started) then
                local previous=latest[key]
                if not previous or started>previous.started then latest[key]={inner=inner,started=started} ambiguous[key]=false
                elseif started==previous.started then ambiguous[key]=true end
            end
        end
        for _,inner in ipairs(children) do
            if not inner:IsA("GuiObject") then continue end
            local outer=outers[inner.ZIndex-1]
            local label=U.path(inner,"QTEMain","Button","Inner","Info")
            local text=U.get(label,"Text")
            local key=PC[text] and text or PAD[text]
            local started=inner:GetAttribute("StartedAt")
            if not outer or not key or not U.finite(started) then continue end
            seen[inner]=true
            local state=self.attempts[inner]
            if not state or state.started~=started then
                state={started=started,key=key,samples={},first=now}
                self.attempts[inner]=state
                self.telemetry:record("qte","detected",{key=key})
            end
            local failed=inner:GetAttribute("Failed")==true
            local pressed=outer:GetAttribute("PressedOnce")==true
            if failed or pressed then
                if not state.result then
                    state.result=state.sent and (failed and "local_fail" or "local_pass") or (failed and "unanswered_failure" or "other_input_observed")
                    if state.sent then if failed then self.failures+=1 else self.passes+=1 end end
                    self.telemetry:record("qte",state.result,{key=key})
                end
                continue
            end
            if inner:GetAttribute("Tweening") or not U.visible(inner,context.pg) or not U.visible(outer,context.pg) then continue end
            self.busy=true
            self.sender:reserve("qte",{key},100,os.clock()+0.12)
            local size=outer.Size.X.Scale
            local samples=state.samples
            if #samples==0 or now>samples[#samples].t then
                samples[#samples+1]={t=now,size=size}
                if #samples>7 then table.remove(samples,1) end
            end
            local duration=Logic.ringDuration(samples,started)
            if not duration then self.status="Reading prompt timing" continue end
            local ratio=(now-started)/duration
            self.status=enabled and "Timing matching keys" or "Manual prompt · helpers paused"
            if enabled and latest[key] and latest[key].inner==inner and not ambiguous[key] and context.alive and not (context.started and context.participant==false) and not state.sent and Logic.inWindow(ratio,1/2.15,1/1.75) then
                if self.sender:pulse("qte",key) then
                    state.sent=true self.inputs+=1
                    self.telemetry:record("qte","input_sent",{key=key,ratio=ratio,duration=duration})
                end
            end
        end
    end end
    for inner,state in pairs(self.attempts) do
        if not seen[inner] and not state.closed then
            state.closed=true
            if state.sent and not state.result then self.telemetry:record("qte","outcome_unknown",{key=state.key}) end
            if not state.sent and not state.result then self.telemetry:record("qte","unanswered_or_cancelled",{key=state.key}) end
        end
    end
    return self.busy
end
function QTE:Destroy() self.destroyed=true self:bind(nil) self.sender:releaseOwner("qte") self.attempts={} end
return QTE
end

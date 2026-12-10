-- Vexed Ink Core 7 module Logic / 7.0.1.
if game.GameId~=7008097940 then return end
return function(deps)
local U=deps.U
local Scope=deps.Scope
local Runtime=deps.Runtime
local Index=deps.Index
local Sender=deps.Sender
local Context=deps.Context
local QTE=deps.QTE
local Cookie=deps.Cookie
local Tug=deps.Tug
local Jump=deps.Jump
local Glass=deps.Glass
local HNS=deps.HNS
local Visuals=deps.Visuals
local Engine=deps.Engine
local Logic={}
function Logic.angleError(angle,goal) return (angle-goal+180)%360-180 end
function Logic.inWindow(ratio,lower,upper)
    return U.finite(ratio) and U.finite(lower) and U.finite(upper) and lower<upper and ratio>=lower+(upper-lower)*0.12 and ratio<upper-(upper-lower)*0.04
end
function Logic.ringDuration(samples,started)
    if #samples<2 then return nil end
    local first,last=samples[1],samples[#samples]
    local dt=last.t-first.t
    if dt<0.008 or first.size<=last.size or last.size<0 then return nil end
    local slope=(last.size-first.size)/dt
    local duration=(last.t-started)-last.size/slope
    if not U.finite(duration) or duration<0.15 or duration>120 then return nil end
    local tolerance=math.max(first.size*0.012,0.00001)
    for _,sample in ipairs(samples) do
        if math.abs(sample.size-(first.size+slope*(sample.t-first.t)))>tolerance then return nil end
    end
    return duration
end
return Logic
end

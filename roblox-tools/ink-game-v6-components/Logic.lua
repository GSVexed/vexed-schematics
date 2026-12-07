-- Vexed Ink V6 module Logic / 6.3.2.
if game.GameId~=7008097940 then return end
return function(deps)
local U=deps.U
local Runtime=deps.Runtime
local Index=deps.Index
local Sender=deps.Sender
local Context=deps.Context
local QTE=deps.QTE
local Cookie=deps.Cookie
local Checks=deps.Checks
local Assists=deps.Assists
local Navigation=deps.Navigation
local Glass=deps.Glass
local Visuals=deps.Visuals
local Engine=deps.Engine
local Logic={}
local healthColours={Color3.fromRGB(164,215,166),Color3.fromRGB(237,195,111),Color3.fromRGB(232,125,119)}
function Logic.angleError(angle,goal) return (angle-goal+180)%360-180 end
function Logic.angleHit(angle,goal,margin)
    return U.finite(angle) and U.finite(goal) and math.abs(Logic.angleError(angle,goal))<=margin
end
function Logic.inWindow(ratio,lower,upper)
    if not U.finite(ratio) or not U.finite(lower) or not U.finite(upper) or lower>=upper then return false end
    return ratio>=lower+(upper-lower)*0.12 and ratio<upper-(upper-lower)*0.04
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
function Logic.roomScore(room,required,timeLeft,speed)
    if not room or not U.finite(required) or required<1 or not room.distance then return nil end
    if room.blocked then return nil end
    local eta=room.distance/math.max(1,speed or 16)+0.8
    if timeLeft and eta>=timeLeft then return nil end
    local count=room.count or 0
    local after=count+(room.localInside and 0 or 1)
    if after>required then return nil end
    local missing=required-after
    return 100-missing*17-room.distance*0.22-(room.doorKnown and 0 or 4),eta
end
function Logic.nearest(points,position,used)
    local best,distance
    for i,point in ipairs(points) do
        if not used or not used[i] then
            local d=(point-position).Magnitude
            if not distance or d<distance then best,distance=i,d end
        end
    end
    return best,distance
end
function Logic.health(health,maximum)
    local p=(tonumber(health) or 0)/math.max(1,tonumber(maximum) or 100)
    if p>0.65 then return healthColours[1] end
    if p>0.3 then return healthColours[2] end
    return healthColours[3]
end
function Logic.balanceKey(position,velocity)
    if not U.finite(position) or not U.finite(velocity) then return nil end
    local desired=math.clamp((0.5-position)*3,-0.6,0.6)
    local error=desired-velocity
    if error>0.18 then return "D" end
    if error< -0.2 then return "A" end
    return nil
end
return Logic
end

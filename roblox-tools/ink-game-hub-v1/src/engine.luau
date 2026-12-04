local Engine={}
Engine.__index=Engine
function Engine.new()
    return setmetatable({prompts=setmetatable({}, {__mode="k"}),lastBreath=-math.huge,
        balance=setmetatable({}, {__mode="k"})},Engine)
end
function Engine:qte(prompt,now)
    if not prompt or not prompt.id or not prompt.visible or not prompt.key then return nil end
    local ratio,lower,upper=prompt.ratio,prompt.lower,prompt.upper
    if type(ratio)~="number" or type(lower)~="number" or type(upper)~="number" or lower>=upper then return nil end
    if ratio~=ratio or lower~=lower or upper~=upper then return nil end
    local state=self.prompts[prompt.id]
    if not state or state.key~=prompt.key or state.cycle~=prompt.cycle then
        state={key=prompt.key,cycle=prompt.cycle,pressed=false}
        self.prompts[prompt.id]=state
    end
    if state.pressed then return nil end
    -- Only use an adapter's established acceptance interval; no guessed timings.
    local margin=(upper-lower)*0.15
    if ratio>=lower+margin and ratio<=upper-(upper-lower)*0.05 then
        state.pressed=true
        state.at=now
        return prompt.key
    end
    return nil
end
function Engine:forgetPrompt(id)
    self.prompts[id]=nil
end
function Engine:breathe(active,fear,now)
    if not active or type(fear)~="number" or fear<7 or now-self.lastBreath<2.12 then return nil end
    self.lastBreath=now
    return "Q"
end
function Engine:resist(id,rotation,now)
    if not id or type(rotation)~="number" or rotation~=rotation then return nil end
    local state=self.balance[id]
    if not state then
        if math.abs(rotation)<0.2 then return nil end
        state={sign=rotation>0 and 1 or -1,last=-math.huge}
        self.balance[id]=state
    end
    if rotation*state.sign<=0 or now-state.last<0.15 then return nil end
    state.last=now
    return state.sign>0 and "A" or "D"
end
function Engine.brake(enabled,round,red,alive)
    return enabled==true and round=="RedLightGreenLight" and red==true and alive==true
end
function Engine.healthColour(health,maximum)
    local fraction=math.clamp((tonumber(health) or 0)/math.max(1,tonumber(maximum) or 100),0,1)
    if fraction>0.65 then return 0.61,0.83,0.62 end
    if fraction>0.3 then return 0.93,0.76,0.4 end
    return 0.9,0.4,0.36
end
function Engine.glassPair(firstFlag,secondFlag)
    if firstFlag==true and secondFlag~=true then return false,true end
    if secondFlag==true and firstFlag~=true then return true,false end
    return nil,nil
end
return Engine

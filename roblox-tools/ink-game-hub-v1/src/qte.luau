-- Current HBGQTE uses tick()-StartedAt >= Duration/2.15 and expires at Duration/1.75.
-- Read its active prompt state and send ordinary inputs; no hooks or result remotes.
local QTE={}
QTE.__index=QTE
local KEYS={E=true,F=true,R=true,Q=true,G=true,X=true,Y=true,A=true,B=true}
local function find(object,name)
    return object and object:FindFirstChild(name) or nil
end
local function shown(object,pg)
    local node=object
    while node and node~=pg do
        if node:IsA("GuiObject") and not node.Visible then return false end
        if node:IsA("LayerCollector") and not node.Enabled then return false end
        node=node.Parent
    end
    return node==pg
end
local function live(inner,outer,pg)
    return inner and outer and inner.Parent and outer.Parent and shown(inner,pg) and shown(outer,pg)
        and not inner:GetAttribute("Failed") and not inner:GetAttribute("Tweening") and not outer:GetAttribute("PressedOnce")
end
function QTE.new(replicated,player,world,loader)
    return setmetatable({replicated=replicated,player=player,world=world,loader=loader or require,
        history=setmetatable({}, {__mode="k"}),module=nil,moduleScript=nil,nextLoad=0,alive=true},QTE)
end
function QTE:poll()
    if not self.alive then return {},false end
    local pg=self.player:FindFirstChildOfClass("PlayerGui")
    local impact=find(pg,"ImpactFrames")
    if not impact or not find(impact,"QTEHolder") then return {},false end
    local now=tick()
    local source=find(find(self.replicated,"Modules"),"HBGQTE")
    if source~=self.moduleScript then self.module,self.moduleScript,self.nextLoad=nil,source,0 end
    if source and not self.module and now>=self.nextLoad then
        self.nextLoad=now+5
        local ok,module=pcall(self.loader,source)
        if ok and type(module)=="table" and type(module.ActiveButtons)=="table" then self.module=module end
    end
    local out,seen={},{}
    local busy=false
    if self.module then
        for key,entry in pairs(self.module.ActiveButtons) do
            if KEYS[key] and type(entry)=="table" and live(entry.Inner,entry.Outer,pg) then
                busy=true
                local duration,started=entry.Duration,entry.StartedAt
                if type(duration)=="number" and duration>0 and duration<120 and type(started)=="number" then
                    seen[entry.Inner]=true
                    out[#out+1]={id=entry.Inner,key=entry.Console and "Button"..key or key,
                        cycle=entry.Inner:GetAttribute("StartedAt") or started,visible=true,
                        ratio=(now-started)/duration,lower=1/2.15,upper=1/1.75}
                end
            end
        end
    end
    -- A separate script VM can expose a different require cache. The GUI carries
    -- StartedAt and the native linear outer-ring tween supplies the same duration.
    local templates=find(find(self.replicated,"UI"),"QTEs")
    local template=find(templates,"OuterRingTemplate")
    local initial=template and template.Size.X.Scale
    for _,holder in ipairs(impact:GetChildren()) do
        if holder.Name=="QTEHolder" then
            local children=holder:GetChildren()
            local outerByZ={}
            for _,node in ipairs(children) do
                if node:IsA("GuiObject") and node.Name=="OuterRingTemplate" then outerByZ[node.ZIndex]=node end
            end
            for _,inner in ipairs(children) do
                if not inner:IsA("GuiObject") then continue end
                local main=find(inner,"QTEMain")
                local label=find(find(find(main,"Button"),"Inner"),"Info")
                local key=label and label.Text
                local outer=outerByZ[inner.ZIndex and inner.ZIndex-1]
                local started=inner:GetAttribute("StartedAt")
                if not seen[inner] and KEYS[key] and type(started)=="number" and live(inner,outer,pg) then
                    busy=true
                    local size=outer.Size.X.Scale
                    local previous=self.history[outer]
                    local duration=previous and previous.duration
                    if previous and now>previous.time and size<previous.size and initial and initial>0 then
                        local inferred=(now-previous.time)*initial/(previous.size-size)
                        if inferred>0.1 and inferred<120 then duration=inferred end
                    end
                    self.history[outer]={time=now,size=size,duration=duration}
                    if duration then
                        out[#out+1]={id=inner,key=key,cycle=started,visible=true,ratio=(now-started)/duration,lower=1/2.15,upper=1/1.75}
                    end
                end
            end
        end
    end
    return out,busy
end
function QTE:Destroy()
    self.alive=false self.module=nil self.history={}
end
return QTE

-- Native gait presentation only. No gameplay attributes are published.
local Hud = {}
local function equal(a,b)
    if typeof(a)=="Color3" and typeof(b)=="Color3" then return math.abs(a.R-b.R)+math.abs(a.G-b.G)+math.abs(a.B-b.B)<1e-6 end
    return a==b
end
function Hud.new(Core,bridge)
    local h={state=nil,status="native HUD"}
    local on,burst=Color3.fromRGB(246,200,64),Color3.fromRGB(255,140,60)
    local ink,ghost,white=Color3.fromRGB(255,236,170),Color3.fromRGB(255,190,120),Color3.fromRGB(255,255,255)
    local function playing(e,now)
        if not e.tween or now>e.untilAt+.04 then return false end
        local ok,state=pcall(function()return e.tween.PlaybackState end)
        return ok and state==Enum.PlaybackState.Playing
    end
    local function cancel(e)
        if e.tween then pcall(function()e.tween:Cancel()end);e.tween=nil end
    end
    local function goals(record,active,palette)
        local result={{object=record.rim,key="Color",value=active and (record.name=="burst" and burst or on) or palette.bone}}
        if record.plate then table.insert(result,{object=record.plate,key="ImageTransparency",value=active and palette.key.ACTIVE_T or palette.key.REST_T})
        else table.insert(result,{object=record.cap,key="BackgroundTransparency",value=active and .15 or .42}) end
        if record.icon then table.insert(result,{object=record.icon,key="ImageColor3",value=active and (record.plate and palette.track or ink) or white}) end
        if record.ghost then table.insert(result,{object=record.ghost,key="ImageColor3",value=active and (record.plate and palette.track or ghost) or white}) end
        return result
    end
    function h:close()
        local p=self.state;self.state=nil;self.status="native HUD"
        if not p then return end
        local native,now={},bridge.clock()
        for _,record in pairs(p.keys) do
            for _,target in ipairs(goals(record,bridge:attribute(bridge.player,record.attribute)==true,p.palette)) do
                native[target.object]=native[target.object] or {};native[target.object][target.key]=target.value
            end
            if record.scale then native[record.scale]={Scale=1} end
        end
        for _,e in ipairs(p.entries) do
            pcall(function()
                local owned=e.owned and (equal(e.object[e.key],e.target) or playing(e,now))
                cancel(e)
                if owned and e.object.Parent then
                    local target=native[e.object]
                    e.object[e.key]=target and target[e.key]~=nil and target[e.key] or e.before
                end
            end)
        end
    end
    function h:bind(gui,cluster)
        local theme=bridge:config("UITheme")
        if type(theme)~="table" then return false end
        local palette=theme
        if theme.hud then
            if type(theme.hudTheme)~="function" then return false end
            local ok,value=pcall(theme.hudTheme)
            if not ok or type(value)~="table" then return false end
            palette=value
        end
        if typeof(palette.BONE)~="Color3" then return false end
        local config=bridge:config("HudConfig")
        local stats=config and config.STATS_G
        local style={bone=palette.BONE,key=stats and stats.KEY,track=stats and stats.TRACK}
        local keys={}
        for _,name in ipairs({"trot","sprint","burst"}) do
            local outline=cluster:FindFirstChild(name,true)
            local cap=outline and outline:IsA("Frame") and outline:FindFirstChild("Cap")
            local rim=cap and cap:IsA("Frame") and cap:FindFirstChildOfClass("UIStroke")
            if not rim then return false end
            local plate=cap:FindFirstChild("Plate")
            if plate and (not plate:IsA("ImageLabel") or type(style.key)~="table"
                or not Core.finite(style.key.ACTIVE_T) or style.key.ACTIVE_T<0 or style.key.ACTIVE_T>1
                or not Core.finite(style.key.REST_T) or style.key.REST_T<0 or style.key.REST_T>1
                or typeof(style.track)~="Color3") then return false end
            local icon,shadow
            for _,child in ipairs(cap:GetChildren()) do
                if child:IsA("ImageLabel") or child:IsA("ImageButton") then
                    if child.Name=="Ghost" then shadow=child
                    elseif child.Name~="Plate" and child.Name~="Edge" and child.Name~="Lit" then icon=icon or child end
                end
            end
            keys[name]={name=name,attribute="Hud"..name:sub(1,1):upper()..name:sub(2),outline=outline,cap=cap,rim=rim,
                plate=plate,icon=icon,ghost=shadow,scale=outline:FindFirstChildOfClass("UIScale")}
        end
        local ok,tweens=pcall(function()return game:GetService("TweenService")end)
        self.state={gui=gui,cluster=cluster,keys=keys,palette=style,theme=theme,config=config,
            entries={},byObject={},active={},tweens=ok and tweens or nil}
        return true
    end
    function h:write(object,key,target,duration,easing,now)
        local p=self.state
        local entries=p.byObject[object];local e=entries and entries[key]
        if e and equal(e.target,target) and playing(e,now) then return end
        if equal(object[key],target) then return end
        if not e then
            e={object=object,key=key,before=object[key]}
            p.byObject[object]=entries or {};p.byObject[object][key]=e;table.insert(p.entries,e)
        end
        cancel(e);e.target=target;e.owned=true
        if duration>0 and p.tweens and type(TweenInfo)=="table" and type(TweenInfo.new)=="function" then
            local ok,tween=pcall(function()return p.tweens:Create(object,TweenInfo.new(duration,easing or Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{[key]=target})end)
            if ok and tween then
                e.tween=tween;e.untilAt=now+duration
                if pcall(function()tween:Play()end) then return end
                cancel(e)
            end
        end
        object[key]=target
    end
    function h:apply(tier)
        if tier~="sprint" and tier~="burst" or not bridge:capability("hudGait") then self:close();return false end
        local pg=bridge.player:FindFirstChild("PlayerGui")
        local gui=pg and pg:FindFirstChild("FeralHUD")
        local p=self.state
        local cluster=p and p.gui==gui and p.cluster:IsDescendantOf(gui) and p.cluster or gui and gui:FindFirstChild("Cluster",true)
        if not cluster then self:close();self.status="native HUD unavailable";return false end
        if p and (p.gui~=gui or p.cluster~=cluster or p.theme~=bridge:config("UITheme") or p.config~=bridge:config("HudConfig")) then self:close();p=nil end
        if not p then
            if not self:bind(gui,cluster) then self.status="native HUD layout unavailable";return false end
            p=self.state
        end
        for _,record in pairs(p.keys) do
            if not record.outline:IsDescendantOf(cluster) or record.cap.Parent~=record.outline or record.rim.Parent~=record.cap
                or record.plate and record.plate.Parent~=record.cap or record.icon and record.icon.Parent~=record.cap
                or record.ghost and record.ghost.Parent~=record.cap or record.scale and record.scale.Parent~=record.outline then
                self:close();self.status="native HUD rebuilding";return false
            end
        end
        local now=bridge.clock()
        local wanted={trot=false,sprint=true,burst=tier=="burst"}
        local changed=p.tier~=tier;p.tier=tier
        for name,record in pairs(p.keys) do
            local active=wanted[name]
            for _,target in ipairs(goals(record,active,p.palette)) do self:write(target.object,target.key,target.value,changed and .15 or .08,nil,now) end
            if active and p.active[name]~=true and record.scale then
                self:write(record.scale,"Scale",.86,0,nil,now)
                self:write(record.scale,"Scale",1,.22,Enum.EasingStyle.Back,now)
            end
            p.active[name]=active
        end
        self.status="native "..tier.." HUD synced"
        return true
    end
    return h
end
return Hud

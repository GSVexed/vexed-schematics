-- VEXED VD / Lattice compact interface - rc.29
-- Lightweight low-chrome survivor workspace. Small default footprint,
-- legible type, one stable ScreenGui, no blur or per-frame layout rebuilding.
local Ui = {}
function Ui.geometry(viewportX,viewportY,size,position)
    local w=math.clamp(size.w,610,980)
    local h=math.clamp(size.h,465,740)
    local factor=math.max(.1,math.min(1,(viewportX-18)/w,(viewportY-18)/h))
    local halfW,halfH=w*factor*.5,h*factor*.5
    return {width=w,height=h,scale=factor,
        x=math.clamp(position.x*viewportX,halfW+8,math.max(halfW+8,viewportX-halfW-8)),
        y=math.clamp(position.y*viewportY,halfH+8,math.max(halfH+8,viewportY-halfH-8)),
        contentWidth=w-182,contentHeight=h-150}
end
function Ui.number(raw,low,high,step)
    local value=type(raw)=="number" and raw or type(raw)=="string" and
        (tonumber(raw) or tonumber((raw:gsub("[^%d%.%-]","")))) or nil
    if type(value)~="number" or value~=value or math.abs(value)==math.huge then return nil end
    return math.clamp(math.floor(value/step+.5)*step,low,high)
end
function Ui.assistState(hub,path)
    if hub:get(path)~=true then return "OFF",false end
    if path[1]~="assist" then return "ON",true end
    local key=path[2]
    local caps=hub.assist and hub.assist.capabilities or {}
    if (key=="shieldMotion" or key=="shieldCharge" or key=="shieldFastRamp" or key=="shieldBoostAfterRamp")
        and not hub.shieldCharge
        or key=="shieldGuide" and not hub.shieldGuide
        or key=="abyssCrouch" and not hub.abyssCrouch
        or key=="parry" and not (hub.parry and hub.parry.capable)
        or key=="shieldHoming" and not hub.shieldHoming
        or hub:roundActive() and ((key=="gun" and not caps.gun)
            or (key=="flashlight" and not caps.flashFacing)
            or ((key=="haste" or key=="noFall") and not caps.haste)
            or key=="fastVault" and not caps.fastVault) then return "WAIT",false end
    if key=="shieldMotion" or key=="shieldCharge" or key=="shieldFastRamp"
        or key=="shieldBoostAfterRamp" or key=="haste" or key=="noFall"
        or key=="abyssCrouch" or key=="shieldSteer" or key=="shieldHoming" then return "TEST",false end
    return "ON",true
end
function Ui.mount(hub,Config)
    local S,scope=hub.S,hub.scope:child()
    local self={scope=scope,layouts={},rows={},navItems={},lastLive=0,
        pageScope=nil,width=465,slider=nil,dragging=nil,resizing=nil,capturing=false}
    local NAV_W,CONTENT_LEFT,CONTENT_TOP,FOOTER_H=152,168,96,44
    local function Y(value) return math.floor(value*.82+.5) end
    local C={
        bg=Color3.fromRGB(12,17,23),nav=Color3.fromRGB(17,23,30),
        head=Color3.fromRGB(13,19,26),panel=Color3.fromRGB(21,29,37),
        raised=Color3.fromRGB(27,38,47),line=Color3.fromRGB(48,63,74),
        accent=Color3.fromRGB(131,218,201),glow=Color3.fromRGB(70,146,135),
        text=Color3.fromRGB(231,240,245),dim=Color3.fromRGB(155,170,181),
        faint=Color3.fromRGB(106,125,137),mint=Color3.fromRGB(129,222,184),
        red=Color3.fromRGB(238,138,146),off=Color3.fromRGB(31,43,53)}
    local pages={"Overview","Visuals","Combat","Movement","Shield","Camera","Theme"}
    local titles={
        Overview={"Overview","Session status and quick access"},
        Visuals={"Visuals","Players, objectives and world markers"},
        Combat={"Combat","Defence, timing and equipment"},
        Movement={"Movement","Chase decisions and mobility"},
        Shield={"Riot shield","Rush state and save assistance"},
        Camera={"Camera","View settings and native aiming"},
        Theme={"Appearance","Colours, outlines and labels"}}
    local colorNames={killer="Killer",survivors="Survivors",generators="Generators",
        pallets="Pallets",windows="Windows",hooks="Hooks",exits="Exit gates",
        traps="Traps",zombies="Zombies",carrying="Carry cue"}
    local icons={"O","V","C","M","S","F","T"}
    local function make(class,props,parent)
        local item=Instance.new(class)
        for key,value in pairs(props or {}) do item[key]=value end
        item.Parent=parent
        return item
    end
    local function round(frame,r)
        make("UICorner",{CornerRadius=UDim.new(0,r or 10)},frame)
        return frame
    end
    local function stroke(frame,col,alpha,size)
        return make("UIStroke",{Name="Border",Color=col or C.line,
            Transparency=alpha or 0,Thickness=size or 1,
            ApplyStrokeMode=Enum.ApplyStrokeMode.Border},frame)
    end
    local function grad(frame,a,b,rotation)
        return make("UIGradient",{
            Color=ColorSequence.new({ColorSequenceKeypoint.new(0,a),ColorSequenceKeypoint.new(1,b)}),
            Rotation=rotation or 0},frame)
    end
    local function text(parent,txt,x,y,w,h,size,color,bold)
        local item=make("TextLabel",{Text=txt or "",Position=UDim2.fromOffset(x,y),
            Size=UDim2.fromOffset(w,h),BackgroundTransparency=1,BorderSizePixel=0,
            Font=bold and Enum.Font.GothamBold or Enum.Font.Gotham,
            TextSize=size or 12,TextColor3=color or C.text,
            TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Center,
            TextTruncate=Enum.TextTruncate.AtEnd},parent)
        return item
    end
    local function btn(parent,txt,x,y,w,h,color)
        local b=make("TextButton",{Text=txt or "",Position=UDim2.fromOffset(x,y),
            Size=UDim2.fromOffset(w,h),BackgroundColor3=color or C.panel,
            BorderSizePixel=0,AutoButtonColor=false,Font=Enum.Font.GothamBold,
            TextSize=11,TextColor3=C.text,Modal=false},parent)
        return round(b,7)
    end
    local function rule(parent,x,y,w,h,col)
        return make("Frame",{Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),
            BorderSizePixel=0,BackgroundColor3=col or C.line},parent)
    end
    local function dot(parent,x,y,c,size)
        return round(make("Frame",{Position=UDim2.fromOffset(x,y),
            Size=UDim2.fromOffset(size or 6,size or 6),
            BorderSizePixel=0,BackgroundColor3=c or C.mint},parent),10)
    end
    local function fmt(v,n)
        return type(v)=="number" and string.format(n or "%.1f",v) or "--"
    end
    local host
    local getUI=hub:api("gethui")
    if getUI then local ok,v=pcall(getUI) if ok and typeof(v)=="Instance" then host=v end end
    if not host then
        local ok,v=pcall(game.GetService,game,"CoreGui")
        if ok then host=v end
    end
    assert(host and not host:IsA("PlayerGui"),"VD premium UI: protected host unavailable")
    self.host=host
    local gui=make("ScreenGui",{Name="VexedVD_Hub",ResetOnSpawn=false,
        IgnoreGuiInset=true,DisplayOrder=475,ZIndexBehavior=Enum.ZIndexBehavior.Sibling},host)
    self.gui=gui
    scope:add(function() gui:Destroy() end)
    local shadow=round(make("Frame",{Name="Shadow",AnchorPoint=Vector2.new(.5,.5),
        BackgroundColor3=Color3.fromRGB(0,0,0),BackgroundTransparency=.68,
        BorderSizePixel=0,Active=false,Visible=hub.cfg.menuVisible},gui),15)
    local window=round(make("Frame",{Name="Window",AnchorPoint=Vector2.new(.5,.5),
        BackgroundColor3=C.bg,BorderSizePixel=0,Active=true,
        ClipsDescendants=true,Visible=hub.cfg.menuVisible},gui),13)
    self.window=window
    stroke(window,C.line,.43,1)
    local scale=make("UIScale",{},window)
    local nav=make("Frame",{Name="Navigation",Position=UDim2.fromOffset(0,0),
        BackgroundColor3=C.nav,BorderSizePixel=0,Active=true},window)
    grad(nav,Color3.fromRGB(17,23,30),Color3.fromRGB(15,21,29),90)
    local navEdge=rule(window,NAV_W-1,0,1,600,C.line)
    navEdge.BackgroundTransparency=.5
    local header=make("Frame",{Name="Header",Position=UDim2.fromOffset(NAV_W,0),
        BackgroundColor3=C.head,BorderSizePixel=0,Active=false},window)
    local headerRule=rule(window,NAV_W,85,800,1,C.line)
    headerRule.BackgroundTransparency=.55
    local sideLight=rule(nav,0,0,2,67,C.accent)
    sideLight.BackgroundTransparency=.12
    local logo=round(make("Frame",{Name="BrandMark",Position=UDim2.fromOffset(14,17),
        Size=UDim2.fromOffset(30,30),BackgroundColor3=C.raised,BorderSizePixel=0},nav),8)
    stroke(logo,C.glow,.5)
    text(logo,"V",9,1,16,27,17,C.accent,true)
    local brand=text(nav,"VEXED",53,13,86,26,17,C.text,true)
    brand.TextXAlignment=Enum.TextXAlignment.Left
    text(nav,"VD  /  CONTROL",54,36,92,12,8,C.faint,true)
    local brandRule=rule(nav,14,66,124,1,C.line)
    brandRule.BackgroundTransparency=.55
    local menuLabel=text(nav,"PAGES",16,75,118,14,9,C.faint,true)
    local navButtons={}
    local draw
    for i,page in ipairs(pages) do
        local b=round(make("TextButton",{Name="Page_"..page,
            Text="",Position=UDim2.fromOffset(8,95+(i-1)*38),
            Size=UDim2.fromOffset(136,33),BackgroundColor3=C.nav,
            BorderSizePixel=0,AutoButtonColor=false},nav),7)
        local strip=round(make("Frame",{Position=UDim2.fromOffset(0,8),
            Size=UDim2.fromOffset(2,17),BackgroundColor3=C.accent,
            BorderSizePixel=0,Visible=false},b),3)
        local glyph=round(make("Frame",{Name="Glyph",Position=UDim2.fromOffset(10,6),
            Size=UDim2.fromOffset(22,21),BorderSizePixel=0,
            BackgroundColor3=C.off},b),6)
        local index=text(glyph,icons[i],7,0,12,21,10,C.faint,true)
        local label=text(b,page,42,0,89,33,11,C.dim,true)
        local item={button=b,bar=strip,glyph=glyph,index=index,label=label,page=page,hover=false}
        navButtons[page]=item
        scope:connect(b.Activated,function()
            if self.cameraLooking then return end
            if self.capturing then return end
            hub:set({"page"},page)
            if draw then draw() end
        end)
        scope:connect(b.MouseEnter,function()
            item.hover=true
            if hub.cfg.page~=page then b.BackgroundColor3=C.panel end
        end)
        scope:connect(b.MouseLeave,function()
            item.hover=false
            if hub.cfg.page~=page then b.BackgroundColor3=C.nav end
        end)
    end
    self.navItems=navButtons
    local navStatus=round(make("Frame",{Name="RuntimeIndicator",
        BackgroundColor3=C.panel,BorderSizePixel=0,Position=UDim2.fromOffset(10,0),
        Size=UDim2.fromOffset(132,39)},nav),8)
    stroke(navStatus,C.line,.67)
    local navDot=dot(navStatus,10,12,C.mint,6)
    local navStatusText=text(navStatus,"READY",23,4,103,17,9,C.text,true)
    local navStatusSmall=text(navStatus,"VD sessions only",23,21,102,12,8,C.faint)
    local eyebrow=text(header,"VIOLENCE DISTRICT  /  HUB",18,9,306,14,9,C.accent,true)
    local headline=text(header,"Overview",18,23,342,29,20,C.text,true)
    local summary=text(header,"Session status and quick access",19,51,348,15,10,C.dim)
    local liveChip=round(make("Frame",{BackgroundColor3=C.panel,BorderSizePixel=0},header),7)
    stroke(liveChip,C.line,.67)
    local liveDot=dot(liveChip,8,10,C.mint,6)
    local liveLabel=text(liveChip,"LIVE",20,0,60,26,9,C.mint,true)
    local version=text(header,"",19,68,350,12,8,C.faint,true)
    self.versionLabel=version
    local body=make("ScrollingFrame",{Name="Content",BackgroundTransparency=1,
        BorderSizePixel=0,ScrollingDirection=Enum.ScrollingDirection.Y,
        ScrollBarThickness=3,ScrollBarImageColor3=C.accent,
        CanvasSize=UDim2.fromOffset(0,0),ScrollBarImageTransparency=.25},window)
    self.body=body
    local footer=make("Frame",{Name="Footer",AnchorPoint=Vector2.new(0,1),
        Position=UDim2.fromScale(0,1),Size=UDim2.new(1,0,0,44),
        BackgroundColor3=C.nav,BorderSizePixel=0},window)
    local footerRule=rule(footer,0,0,1200,1,C.line)
    footerRule.BackgroundTransparency=.55
    local keyBtn=btn(footer,"R SHIFT",10,9,81,26,C.raised)
    stroke(keyBtn,C.line,.6)
    local hint=text(footer,"TOGGLE",99,0,83,44,9,C.faint,true)
    local saveBtn=btn(footer,"SAVED",0,9,127,26,C.panel)
    saveBtn.TextColor3=C.mint
    stroke(saveBtn,C.line,.67)
    local unloadBtn=btn(footer,"UNLOAD",0,9,80,26,C.panel)
    unloadBtn.TextColor3=C.dim
    stroke(unloadBtn,C.line,.67)
    -- Minimal in-match Left Alt pursuit indicator independent of the menu's scroll
    -- redraw. Only visible while the physical key is held in an active round.
    local qHud=round(make("Frame",{Name="ShieldAltStatusHud",
        AnchorPoint=Vector2.new(.5,1),Position=UDim2.new(.5,0,1,-147),
        Size=UDim2.fromOffset(306,34),BackgroundColor3=C.bg,
        BackgroundTransparency=.13,BorderSizePixel=0,Visible=false,
        Active=false,ZIndex=65},gui),9)
    stroke(qHud,C.glow,.28)
    local qHudMark=dot(qHud,12,13,C.accent,7)
    qHudMark.ZIndex=66
    local qHudText=text(qHud,"LEFT ALT  /  SHIELD PURSUIT",27,0,267,34,10,C.text,true)
    qHudText.ZIndex=66
    self.homingHud,self.homingHudStatus=qHud,qHudText
    function self:updateHomingHud()
        local status=hub.shieldHoming and hub.shieldHoming:status()
        local rush=hub.shieldCharge and hub.shieldCharge.rush
        local inRush=rush and rush.ackAt and not rush.ended
            and hub.shieldSteer and hub.shieldSteer.active
        local visible=hub.active and hub.cfg.assist.shieldHoming==true
            and status and status.held and inRush and not window.Visible and hub:roundActive()
        qHud.Visible=visible==true
        if not visible then return end
        if status.tracking then
            local carrying=status.carrying==true
            qHudText.Text=string.format("LEFT ALT  /  %s  %s  %.0f studs",
                carrying and "CARRY" or "LOCK",
                tostring(status.target or "KILLER"):sub(1,13),status.distance or 0)
            qHudMark.BackgroundColor3=carrying and Color3.fromRGB(255,194,101) or C.mint
        else
            qHudText.Text="LEFT ALT  /  "..tostring(status.state or "ACQUIRING")
            qHudMark.BackgroundColor3=C.accent
        end
    end
    -- The captured stock 3s reference stays visible alongside the local
    -- Charge gate / phase request. Neither bar establishes server stun eligibility.
    local timingHud=round(make("Frame",{Name="ShieldTimingTestHud",
        AnchorPoint=Vector2.new(.5,1),Position=UDim2.new(.5,0,1,-212),
        Size=UDim2.fromOffset(318,63),BackgroundColor3=C.bg,
        BackgroundTransparency=.08,BorderSizePixel=0,Visible=false,
        Active=false,ZIndex=65},gui),9)
    stroke(timingHud,C.line,.26)
    local timingTitle=text(timingHud,"SHIELD  /  STOCK 3.0s REF",11,3,293,19,10,C.text,true)
    timingTitle.ZIndex=66
    local nativeTrack=round(make("Frame",{Name="NativeReferenceTrack",
        Position=UDim2.fromOffset(11,26),Size=UDim2.fromOffset(296,5),
        BackgroundColor3=C.off,BorderSizePixel=0,ZIndex=66},timingHud),4)
    local nativeFill=round(make("Frame",{Name="NativeReferenceFill",
        Size=UDim2.fromScale(0,1),BackgroundColor3=C.faint,
        BorderSizePixel=0,ZIndex=67},nativeTrack),4)
    local localTrack=round(make("Frame",{Name="LocalRequestTrack",
        Position=UDim2.fromOffset(11,37),Size=UDim2.fromOffset(296,5),
        BackgroundColor3=C.off,BorderSizePixel=0,ZIndex=66},timingHud),4)
    local localFill=round(make("Frame",{Name="LocalRequestFill",
        Size=UDim2.fromScale(0,1),BackgroundColor3=C.accent,
        BorderSizePixel=0,ZIndex=67},localTrack),4)
    local timingCaption=text(timingHud,"TOP: STOCK 3.0s  /  BELOW: LOCAL INPUT GATE",
        11,44,294,15,8,C.dim)
    timingCaption.ZIndex=66
    self.timingHud,self.timingTitle,self.timingCaption=timingHud,timingTitle,timingCaption
    self.timingNativeFill,self.timingLocalFill=nativeFill,localFill
    function self:updateTimingHud()
        local module=hub.shieldCharge
        local a=module and module.rush
        local live=a and a.ackAt and not a.ended and a.character==hub.player.Character
        local wanted=hub.cfg.assist.shieldCharge==true or hub.cfg.assist.shieldMotion==true
            or hub.cfg.assist.shieldFastRamp==true
        local show=hub.active and wanted and live and not window.Visible and hub:roundActive()
        timingHud.Visible=show==true
        if not show then return end
        local report=module:status()
        if not report then return end
        local nativeBurstAge=report.observedNativeChargeAge
        local nativeRushAge=report.observedNativeRushAge
        local burst=hub.cfg.assist.shieldMotion==true and
            (nativeBurstAge or report.activeBurstAge)~=nil
        local actualClock=burst and type(nativeBurstAge)=="number"
            or not burst and type(nativeRushAge)=="number"
        local age=burst and (nativeBurstAge or report.activeBurstAge)
            or (nativeRushAge or report.stunReferenceAge)
        if type(age)~="number" or age~=age then age=0 end
        local localTarget=burst and (report.currentNativeBurstSeconds or 4)
            or (report.currentNativeReadySeconds or report.selectedSeconds or 3)
        localFill.Size=UDim2.fromScale(math.clamp(age/localTarget,0,1),1)
        nativeFill.Size=UDim2.fromScale(math.clamp(age/3,0,1),1)
        if burst then
            timingTitle.Text=string.format("CHARGED BURST  /  %.2fs %s",age,
                actualClock and "elapsed" or "request age")
            timingCaption.Text=string.format("STOCK 3s / LOCAL %.1fs PHASE%s",localTarget,
                actualClock and " / ACTIVE CLOCK" or " / UNVERIFIED")
        else
            local targetRamp=report.normalRampTarget or 4
            local speedMatched=type(report.observedNativeRampSeconds)=="number"
                and math.abs(report.observedNativeRampSeconds-targetRamp)<.01
            local fullRamp=hub.cfg.assist.shieldFastRamp
                and speedMatched and age>=targetRamp
                and type(report.observedPhysicalSpeed)=="number"
                and report.observedPhysicalSpeed>=16.5
            timingTitle.Text=string.format("SHIELD / %.2fs %s / %s",age,
                actualClock and "native" or "request age",
                hub.cfg.assist.shieldFastRamp and
                    (fullRamp and "RAMP FULL" or speedMatched and "ACCELERATING"
                        or "RAMP UNVERIFIED") or "STOCK RAMP")
            local gateSynced=actualClock and report.nativeGateClockMatched
                and type(report.currentNativeReadySeconds)=="number"
                and math.abs(report.currentNativeReadySeconds-(report.selectedSeconds or 3))<.001
            timingCaption.Text=hub.cfg.assist.shieldFastRamp
                and string.format("RAMP %.1fs / STUN CUE 3s / BOOST %.1fs %s",
                    targetRamp,localTarget,gateSynced and "LOCAL" or "PENDING")
                or string.format("STUN CUE 3s / BOOST INPUT %.1fs %s",
                    localTarget,gateSynced and "LOCAL" or "PENDING")
        end
    end
    local toast=round(make("TextLabel",{Name="Toast",Text="",
        BackgroundColor3=C.raised,BorderSizePixel=0,Font=Enum.Font.GothamMedium,
        TextSize=11,TextColor3=C.accent,TextXAlignment=Enum.TextXAlignment.Left,
        TextTruncate=Enum.TextTruncate.AtEnd,ZIndex=50,Visible=false},window),9)
    stroke(toast,C.accent,.6)
    self.toast=function(message)
        if not scope.alive then return end
        toast.Text="     "..tostring(message)
        toast.Visible=true
        local stamp=os.clock()
        self.toastAt=stamp
        task.delay(3.8,function()
            if scope.alive and self.toastAt==stamp then toast.Visible=false end
        end)
    end
    function self:setSaveState(message,failed)
        self.saveFailed=failed
        saveBtn.Text=failed and "SAVE FAILED / RETRY" or
            message=="Saved" and "SAVED" or
            message=="Saving…" and "SAVING..." or tostring(message)
        saveBtn.TextColor3=failed and C.red or C.mint
    end
    scope:connect(saveBtn.Activated,function() if self.saveFailed then hub:save() end end)
    scope:connect(unloadBtn.Activated,function()
        if not self.cameraLooking then hub:Destroy() end
    end)
    scope:connect(keyBtn.Activated,function()
        if not self.cameraLooking then self.capturing=true self:refresh() end
    end)
    local function bindLayout(fn)
        self.layouts[#self.layouts+1]=fn
        fn(self.width)
    end
    local function heading(y,title,detail)
        local at=Y(y)
        local over=text(body,title:upper(),1,at,450,15,9,C.accent,true)
        local sub=text(body,detail or "",1,at+17,510,15,10,C.dim)
        bindLayout(function(w)
            over.Size=UDim2.fromOffset(w-8,15)
            sub.Size=UDim2.fromOffset(w-8,16)
        end)
    end
    local function section(y,value)
        local at=Y(y)
        local l=text(body,value:upper(),2,at,420,16,9,C.faint,true)
        local r=rule(body,0,at+18,400,1,C.line)
        r.BackgroundTransparency=.55
        bindLayout(function(w) l.Size=UDim2.fromOffset(w,16) r.Size=UDim2.fromOffset(w-10,1) end)
    end
    local function selectedButton(b,active)
        b.BackgroundColor3=active and C.accent or C.off
        b.TextColor3=active and C.bg or C.dim
        local edge=b:FindFirstChild("Border")
        if edge then edge.Color=active and C.accent or C.line end
    end
    local function addToggle(y,title,detail,path,major)
        local height=detail and 51 or 43
        local row=round(make("TextButton",{Name="Toggle_"..path[#path],
            Text="",BackgroundColor3=C.panel,BorderSizePixel=0,AutoButtonColor=false,
            Position=UDim2.fromOffset(0,Y(y)),Size=UDim2.fromOffset(465,height)},body),8)
        stroke(row,C.line,.7)
        local bar=round(make("Frame",{Position=UDim2.fromOffset(0,10),
            Size=UDim2.fromOffset(2,height-20),BackgroundColor3=major and C.accent or C.line,
            BorderSizePixel=0},row),3)
        local name=text(row,title,12,detail and 6 or 8,360,21,12,C.text,true)
        local desc=detail and text(row,detail,13,27,380,21,10,C.dim) or nil
        if desc then desc.TextWrapped=true desc.TextTruncate=Enum.TextTruncate.None end
        local badge=round(make("Frame",{Size=UDim2.fromOffset(57,24),
            BackgroundColor3=C.off,BorderSizePixel=0},row),7)
        local bd=dot(badge,9,9,C.faint,6)
        local status=text(badge,"OFF",21,0,33,24,9,C.dim,true)
        bindLayout(function(w)
            row.Size=UDim2.fromOffset(w-5,height)
            name.Size=UDim2.fromOffset(w-96,21)
            if desc then desc.Size=UDim2.fromOffset(w-96,22) end
            badge.Position=UDim2.fromOffset(w-71,(height-24)/2)
        end)
        local function refresh()
            local on=hub:get(path)==true
            local words,ready=Ui.assistState(hub,path)
            local tint=ready and C.mint or on and C.accent or C.dim
            badge.BackgroundColor3=ready and Color3.fromRGB(24,60,53) or C.off
            bd.BackgroundColor3=tint
            status.Text,status.TextColor3=words,tint
            row.BackgroundColor3=on and C.raised or C.panel
            bar.BackgroundColor3=on and tint or C.line
        end
        self.rows[#self.rows+1]=refresh
        self.pageScope:connect(row.Activated,function()
            if self.cameraLooking then return end
            local v=not hub:get(path)
            local ok,reason=hub:canEnable(path,v)
            if not ok then self.toast(reason) return end
            hub:set(path,v)
        end)
        return row
    end
    local function addCard(y,title,detail,path,column,columns,height)
        local b=round(make("TextButton",{Name="Card_"..path[#path],Text="",
            BackgroundColor3=C.panel,BorderSizePixel=0,
            AutoButtonColor=false},body),8)
        stroke(b,C.line,.7)
        local light=round(make("Frame",{Position=UDim2.fromOffset(12,12),
            Size=UDim2.fromOffset(19,19),BackgroundColor3=C.off,
            BorderSizePixel=0},b),6)
        local glyph=text(light,column==1 and "·" or "·",6,0,12,19,13,C.accent,true)
        local name=text(b,title,37,10,170,21,12,C.text,true)
        local desc=text(b,detail or "",12,38,230,36,10,C.dim)
        desc.TextWrapped=true desc.TextTruncate=Enum.TextTruncate.None
        desc.TextYAlignment=Enum.TextYAlignment.Top
        local sw=round(make("Frame",{BackgroundColor3=C.off,BorderSizePixel=0},b),7)
        local state=text(sw,"OFF",0,0,49,22,9,C.dim,true)
        state.TextXAlignment=Enum.TextXAlignment.Center
        bindLayout(function(w)
            local cw=(w-5-(columns-1)*8)/columns
            local hh=math.floor(height*.82+.5)
            b.Position,b.Size=UDim2.fromOffset((column-1)*(cw+8),Y(y)),UDim2.fromOffset(cw,hh)
            name.Size=UDim2.fromOffset(cw-103,21)
            desc.Size=UDim2.fromOffset(cw-26,math.max(28,hh-41))
            sw.Position,sw.Size=UDim2.fromOffset(cw-59,10),UDim2.fromOffset(47,22)
            state.Size=UDim2.fromOffset(47,22)
        end)
        self.rows[#self.rows+1]=function()
            local on=hub:get(path)==true
            b.BackgroundColor3=on and C.raised or C.panel
            local words,ready=Ui.assistState(hub,path)
            sw.BackgroundColor3=ready and Color3.fromRGB(23,60,52) or C.off
            state.Text=words
            state.TextColor3=ready and C.mint or on and C.accent or C.dim
        end
        self.pageScope:connect(b.Activated,function()
            if self.cameraLooking then return end
            local desired=not hub:get(path)
            local ok,reason=hub:canEnable(path,desired)
            if not ok then self.toast(reason) return end
            hub:set(path,desired)
        end)
    end
    local function slider(y,title,path,low,high,step,suffix,logScale,column,columns)
        local frame=round(make("Frame",{Position=UDim2.fromOffset(0,Y(y)),
            BackgroundColor3=C.panel,BorderSizePixel=0},body),8)
        stroke(frame,C.line,.7)
        local name=text(frame,title,12,7,280,21,11,C.text,true)
        local numeric=round(make("TextBox",{Text="",BackgroundColor3=C.off,
            BorderSizePixel=0,ClearTextOnFocus=false,TextColor3=C.accent,
            Font=Enum.Font.GothamBold,TextSize=11,TextXAlignment=Enum.TextXAlignment.Center,
            Size=UDim2.fromOffset(94,25)},frame),7)
        local hit=make("Frame",{Name="SliderHitArea",Position=UDim2.fromOffset(12,32),
            BackgroundTransparency=1,Size=UDim2.new(1,-24,0,23),Active=true},frame)
        local track=round(make("Frame",{Position=UDim2.fromOffset(4,9),
            Size=UDim2.new(1,-8,0,4),BackgroundColor3=C.off,
            BorderSizePixel=0},hit),4)
        local fill=round(make("Frame",{Size=UDim2.fromScale(.5,1),
            BackgroundColor3=C.accent,BorderSizePixel=0},track),4)
        grad(fill,C.glow,C.accent,0)
        local handle=round(make("Frame",{AnchorPoint=Vector2.new(.5,.5),
            Size=UDim2.fromOffset(11,11),Position=UDim2.fromScale(.5,.5),
            BackgroundColor3=C.text,BorderSizePixel=0},track),8)
        bindLayout(function(w)
            local count=columns or 1
            local cw=(w-5-(count-1)*8)/count
            local compact=count>1
            frame.Position=UDim2.fromOffset(((column or 1)-1)*(cw+8),Y(y))
            frame.Size=UDim2.fromOffset(cw,61)
            name.Size=UDim2.fromOffset(cw-(compact and 84 or 114),21)
            numeric.Size=UDim2.fromOffset(compact and 70 or 94,25)
            numeric.Position=UDim2.fromOffset(cw-(compact and 80 or 106),6)
        end)
        local function refresh()
            local value=hub:get(path)
            local ratio=logScale and math.log(value/low)/math.log(high/low) or (value-low)/(high-low)
            ratio=math.clamp(ratio,0,1)
            fill.Size=UDim2.fromScale(ratio,1)
            handle.Position=UDim2.fromScale(ratio,.5)
            if not numeric:IsFocused() then
                numeric.Text=string.format(step<.1 and "%.2f" or step<1 and "%.1f" or "%.0f",value)..(suffix or "")
            end
        end
        self.rows[#self.rows+1]=refresh
        local function change(x)
            local ratio=math.clamp((x-track.AbsolutePosition.X)/math.max(track.AbsoluteSize.X,1),0,1)
            local value=logScale and low*(high/low)^ratio or low+(high-low)*ratio
            value=math.clamp(math.floor(value/step+.5)*step,low,high)
            hub:set(path,value,true)
        end
        self.pageScope:connect(hit.InputBegan,function(input)
            if not self.cameraLooking and (input.UserInputType==Enum.UserInputType.MouseButton1
                or input.UserInputType==Enum.UserInputType.Touch) then
                self.slider=change
                change(input.Position.X)
            end
        end)
        self.pageScope:connect(numeric.FocusLost,function()
            local v=Ui.number(numeric.Text,low,high,step)
            if v then hub:set(path,v)
            else refresh() end
        end)
    end
    local function note(y,heading,detail,color)
        local panel=round(make("Frame",{Position=UDim2.fromOffset(0,Y(y)),
            Size=UDim2.fromOffset(465,50),BackgroundColor3=C.panel,BorderSizePixel=0},body),8)
        stroke(panel,C.line,.7)
        dot(panel,12,10,color or C.accent,6)
        local h=text(panel,heading,24,3,390,20,10,C.text,true)
        local d=text(panel,detail,12,24,430,23,10,C.dim)
        d.TextWrapped=true d.TextTruncate=Enum.TextTruncate.None
        bindLayout(function(w)
            panel.Size=UDim2.fromOffset(w-5,50)
            h.Size=UDim2.fromOffset(w-40,20)
            d.Size=UDim2.fromOffset(w-29,23)
        end)
        return panel
    end
    local function metric(y,col,count,title,value,desc)
        local box=round(make("Frame",{Name="Metric_"..title,
            BackgroundColor3=C.panel,BorderSizePixel=0},body),8)
        stroke(box,C.line,.72)
        local top=text(box,title:upper(),11,6,155,18,9,C.faint,true)
        local number=text(box,value,11,23,140,30,19,C.text,true)
        local caption=text(box,desc or "",11,55,147,16,9,C.dim)
        bindLayout(function(w)
            local cw=(w-5-(count-1)*8)/count
            box.Position,box.Size=UDim2.fromOffset((col-1)*(cw+8),Y(y)),
                UDim2.fromOffset(cw,78)
            top.Size=UDim2.fromOffset(cw-18,18)
            number.Size=UDim2.fromOffset(cw-19,30)
            caption.Size=UDim2.fromOffset(cw-19,16)
        end)
        return {value=number,desc=caption,box=box}
    end
    local function setCanvas(h) body.CanvasSize=UDim2.fromOffset(0,Y(h)) end
    local function modalPalette(category,swatch,hexbox)
        if self.paletteScope then self.paletteScope:destroy() self.paletteScope=nil end
        local ps=self.pageScope:child()
        self.paletteScope=ps
        local panel=round(make("Frame",{Name="Palette",Size=UDim2.fromOffset(312,132),
            AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),
            BackgroundColor3=C.raised,BorderSizePixel=0,ZIndex=35},window),12)
        stroke(panel,C.accent,.3)
        ps:add(function() panel:Destroy() end)
        local caption=text(panel,"CHOOSE "..(colorNames[category] or category):upper().." COLOUR",14,10,278,20,11,C.accent,true)
        local variants={"FF687D","70BDFF","E9C95E","B69B46","83E9C1",
            "B3D378","F2F5FA","FF9369","F4CD69","C5ABF5"}
        for i,hex in ipairs(variants) do
            local b=round(make("TextButton",{Name="Swatch_"..hex,Text="",
                Position=UDim2.fromOffset(14+(i-1)%5*59,44+math.floor((i-1)/5)*37),
                Size=UDim2.fromOffset(48,27),BackgroundColor3=Color3.fromHex(hex),
                BorderSizePixel=0,AutoButtonColor=false,ZIndex=36},panel),8)
            stroke(b,C.line,.3)
            ps:connect(b.Activated,function()
                hub:set({"colours",category},hex)
                swatch.BackgroundColor3=Color3.fromHex(hex)
                hexbox.Text="#"..hex
                self:closePalette()
            end)
        end
        local close=btn(panel,"X",280,6,23,23,C.panel)
        close.ZIndex=36
        ps:connect(close.Activated,function() self:closePalette() end)
    end
    function self:closePalette()
        if self.paletteScope then self.paletteScope:destroy() self.paletteScope=nil end
    end
    local function makeColour(y,category,col)
        local tile=round(make("Frame",{Name="Colour_"..category,
            BackgroundColor3=C.panel,BorderSizePixel=0},body),8)
        stroke(tile,C.line,.7)
        local swatch=btn(tile,"",11,12,22,22,Color3.fromHex(hub.cfg.colours[category]))
        stroke(swatch,C.line,.45)
        local name=text(tile,colorNames[category],41,4,150,19,10,C.text,true)
        local hex=round(make("TextBox",{Text="#"..hub.cfg.colours[category],
            ClearTextOnFocus=false,BackgroundColor3=C.off,BorderSizePixel=0,
            TextColor3=C.accent,Font=Enum.Font.GothamBold,TextSize=9,
            TextXAlignment=Enum.TextXAlignment.Center,Size=UDim2.fromOffset(84,20)},tile),6)
        bindLayout(function(w)
            local cw=(w-13)/2
            local left=(col-1)*(cw+8)
            tile.Position,tile.Size=UDim2.fromOffset(left,Y(y)),UDim2.fromOffset(cw,46)
            name.Size=UDim2.fromOffset(cw-55,19)
            hex.Position=UDim2.fromOffset(cw-94,23)
            hex.Size=UDim2.fromOffset(84,20)
        end)
        self.rows[#self.rows+1]=function()
            swatch.BackgroundColor3=Color3.fromHex(hub.cfg.colours[category])
            if not hex:IsFocused() then hex.Text="#"..hub.cfg.colours[category] end
        end
        self.pageScope:connect(swatch.Activated,function()
            if not self.cameraLooking then modalPalette(category,swatch,hex) end
        end)
        self.pageScope:connect(hex.FocusLost,function()
            local v=hex.Text:gsub("^#",""):upper()
            if #v==6 and v:match("^%x+$") then hub:set({"colours",category},v) end
            hex.Text="#"..hub.cfg.colours[category]
        end)
    end
    local function makeMode(y,category,col)
        local tile=round(make("Frame",{Name="Mode_"..category,
            BackgroundColor3=C.panel,BorderSizePixel=0},body),8)
        stroke(tile,C.line,.7)
        local swatch=round(make("Frame",{Position=UDim2.fromOffset(12,8),
            Size=UDim2.fromOffset(15,15),BackgroundColor3=Color3.fromHex(hub.cfg.colours[category]),
            BorderSizePixel=0},tile),5)
        local title=text(tile,colorNames[category],36,5,200,20,11,C.text,true)
        local modeArea=round(make("Frame",{BackgroundColor3=C.off,BorderSizePixel=0},tile),6)
        local choices={}
        for i,words in ipairs({"OFF","AURA","+ TAG"}) do
            local b=btn(modeArea,words,0,1,55,21,C.off)
            b.Name="Mode_"..category.."_"..(i-1)
            b.TextSize=9
            choices[i]=b
            self.pageScope:connect(b.Activated,function()
                if not self.cameraLooking then hub:set({"modes",category},i-1) end
            end)
        end
        bindLayout(function(w)
            local cw=(w-13)/2
            tile.Position,tile.Size=UDim2.fromOffset((col-1)*(cw+8),Y(y)),
                UDim2.fromOffset(cw,58)
            title.Size=UDim2.fromOffset(cw-52,20)
            modeArea.Position,modeArea.Size=UDim2.fromOffset(11,30),
                UDim2.fromOffset(cw-22,24)
            local sw=(cw-26)/3
            for i,b in ipairs(choices) do
                b.Position,b.Size=UDim2.fromOffset(2+(i-1)*sw,1),
                    UDim2.fromOffset(sw-2,21)
            end
        end)
        self.rows[#self.rows+1]=function()
            local mode=hub.cfg.modes[category]
            for i,b in ipairs(choices) do
                local active=mode==i-1
                b.BackgroundColor3=active and C.accent or C.off
                b.TextColor3=active and C.bg or C.dim
            end
            swatch.BackgroundColor3=Color3.fromHex(hub.cfg.colours[category])
        end
    end
    local function overview()
        heading(0,"AT A GLANCE","Your current VD session, without leaving the match")
        self.liveMetrics={
            match=metric(45,1,3,"Match","LOBBY","Current round"),
            features=metric(45,2,3,"Configured","--","Assistance toggles"),
            errors=metric(45,3,3,"Errors","0","Hub runtime")}
        section(156,"Quick actions")
        addToggle(192,"Auto pallet","Hold left mouse to arm. Native drop with early attack anticipation.",
            {"assist","pallet"},true)
        addToggle(261,"Auto skill checks","Perfect-timing attempts on supported checks.",
            {"assist","skillCheck"},false)
        addToggle(330,"Abysswalker counter","Dark Severance only. Uses Left Ctrl; other killers ignored.",
            {"assist","abyssCrouch"},false)
        self.abyssStatusLabel=text(body,"Crouch status: waiting for target",4,Y(405),510,18,10,C.dim)
        bindLayout(function(w) self.abyssStatusLabel.Size=UDim2.fromOffset(w-10,18) end)
        setCanvas(435)
    end
    local function visuals()
        heading(0,"TARGET DISPLAY","OFF hides it. AURA is outline-only. + TAG adds a small label.")
        local list=Config.categories
        for i,c in ipairs(list) do
            local col=(i-1)%2+1
            local row=math.floor((i-1)/2)
            makeMode(46+row*80,c,col)
        end
        setCanvas(462)
    end
    local function combat()
        heading(0,"CHASE PROTECTION","Precise and deliberate; your movement remains yours")
        section(49,"Defence & timing")
        addToggle(81,"Auto pallet","Hold left mouse near pallets; committed attacks trigger earlier.",
            {"assist","pallet"},true)
        addToggle(150,"Auto parry","Parrying Dagger only; inactive without the dagger.",
            {"assist","parry"},true)
        addToggle(219,"Auto skill checks","Generators, healing and supported unique checks.",
            {"assist","skillCheck"},false)
        addToggle(288,"Auto-crouch / Abysswalker","Dark Severance only. Uses Left Ctrl and native crouch acknowledgement.",
            {"assist","abyssCrouch"},true)
        self.abyssStatusLabel=text(body,"Abysswalker: waiting for native attack cue",5,Y(354),505,20,10,C.dim)
        bindLayout(function(w) self.abyssStatusLabel.Size=UDim2.fromOffset(w-10,20) end)
        section(390,"Aim & equipment")
        addCard(427,"Twist of Fate","Aim correction and hit receipt monitoring.",
            {"assist","gun"},1,2,103)
        addCard(427,"Magic flashlight","Front/side auto-aim. Rear angles excluded.",
            {"assist","flashlight"},2,2,103)
        setCanvas(547)
    end
    local function movement()
        heading(0,"MOTION & CONTROL","Low-overhead quality-of-life and careful handling")
        addCard(46,"Fast sprint vault","Shift sprint vaults; normal slow vaults preserved.",
            {"assist","fastVault"},1,2,105)
        addCard(46,"No fall slowdown","Experimental; native server behaviour applies.",
            {"assist","noFall"},2,2,105)
        addCard(161,"2% haste","A small movement correction; server acceptance varies.",
            {"assist","haste"},1,2,105)
        addCard(161,"Shield steering +","Modest manual turn and speed assist, with stall guard.",
            {"assist","shieldSteer"},2,2,105)
        note(280,"LEFT ALT PURSUIT IN SHIELD TAB","Hold Left Alt during a real shield rush to track the killer.",C.mint)
        slider(359,"Gun selection radius",{"assist","radius"},30,2000,1," px")
        note(449,"SHIELD STATUS","See the Riot Shield tab for wall cleanup and genuine server feedback.",C.accent)
        setCanvas(514)
    end
    local function shield()
        local advanced=self.shieldAdvanced==true
        heading(0,advanced and "SHIELD TIMING" or "RIOT SHIELD",
            advanced and "Accelerate early travel; burst and stun readiness stay separate"
                or "Hold Left Alt during an active rush to steer toward the killer")
        self.liveMetrics={
            cooldown=metric(43,1,3,"Cooldown","--","Server receipt"),
            ramp=metric(43,2,3,"Ramp","4s","Native reference"),
            burst=metric(43,3,3,"Burst","3s","Native reference")}
        if not advanced then
            addToggle(145,"Hold Left Alt / Killer pursuit","Real rush only; targets killers whether carrying or not.",
                {"assist","shieldHoming"},true)
            self.shieldHomingLabel=text(body,"LEFT ALT: ARMED - hold during a native shield rush",
                5,Y(212),505,19,10,C.mint,true)
            addToggle(240,"Responsive shield steering","Stronger turns; WASD stays relative to the shield when looking back.",
                {"assist","shieldSteer"},true)
            addToggle(308,"Pickup alert + save guide","Warns when the pickup animation starts; follows the downed body.",
                {"assist","shieldGuide"},false)
            slider(380,"Left Alt target range",{"assist","shieldHomingRange"},40,300,5,"",false,1,2)
            slider(380,"Left Alt turn rate",{"assist","shieldHomingTurnRate"},80,240,5,"",false,2,2)
            section(465,"Native rush / stun receipts")
            self.shieldStatusLabel=text(body,"Rush: awaiting server acceptance",5,Y(489),505,18,10,C.accent,true)
            self.shieldRequestLabel=text(body,"Charge input: stock three-second reference",5,Y(513),505,18,10,C.dim)
            self.shieldEvidenceLabel=text(body,"Server stuns: no current-session receipt",5,Y(537),505,18,10,C.dim)
            self.shieldMotionLabel=text(body,"Last stop: waiting",5,Y(561),505,18,10,C.dim)
            self.shieldCooldownLabel=text(body,"Cooldown: awaiting native server reply",5,Y(585),505,18,10,C.dim)
            self.shieldImpactLabel=text(body,"Carry release: none observed",5,Y(609),505,18,10,C.dim)
            bindLayout(function(w)
                self.shieldHomingLabel.Size=UDim2.fromOffset(w-10,19)
                for _,v in ipairs({self.shieldStatusLabel,self.shieldRequestLabel,self.shieldEvidenceLabel,
                    self.shieldMotionLabel,self.shieldCooldownLabel,self.shieldImpactLabel}) do
                    v.Size=UDim2.fromOffset(w-10,v.Size.Y.Offset)
                end
            end)
        else
            note(124,"STUN INDICATOR FIXED AT 3.0 SECONDS",
                "Only native acceleration and manual boost input are adjustable.",C.mint)
            addToggle(179,"Shorter wind-up / faster ramp","2s normal speed target plus subtle native startup animation speed.",
                {"assist","shieldFastRamp"},true)
            slider(242,"Time to normal max speed",{"assist","shieldRampSeconds"},1.5,4,.1," s")
            addToggle(310,"Boost as soon as ramp finishes","Native manual boost gate targets end of wind-up; server unverified.",
                {"assist","shieldBoostAfterRamp"},true)
            addToggle(377,"4-second charged burst","Experimental charged-phase timer; native stops remain authoritative.",
                {"assist","shieldMotion"},false)
            addToggle(444,"Custom early boost gate","Only used if ramp-linked boost is OFF; local input, not stun.",
                {"assist","shieldCharge"},false)
            slider(507,"Custom boost input timing",{"assist","shieldChargeSeconds"},1,3,.1," s")
            note(580,"NO FAKE STUN READINESS",
                "The game's original stun cue and ready animation stay at 3s.",C.accent)
        end
        local switch=btn(body,advanced and "BACK TO SHIELD PURSUIT" or "ADVANCED STUN / BURST SETTINGS",
            0,Y(659),self.width-5,30,C.raised)
        stroke(switch,C.accent,.63)
        switch.TextColor3=C.accent
        bindLayout(function(w) switch.Size=UDim2.fromOffset(w-5,30) end)
        self.pageScope:connect(switch.Activated,function()
            if self.cameraLooking then return end
            self.shieldAdvanced=not advanced
            if draw then draw() end
        end)
        setCanvas(706) -- no scrolling in 740px compact layout; advanced stays accessible
    end
    local function camera()
        heading(0,"YOUR CAMERA","All changes are local and revert on unload")
        addToggle(46,"Zoom unlocker","Increase the camera's maximum permitted distance.",
            {"camera","zoom"},true)
        slider(120,"Maximum zoom",{"camera","zoomDistance"},8,1000000,1," studs",true)
        addToggle(213,"Field of view","Use a personally adjustable field of view.",
            {"camera","fov"},true)
        slider(287,"Field of view",{"camera","fovValue"},40,120,1," deg")
        addToggle(379,"Preserve native item aiming","Temporarily respect normal ADS zoom and aiming behaviour.",
            {"camera","preserveAim"},false)
        setCanvas(454)
    end
    local function theme()
        heading(0,"TINT & CLARITY","Hollow outlines, compact labels and your saved palette")
        for i,c in ipairs({"killer","survivors","generators","pallets","windows",
            "hooks","exits","traps","zombies","carrying"}) do
            makeColour(46+math.floor((i-1)/2)*60,c,(i-1)%2+1)
        end
        addCard(357,"Objective colours","Live state colours; completed generators disappear.",
            {"style","states"},1,2,103)
        addCard(357,"Killer carry cue","Carry state changes the killer outline colour.",
            {"style","carryCue"},2,2,103)
        addToggle(470,"Player health colours","Injured players turn gold or red; carry cue takes priority.",
            {"style","health"},false)
        slider(546,"Outline strength",{"style","strength"},.05,1,.01,"",false,1,2)
        slider(546,"Label size",{"style","tagSize"},10,24,1," px",false,2,2)
        slider(626,"Object range",{"style","distance"},50,1000000,1,"",true,1,2)
        slider(626,"Player range",{"style","playerDistance"},50,1000000,1,"",true,2,2)
        setCanvas(710)
    end
    local drawers={Overview=overview,Visuals=visuals,Combat=combat,
        Movement=movement,Shield=shield,Camera=camera,Theme=theme}
    draw=function()
        -- A pointer callback must never retain controls from a destroyed page.
        self.slider,self.dragging,self.resizing=nil,nil,nil
        local focused=S.Input:GetFocusedTextBox()
        if focused and focused:IsDescendantOf(gui) then pcall(focused.ReleaseFocus,focused) end
        self:closePalette()
        if self.pageScope then self.pageScope:destroy() end
        self.pageScope=scope:child()
        table.clear(self.layouts)
        table.clear(self.rows)
        self.shieldStatusLabel,self.shieldEvidenceLabel,self.shieldRequestLabel=nil,nil,nil
        self.shieldMotionLabel,self.shieldCooldownLabel,self.shieldImpactLabel,self.abyssStatusLabel=nil,nil,nil
        self.shieldHomingLabel=nil
        self.liveMetrics=nil
        for _,child in ipairs(body:GetChildren()) do child:Destroy() end
        body.CanvasPosition=Vector2.zero
        local page=hub.cfg.page
        if not drawers[page] then page="Overview" end
        local title=titles[page] or titles.Overview
        headline.Text=title[1]
        summary.Text=title[2]
        drawers[page]()
        self:refresh()
        self:fit()
    end
    local function navRefresh()
        for page,item in pairs(navButtons) do
            local active=hub.cfg.page==page
            item.button.BackgroundColor3=active and C.raised or item.hover and C.panel or C.nav
            item.bar.Visible=active
            item.label.TextColor3=active and C.text or C.dim
            item.glyph.BackgroundColor3=active and C.panel or C.off
            item.index.TextColor3=active and C.accent or C.faint
        end
    end
    function self:updateLive()
        if not scope.alive then return end
        local roundActive=hub:roundActive()
        navDot.BackgroundColor3=roundActive and C.mint or C.accent
        navStatusText.Text=roundActive and "MATCH ACTIVE" or "LOBBY / IDLE"
        navStatusSmall.Text=roundActive and "Monitoring this round" or "Waiting for a round"
        liveDot.BackgroundColor3=roundActive and C.mint or C.accent
        liveLabel.Text=roundActive and "IN MATCH" or "LOBBY"
        liveLabel.TextColor3=roundActive and C.mint or C.accent
        local report=hub.shieldCharge and hub.shieldCharge:status()
        if self.shieldHomingLabel then
            local homing=hub.shieldHoming and hub.shieldHoming:status()
            if not hub.cfg.assist.shieldHoming then
                self.shieldHomingLabel.Text="LEFT ALT: OFF - enable killer pursuit above"
                self.shieldHomingLabel.TextColor3=C.dim
            elseif homing and homing.tracking then
                self.shieldHomingLabel.Text=string.format("LEFT ALT: LOCKED / %s%s / %.0f studs",
                    tostring(homing.target or "killer"):sub(1,22),
                    homing.carrying and " [CARRYING]" or "",
                    homing.distance or 0)
                self.shieldHomingLabel.TextColor3=C.mint
            elseif homing and homing.held then
                self.shieldHomingLabel.Text="LEFT ALT: "..tostring(homing.state)
                self.shieldHomingLabel.TextColor3=C.accent
            else
                self.shieldHomingLabel.Text="LEFT ALT: ARMED - hold during any native Riot Shield rush"
                self.shieldHomingLabel.TextColor3=C.dim
            end
        end
        if self.shieldStatusLabel then
            self.shieldStatusLabel.Text=report and ("Rush: "..tostring(report.lifecycleState or "observing")..
                "  |  last stop: "..tostring(report.lastStopReason or "none")) or "Shield module unavailable"
            local gateSynced=report and report.nativeGateClockMatched
                and report.currentNativeReadySeconds
                and math.abs(report.currentNativeReadySeconds-(report.selectedSeconds or 3))<.001
            local nativeCue=report and report.activeIndicatorLaunchMatched==true
            self.shieldRequestLabel.Text=string.format(
                "STUN CUE 3s %s / manual BOOST %.1fs: gate %s",
                nativeCue and "MATCH" or "UNVERIFIED",
                report and report.selectedSeconds or 3,
                gateSynced and "LOCAL MATCH" or "PENDING")
            local count=report and report.serverStunCount or 0
            self.shieldEvidenceLabel.Text="Server stuns: "..tostring(count)..
                " | under 3s: "..tostring(report and report.underThreeStunReceipts or 0)..
                " | target window: "..tostring(report and report.selectedTargetStunReceipts or 0)
            local observed=report and report.observedBurstSeconds
            self.shieldMotionLabel.Text=report and report.lastStopReason
                and ("Last stop: "..tostring(report.lastStopReason)..
                    (observed and string.format(" | charged %.3fs",observed) or ""))
                or "Last stop: awaiting matched native server event"
            local cooldown=report and report.serverCooldownValue
            self.shieldCooldownLabel.Text=type(cooldown)=="number"
                and string.format("Cooldown: %.0fs native server reply",cooldown)
                or "Cooldown: awaiting native server result"
            local carry=report and report.lastCarryOutcome
            self.shieldImpactLabel.Text=carry and string.format(
                "Carry: %d drop flag, %d cleared / %d tracked | %s",
                carry.released or 0,carry.clearedFlag or 0,carry.tracked or 0,
                tostring(carry.stopReason))
                or "Carry check: no verified post-stop transition yet"
        end
        if self.abyssStatusLabel then
            local crouch=hub.abyssCrouch and hub.abyssCrouch:status()
            self.abyssStatusLabel.Text=not crouch and "Auto-crouch module unavailable" or not crouch.enabled and "Auto-crouch: OFF"
                or crouch.correctMorph and ("Abysswalker: "..tostring(crouch.state):sub(1,43)..
                    " | native crouches: "..tostring(crouch.stats and crouch.stats.crouched or 0))
                or "Auto-crouch waiting: no Abysswalker killer"
        end
        for _,fn in ipairs(self.rows) do fn() end
        if not self.liveMetrics then return end
        local m=self.liveMetrics
        if m.match then
            m.match.value.Text=roundActive and "LIVE" or "IDLE"
            m.match.value.TextColor3=roundActive and C.mint or C.text
        end
        if m.features then
            local count=0
            for _,value in pairs(hub.cfg.assist) do
                if type(value)=="boolean" and value then count+=1 end
            end
            m.features.value.Text=tostring(count)
            m.features.desc.Text="Assists configured ON"
        end
        if m.errors then
            local count=0
            for _,value in pairs(hub.errors or {}) do count+=value end
            m.errors.value.Text=tostring(count)
            m.errors.value.TextColor3=count>0 and C.red or C.mint
            m.errors.desc.Text=count==0 and "No recorded errors" or "Review diagnostics"
        end
        if m.cooldown then
            local cd=report and report.serverCooldownValue
            m.cooldown.value.Text=type(cd)=="number" and fmt(cd,"%.0fs") or "--"
            m.cooldown.desc.Text=type(cd)=="number" and "Current server response" or "Awaiting response"
        end
        if m.burst then
            m.burst.value.Text=hub.cfg.assist.shieldMotion and "4s" or "3s"
            m.burst.value.TextColor3=hub.cfg.assist.shieldMotion and C.accent or C.text
            m.burst.desc.Text=hub.cfg.assist.shieldMotion and "Local phase target" or "Stock reference"
        end
        if m.ramp then
            m.ramp.value.Text=hub.cfg.assist.shieldFastRamp
                and string.format("%.1fs?",hub.cfg.assist.shieldRampSeconds or 2) or "4s"
            m.ramp.desc.Text=hub.cfg.assist.shieldFastRamp
                and "Native local target" or "Stock reference"
        end
    end
    function self:refresh()
        if not scope.alive then return end
        version.Text="VERSION  "..hub.version:upper().." / "..tostring(hub.build):upper()
        keyBtn.Text=self.capturing and "PRESS A KEY" or
            hub.cfg.menuKey=="RightShift" and "R SHIFT" or hub.cfg.menuKey:upper()
        navRefresh()
        self:updateLive()
        self:updateScrolling()
    end
    function self:updateScrolling()
        local content=body.CanvasSize.Y.Offset
        local visible=body.Size.Y.Offset
        local needed=content>visible+1
        body.ScrollingEnabled=needed
        body.ScrollBarThickness=needed and 3 or 0
        if not needed then body.CanvasPosition=Vector2.zero
        elseif body.CanvasPosition.Y>content-visible then
            body.CanvasPosition=Vector2.new(0,math.max(0,content-visible))
        end
    end
    function self:fit()
        local camera=S.Workspace.CurrentCamera
        local viewport=camera and camera.ViewportSize or Vector2.new(1280,720)
        local geometry=Ui.geometry(viewport.X,viewport.Y,hub.cfg.size,hub.cfg.position)
        local w,h,factor,x,y=geometry.width,geometry.height,geometry.scale,geometry.x,geometry.y
        scale.Scale=factor
        window.Size=UDim2.fromOffset(w,h)
        window.Position=UDim2.fromOffset(x,y)
        shadow.Position=UDim2.fromOffset(x,y+5*factor)
        shadow.Size=UDim2.fromOffset((w+15)*factor,(h+15)*factor)
        nav.Size=UDim2.fromOffset(NAV_W,h-FOOTER_H)
        navEdge.Size=UDim2.fromOffset(1,h-FOOTER_H)
        navStatus.Position=UDim2.fromOffset(10,h-91)
        header.Size=UDim2.fromOffset(w-NAV_W,86)
        headerRule.Size=UDim2.fromOffset(w-NAV_W,1)
        liveChip.Position=UDim2.fromOffset(w-NAV_W-99,13)
        liveChip.Size=UDim2.fromOffset(81,26)
        eyebrow.Size=UDim2.fromOffset(w-NAV_W-135,14)
        headline.Size=UDim2.fromOffset(w-NAV_W-142,29)
        summary.Size=UDim2.fromOffset(w-NAV_W-40,15)
        body.Position=UDim2.fromOffset(CONTENT_LEFT,CONTENT_TOP)
        body.Size=UDim2.fromOffset(w-CONTENT_LEFT-14,h-CONTENT_TOP-FOOTER_H-10)
        footer.Size=UDim2.new(1,0,0,FOOTER_H)
        saveBtn.Position=UDim2.fromOffset(w-224,9)
        unloadBtn.Position=UDim2.fromOffset(w-89,9)
        hint.Visible=w>=610
        version.Size=UDim2.fromOffset(w-NAV_W-39,12)
        self.width=w-CONTENT_LEFT-15
        for _,fn in ipairs(self.layouts) do fn(self.width) end
        self:updateScrolling()
        toast.Position=UDim2.fromOffset(CONTENT_LEFT,h-FOOTER_H-42)
        toast.Size=UDim2.fromOffset(w-CONTENT_LEFT-14,32)
    end
    function self:finishInteractions()
        self.slider=nil
        self.dragging=nil
        self.resizing=nil
        self.capturing=false
        self:closePalette()
        for _,item in pairs(navButtons) do item.hover=false end
        local focused=S.Input:GetFocusedTextBox()
        if focused and focused:IsDescendantOf(gui) then pcall(focused.ReleaseFocus,focused) end
        if hub.dirty then hub:save() end
        self:refresh()
    end
    local mouseShield=make("Frame",{Name="MouseLookShield",Size=UDim2.fromScale(1,1),
        BackgroundTransparency=1,Active=true,Visible=false,ZIndex=42},window)
    function self:setCameraLooking(value)
        if self.cameraLooking==value then return end
        if value then self:finishInteractions() end
        self.cameraLooking=value
        mouseShield.Visible=value
        summary.Text=value and "Release right mouse to edit the hub." or
            (titles[hub.cfg.page] or titles.Overview)[2]
    end
    function self:updateMouse()
        if hub.cursor then hub.cursor:step() end
    end
    function self:setVisible(value)
        if not value then self:finishInteractions() end
        window.Visible,shadow.Visible=value,value
        self:updateMouse()
        hub:set({"menuVisible"},value)
    end
    local function pointer(input)
        return Vector2.new(input.Position.X,input.Position.Y)
    end
    local function startResize(input,dx,dy)
        if input.UserInputType~=Enum.UserInputType.MouseButton1
            and input.UserInputType~=Enum.UserInputType.Touch then return end
        if self.cameraLooking then return end
        self:closePalette()
        self.resizing={at=pointer(input),w=window.Size.X.Offset,
            h=window.Size.Y.Offset,x=window.Position.X.Offset,
            y=window.Position.Y.Offset,dx=dx,dy=dy,factor=scale.Scale}
        self.dragging=nil
    end
    for _,edge in ipairs({{-1,0},{1,0},{0,-1},{0,1},{-1,-1},{1,-1},{-1,1},{1,1}}) do
        local dx,dy=edge[1],edge[2]
        local grip=make("Frame",{Name="Resize_"..dx.."_"..dy,
            BackgroundTransparency=1,BorderSizePixel=0,Active=true,ZIndex=6,
            AnchorPoint=Vector2.new(dx==1 and 1 or 0,dy==1 and 1 or 0),
            Position=UDim2.new(dx==1 and 1 or 0,0,dy==1 and 1 or 0,0),
            Size=UDim2.new(dx==0 and 1 or 0,dx==0 and -20 or (dy==0 and 7 or 13),
                dy==0 and 1 or 0,dy==0 and -20 or (dx==0 and 7 or 13))},window)
        scope:connect(grip.InputBegan,function(input) startResize(input,dx,dy) end)
    end
    scope:connect(window.InputBegan,function(input)
        if input.UserInputType~=Enum.UserInputType.MouseButton1
            and input.UserInputType~=Enum.UserInputType.Touch then return end
        local point=pointer(input)
        local offset=(point-window.AbsolutePosition)/scale.Scale
        if self.cameraLooking or self.resizing or offset.Y<5 or offset.Y>80
            or offset.X<NAV_W+6 or offset.X>window.Size.X.Offset-106 then return end
        self.dragging={at=point,x=window.Position.X.Offset,y=window.Position.Y.Offset}
    end)
    scope:connect(S.Input.InputChanged,function(input)
        if input.UserInputType~=Enum.UserInputType.MouseMovement
            and input.UserInputType~=Enum.UserInputType.Touch then return end
        local camera=S.Workspace.CurrentCamera
        local viewport=camera and camera.ViewportSize or Vector2.new(1280,720)
        if self.slider then self.slider(input.Position.X)
        elseif self.resizing then
            local r=self.resizing
            local delta=(pointer(input)-r.at)/r.factor
            local w=math.clamp(r.w+delta.X*r.dx,610,math.max(610,math.min(980,viewport.X-24)))
            local h=math.clamp(r.h+delta.Y*r.dy,465,math.max(465,math.min(740,viewport.Y-24)))
            hub:set({"size"},{w=w,h=h},true)
            hub:set({"position"},{x=(r.x+(w-r.w)*r.dx*r.factor*.5)/viewport.X,
                y=(r.y+(h-r.h)*r.dy*r.factor*.5)/viewport.Y},true)
            self:fit()
        elseif self.dragging then
            local delta=pointer(input)-self.dragging.at
            hub:set({"position"},{x=(self.dragging.x+delta.X)/viewport.X,
                y=(self.dragging.y+delta.Y)/viewport.Y},true)
            self:fit()
        end
    end)
    scope:connect(S.Input.InputEnded,function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1
            or input.UserInputType==Enum.UserInputType.Touch then
            if self.slider or self.dragging or self.resizing then
                self:finishInteractions()
            end
        end
    end)
    self:fit()
    draw()
    return self
end
return Ui

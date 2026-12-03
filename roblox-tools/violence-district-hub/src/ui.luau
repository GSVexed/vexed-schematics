-- VEXED VD / NOVA UI system - rc.28
-- A purpose-built lightweight Roblox interface. Single ScreenGui, no blur,
-- no large assets, no per-frame layout reconstruction or background polling.
local Ui = {}
function Ui.geometry(viewportX,viewportY,size,position)
    local w=math.clamp(size.w,720,1180)
    local h=math.clamp(size.h,600,920)
    local factor=math.max(.1,math.min(1,(viewportX-18)/w,(viewportY-18)/h))
    local halfW,halfH=w*factor*.5,h*factor*.5
    return {width=w,height=h,scale=factor,
        x=math.clamp(position.x*viewportX,halfW+8,math.max(halfW+8,viewportX-halfW-8)),
        y=math.clamp(position.y*viewportY,halfH+8,math.max(halfH+8,viewportY-halfH-8)),
        contentWidth=w-240,contentHeight=h-195}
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
    if (key=="shieldMotion" or key=="shieldCharge") and not hub.shieldCharge
        or key=="shieldGuide" and not hub.shieldGuide
        or key=="abyssCrouch" and not hub.abyssCrouch
        or key=="adaptiveEvade" and not hub.evade
        or key=="parry" and not (hub.parry and hub.parry.capable)
        or hub:roundActive() and ((key=="gun" and not caps.gun)
            or (key=="flashlight" and not caps.flashFacing)
            or ((key=="haste" or key=="noFall") and not caps.haste)
            or key=="fastVault" and not caps.fastVault) then return "WAIT",false end
    if key=="shieldMotion" or key=="shieldCharge" or key=="haste" or key=="noFall"
        or key=="abyssCrouch" or key=="adaptiveEvade" then return "TEST",false end
    return "ON",true
end
function Ui.mount(hub,Config)
    local S,scope=hub.S,hub.scope:child()
    local self={scope=scope,layouts={},rows={},navItems={},lastLive=0,
        pageScope=nil,width=540,slider=nil,dragging=nil,resizing=nil,capturing=false}
    local C={
        bg=Color3.fromRGB(12,18,29),nav=Color3.fromRGB(16,23,36),
        head=Color3.fromRGB(18,26,40),panel=Color3.fromRGB(22,31,46),
        raised=Color3.fromRGB(27,38,56),line=Color3.fromRGB(45,61,81),
        accent=Color3.fromRGB(236,192,116),glow=Color3.fromRGB(180,124,55),
        text=Color3.fromRGB(242,245,251),dim=Color3.fromRGB(150,166,184),
        faint=Color3.fromRGB(108,126,149),mint=Color3.fromRGB(105,226,186),
        red=Color3.fromRGB(240,145,141),off=Color3.fromRGB(36,48,66)}
    local pages={"Overview","Visuals","Combat","Movement","Shield","Camera","Theme"}
    local titles={
        Overview={"COMMAND CENTRE","Live status, active systems and quick controls"},
        Visuals={"VISUAL INTELLIGENCE","Hollow outlines and clean contextual labels"},
        Combat={"COMBAT ASSISTS","Timing, precision and chase survival"},
        Movement={"MOVEMENT TUNING","Subtle, responsive movement controls"},
        Shield={"RIOT SHIELD","Server-aware rush diagnostics and controls"},
        Camera={"CAMERA CONTROL","Free look, field of view and normal aiming"},
        Theme={"APPEARANCE","Aura styles, palette and visibility range"}}
    local colorNames={killer="Killer",survivors="Survivors",generators="Generators",
        pallets="Pallets",windows="Windows",hooks="Hooks",exits="Exit gates",
        traps="Traps",zombies="Zombies",carrying="Carry cue"}
    local icons={"01","02","03","04","05","06","07"}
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
        return round(b,9)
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
        BackgroundColor3=Color3.fromRGB(0,0,0),BackgroundTransparency=.55,
        BorderSizePixel=0,Active=false,Visible=hub.cfg.menuVisible},gui),20)
    local window=round(make("Frame",{Name="Window",AnchorPoint=Vector2.new(.5,.5),
        BackgroundColor3=C.bg,BorderSizePixel=0,Active=true,
        ClipsDescendants=true,Visible=hub.cfg.menuVisible},gui),17)
    self.window=window
    stroke(window,C.line,.08,1.15)
    local scale=make("UIScale",{},window)
    local nav=make("Frame",{Name="Navigation",Position=UDim2.fromOffset(0,0),
        BackgroundColor3=C.nav,BorderSizePixel=0,Active=true},window)
    grad(nav,Color3.fromRGB(18,29,44),C.nav,90)
    local navEdge=rule(window,193,0,1,600,C.line)
    local header=make("Frame",{Name="Header",Position=UDim2.fromOffset(195,0),
        BackgroundColor3=C.head,BorderSizePixel=0,Active=false},window)
    grad(header,Color3.fromRGB(29,42,59),C.head,0)
    rule(window,195,113,800,1,C.line)
    local sideLight=rule(nav,0,0,3,92,C.accent)
    sideLight.BackgroundTransparency=.2
    local logo=round(make("Frame",{Name="BrandMark",Position=UDim2.fromOffset(20,26),
        Size=UDim2.fromOffset(35,35),BackgroundColor3=C.raised,BorderSizePixel=0},nav),10)
    stroke(logo,C.glow,.15)
    text(logo,"V",10,1,18,32,20,C.accent,true)
    local brand=text(nav,"VEXED",65,21,120,25,20,C.text,true)
    brand.TextXAlignment=Enum.TextXAlignment.Left
    text(nav,"DISTRICT / CONTROL",66,48,123,13,9,C.accent,true)
    rule(nav,20,85,155,1,C.line)
    local menuLabel=text(nav,"WORKSPACE",20,104,145,17,10,C.faint,true)
    local navButtons={}
    local draw
    for i,page in ipairs(pages) do
        local b=round(make("TextButton",{Name="Page_"..page,
            Text="",Position=UDim2.fromOffset(12,128+(i-1)*52),
            Size=UDim2.fromOffset(171,44),BackgroundColor3=C.nav,
            BorderSizePixel=0,AutoButtonColor=false},nav),10)
        local strip=round(make("Frame",{Position=UDim2.fromOffset(0,9),
            Size=UDim2.fromOffset(3,26),BackgroundColor3=C.accent,
            BorderSizePixel=0,Visible=false},b),5)
        local glyph=round(make("Frame",{Name="Glyph",Position=UDim2.fromOffset(12,9),
            Size=UDim2.fromOffset(27,26),BorderSizePixel=0,
            BackgroundColor3=C.off},b),7)
        local index=text(glyph,icons[i],5,0,20,26,10,C.faint,true)
        local label=text(b,page,49,0,115,44,12,C.dim,true)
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
        BackgroundColor3=C.panel,BorderSizePixel=0,Position=UDim2.fromOffset(15,0),
        Size=UDim2.fromOffset(162,45)},nav),10)
    stroke(navStatus,C.line,.3)
    local navDot=dot(navStatus,11,13,C.mint,8)
    local navStatusText=text(navStatus,"RUNTIME READY",26,5,128,20,10,C.text,true)
    local navStatusSmall=text(navStatus,"VD universe only",26,24,128,14,9,C.dim)
    local eyebrow=text(header,"VEXED  /  SURVIVOR OPERATIONS",25,14,390,16,10,C.accent,true)
    local headline=text(header,"COMMAND CENTRE",25,33,430,34,25,C.text,true)
    local summary=text(header,"Live status, active systems and quick controls",26,73,475,23,11,C.dim)
    local liveChip=round(make("Frame",{BackgroundColor3=C.panel,BorderSizePixel=0},header),11)
    stroke(liveChip,C.line,.22)
    local liveDot=dot(liveChip,12,11,C.mint,8)
    local liveLabel=text(liveChip,"LIVE",25,0,75,31,10,C.mint,true)
    local version=text(header,"",26,94,450,13,9,C.faint,true)
    self.versionLabel=version
    local body=make("ScrollingFrame",{Name="Content",BackgroundTransparency=1,
        BorderSizePixel=0,ScrollingDirection=Enum.ScrollingDirection.Y,
        ScrollBarThickness=2,ScrollBarImageColor3=C.accent,
        CanvasSize=UDim2.fromOffset(0,0),ScrollBarImageTransparency=.18},window)
    self.body=body
    local footer=make("Frame",{Name="Footer",AnchorPoint=Vector2.new(0,1),
        Position=UDim2.fromScale(0,1),Size=UDim2.new(1,0,0,54),
        BackgroundColor3=C.nav,BorderSizePixel=0},window)
    rule(footer,0,0,1200,1,C.line)
    local keyBtn=btn(footer,"R SHIFT",18,12,93,30,C.raised)
    stroke(keyBtn,C.line,.15)
    local hint=text(footer,"SHOW / HIDE",121,0,140,54,10,C.dim,true)
    local saveBtn=btn(footer,"ALL CHANGES SAVED",0,12,158,30,C.panel)
    saveBtn.TextColor3=C.mint
    stroke(saveBtn,C.line,.3)
    local unloadBtn=btn(footer,"UNLOAD",0,12,84,30,C.panel)
    unloadBtn.TextColor3=C.dim
    stroke(unloadBtn,C.line,.3)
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
            message=="Saved" and "ALL CHANGES SAVED" or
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
        local over=text(body,title:upper(),2,y,450,16,10,C.accent,true)
        local sub=text(body,detail or "",2,y+19,510,19,11,C.dim)
        bindLayout(function(w)
            over.Size=UDim2.fromOffset(w-8,16)
            sub.Size=UDim2.fromOffset(w-8,20)
        end)
    end
    local function section(y,value)
        local l=text(body,value:upper(),3,y,420,18,10,C.faint,true)
        local r=rule(body,0,y+22,400,1,C.line)
        bindLayout(function(w) l.Size=UDim2.fromOffset(w,18) r.Size=UDim2.fromOffset(w-10,1) end)
    end
    local function selectedButton(b,active)
        b.BackgroundColor3=active and C.accent or C.off
        b.TextColor3=active and C.bg or C.dim
        local edge=b:FindFirstChild("Border")
        if edge then edge.Color=active and C.accent or C.line end
    end
    local function addToggle(y,title,detail,path,major)
        local height=detail and 62 or 52
        local row=round(make("TextButton",{Name="Toggle_"..path[#path],
            Text="",BackgroundColor3=C.panel,BorderSizePixel=0,AutoButtonColor=false,
            Position=UDim2.fromOffset(0,y),Size=UDim2.fromOffset(540,height)},body),11)
        stroke(row,C.line,.28)
        local bar=round(make("Frame",{Position=UDim2.fromOffset(0,10),
            Size=UDim2.fromOffset(3,height-20),BackgroundColor3=major and C.accent or C.line,
            BorderSizePixel=0},row),5)
        local name=text(row,title,17,detail and 10 or 8,360,24,13,C.text,true)
        local desc=detail and text(row,detail,18,32,380,25,10,C.dim) or nil
        if desc then desc.TextWrapped=true desc.TextTruncate=Enum.TextTruncate.None end
        local badge=round(make("Frame",{Size=UDim2.fromOffset(67,29),
            BackgroundColor3=C.off,BorderSizePixel=0},row),9)
        local bd=dot(badge,10,12,C.faint,6)
        local status=text(badge,"OFF",23,0,42,29,10,C.dim,true)
        bindLayout(function(w)
            row.Size=UDim2.fromOffset(w-6,height)
            name.Size=UDim2.fromOffset(w-115,24)
            if desc then desc.Size=UDim2.fromOffset(w-112,25) end
            badge.Position=UDim2.fromOffset(w-87,(height-29)/2)
        end)
        local function refresh()
            local on=hub:get(path)==true
            local words,ready=Ui.assistState(hub,path)
            local tint=ready and C.mint or on and C.accent or C.dim
            badge.BackgroundColor3=ready and Color3.fromRGB(26,65,58) or C.off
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
            AutoButtonColor=false},body),12)
        stroke(b,C.line,.22)
        local light=round(make("Frame",{Position=UDim2.fromOffset(14,14),
            Size=UDim2.fromOffset(26,26),BackgroundColor3=C.off,
            BorderSizePixel=0},b),8)
        local glyph=text(light,column==1 and "01" or "02",5,0,18,26,10,C.accent,true)
        local name=text(b,title,14,41,205,24,12,C.text,true)
        local desc=text(b,detail or "",14,68,230,29,10,C.dim)
        desc.TextWrapped=true desc.TextTruncate=Enum.TextTruncate.None
        desc.TextYAlignment=Enum.TextYAlignment.Top
        local sw=round(make("Frame",{BackgroundColor3=C.off,BorderSizePixel=0},b),8)
        local state=text(sw,"OFF",0,0,58,27,10,C.dim,true)
        state.TextXAlignment=Enum.TextXAlignment.Center
        bindLayout(function(w)
            local cw=(w-6-(columns-1)*9)/columns
            b.Position,b.Size=UDim2.fromOffset((column-1)*(cw+9),y),UDim2.fromOffset(cw,height)
            name.Size=UDim2.fromOffset(cw-28,24)
            desc.Size=UDim2.fromOffset(cw-28,height-73)
            sw.Position,sw.Size=UDim2.fromOffset(cw-68,13),UDim2.fromOffset(54,27)
            state.Size=UDim2.fromOffset(54,27)
        end)
        self.rows[#self.rows+1]=function()
            local on=hub:get(path)==true
            b.BackgroundColor3=on and C.raised or C.panel
            local words,ready=Ui.assistState(hub,path)
            sw.BackgroundColor3=ready and Color3.fromRGB(28,66,58) or C.off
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
        local frame=round(make("Frame",{Position=UDim2.fromOffset(0,y),
            BackgroundColor3=C.panel,BorderSizePixel=0},body),11)
        stroke(frame,C.line,.24)
        local name=text(frame,title,15,8,310,25,12,C.text,true)
        local numeric=round(make("TextBox",{Text="",BackgroundColor3=C.off,
            BorderSizePixel=0,ClearTextOnFocus=false,TextColor3=C.accent,
            Font=Enum.Font.GothamBold,TextSize=12,TextXAlignment=Enum.TextXAlignment.Center,
            Size=UDim2.fromOffset(108,29)},frame),8)
        local hit=make("Frame",{Name="SliderHitArea",Position=UDim2.fromOffset(14,40),
            BackgroundTransparency=1,Size=UDim2.new(1,-28,0,25),Active=true},frame)
        local track=round(make("Frame",{Position=UDim2.fromOffset(4,10),
            Size=UDim2.new(1,-8,0,5),BackgroundColor3=C.off,
            BorderSizePixel=0},hit),4)
        local fill=round(make("Frame",{Size=UDim2.fromScale(.5,1),
            BackgroundColor3=C.accent,BorderSizePixel=0},track),4)
        grad(fill,C.glow,C.accent,0)
        local handle=round(make("Frame",{AnchorPoint=Vector2.new(.5,.5),
            Size=UDim2.fromOffset(12,12),Position=UDim2.fromScale(.5,.5),
            BackgroundColor3=C.text,BorderSizePixel=0},track),8)
        bindLayout(function(w)
            local count=columns or 1
            local cw=(w-6-(count-1)*9)/count
            local compact=count>1
            frame.Position=UDim2.fromOffset(((column or 1)-1)*(cw+9),y)
            frame.Size=UDim2.fromOffset(cw,73)
            name.Size=UDim2.fromOffset(cw-(compact and 105 or 135),25)
            numeric.Size=UDim2.fromOffset(compact and 76 or 108,29)
            numeric.Position=UDim2.fromOffset(cw-(compact and 90 or 120),8)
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
        local panel=round(make("Frame",{Position=UDim2.fromOffset(0,y),
            Size=UDim2.fromOffset(530,59),BackgroundColor3=C.panel,BorderSizePixel=0},body),10)
        stroke(panel,C.line,.4)
        dot(panel,15,13,color or C.accent,6)
        local h=text(panel,heading,28,5,490,24,12,C.text,true)
        local d=text(panel,detail,15,28,500,27,10,C.dim)
        d.TextWrapped=true d.TextTruncate=Enum.TextTruncate.None
        bindLayout(function(w)
            panel.Size=UDim2.fromOffset(w-6,59)
            h.Size=UDim2.fromOffset(w-50,24)
            d.Size=UDim2.fromOffset(w-38,27)
        end)
        return panel
    end
    local function metric(y,col,count,title,value,desc)
        local box=round(make("Frame",{Name="Metric_"..title,
            BackgroundColor3=C.panel,BorderSizePixel=0},body),12)
        stroke(box,C.line,.3)
        local top=text(box,title:upper(),13,8,170,19,9,C.faint,true)
        local number=text(box,value,14,29,145,34,21,C.text,true)
        local caption=text(box,desc or "",14,66,155,17,9,C.dim)
        bindLayout(function(w)
            local cw=(w-6-(count-1)*9)/count
            box.Position,box.Size=UDim2.fromOffset((col-1)*(cw+9),y),
                UDim2.fromOffset(cw,93)
            top.Size=UDim2.fromOffset(cw-20,19)
            number.Size=UDim2.fromOffset(cw-23,34)
            caption.Size=UDim2.fromOffset(cw-23,17)
        end)
        return {value=number,desc=caption,box=box}
    end
    local function setCanvas(h) body.CanvasSize=UDim2.fromOffset(0,h) end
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
            BackgroundColor3=C.panel,BorderSizePixel=0},body),10)
        stroke(tile,C.line,.35)
        local swatch=btn(tile,"",12,14,26,26,Color3.fromHex(hub.cfg.colours[category]))
        stroke(swatch,C.line,.2)
        local name=text(tile,colorNames[category],47,6,132,20,11,C.text,true)
        local hex=round(make("TextBox",{Text="#"..hub.cfg.colours[category],
            ClearTextOnFocus=false,BackgroundColor3=C.off,BorderSizePixel=0,
            TextColor3=C.accent,Font=Enum.Font.GothamBold,TextSize=10,
            TextXAlignment=Enum.TextXAlignment.Center,Size=UDim2.fromOffset(95,24)},tile),7)
        bindLayout(function(w)
            local cw=(w-15)/2
            local left=(col-1)*(cw+9)
            tile.Position,tile.Size=UDim2.fromOffset(left,y),UDim2.fromOffset(cw,56)
            name.Size=UDim2.fromOffset(cw-60,20)
            hex.Position=UDim2.fromOffset(cw-106,27)
            hex.Size=UDim2.fromOffset(cw<265 and 85 or 95,23)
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
            BackgroundColor3=C.panel,BorderSizePixel=0},body),11)
        stroke(tile,C.line,.33)
        local swatch=round(make("Frame",{Position=UDim2.fromOffset(12,13),
            Size=UDim2.fromOffset(18,18),BackgroundColor3=Color3.fromHex(hub.cfg.colours[category]),
            BorderSizePixel=0},tile),5)
        local title=text(tile,colorNames[category],39,9,200,26,12,C.text,true)
        local modeArea=round(make("Frame",{BackgroundColor3=C.off,BorderSizePixel=0},tile),7)
        local choices={}
        for i,words in ipairs({"OFF","AURA","+ TAG"}) do
            local b=btn(modeArea,words,0,1,55,24,C.off)
            b.Name="Mode_"..category.."_"..(i-1)
            b.TextSize=10
            choices[i]=b
            self.pageScope:connect(b.Activated,function()
                if not self.cameraLooking then hub:set({"modes",category},i-1) end
            end)
        end
        bindLayout(function(w)
            local cw=(w-15)/2
            tile.Position,tile.Size=UDim2.fromOffset((col-1)*(cw+9),y),
                UDim2.fromOffset(cw,70)
            title.Size=UDim2.fromOffset(cw-52,26)
            modeArea.Position,modeArea.Size=UDim2.fromOffset(12,40),
                UDim2.fromOffset(cw-24,26)
            local sw=(cw-28)/3
            for i,b in ipairs(choices) do
                b.Position,b.Size=UDim2.fromOffset(2+(i-1)*sw,1),
                    UDim2.fromOffset(sw-2,24)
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
            features=metric(45,2,3,"Enabled","--","Assistance toggles"),
            errors=metric(45,3,3,"Errors","0","Hub runtime")}
        section(156,"Quick actions")
        addToggle(192,"Auto pallet","Hold left mouse to arm. Native drop with early attack anticipation.",
            {"assist","pallet"},true)
        addToggle(261,"Auto skill checks","Perfect-timing attempts on supported checks.",
            {"assist","skillCheck"},false)
        addToggle(330,"Abysswalker counter","Dark Severance only. Uses Left Ctrl; other killers ignored.",
            {"assist","abyssCrouch"},false)
        self.abyssStatusLabel=text(body,"Crouch status: waiting for target",4,405,510,18,10,C.dim)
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
        self.abyssStatusLabel=text(body,"Abysswalker: waiting for native attack cue",5,354,505,20,10,C.dim)
        bindLayout(function(w) self.abyssStatusLabel.Size=UDim2.fromOffset(w-10,20) end)
        section(390,"Aim & equipment")
        addCard(427,"Twist of Fate","Aim correction and hit receipt monitoring.",
            {"assist","gun"},1,2,103)
        addCard(427,"Flashlight","Item-specific aim and interaction checks.",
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
        addToggle(282,"Adaptive Evade / hold Q","Survivors only. Scores clear routes; releases to your native WASD movement.",
            {"assist","adaptiveEvade"},true)
        self.evadeStatusLabel=text(body,"Evade: Armed · hold Q  |  experimental",5,357,510,18,10,C.dim)
        bindLayout(function(w) self.evadeStatusLabel.Size=UDim2.fromOffset(w-10,18) end)
        slider(390,"Aim selection radius",{"assist","radius"},30,2000,1," px")
        note(485,"NATIVE MOVEMENT","Q yields to pallet, parry, crouch, aiming and shield. No speed or hitbox changes.",C.mint)
        setCanvas(550)
    end
    local function shield()
        heading(0,"RIOT SHIELD TELEMETRY","Experimental buffs, native rush and server confirmation")
        self.liveMetrics={
            cooldown=metric(43,1,3,"Cooldown","--","Last rc26: 50s"),
            ramp=metric(43,2,3,"Ramp target","3s","Client target"),
            burst=metric(43,3,3,"Burst target","4s","Experimental")}
        addToggle(149,"Shield motion target","Experimental: 3s ramp and 4s burst; server outcome tracked.",
            {"assist","shieldMotion"},true)
        addToggle(218,"Stun readiness target","Experimental: earlier local gate; early server stun unverified.",
            {"assist","shieldCharge"},true)
        slider(291,"Stun-ready target",{"assist","shieldChargeSeconds"},1,3,.1," s")
        section(381,"Live verification")
        self.shieldStatusLabel=text(body,"Rush: observing native state",5,407,505,20,11,C.accent,true)
        self.shieldRequestLabel=text(body,"Requested: 4s burst / 1.5s readiness",5,432,505,18,10,C.dim)
        self.shieldEvidenceLabel=text(body,"Native patch: waiting for evidence",5,455,505,18,10,C.dim)
        self.shieldMotionLabel=text(body,"Server: four-second burst unverified",5,478,505,18,10,C.dim)
        self.shieldCooldownLabel=text(body,"Cooldown: native response pending",5,501,505,18,10,C.dim)
        bindLayout(function(w)
            for _,v in ipairs({self.shieldStatusLabel,self.shieldRequestLabel,self.shieldEvidenceLabel,
                self.shieldMotionLabel,self.shieldCooldownLabel}) do
                v.Size=UDim2.fromOffset(w-10,v.Size.Y.Offset)
            end
        end)
        addToggle(536,"Pickup save guide","Body-based route estimate; pickup timing and save outcome remain unverified.",
            {"assist","shieldGuide"},false)
        note(605,"PRIOR MATCH EVIDENCE","rc.26 charged stop: 3.147s. The extra second is still unverified.",C.accent)
        setCanvas(677)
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
        self.shieldMotionLabel,self.shieldCooldownLabel,self.abyssStatusLabel=nil,nil,nil
        self.evadeStatusLabel=nil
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
        if self.shieldStatusLabel then
            self.shieldStatusLabel.Text=report and ("Rush: "..tostring(report.lifecycleState or "observing")..
                "  |  last stop: "..tostring(report.lastStopReason or "none")) or "Shield module unavailable"
            self.shieldRequestLabel.Text=string.format("Requested: %.1fs burst / %.1fs stun-ready gate",
                report and report.requestedBurstSeconds or 4,hub.cfg.assist.shieldChargeSeconds)
            self.shieldEvidenceLabel.Text=report and ("Native patches: burst "..
                (report.nativeBurstPatched and "YES" or "NO").." / readiness "..
                (report.nativeReadyPatched and "YES" or "NO")) or "Native patches: not available"
            local observed=report and report.observedBurstSeconds
            self.shieldMotionLabel.Text=observed and string.format("Charged stop: %.3fs observed / 4s server extension unverified",observed)
                or "Server: 4s extension and early stun unverified this session"
            local cooldown=report and report.serverCooldownValue
            self.shieldCooldownLabel.Text=type(cooldown)=="number" and string.format("Cooldown: %.0fs from native server response",cooldown)
                or "Cooldown: awaiting current-session response (rc.26: 50s)"
        end
        if self.evadeStatusLabel then
            local evade=hub.evade and hub.evade:status()
            self.evadeStatusLabel.Text="Evade: "..(evade and tostring(evade.state or "Armed") or "preparing").."  |  experimental"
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
            m.features.desc.Text="Assist features enabled"
        end
        if m.errors then
            local count=0
            for _,value in pairs(hub.errors or {}) do count+=value end
            m.errors.value.Text=tostring(count)
            m.errors.value.TextColor3=count>0 and C.red or C.mint
            m.errors.desc.Text=count==0 and "No recorded errors" or "Review diagnostics"
        end
        if m.cooldown then
            local r=hub.shieldCharge and hub.shieldCharge:status()
            local cd=r and r.serverCooldownValue
            m.cooldown.value.Text=type(cd)=="number" and fmt(cd,"%.0fs") or "--"
            m.cooldown.desc.Text=type(cd)=="number" and "Current server response" or "rc.26 response: 50s"
        end
        if m.burst then
            local r=hub.shieldCharge and hub.shieldCharge:status()
            m.burst.value.Text="4s"
            m.burst.value.TextColor3=C.accent
            m.burst.desc.Text=hub.cfg.assist.shieldMotion and "Requested / unverified" or "Target disabled"
        end
        if m.ramp then
            m.ramp.value.Text=hub.cfg.assist.shieldMotion and "3s" or "4s"
            m.ramp.desc.Text="Client ramp target"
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
        body.ScrollBarThickness=needed and 2 or 0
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
        nav.Size=UDim2.fromOffset(194,h-54)
        navEdge.Size=UDim2.fromOffset(1,h-54)
        navStatus.Position=UDim2.fromOffset(15,h-112)
        header.Size=UDim2.fromOffset(w-195,114)
        liveChip.Position=UDim2.fromOffset(w-305,38)
        liveChip.Size=UDim2.fromOffset(102,31)
        eyebrow.Size=UDim2.fromOffset(w-340,16)
        headline.Size=UDim2.fromOffset(w-344,34)
        summary.Size=UDim2.fromOffset(w-350,23)
        body.Position=UDim2.fromOffset(216,129)
        body.Size=UDim2.fromOffset(w-240,h-195)
        footer.Size=UDim2.new(1,0,0,54)
        saveBtn.Position=UDim2.fromOffset(w-272,12)
        unloadBtn.Position=UDim2.fromOffset(w-103,12)
        hint.Visible=w>=760
        version.Size=UDim2.fromOffset(w-348,13)
        self.width=w-242
        for _,fn in ipairs(self.layouts) do fn(self.width) end
        self:updateScrolling()
        toast.Position=UDim2.fromOffset(216,h-101)
        toast.Size=UDim2.fromOffset(w-240,35)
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
        if self.cameraLooking or self.resizing or offset.Y<5 or offset.Y>90
            or offset.X<198 or offset.X>window.Size.X.Offset-137 then return end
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
            local w=math.clamp(r.w+delta.X*r.dx,720,math.max(720,math.min(1180,viewport.X-24)))
            local h=math.clamp(r.h+delta.Y*r.dy,600,math.max(600,math.min(920,viewport.Y-24)))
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

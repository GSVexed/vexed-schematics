-- Vexed Ink V6 module Checks / 6.3.2.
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
local Assists=deps.Assists
local Navigation=deps.Navigation
local Glass=deps.Glass
local Visuals=deps.Visuals
local Engine=deps.Engine
local controlNames={CircleBase=true,MainBar=true,DdakjiPowerBar=true,QTEScreen=true,Indicator=true}
local Checks={}
Checks.__index=Checks
local function ancestorNamed(node,name,root)
    while node and node~=root do if node.Name==name then return node end node=node.Parent end
    return nil
end
function Checks.new(sender,telemetry)
    local self=setmetatable({sender=sender,telemetry=telemetry,states=U.weak(),status={},recoveryResults=0},Checks)
    self.index=Index.new(function(object) return controlNames[object.Name]==true end,256)
    self.worldIndex=Index.new(function(object)
        return object.Name=="GrabHighlight" and object:IsA("Highlight") or object.Name=="Ball" and object:IsA("BasePart")
            or object.Name==self.characterName and object:IsA("Model")
    end,256)
    return self
end
function Checks:feedback(name,packet)
    if name=="LunchboxRecovery" and type(packet)=="table" and packet.Action=="Result" then
        self.recoveryResults+=1
        self.telemetry:record("recovery",packet.Success and "confirmed_success" or "confirmed_failure",{})
    elseif name=="JumpRopeRating" and type(packet)=="table" then
        if packet.Action=="BalanceResult" or packet.Action=="CancelBalance" then
            self.balanceEnd=os.clock() self.balanceActive=false
            self.telemetry:record("balance",packet.Action=="CancelBalance" and "cancelled" or packet.Success and "confirmed_success" or "confirmed_failure",{})
        elseif packet.Action=="StartBalance" then self.balanceEnd=nil self.balanceActive=true end
    end
end
function Checks:scan(context,config)
    local active=(context.round=="TugOfWar" and config.tug) or (context.round=="Pentathlon" and (config.pentathlon or config.ddakjiGuide)) or (context.round=="JumpRope" and (config.balance or config.jump))
    if self.pg~=context.pg or self.active~=active or not self.rootsAt or os.clock()-self.rootsAt>=0.5 then
        self.rootsAt=os.clock()
        self.pg=context.pg self.active=active
        local roots={}
        if active then for _,object in ipairs(U.children(context.pg)) do
            if object.Name=="ImpactFrames" or object.Name=="OtherUIHolder" or object.Name:lower():find("tug",1,true) then roots[#roots+1]=object end
        end end
        self.index:setRoots(roots)
    end
    local effects=active and context.round=="Pentathlon" and config.pentathlon and U.find(context.world,"Effects") or nil
    self.worldIndex:setRoots(effects and {effects} or {})
    self.characterName=context.character and context.character.Name
    if not self.externalPump then self.index:step(64,0.0004) self.worldIndex:step(48,0.0003) end
end
function Checks:recovery(context,enabled,busy)
    self.status.recovery=enabled and "Waiting for recovery check" or "Off"
    local gui=U.find(context.pg,"LunchboxRecoveryCheck")
    if not gui or not U.visible(gui,context.pg) then return end
    if not enabled or busy or not context.alive or context.guard or context.participant==false then return end
    self.sender:reserve("recovery",{"Space"},90,os.clock()+0.12)
    local started,goal,id=gui:GetAttribute("StartsAt"),gui:GetAttribute("GoalAngle"),gui:GetAttribute("CheckId")
    if not U.finite(started) or not U.finite(goal) or not context.serverNow then self.status.recovery="Unsupported check timing" return end
    local state=self.states[gui]
    if not state or state.id~=id then state={id=id} self.states[gui]=state self.telemetry:record("recovery","detected",{}) end
    self.status.recovery="Timing recovery check"
    local age=context.serverNow-started
    if not state.sent and age>=0 and age<=2 and Logic.angleHit(age*180%360,goal,12) then
        if self.sender:pulse("recovery","Space") then state.sent=true self.telemetry:record("recovery","input_sent",{age=age}) end
    end
end
function Checks:circle(node,owner,context)
    local arrow=U.find(node,"Arrow")
    local goal
    for _,name in ipairs({"Small","Medium","Large"}) do
        local candidate=U.find(node,name)
        if candidate and U.visible(candidate,context.pg) then goal=candidate break end
    end
    local button=U.find(node,"TextButton")
    local label=button and button:FindFirstChildWhichIsA("TextLabel",true)
    local key=U.key(U.get(label,"Text"))
    if key=="X" then key="ButtonX" end
    if not arrow or not goal or not key or not U.visible(arrow,context.pg) then return false end
    local a,g=U.get(arrow,"Rotation"),U.get(goal,"Rotation")
    if not U.finite(a) or not U.finite(g) then return false end
    local state=self.states[node]
    if not state then state={last=-10,armed=true} self.states[node]=state end
    local errorAngle=math.abs(Logic.angleError(a,g))
    if state.goal~=g then state.goal=g state.armed=true end
    if errorAngle>45 then state.armed=true end
    if state.armed and errorAngle<=4 and os.clock()-state.last>=0.25 then
        if self.sender:pulse(owner,key) then
            state.last=os.clock() state.armed=false
            self.telemetry:record(owner,"input_sent",{layout="circle",angle_error=errorAngle})
        end
    end
    return true
end
function Checks:linear(node,owner,context,key,lower,upper)
    local mover=U.find(node,"PlayerMover") or U.find(node,"Needle") or U.find(node,"Indicator") or U.find(node,"Pointer")
    if not mover or not U.visible(mover,context.pg) then return false end
    local state=self.states[mover]
    if not state then state={last=-10,armed=true} self.states[mover]=state end
    local x=mover.Position.X.Scale
    if not lower then
        local zone=U.find(node,"SuccessZone") or U.find(node,"Perfect") or U.find(node,"HitArea") or U.find(node,"Target")
        local mx=U.guiX(mover)
        if not zone or not mx or not U.visible(zone,context.pg) then return false end
        local left,size=zone.AbsolutePosition.X,zone.AbsoluteSize.X
        if size<=0 then return false end
        x=(mx-left)/size lower,upper=0.25,0.75
    end
    local inside=x>=lower and x<=upper
    if not inside then state.armed=true end
    if inside and state.armed and os.clock()-state.last>=0.14 then
        if self.sender:pulse(owner,key) then state.last=os.clock() state.armed=false self.telemetry:record(owner,"input_sent",{layout="bar",ratio=x}) end
    end
    return true
end
-- Non-invasive Ddakji guidance. Actual aim/throw remains native and manual.
-- The game can change its bar structure; never infer success from an unknown GUI.
function Checks:ddakji(context,enabled)
    self.status.ddakjiGuide=enabled and "Waiting for Ddakji" or "Off"
    local found
    if enabled and context.round=="Pentathlon" then
        for node in pairs(self.index.items) do
            if node.Name=="DdakjiPowerBar" and node.Parent and U.visible(node,context.pg) then
                found=node
                break
            end
        end
    end
    if not found or not context.pg then
        if self.ddakjiGui then self.ddakjiGui:Destroy() self.ddakjiGui=nil self.ddakjiLabel=nil end
        return
    end
    local value
    for _,name in ipairs({"Power","CurrentPower","Charge","Progress","Percentage"}) do
        local n=found:GetAttribute(name)
        if U.finite(n) then value=n>1 and n<=100 and n/100 or n break end
    end
    if not value then
        for _,name in ipairs({"Fill","Progress","PowerFill","Bar","Meter"}) do
            local child=U.find(found,name)
            local size=U.get(child,"Size")
            if size and size.X and U.finite(size.X.Scale) and size.X.Scale>=0 and size.X.Scale<=1 then
                value=size.X.Scale break
            end
        end
    end
    if value and (value<0 or value>1) then value=nil end
    local info=value and ("Power %.0f%% · native aim / throw"):format(value*100)
        or "Power unavailable · use native meter and aim"
    self.status.ddakjiGuide="Ddakji · "..info
    if not self.ddakjiGui then
        local root=Instance.new("ScreenGui")
        root.Name="VexedInkDdakjiGuide"
        root.ResetOnSpawn=false
        root.IgnoreGuiInset=false
        root.DisplayOrder=123
        root.Parent=context.pg
        local caption=Instance.new("TextLabel")
        caption.Name="Guide"
        caption.Position=UDim2.fromScale(0.27,0.08)
        caption.Size=UDim2.fromScale(0.46,0.045)
        caption.BackgroundColor3=Color3.fromRGB(23,30,31)
        caption.BackgroundTransparency=0.18
        caption.TextColor3=Color3.fromRGB(230,229,196)
        caption.TextStrokeTransparency=0.55
        caption.Font=Enum.Font.GothamMedium
        caption.TextSize=12
        caption.Parent=root
        self.ddakjiGui=root self.ddakjiLabel=caption
    end
    if self.ddakjiLabel then U.set(self.ddakjiLabel,"Text",self.status.ddakjiGuide) end
end

function Checks:step(context,config,busy,menuOpen)
    if context.round~="JumpRope" then self.balanceActive=nil self.balanceEnd=nil end
    self:scan(context,config)
    if self.activeRevision~=self.index.revision or not self.activeAt or os.clock()-self.activeAt>=0.05 then
        self.activeAt=os.clock() self.activeRevision=self.index.revision self.activeControls={}
        for node in pairs(self.index.items) do
            if #self.activeControls>=24 then break end
            if U.visible(node,context.pg) then self.activeControls[#self.activeControls+1]=node end
        end
    end
    self:recovery(context,config.recovery,busy)
    self:ddakji(context,config.ddakjiGuide==true)
    self.status.tug=config.tug and "Waiting for Tug of War" or "Off"
    self.status.pentathlon=config.pentathlon and "Waiting for Pentathlon" or "Off"
    if not context.alive or busy or context.started and context.participant==false then return end
    if context.round=="TugOfWar" and config.tug then
        local compatible=false
        for _,node in ipairs(self.activeControls) do
            if not U.visible(node,context.pg) or ancestorNamed(node,"LunchboxRecoveryCheck",context.pg) then continue end
            if node.Name=="CircleBase" then compatible=self:circle(node,"tug",context) or compatible
            elseif node.Name=="MainBar" then
                local root=node
                local isTug=false
                while root and root~=context.pg do if root.Name:lower():find("tug",1,true) then isTug=true break end root=root.Parent end
                if isTug then
                    local label=node.Parent:FindFirstChild("Keybind",true) or node.Parent:FindFirstChild("InputKey",true)
                    local key=U.key(U.get(label,"Text"))
                    if key then compatible=self:linear(node,"tug",context,key) or compatible end
                end
            end
        end
        self.status.tug=compatible and "Timing native check · live verification pending" or "Waiting for compatible skill-check UI"
    end
    if not config.pentathlon or context.round~="Pentathlon" then return end
    self.status.pentathlon="Waiting for active event"
    for _,node in ipairs(self.activeControls) do
        if not U.visible(node,context.pg) then continue end
        local gonggi=ancestorNamed(node,"Gonggi",context.pg)
        if node.Name=="QTEScreen" and gonggi then
            local inner=U.path(node,"MainBar","ButtonContents","Inner")
            local best
            for _,o in ipairs(U.children(inner)) do
                if o:IsA("ImageLabel") and o.Visible and o.ImageTransparency<0.2 and o:GetAttribute("InputType") then
                    if not best or o.LayoutOrder<best.LayoutOrder then best=o end
                end
            end
            if best then
                local n=best:GetAttribute("InputType")
                local key=({"One","Two","Three","Four"})[n]
                local state=self.states[best]
                if key and not state then
                    if self.sender:pulse("pentathlon",key) then self.states[best]={sent=true} self.telemetry:record("pentathlon","gonggi_key_sent",{number=n}) end
                end
                self.status.pentathlon="Gonggi · matching the sequence"
            end
        elseif node.Name=="MainBar" and ancestorNamed(node,"FlyingStone",context.pg) and not menuOpen then
            self:linear(node,"pentathlon",context,"Mouse1",0.486,0.514)
            self.status.pentathlon="Flying Stone · timing centre"
        elseif node.Name=="MainBar" and ancestorNamed(node,"SpinningTop",context.pg) then
            local mover=U.find(node,"PlayerMover")
            if mover then
                local row=self.states[mover] or {last=-10} self.states[mover]=row
                local x,now=mover.Position.X.Scale,os.clock()
                local velocity=row.sampleAt and now>row.sampleAt and (x-row.x)/(now-row.sampleAt) or 0
                row.x=x row.sampleAt=now
                local key=Logic.balanceKey(x,velocity)
                if key and now-row.last>=0.085 then
                    if self.sender:pulse("pentathlon",key) then row.last=now end
                end
                self.status.pentathlon="Spinning Top · stabilizing"
            end
        end
    end
    if not menuOpen then self:worldPentathlon(context) end
end
function Checks:worldPentathlon(context)
    local holder=U.find(context.pg,"OtherUIHolder")
    local gonggi=U.find(holder,"Gonggi")
    local jegi=U.find(holder,"Jegi")
    local gonggiActive=gonggi and U.visible(gonggi,context.pg)
    local jegiActive=jegi and U.visible(jegi,context.pg)
    if not gonggiActive and not jegiActive then return end
    if not self.lastWorldScan or os.clock()-self.lastWorldScan>=0.6 then
        self.lastWorldScan=os.clock() self.pieces={} self.jegiBall=nil self.jegiRoot=nil
        local effects=U.find(context.world,"Effects")
        for o in pairs(self.worldIndex.items) do
            if not o.Parent then continue end
            if o.Name=="GrabHighlight" and o.Parent:IsA("BasePart") then self.pieces[#self.pieces+1]=o.Parent end
            if o.Name=="Ball" and U.find(o,"Trail") then self.jegiBall=o end
            if o.Name==self.characterName and o:IsA("Model") then self.jegiRoot=U.find(o,"Right Leg") end
        end
    end
    if gonggiActive then
        local qte=U.find(gonggi,"QTEScreen")
        if qte and U.visible(qte,context.pg) then return end
        local camera=context.world.CurrentCamera
        if not camera then return end
        for _,p in ipairs(self.pieces or {}) do
            if not p.Parent or not U.find(p,"GrabHighlight") then continue end
            local row=self.states[p] or {last=-10} self.states[p]=row
            if os.clock()-row.last<0.8 then continue end
            local screen,visible=camera:WorldToScreenPoint(p.Position)
            if visible and screen.Z>0 and self.sender:move("pentathlon",screen.X,screen.Y) and self.sender:pulse("pentathlon","Mouse1") then
                row.last=os.clock() self.telemetry:record("pentathlon","gonggi_piece_input",{})
                self.status.pentathlon="Gonggi · selecting highlighted piece"
                return
            end
        end
    elseif jegiActive and self.jegiBall and self.jegiRoot and self.jegiBall.Parent and self.jegiRoot.Parent then
        local ball,now=self.jegiBall,os.clock()
        local foot=self.jegiRoot.CFrame:PointToWorldSpace(Vector3.new(0,-1,-0.5))
        local distance=(ball.Position-foot).Magnitude
        local falling=self.jegiPosition and ball.Position.Y<self.jegiPosition.Y
        self.jegiPosition=ball.Position
        local trail=U.find(ball,"Trail")
        local waiting=trail and trail.Enabled==false or U.get(ball,"Transparency")==1
        if distance<0.82 and (falling or waiting) and now-(self.lastJegi or -10)>0.72 then
            if self.sender:pulse("pentathlon","Space") then
                self.lastJegi=now self.telemetry:record("pentathlon","jegi_kick_input",{distance=distance})
            end
        end
        self.status.pentathlon="Jegi · watching the kick window"
    end
end
function Checks:Destroy() if self.ddakjiGui then self.ddakjiGui:Destroy() self.ddakjiGui=nil end self.index:Destroy() self.worldIndex:Destroy() for _,owner in ipairs({"tug","recovery","pentathlon"}) do self.sender:releaseOwner(owner) end self.states={} end
return Checks
end

local function fixture()
    local kit={clock=0,files={},queued={},events={},delayed={},warnings={},physical={},mouseDown=false,mouse={X=0,Y=0}}
    local function signal()
        local s={handlers={}}
        function s:Connect(fn) local c={Connected=true,fn=fn} function c:Disconnect() self.Connected=false end self.handlers[#self.handlers+1]=c return c end
        function s:Fire(...) for _,c in ipairs(table.clone(self.handlers)) do if c.Connected then c.fn(...) end end end
        return s
    end
    kit.signal=signal
    local V={}
    local vector
    vector=function(x,y,z)
        return setmetatable({X=x or 0,Y=y or 0,Z=z or 0},V)
    end
    V.__index=function(v,k)
        if k=="Magnitude" then return math.sqrt(v.X*v.X+v.Y*v.Y+v.Z*v.Z) end
        if k=="Unit" then return v/math.max(v.Magnitude,1e-10) end
        if k=="Dot" then return function(a,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end end
        if k=="Lerp" then return function(a,b,t) return a+(b-a)*t end end
    end
    V.__add=function(a,b) return vector(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
    V.__sub=function(a,b) return vector(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
    V.__unm=function(a) return vector(-a.X,-a.Y,-a.Z) end
    V.__mul=function(a,b) if type(a)=="number" then a,b=b,a end return vector(a.X*b,a.Y*b,a.Z*b) end
    V.__div=function(a,b) return vector(a.X/b,a.Y/b,a.Z/b) end
    kit.vector=vector
    local CF={}
    local cf
    cf=function(x,y,z,rx,ry,rz)
        local p=type(x)=="table" and x or vector(x,y,z)
        return setmetatable({Position=p,XVector=rx or vector(1,0,0),YVector=ry or vector(0,1,0),ZVector=rz or vector(0,0,1)},CF)
    end
    function CF:PointToWorldSpace(p) return self.Position+self.XVector*p.X+self.YVector*p.Y+self.ZVector*p.Z end
    function CF:PointToObjectSpace(p) local d=p-self.Position return vector(d:Dot(self.XVector),d:Dot(self.YVector),d:Dot(self.ZVector)) end
    function CF:ToObjectSpace(other) return cf(self:PointToObjectSpace(other.Position)) end
    function CF:ToAxisAngle() return vector(0,1,0),0 end
    CF.__index=CF
    CF.__add=function(a,b) return cf(a.Position+b,nil,nil,a.XVector,a.YVector,a.ZVector) end
    CF.__sub=function(a,b) return cf(a.Position-b,nil,nil,a.XVector,a.YVector,a.ZVector) end
    CF.__mul=function(a,b) return cf(a:PointToWorldSpace(b.Position)) end
    kit.cf=cf
    local function dim(a,b,c,d) return {X={Scale=a,Offset=b},Y={Scale=c,Offset=d}} end
    kit.dim=dim
    local events={InputBegan=true,InputEnded=true,InputChanged=true,MouseButton1Click=true,Heartbeat=true,RenderStepped=true,
        Idled=true,OnTeleport=true,OnClientEvent=true,WindowFocusReleased=true,WindowFocused=true,CharacterAdded=true,DescendantAdded=true,DescendantRemoving=true,ChildAdded=true,ChildRemoved=true}
    local methods={}
    local object
    object=function(class,name,parent,props)
        local o={props=props or {},children={},signals={},attributes={}}
        o.props.ClassName=class o.props.Name=name or class
        if o.props.Visible==nil then o.props.Visible=true end if o.props.Enabled==nil then o.props.Enabled=true end
        if class=="CanvasGroup" then o.props.GroupTransparency=o.props.GroupTransparency or 0 end
        if class=="ImageLabel" then o.props.ImageTransparency=o.props.ImageTransparency or 0 end
        if class=="Highlight" then o.props.OutlineColor={R=1,G=1,B=1} end
        if class=="TextLabel" then o.props.Text=o.props.Text or "" o.props.TextColor3=o.props.TextColor3 or {R=1,G=1,B=1} end
        if class=="Part" then
            o.props.Size=o.props.Size or vector(1,1,1) o.props.Position=o.props.Position or vector()
            o.props.CFrame=o.props.CFrame or cf(o.props.Position) o.props.AssemblyLinearVelocity=o.props.AssemblyLinearVelocity or vector()
        end
        setmetatable(o,{__index=function(_,key)
            if methods[key] then return methods[key] end
            if o.props[key]~=nil then return o.props[key] end
            if key=="Adornee" or key=="Parent" or key=="Character" or key=="PrimaryPart" or key=="CurrentCamera" then return nil end
            if key=="LayoutOrder" then return 0 end
            if key=="AnchorPoint" then return vector() end
            if key=="AbsoluteSize" then
                local size=o.props.Size
                if not size then return vector(1920,1080) end
                local p=o.props.Parent and o.props.Parent.AbsoluteSize or vector(1920,1080)
                return vector(size.X.Offset+size.X.Scale*p.X,size.Y.Offset+size.Y.Scale*p.Y)
            end
            if key=="AbsolutePosition" then
                local p=o.props.Position or dim(0,0,0,0)
                local size=o.props.Parent and o.props.Parent.AbsoluteSize or vector(1920,1080)
                local start=o.props.Parent and o.props.Parent.AbsolutePosition or vector()
                return start+vector(p.X.Offset+p.X.Scale*size.X,p.Y.Offset+p.Y.Scale*size.Y)
            end
            if events[key] then o.signals[key]=o.signals[key] or signal() return o.signals[key] end
            for _,child in ipairs(o.children) do if child.Name==key then return child end end
            error(key.." is not a valid member of "..class,2)
        end,__newindex=function(_,key,value)
            if key=="Parent" then
                local old=o.props.Parent
                local ancestor=old while ancestor do if ancestor.signals.DescendantRemoving then ancestor.signals.DescendantRemoving:Fire(o) end ancestor=ancestor.Parent end
                if old then local n=table.find(old.children,o) if n then table.remove(old.children,n) end end
                o.props.Parent=value
                if old and old.signals.ChildRemoved then old.signals.ChildRemoved:Fire(o) end
                if value and value.signals.ChildAdded then value.signals.ChildAdded:Fire(o) end
                if value then value.children[#value.children+1]=o end
                local node=value while node do if node.signals.DescendantAdded then node.signals.DescendantAdded:Fire(o) end node=node.Parent end
            elseif key=="CFrame" then o.props.CFrame=value o.props.Position=value.Position
            elseif key=="Position" and class=="Part" then o.props.Position=value o.props.CFrame=cf(value)
            else o.props[key]=value end
        end})
        o.Parent=parent return o
    end
    kit.object=object
    function methods:IsA(c)
        return c==self.ClassName or c=="BasePart" and self.ClassName=="Part"
            or c=="GuiObject" and ({Frame=true,ScrollingFrame=true,TextLabel=true,TextButton=true,ImageLabel=true,ImageButton=true,CanvasGroup=true})[self.ClassName]
            or c=="LayerCollector" and self.ClassName=="ScreenGui"
    end
    function methods:GetChildren() if kit.phase=="render" then kit.renderTreeReads=(kit.renderTreeReads or 0)+1 end kit.treeReads=(kit.treeReads or 0)+1 return table.clone(self.children) end
    function methods:FindFirstChild(name,recursive)
        for _,o in ipairs(self.children) do if o.Name==name then return o end end
        if recursive then for _,o in ipairs(self.children) do local found=o:FindFirstChild(name,true) if found then return found end end end
        return nil
    end
    function methods:FindFirstChildOfClass(class) for _,o in ipairs(self.children) do if o:IsA(class) then return o end end return nil end
    function methods:FindFirstChildWhichIsA(class,recursive)
        local direct=self:FindFirstChildOfClass(class) if direct then return direct end
        if recursive then for _,o in ipairs(self.children) do local found=o:FindFirstChildWhichIsA(class,true) if found then return found end end end
        return nil
    end
    function methods:WaitForChild(name) return self:FindFirstChild(name) end
    function methods:GetAttribute(name) return self.attributes[name] end
    function methods:SetAttribute(name,value) self.attributes[name]=value end
    function methods:GetPropertyChangedSignal(name) self.signals[name]=self.signals[name] or signal() return self.signals[name] end
    function methods:Destroy() for _,o in ipairs(self:GetChildren()) do o:Destroy() end self.Parent=nil self.props.destroyed=true end
    function methods:GetFocusedTextBox() return kit.focused end
    function methods:IsKeyDown(key) return kit.physical[key.Name]==true end
    function methods:IsMouseButtonPressed(button) return kit.physical[button.Name=="MouseButton2" and "Mouse2" or "Mouse1"]==true end
    function methods:GetMouseLocation() return vector(kit.mouse.X,kit.mouse.Y) end
    function methods:GetServerTimeNow() return kit.clock end
    function methods:Move(v) self.props.lastMove=v end
    function methods:FireServer() error("Production code attempted a direct game remote") end
    local enum=setmetatable({}, {__index=function(t,k)
        local values=setmetatable({}, {__index=function(v,name) local e={Name=name} rawset(v,name,e) return e end}) rawset(t,k,values) return values
    end})
    local game=object("DataModel","game",nil,{GameId=7008097940,JobId="fixture-job"})
    function game:IsLoaded() return true end
    local services={}
    for _,name in ipairs({"Players","Workspace","UserInputService","RunService","ReplicatedStorage","HttpService","ContextActionService","VirtualInputManager","VirtualUser","GuiService"}) do services[name]=object(name,name,game) end
    function game:GetService(name) return assert(services[name],"Unexpected service "..name) end
    kit.game=game kit.services=services kit.enum=enum
    local world=services.Workspace
    function world:Raycast() return kit.raycastResult end
    local camera=object("Camera","Camera",world,{ViewportSize=vector(1920,1080),CameraType=enum.CameraType.Custom,FieldOfView=70})
    function camera:WorldToScreenPoint(v) return vector(960+v.X*100,500-v.Z*100+36,1),true end
    world.CurrentCamera=camera
    local player=object("Player","LocalPlayer",services.Players,{CameraMaxZoomDistance=40})
    services.Players.LocalPlayer=player
    function services.Players:GetPlayers() return kit.players or {player} end
    local pg=object("PlayerGui","PlayerGui",player)
    object("ScreenGui","ImpactFrames",pg)
    local character=object("Model","Character",world) player.Character=character
    local hum=object("Humanoid","Humanoid",character,{Health=100,MaxHealth=100,WalkSpeed=16,HipHeight=2,FloorMaterial=enum.Material.Plastic})
    local root=object("Part","HumanoidRootPart",character)
    kit.pg=pg kit.player=player kit.character=character kit.humanoid=hum kit.root=root kit.camera=camera
    local values=object("Folder","Values",world)
    kit.round=object("StringValue","CurrentGame",values,{Value=""})
    object("BoolValue","GameStarted",values,{Value=false})
    local remotes=object("Folder","Remotes",services.ReplicatedStorage)
    for _,name in ipairs({"Effects","EffectsUnreliable","LunchboxRecovery","JumpRopeRating"}) do object("RemoteEvent",name,remotes) end
    services.UserInputService.MouseIconEnabled=false
    kit.bound={}
    function services.ContextActionService:BindActionAtPriority(name,fn) kit.bound[name]=fn end
    function services.ContextActionService:UnbindAction(name) kit.bound[name]=nil end
    function services.GuiService:GetGuiInset() return vector(0,36),vector() end
    function services.HttpService:JSONDecode(raw)
        if raw=="[\"LocalPlayer\"]" then return {"LocalPlayer"} end
        error("No fixture settings")
    end
    function services.HttpService:JSONEncode(doc) kit.encodings=kit.encodings or {} kit.encodings[#kit.encodings+1]=doc return "{}" end
    function services.VirtualInputManager:SendKeyEvent(down,key)
        if kit.failDown and down or kit.failUp and not down then error("Transient backend failure") end
        kit.events[#kit.events+1]={key=key.Name,down=down,t=kit.clock}
    end
    function services.VirtualInputManager:SendMouseMoveEvent(x,y) kit.mouse.X=x kit.mouse.Y=y kit.events[#kit.events+1]={move=true,x=x,y=y} end
    function services.VirtualInputManager:SendMouseButtonEvent(_,_,button,down)
        if kit.failDown and down or kit.failUp and not down then error("Transient mouse backend failure") end
        local key=button==1 and "Mouse2" or "Mouse1"
        if button==1 then kit.mouse2Down=down else kit.mouseDown=down end
        kit.events[#kit.events+1]={key=key,down=down,t=kit.clock}
    end
    local env=setmetatable({game=game,Enum=enum,Instance={new=function(class) return object(class,class) end},
        Color3={new=function(r,g,b) return {R=r,G=g,B=b} end,fromRGB=function(r,g,b) return {R=r/255,G=g/255,B=b/255} end},
        UDim={new=function(a,b) return {Scale=a,Offset=b} end},UDim2={new=dim,fromOffset=function(x,y) return dim(0,x,0,y) end,fromScale=function(x,y) return dim(x,0,y,0) end},
        RaycastParams={new=function() return {} end},Vector3={new=vector,zero=vector()},Vector2={new=vector,zero=vector()},CFrame={new=cf,fromAxisAngle=function() return cf(0,0,0) end},
        os={clock=function() return kit.clock end,time=function() return 1796389200 end},tick=function() return kit.clock end,
        task={wait=function(t) kit.clock+=t or 1/60 return t or 1/60 end,spawn=function(fn) fn() end,defer=function(fn) fn() end,
            delay=function(t,fn) kit.delayed[#kit.delayed+1]={at=kit.clock+t,fn=fn} end},
        readfile=function(name) return assert(kit.files[name],"No fixture file") end,writefile=function(name,value)
            kit.writes=kit.writes or {} kit.writes[#kit.writes+1]={name=name,bytes=#value,phase=kit.phase}
            kit.files[name]=value
        end,
        print=function(message) kit.prints=kit.prints or {} kit.prints[#kit.prints+1]=tostring(message) end,queue_on_teleport=function(source) kit.queued[#kit.queued+1]=source end,warn=function(message) kit.warnings[#kit.warnings+1]=message end,
        typeof=function(v) if type(v)=="table" and v.props then return "Instance" end return type(v) end,
    }, {__index=getfenv()})
    env.getgenv=function() return env end
    env.loadstring=function(source) local f=assert(loadstring(source)) setfenv(f,env) return f end
    kit.env=env
    function kit:load(source) return env.loadstring(source)() end
    function kit:advance(dt)
        self.clock+=dt
        local pending=self.delayed self.delayed={}
        for _,row in ipairs(pending) do if row.at<=self.clock then row.fn() else self.delayed[#self.delayed+1]=row end end
    end
    function kit:frame(dt) self:advance(dt) self.phase="render" services.RunService.RenderStepped:Fire(dt) self.phase="heartbeat" services.RunService.Heartbeat:Fire(dt) self.phase=nil end
    return kit
end
return fixture

local function check(v,message) if not v then error(message,2) end end
local clock=0
local function signal()
    local s={handlers={}}
    function s:Connect(fn)
        local c={Connected=true,fn=fn}
        function c:Disconnect() self.Connected=false end
        self.handlers[#self.handlers+1]=c
        return c
    end
    function s:Fire(...)
        for _,c in ipairs(table.clone(self.handlers)) do if c.Connected then c.fn(...) end end
    end
    return s
end
local function vector(x,y,z)
    return setmetatable({X=x or 0,Y=y or 0,Z=z or 0},{__sub=function(a,b) return vector(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end})
end
local function dim(xs,xo,ys,yo) return {X={Scale=xs,Offset=xo},Y={Scale=ys,Offset=yo}} end
local methods={}
local events={InputBegan=true,InputEnded=true,InputChanged=true,MouseButton1Click=true,Heartbeat=true,RenderStepped=true,Idled=true,OnClientEvent=true}
local function object(class,name,parent,props)
    local self={props=props or {},children={},signals={},attributes={}}
    self.props.ClassName,self.props.Name=class,name or class
    if self.props.Visible==nil then self.props.Visible=true end
    self.props.Enabled=true
    setmetatable(self,{__index=function(_,key)
        if methods[key] then return methods[key] end
        local v=self.props[key]
        if v~=nil then return v end
        if key=="Parent" or key=="Character" or key=="PrimaryPart" then return nil end
        if events[key] then self.signals[key]=self.signals[key] or signal() return self.signals[key] end
        if key=="AbsoluteSize" then
            local size=self.props.Size
            return size and vector(size.X.Offset,size.Y.Offset) or vector(1920,1080)
        end
        for _,child in ipairs(self.children) do if child.Name==key then return child end end
        error(key.." is not a valid member of "..class)
    end,__newindex=function(_,key,v)
        if key=="Parent" then
            local old=self.props.Parent
            if old then local i=table.find(old.children,self) if i then table.remove(old.children,i) end end
            self.props.Parent=v
            if v then v.children[#v.children+1]=self end
        else self.props[key]=v end
    end})
    self.Parent=parent
    return self
end
function methods:IsA(class)
    return class==self.ClassName or class=="GuiObject" and ({Frame=true,TextLabel=true,TextButton=true})[self.ClassName]
        or class=="LayerCollector" and self.ClassName=="ScreenGui"
end
function methods:GetChildren() return table.clone(self.children) end
function methods:FindFirstChild(name) for _,child in ipairs(self.children) do if child.Name==name then return child end end end
function methods:FindFirstChildOfClass(class) for _,child in ipairs(self.children) do if child:IsA(class) then return child end end end
function methods:WaitForChild(name) return assert(self:FindFirstChild(name),"Missing fixture child "..name) end
function methods:GetAttribute(name) return self.attributes[name] end
function methods:GetPropertyChangedSignal(name) self.signals[name]=self.signals[name] or signal() return self.signals[name] end
function methods:Destroy()
    for _,child in ipairs(self:GetChildren()) do child:Destroy() end
    self.Parent=nil self.props.destroyed=true
end
function methods:GetFocusedTextBox() return nil end
function methods:IsKeyDown() return false end
function methods:Move(v) self.props.lastMove=v end
local enum=setmetatable({}, {__index=function(t,category)
    local values=setmetatable({}, {__index=function(v,name) local key={Name=name} rawset(v,name,key) return key end})
    rawset(t,category,values) return values
end})
local game=object("DataModel","game",nil,{GameId=7008097940})
function game:IsLoaded() return true end
local services={}
for _,name in ipairs({"Players","Workspace","UserInputService","RunService","ReplicatedStorage","HttpService","ContextActionService","VirtualInputManager","VirtualUser"}) do services[name]=object(name,name,game) end
function game:GetService(name) return assert(services[name],"Unexpected service "..name) end
local world=services.Workspace
local camera=object("Camera","Camera",world,{ViewportSize=vector(1920,1080),CameraType=enum.CameraType.Custom,FieldOfView=70})
world.CurrentCamera=camera
local player=object("Player","LocalPlayer",services.Players,{CameraMaxZoomDistance=40})
services.Players.LocalPlayer=player
function services.Players:GetPlayers() return {player} end
local pg=object("PlayerGui","PlayerGui",player)
object("ScreenGui","ImpactFrames",pg)
local character=object("Model","Character",world)
player.Character=character
object("Humanoid","Humanoid",character,{Health=100,MaxHealth=100})
local values=object("Folder","Values",world)
local current=object("StringValue","CurrentGame",values,{Value="RedLightGreenLight"})
object("BoolValue","GameStarted",values,{Value=true})
local remotes=object("Folder","Remotes",services.ReplicatedStorage)
local effects=object("RemoteEvent","Effects",remotes)
object("UnreliableRemoteEvent","EffectsUnreliable",remotes)
services.UserInputService.MouseIconEnabled=false
local bound={}
function services.ContextActionService:BindActionAtPriority(name,handler) bound[name]=handler end
function services.ContextActionService:UnbindAction(name) bound[name]=nil end
function services.HttpService:JSONDecode() error("No saved settings") end
function services.HttpService:JSONEncode() return "{}" end
local files,queued={},{}
local env=setmetatable({game=game,Enum=enum,Instance={new=function(class) return object(class,class) end},
    Color3={new=function(r,g,b) return {R=r,G=g,B=b} end,fromRGB=function(r,g,b) return {R=r/255,G=g/255,B=b/255} end},
    UDim={new=function(s,o) return {Scale=s,Offset=o} end},
    UDim2={new=dim,fromOffset=function(x,y) return dim(0,x,0,y) end,fromScale=function(x,y) return dim(x,0,y,0) end},
    Vector3={new=vector,zero=vector()},Vector2={new=vector,zero=vector()},
    os={clock=function() return clock end},tick=function() return clock end,
    task={wait=function() return 0 end,delay=function() end},
    writefile=function(name,data) files[name]=data end,readfile=function(name) return assert(files[name],"No file") end,
    queue_on_teleport=function(source) queued[#queued+1]=source end,
    warn=function(message) error("Unexpected runtime warning: "..message) end,
}, {__index=getfenv()})
env.getgenv=function() return env end
env.loadstring=function(source) local fn=assert(loadstring(source)) setfenv(fn,env) return fn end
local run=env.loadstring(SOURCE)
local state=run()
check(state.running and state.ui.open,"Hub did not initialize its interface")
check(player.CameraMaxZoomDistance==40,"Camera changed before first session update")
check(#queued==1 and files['VEXED_INK_HUB_STATE_v1.0.0.txt']=='running',"Continuation was not set up")
check(run()==state and #queued==1,"Duplicate loading created another hub or continuation")
services.UserInputService.InputBegan:Fire({KeyCode=enum.KeyCode.RightShift})
check(not state.ui.open and services.UserInputService.MouseIconEnabled==false,"Right Shift did not hide and restore the cursor")
state.settings.redlight=true
state.settings.fovEnabled=true
effects.OnClientEvent:Fire({EffectName="TrafficLight",RedLight=true})
clock=1 services.RunService.Heartbeat:Fire(0.25)
check(bound.VexedInkBrake and player.CameraMaxZoomDistance==512 and camera.FieldOfView==85,"Round brake or camera settings failed")
current.Value="Dalgona"
clock=2 services.RunService.Heartbeat:Fire(0.25)
check(not bound.VexedInkBrake,"Round transition left movement blocked")
state.unload()
check(not state.running and player.CameraMaxZoomDistance==40 and camera.FieldOfView==70,"Unload did not restore owned camera changes")
check(files['VEXED_INK_HUB_STATE_v1.0.0.txt']=='stopped',"Unload did not stop queued continuation")
for _,c in ipairs(services.RunService.Heartbeat.handlers) do check(not c.Connected,"Session connection leaked") end
env.loadstring(queued[1])()
check(env.VEXED_INK_HUB==state and not state.running,"Queued code restarted an unloaded hub")
print("PASS: complete hub UI initialization, duplicate load, Right Shift/cursor, round transition, camera restoration, continuation and unload.")

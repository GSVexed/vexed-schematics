local count=0
local function check(value,message) count+=1 if not value then error(message,2) end end
local function signal()
    local s={callbacks={}}
    function s:Connect(fn)
        local c={fn=fn,Connected=true}
        function c:Disconnect() self.Connected=false end
        self.callbacks[#self.callbacks+1]=c return c
    end
    function s:Fire(...) for _,c in ipairs(self.callbacks) do if c.Connected then c.fn(...) end end end
    return s
end
local vector={}
local function vec(x,y,z) return setmetatable({X=x or 0,Y=y or 0,Z=z or 0},vector) end
vector.__index=function(v,k)
    if k=="Magnitude" then return math.sqrt(v.X*v.X+v.Y*v.Y+v.Z*v.Z) end
    if k=="Dot" then return function(a,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end end
end
vector.__add=function(a,b) return vec(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
vector.__sub=function(a,b) return vec(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
vector.__div=function(a,b) return vec(a.X/b,a.Y/b,a.Z/b) end
local created={}
local function node(class,name,parent)
    local n={ClassName=class,Name=name,Parent=parent,children={},attributes={},joints={},CharacterRemoving=signal(),
        Position=vec(),Health=100,AssemblyLinearVelocity=vec(),tracks={}}
    if parent then parent.children[#parent.children+1]=n end
    function n:IsA(want) return want==self.ClassName or want=="BasePart" and self.ClassName=="Part" end
    function n:FindFirstChild(want) for _,c in ipairs(self.children) do if c.Parent==self and c.Name==want then return c end end end
    function n:FindFirstChildOfClass(want) for _,c in ipairs(self.children) do if c.Parent==self and c:IsA(want) then return c end end end
    function n:IsDescendantOf(ancestor) local p=self.Parent while p do if p==ancestor then return true end p=p.Parent end return false end
    function n:GetAttribute(key) return self.attributes[key] end
    function n:GetJoints() return self.joints end
    function n:GetPlayingAnimationTracks() return self.tracks end
    function n:Destroy() self.Parent=nil self.destroyed=true end
    return n
end
local env=setmetatable({Vector3={new=vec},RaycastParams={new=function() return {} end},
    Enum={RaycastFilterType={Exclude="Exclude"},Font={GothamMedium="GothamMedium"}},
    UDim2={fromOffset=function(...) return {...} end,fromScale=function(...) return {...} end},
    Color3={fromRGB=function(...) return {...} end},
    Instance={new=function(class) local n=node(class,class) created[#created+1]=n return n end},
    Rules={role=function(p) return p.role end}}, {__index=getfenv()})
local function load(source) local f=assert(loadstring(source)) setfenv(f,env) return f() end
local Guide,Scope=load(SHIELDGUIDE),load(SCOPE)
local workspace=node("Workspace","Workspace")
local function actor(name,role,position,health)
    local p=node("Player",name) p.role=role
    local c=node("Model",name,workspace) p.Character=c
    local h=node("Humanoid","Humanoid",c) h.Health=health or 100
    local r=node("Part","HumanoidRootPart",c) r.Position=position or vec()
    return p,c,r,h
end
local player,character,root=actor("PrivateLocal","survivors",vec())
local pg=node("PlayerGui","PlayerGui",player)
local a,body,bodyRoot,bodyHum=actor("PrivateBody","survivors",vec(12,0,0),20)
local b,body2,bodyRoot2=actor("PrivateBody2","survivors",vec(18,0,0),20)
local killer,killerChar,killerRoot,killerHum=actor("PrivateKiller","killer",vec(12,0,0))
local other,otherChar,otherRoot=actor("PrivateOtherKiller","killer",vec(12,0,0))
local kind,anchor=Guide.bodyState(body,20)
check(kind=="BODY" and anchor==bodyRoot,"Native threshold body not found")
check(Guide.bodyState(body,nil)==nil,"Unknown native threshold guessed")
check(Guide.bodyState(body,19)==nil,"Native threshold ignored")
bodyHum.Health=0 check(Guide.bodyState(body,20)==nil,"Dead character targeted") bodyHum.Health=20
body.attributes.IsHooked=true check(Guide.bodyState(body,20)==nil,"Hooked body targeted") body.attributes.IsHooked=nil
body.attributes.HookedProgress=1 check(Guide.bodyState(body,20)==nil,"In-progress hook targeted") body.attributes.HookedProgress=2
check(Guide.bodyState(body,20)=="BODY","Native completed HookedProgress incorrectly excluded")
body.attributes.HookedProgress="unknown" check(Guide.bodyState(body,20)==nil,"Unknown hook progress accepted") body.attributes.HookedProgress=nil
body.attributes.IsCarried=true check(Guide.bodyState(body,nil)=="CARRIED","Explicit carried state needs guessed health threshold")
local carriers={{character=killerChar,root=killerRoot},{character=otherChar,root=otherRoot}}
killerChar.attributes.IsCarrying=true
check(Guide.carrier(body,carriers)==nil,"Nearby killer guessed as carrier")
local joint=node("WeldConstraint","CarryLink",bodyRoot) joint.Part0,joint.Part1=bodyRoot,killerRoot bodyRoot.joints={joint}
check(Guide.carrier(body,carriers)==carriers[1],"Explicit physical carrier link missed")
killerChar.attributes.IsCarrying=false check(Guide.carrier(body,carriers)==nil,"Carrier state omitted") killerChar.attributes.IsCarrying=true
local joint2=node("JointInstance","OtherLink",bodyRoot) joint2.Part0,joint2.Part1=bodyRoot,otherRoot
otherChar.attributes.IsCarrying=true bodyRoot.joints={joint,joint2}
check(Guide.carrier(body,carriers)==nil,"Ambiguous carrier link guessed") bodyRoot.joints={joint}
local animator=node("Animator","Animator",killerHum)
local track={IsPlaying=true,Speed=1,Animation={AnimationId="rbxassetid://123"}}
animator.tracks={track}
check(not Guide.pickup(killerChar),"Unknown pickup ID guessed")
killerChar.attributes.killercarry=123 check(Guide.pickup(killerChar),"Native killercarry track missed")
track.Speed=0 check(not Guide.pickup(killerChar),"Paused track called active pickup") track.Speed=1
track.IsPlaying=false check(not Guide.pickup(killerChar),"Stopped track called pickup") track.IsPlaying=true
track.Animation.AnimationId="rbxassetid://456" check(not Guide.pickup(killerChar),"Wrong pickup track accepted") track.Animation.AnimationId="rbxassetid://123"
check(math.abs(Guide.rampTravel(3,4)-37.875)<.001,
    "native 3s shield ramp travel estimate wrong")
check(math.abs(Guide.rampTravel(3,3)-40.5)<.001
    and math.abs(Guide.rampTravel(3,2)-44)<.001,
    "Fast ramp ideal 3s run-up advantage was miscalculated")
check(Guide.rampTravel(-1)==nil and Guide.rampTravel(0/0)==nil,
    "invalid runup should not fabricate a save window")
local route,eta,distance,height=Guide.estimate(vec(),vec(12,0,0),vec(6,0,0),false)
check(route=="STRAIGHT-LINE ESTIMATE" and eta==2 and distance==12 and height==0,"Relative approach estimate incorrect")
route,eta=Guide.estimate(vec(),vec(12,0,0),vec(-6,0,0),false) check(eta==nil,"Moving away has arrival ETA")
route,eta=Guide.estimate(vec(),vec(12,0,0),vec(),false) check(eta==nil,"Stationary ETA invented")
route,eta=Guide.estimate(vec(),vec(12,0,0),vec(80,0,0),false) check(eta==nil,"Anomalous speed gave precise ETA")
route,eta=Guide.estimate(vec(),vec(12,4,0),vec(6,0,0),false) check(route=="HEIGHT MISMATCH" and eta==nil,"Other floor got ETA")
route,eta=Guide.estimate(vec(),vec(12,0,0),vec(6,0,0),true) check(route=="ROUTE BLOCKED" and eta==nil,"Blocked route got ETA")
route,eta=Guide.estimate(vec(),vec(12,0,0),vec(6,0,0),nil) check(route=="PATH UNKNOWN" and eta==nil,"Failed ray became clear")
route=Guide.estimate(vec(),vec(0/0,0,0),vec(),false) check(route=="PATH UNKNOWN","Nonfinite route accepted")
body.attributes.IsCarried=nil
local reads,rays,records=0,0,{}
local obstruction=nil
function workspace:Raycast(_,_,params)
    rays+=1 check(params.RespectCanCollide and params.FilterType=="Exclude","Ray geometry missing collidable filter")
    if obstruction=="error" then error("unavailable") end return obstruction
end
local hub={scope=Scope.new(),player=player,cfg={assist={shieldGuide=true}},S={Workspace=workspace,Players={}},
    shieldCharge={profileVerified=true},active=true}
function hub.S.Players:GetPlayers() reads+=1 return {player,a,b,killer,other} end
function hub:module(path) check(path=="Killers.KillerConfig","Wrong native config module") return {SURVIVOR_HEALTH_THRESHOLD=20} end
function hub:roundActive() return self.round~=false end
function hub:record(kind,data) records[#records+1]={kind=kind,data=data} end
function hub:cover(_,stage) self.coverage=stage end
local guide=Guide.mount(hub)
guide:step(1) check(guide.stage=="waiting-shield" and reads==0,"Unequipped guide scans players")
local shield=node("Model","Riot Shield",character)
guide:step(1.3) check(guide.stage=="waiting-body" and guide.gui==nil,"Missing native threshold created body marker")
guide:mountModule() root.AssemblyLinearVelocity=vec(6,0,0)
guide:step(1.6)
check(guide.stage=="body" and guide.target==body and guide.gui.Adornee==bodyRoot,"Actual nearest body not marked")
check(guide.eta==2 and guide.route=="STRAIGHT-LINE ESTIMATE","Live route did not use real velocities")
check(guide:status().serverConfirmed==false and guide.readiness:find("unverified",1,true),"Guide promoted timing to server success")
local gui=guide.gui local beforeReads,beforeRays=reads,rays
guide:step(1.7) check(reads==beforeReads and rays==beforeRays,"Guide exceeded 5 Hz")
bodyRoot2.Position=vec(1,0,0) guide:step(1.9)
check(guide.target==body and guide.gui==gui and #created==2,"Stable body selection or one-tag reuse failed")
hub.shieldCharge.rush={character=character,ackAt=2,ended=false,target=1.5}
function hub.shieldCharge:readNativeTiming(_,_) return {rushAge=1.9} end
guide:step(2.2)
check(guide.readiness:find("STUN REF 3s",1,true)~=nil,
    "Stock three-second stun reference missing from early boost guidance")
check(guide.localCueReady==true and math.abs(guide.stockReferenceRemaining-1.1)<.001
    and guide.readiness:find("BOOST INPUT 1.5s local",1,true)~=nil,
    "Guide counted late server acknowledgement instead of the actual native 1.9s rush age")
check(not guide:status().serverConfirmed,
    "Original native rush clock was falsely called a confirmed server stun")
hub.shieldCharge.readNativeTiming=nil
bodyHum.Health=100 guide:step(2.5)
check(guide.stage=="target-lost" and guide.gui==nil and gui.destroyed and guide.target==body,"Target changed during manual rush")
hub.shieldCharge.rush.ended=true guide:step(2.8)
check(guide.target==body2 and guide.stage=="body","Target did not refresh after rush ended")
bodyHum.Health=20 bodyRoot2.Position=vec(200,0,0) guide:step(3.1)
check(guide.target==body,"Distant body retained outside bounded range")
body.attributes.IsCarried=true killerRoot.Position=vec(9,0,0) guide:step(3.4)
check(guide.targetKind=="PICKUP OBSERVED" and guide.gui.Adornee==killerRoot,"Verified pickup/link did not follow carrier")
track.IsPlaying=false killerRoot.Position=vec(7,0,0) guide:step(3.7)
check(guide.targetKind=="CARRIED" and guide.distance==7,"Carried moving target used stale body position")
bodyRoot.joints={} bodyRoot.Position=vec(8,0,0) guide:step(4)
check(guide.targetKind=="CARRIED" and guide.gui.Adornee==bodyRoot and guide.label.Text:find("carrier unknown",1,true),"Unknown carrier guessed from nearby killer")
obstruction={} guide:step(4.3) check(guide.route=="ROUTE BLOCKED" and guide.eta==nil,"Live obstacle ignored")
obstruction="error" guide:step(4.6) check(guide.route=="PATH UNKNOWN","Ray failure claimed reachable") obstruction=nil
bodyRoot.Position=vec(8,5,0) guide:step(4.9) check(guide.route=="HEIGHT MISMATCH","Live vertical mismatch ignored")
for _,record in ipairs(records) do
    for _,value in pairs(record.data) do check(type(value)~="table" and not (type(value)=="string" and value:find("Private",1,true)),"Guide leaked player identity") end
end
gui=guide.gui hub.cfg.assist.shieldGuide=false guide:step(5.2)
check(gui.destroyed and guide.gui==nil and guide.stage=="disabled","Toggle-off left guide alive")
hub.cfg.assist.shieldGuide=true guide:step(5.5) gui=guide.gui
player.CharacterRemoving:Fire() check(gui.destroyed and guide.target==nil,"Respawn leaked guide")
guide:step(5.8) gui=guide.gui hub.scope:destroy()
check(gui.destroyed and guide.gui==nil,"Unload leaked tag")
beforeReads=reads guide:step(6.1) check(reads==beforeReads,"Destroyed guide scanned players")
print("VD_RC27_SHIELDGUIDE_BEHAVIOR=PASS_"..count)

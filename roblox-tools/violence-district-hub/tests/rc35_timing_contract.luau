-- Independent translation of the captured native timing contracts. This does
-- not execute the recovered game program or invent its unseen server handler.
local clock=10
local os={clock=function() return clock end}
local passed,failed,assertions=0,0,0
local function check(value,message)
    assertions+=1
    if not value then error(message,2) end
end
local function near(a,b) return type(a)=="number" and math.abs(a-b)<.000001 end
local function case(name,fn)
    local ok,err=xpcall(fn,function(value) return tostring(value) end)
    if ok then passed+=1 print("PASS "..name)
    else failed+=1 print("FAIL "..name..": "..err) end
end
local vectorMeta={}
local Vector3={}
function Vector3.new(x,y,z) return setmetatable({X=x or 0,Y=y or 0,Z=z or 0},vectorMeta) end
vectorMeta.__index=function(v,key)
    if key=="Magnitude" then return math.sqrt(v.X*v.X+v.Y*v.Y+v.Z*v.Z) end
    if key=="Unit" then return v*(1/v.Magnitude) end
    if key=="Dot" then return function(a,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end end
    if key=="Lerp" then return function(a,b,t) return a+(b-a)*t end end
end
vectorMeta.__add=function(a,b) return Vector3.new(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
vectorMeta.__sub=function(a,b) return Vector3.new(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
vectorMeta.__mul=function(a,b)
    if type(a)=="number" then a,b=b,a end
    return Vector3.new(a.X*b,a.Y*b,a.Z*b)
end
local function typeof(value) return getmetatable(value)==vectorMeta and "Vector3" or type(value) end
local Enum={ActuatorRelativeTo={World="world"},VelocityConstraintMode={Vector="vector"},
    RaycastFilterType={Exclude="exclude"},CameraType={Scriptable="scriptable"}}
local Vector2={new=function(x,y) return {X=x,Y=y} end}
local RaycastParams={new=function() return {} end}
local Rules={role=function(player) return player.role end}
local introspection={}
local function cell(value) return {reference=true,value=value} end
local function read(binding)
    if type(binding)=="table" and binding.reference then return binding.value end
    return binding
end
-- Each closed numeric binding is a separate value. Only explicit reference
-- cells model native mutable upvalues shared across its sibling closures.
local function nativeClosure(constants,bindings,body)
    local proxy=setmetatable({}, {
        __index=function(_,index) return read(bindings[index]) end,
        __newindex=function(_,index,value)
            local binding=bindings[index]
            if type(binding)=="table" and binding.reference then binding.value=value else bindings[index]=value end
        end,
    })
    local fn=function(...) return body(proxy,...) end
    introspection[fn]={source="ReplicatedStorage.Modules.Items.RiotShield.RiotShieldClient",
        constants=constants,bindings=bindings,proxy=proxy,writes={}}
    return fn
end
local debug={
    getinfo=function(fn) return {source=assert(introspection[fn],"unknown native function").source} end,
    getconstants=function(fn) return assert(introspection[fn]).constants end,
    getupvalues=function(fn)
        local out={} for index,binding in pairs(assert(introspection[fn]).bindings) do out[index]=read(binding) end
        return out
    end,
    getupvalue=function(fn,index) return assert(introspection[fn]).proxy[index] end,
    setupvalue=function(fn,index,value)
        local entry=assert(introspection[fn]) entry.writes[#entry.writes+1]=index entry.proxy[index]=value
    end,
}
local function require(module) return assert(module.nativeValues,"unexpected fixture module") end
-- @SHIELDMOTION@

local function signal()
    local s={listeners={}}
    function s:Connect(fn)
        local c={Connected=true,fn=fn}
        function c:Disconnect() self.Connected=false end
        self.listeners[#self.listeners+1]=c return c
    end
    function s:Fire(...) for _,c in ipairs(self.listeners) do if c.Connected then c.fn(...) end end end
    return s
end
local function scope()
    local s={alive=true,tasks={},children={}}
    function s:child() local child=scope() self.children[#self.children+1]=child return child end
    function s:add(fn) self.tasks[#self.tasks+1]=fn end
    function s:connect(event,fn)
        local connection=event:Connect(fn) self:add(function() connection:Disconnect() end) return connection
    end
    function s:destroy()
        if not self.alive then return end self.alive=false
        for _,child in ipairs(self.children) do child:destroy() end
        for index=#self.tasks,1,-1 do self.tasks[index]() end
    end
    return s
end
local function object(class,name,parent)
    local o={ClassName=class,Name=name,Parent=parent,children={},attributes={},tags={}}
    if parent then parent.children[name]=o end
    function o:FindFirstChild(key,recursive)
        if self.children[key] then return self.children[key] end
        if recursive then for _,child in pairs(self.children) do local found=child:FindFirstChild(key,true) if found then return found end end end
    end
    function o:FindFirstChildOfClass(kind)
        for _,child in pairs(self.children) do if child:IsA(kind) then return child end end
    end
    function o:GetChildren() local all={} for _,child in pairs(self.children) do all[#all+1]=child end return all end
    function o:IsA(kind) return self.ClassName==kind or kind=="BasePart" and self.ClassName=="Part" end
    function o:IsDescendantOf(ancestor) local p=self.Parent while p do if p==ancestor then return true end p=p.Parent end return false end
    function o:GetAttribute(key) return self.attributes[key] end
    function o:SetAttribute(key,value) self.attributes[key]=value end
    function o:HasTag(tag) return self.tags[tag]==true end
    function o:Destroy()
        if self.Parent and self.Parent.children[self.Name]==self then self.Parent.children[self.Name]=nil end self.Parent=nil
    end
    return o
end
local guardConstants={"os","clock","FireServer","Enum","EasingStyle","Back","EasingDirection","Out","Set",
    "charge","startup","IsPlaying","Stop","transition","loop","weight","Play"}
local rendererConstants={"VectorVelocity","AssemblyAngularVelocity","charged","MoveDirection","clock","Raycast","Terrain",
    "FireServer","task","delay","GetValue","AdjustSpeed","CFrame","lookAt","Angles",3}
local factoryConstants={"os","clock","resetImpactPrediction","Fire","Enum","EasingStyle","Linear","Set","task","delay",
    "overridelookscript","SetAttribute","AutoRotate","Destroy","RushVelocity","FindFirstChild","RushAttachment",
    "Instance","new","Part","RiotShieldWallProbe","Name","COLLISION_SIZE","Size","collisionCFrame","CFrame",
    "Anchored","CanCollide","AudioCanCollide","CanTouch","CanQuery","Transparency","CastShadow","workspace","Parent",
    "Attachment","LinearVelocity","Attachment0","ActuatorRelativeTo","World","RelativeTo","VelocityConstraintMode","Vector",
    "ForceLimitMode","PerAxis","MaxAxesForce","VectorVelocity","LookVector","X","Z","Vector3","Magnitude","Unit",
    "RaycastParams","RaycastFilterType","Exclude","FilterType","FilterDescendantsInstances","RespectCanCollide","IgnoreWater",
    "OverlapParams","Rush","RenderPriority","Character","Value","BindToRenderStep"}
local startConstants={"idle","IsPlaying","Stop","stowedIdle","stow","unstow","crash","wallHit","killerHit","chargeEndlag",
    "startup","weight","Play","loopAfter","task","delay","transition","Stopped","Once","loop","GetNetworkPing"}
local resumeConstants={"wallHit","crash","IsPlaying","Stop","idle","stowedIdle","Set","os","clock","item","name",
    "GetAttribute","typeof","string","FindFirstChild","rushvfx","start","Fire","charge","loop","weight","Play","startup","task","delay"}
local cueConstants={"pcall","Destroy","Parent","Clone","Enabled","Frame","FindFirstChild","element","UIGradient","Vector2",
    "new","Offset","TweenInfo","Enum","EasingStyle","Linear","EasingDirection","Out","Create","Play"}
local stopConstants={"stop","Fire","charged","task","delay","wall","killerstun","Release","pcall","Destroy","RushVelocity",
    "FindFirstChild","RushAttachment","overridelookscript","SetAttribute","Parent","AssemblyAngularVelocity","chained",
    "AssemblyLinearVelocity","Y","Vector3","new"}

local function fixture(options)
    options=options or {} clock=10
    local F={sent={},events={},scheduled={},cues={},stops={},heap={},renderers={},serverStuns=0,
        strictServer=options.strictServer==true,strictServerReady=3}
    local world=object("Workspace","Workspace")
    local character=object("Model","Survivor",world)
    local root=object("Part","HumanoidRootPart",character)
    root.Position=Vector3.new(0,0,0) root.CFrame={LookVector=Vector3.new(0,0,-1)}
    root.AssemblyLinearVelocity=Vector3.new(0,0,0) root.Anchored=false
    local hum=object("Humanoid","Humanoid",character)
    hum.Health=100 hum.WalkSpeed=17 hum.MoveDirection=Vector3.new(0,0,-1) hum.AutoRotate=true
    object("Model","Riot Shield",character)
    local player=object("Player","LocalPlayer") player.Character=character player.CharacterRemoving=signal()
    function player:GetNetworkPing() return .02 end
    local replicated=object("ReplicatedStorage","ReplicatedStorage")
    local remotesRoot=object("Folder","Remotes",replicated)
    local items=object("Folder","Items",remotesRoot)
    local remotes=object("Folder","Riot Shield",items)
    local charge=object("RemoteEvent","Charge",remotes)
    local wall=object("RemoteEvent","WallContact",remotes)
    local result=object("RemoteEvent","RushResult",remotes) result.OnClientEvent=signal()
    local stopped=object("RemoteEvent","RushStop",remotes) stopped.OnClientEvent=signal()
    local modules=object("Folder","Modules",replicated)
    local itemModules=object("Folder","Items",modules)
    local riot=object("Folder","RiotShield",itemModules)
    local hitbox=object("ModuleScript","RiotShieldHitbox",riot)
    local nativeValues={STUN_READY_TIME=3,RAMP_TIME=4,CHARGE_TIME=3,START_SPEED=10,RUSH_SPEED=17,CHARGE_SPEED=22}
    hitbox.nativeValues=nativeValues
    local tween,run,fov={},{},{}
    local tracks,specs={},{}
    for _,kind in ipairs({"startup","transition"}) do
        local track={IsPlaying=true,Speed=1,changes=0}
        function track:IsA(class) return class=="AnimationTrack" end
        function track:AdjustSpeed(speed) self.Speed=speed self.changes+=1 end
        tracks[kind]=track
    end
    F.nativeTracks=tracks
    local hub={S={Replicated=replicated,Tween=tween,Run=run,Workspace=world,Players={GetPlayers=function() return {player} end}},
        scope=scope(),player=player,active=true,cfg={assist={shieldCharge=true,shieldChargeSeconds=1.5,
            shieldMotion=true,shieldFastRamp=true,shieldRampSeconds=2,
            shieldBoostAfterRamp=false},menuVisible=false},
        inputBlocked=false,heap=F.heap,events=F.events}
    function hub:record(kind,data) self.events[#self.events+1]={kind=kind,data=data} end
    function hub:cover() end
    function hub:roundActive() return true end
    function hub:isFocused() return true end
    function hub:api(name) if name=="getgc" then return function() return self.heap end end end
    F.hub,F.character,F.root,F.hum,F.player,F.nativeValues=hub,character,root,hum,player,nativeValues
    F.state={active=cell(false),rushStarted=cell(0),chargeStarted=cell(nil),pause=cell(nil),sequence=cell(0),animToken=cell(0)}
    local state=F.state
    function F:schedule(kind,seconds,fn)
        self.scheduled[#self.scheduled+1]={kind=kind,at=clock+seconds,fn=fn}
    end
    function F:advanceTo(time)
        check(time>=clock,"Fixture time cannot reverse")
        while true do
            local best,index
            for i,event in ipairs(self.scheduled) do if event.at<=time and (not best or event.at<best.at) then best,index=event,i end end
            if not best then break end
            table.remove(self.scheduled,index) clock=best.at best.fn()
        end
        clock=time
    end
    function F:add(fn) self.heap[#self.heap+1]=fn return fn end
    -- Copies happen before the hub patches the module table. No automatic
    -- test-side synchronization of cached scalars is permitted after this.
    local ready,ramp,burst=nativeValues.STUN_READY_TIME,nativeValues.RAMP_TIME,nativeValues.CHARGE_TIME
    local function onReady(token) if token==state.animToken.value then F.cues[#F.cues+1]={kind="animation",at=clock} end end
    F.startAnims=F:add(nativeClosure(startConstants,{[1]=state.animToken,[2]=tracks,[3]=cell(0),[4]=specs,[5]=ready,[6]=player,[7]=onReady},function(u)
        u[1]+=1 local token=u[1]
        F:schedule("animation",u[5]+u[6]:GetNetworkPing()*.5,function() u[7](token) end)
    end))
    F.resumeAnims=F:add(nativeClosure(resumeConstants,{[1]=state.animToken,[2]=tracks,[3]=state.chargeStarted,[4]=cell(0),[5]=cell(true),
        [6]=fov,[7]=state.rushStarted,[8]=ready,[9]={},[10]={},[11]={},[12]=character,[13]=specs,[14]=onReady},function(u)
        u[1]+=1 local token=u[1] local age=clock-u[7]
        if age>=u[8] then F.cues[#F.cues+1]={kind="resume-ready",at=clock}
        else F:schedule("resume-animation",u[8]-age,function() u[14](token) end) end
    end))
    F.indicator=F:add(nativeClosure(cueConstants,{[1]=cell(nil),[2]=cell(nil),[3]={},[4]=root,[5]=ready,[6]=tween},function(u)
        F:schedule("indicator",u[5],function() F.cues[#F.cues+1]={kind="indicator",at=clock} end)
    end))
    F.stop=F:add(nativeClosure(stopConstants,{[2]=character,[6]=state.active,[10]=state.pause,[11]=state.chargeStarted,[21]=root},function(u,reason,localExpiry)
        if not u[6] then return end
        u[6]=false
        F.stops[#F.stops+1]={reason=reason,localExpiry=localExpiry==true,at=clock,burstAge=state.chargeStarted.value and clock-state.chargeStarted.value}
        u[10]=nil u[11]=nil
        local velocity=root:FindFirstChild("RushVelocity") if velocity then velocity:Destroy() end
    end))
    function charge:FireServer(who,sequence)
        check(who==character and sequence==state.sequence.value,"Native Charge changed actual character or sequence")
        F.sent[#F.sent+1]={at=clock,character=who,sequence=sequence,kind="Charge"}
        if F.strictServer then
            if clock-F.serverRushStarted>=F.strictServerReady then F.serverChargeStarted=clock end
        end
        if hub.shieldCharge then hub.shieldCharge:onOutgoing("charge",{who,sequence}) end
    end
    local function makeGuard(startCell)
        return nativeClosure(guardConstants,{[1]=state.active,[2]=state.chargeStarted,[3]=state.pause,[4]=startCell or state.rushStarted,
            [5]=ready,[6]=charge,[7]=character,[8]=state.sequence,[9]=cell(0),[10]=cell(true),[11]=fov,[12]=tracks,[13]=state.animToken,[14]=specs},function(u)
            if not u[1] or u[2] or u[3] then return false end
            if clock-u[4]<u[5] then return false end
            u[2]=clock u[6]:FireServer(u[7],u[8]) return true
        end)
    end
    F.guard=F:add(makeGuard()) F.makeGuard=makeGuard
    F.factory=F:add(nativeClosure(factoryConstants,{[1]=state.active,[2]=state.rushStarted,[3]=state.pause,[4]=cell(false),[5]=state.chargeStarted,
        [6]=cell(false),[7]={},[8]=character,[9]=F.indicator,[10]=ramp,[11]=cell(0),[12]=cell(true),[13]=fov,[14]=ready,
        [15]=cell(true),[16]=F.startAnims,[17]=hum,[18]=cell(nil),[19]=root,[20]=nativeValues,[21]={},[22]={},[23]=function() end,
        [24]={},[25]=wall,[26]=state.sequence,[27]=run,[28]=F.stop,[29]=F.resumeAnims,[30]=10,[31]=17,[32]=burst,[33]=tween,
        [34]=.5,[35]=22,[36]=tracks,[37]=specs},function(u)
        if u[1] then return nil end
        u[1]=true u[2]=clock u[3]=nil u[5]=nil
        u[9]()
        local start=u[2]
        F:schedule("fov",u[14],function()
            if state.active.value and state.rushStarted.value==start and not state.chargeStarted.value and not state.pause.value then
                F.cues[#F.cues+1]={kind="fov",at=clock}
            end
        end)
        local velocity=object("LinearVelocity","RushVelocity",root)
        velocity.RelativeTo="world" velocity.VelocityConstraintMode="vector" velocity.VectorVelocity=Vector3.new(0,0,0)
        -- Closed CAPTURE UPVAL copies numeric factory values into this fresh
        -- renderer. Patching an older renderer must not change this factory.
        local renderer=nativeClosure(rendererConstants,{[1]=state.active,[2]=root,[3]=u[28],[4]=state.pause,[5]=velocity,[6]=u[29],
            [7]=state.rushStarted,[8]=u[10],[9]=u[30],[10]=u[31],[11]=state.chargeStarted,[12]=u[32],[13]=u[33],[14]=u[34],[15]=u[35],
            [16]=u[17],[17]=cell(Vector3.new(0,0,-1)),[28]=u[25],[29]=u[8],[30]=state.sequence,[31]=tracks,[32]=specs},function(v,dt)
            if not v[1] then return end
            if not root.Parent then v[3]() return end
            if v[4] then v[5].VectorVelocity=Vector3.new(0,0,0) return end
            local progress=math.clamp((clock-v[7])/v[8],0,1)
            local speed=v[9]+(v[10]-v[9])*progress
            if v[11] then
                local age=clock-v[11]
                if age>=v[12] then v[3]("charged",true) return end
                local t=math.clamp(age/v[14],0,1)
                speed+=(v[15]-speed)*(.5-.5*math.cos(math.pi*t))
            end
            v[5].VectorVelocity=v[17]*speed
            root.AssemblyLinearVelocity=v[5].VectorVelocity
            root.Position+=root.AssemblyLinearVelocity*(dt or 0)
        end)
        F:add(renderer) F.renderers[#F.renderers+1]=renderer F.renderer,F.velocity=renderer,velocity
        return renderer
    end))
    hub.shieldCharge=ShieldMotion.mount(hub)
    F.motion=hub.shieldCharge
    F.motion:patch(clock)
    function F:scan()
        self.motion.scanHeap=nil self.motion.scanRequested=true self.motion.nextGc=0 self.motion.nextSlice=0
        self.motion:patchNativeClosures(clock)
    end
    function F:begin(ackDelay)
        state.sequence.value+=1 state.active.value=false state.chargeStarted.value=nil state.pause.value=nil
        self.requestAt=clock self.serverRushStarted=clock self.serverChargeStarted=nil
        self.motion:onOutgoing("rush",{character,state.sequence.value})
        self.startAnims()
        if ackDelay and ackDelay>0 then self:advanceTo(clock+ackDelay) end
        self.motion:onResult(true,50,character,state.sequence.value,clock)
        self.factory()
        self.motion:observeConstraint(clock)
        return self.motion.rush
    end
    function F:serverStop(reason)
        self.motion:onStop(reason,character,state.sequence.value,clock)
        self.stop(reason,false)
    end
    function F:strictContact()
        check(self.strictServer,"Only the explicit hypothetical strict oracle may resolve this fixture contact")
        if state.active.value and clock-self.serverRushStarted>=self.strictServerReady then
            self.serverStuns+=1 self:serverStop("killerstun") return true
        end
        return false
    end
    function F:close() self.hub.scope:destroy() end
    return F
end

case("native initialization copies timings instead of rereading patched table",function()
    local F=fixture()
    check(F.nativeValues.STUN_READY_TIME==3,
        "Local boost input illegally shortened the real stun-ready indicator")
    F:begin() local began=F.state.rushStarted.value
    F:advanceTo(began+1.5)
    check(not F.guard() and #F.sent==0,"Changing the table magically rewrote an already captured guard")
    F:scan()
    check(F.guard() and #F.sent==1,"Actual captured guard patch did not change native request behavior")
    F:close()
end)

case("manual Charge uses native start clock and one-shot boundary",function()
    local F=fixture() F:begin(.1) F:scan()
    local began=F.state.rushStarted.value
    F:advanceTo(F.requestAt+1.5)
    check(not F.guard(),"Request age was mistaken for native rush age")
    F:advanceTo(began+1.49) check(not F.guard() and #F.sent==0,"Charge emitted before native1.5 boundary")
    F:advanceTo(began+1.5) check(F.guard() and #F.sent==1,"Manual Charge did not pass native1.5 boundary")
    check(near(F.sent[1].at,began+1.5),"Native request was delayed to fabricate longer duration")
    F:advanceTo(began+1.8) check(not F.guard() and #F.sent==1,"Second input duplicated Charge")
    F:close()
end)

case("wall pause and stop veto Charge without changing native identity",function()
    local F=fixture() F:begin() F:scan() local began=F.state.rushStarted.value
    F:advanceTo(began+1.5) F.state.pause.value=clock
    check(not F.guard() and #F.sent==0,"Predicted wall pause allowed early Charge")
    F.renderer(.016) check(F.velocity.VectorVelocity.Magnitude==0,"Wall pause was revived by timing patch")
    F.state.pause.value=nil check(F.guard() and #F.sent==1,"Cleared native wall pause did not restore normal input")
    F:serverStop("wall") F:advanceTo(clock+.2)
    check(not F.guard() and #F.sent==1,"Stopped native attempt emitted another Charge")
    check(F.stops[#F.stops].reason=="wall","Timing patch rewrote native wall reason")
    F:close()
end)

case("prewarmed native factory creates a four-second renderer without late scan",function()
    local F=fixture() F:scan() F:begin()
    local began=F.state.rushStarted.value
    F:advanceTo(began+1.5) check(F.guard(),"Prewarmed native manual guard remained cold")
    local charged=F.state.chargeStarted.value
    F:advanceTo(charged+3.05) F.renderer(.05)
    check(F.state.active.value and F.velocity.Parent==F.root and F.velocity.VectorVelocity.Magnitude>21.9,
        "Factory created a three-second renderer despite timing configuration")
    F:advanceTo(charged+4) F.renderer(.016)
    check(not F.state.active.value and #F.stops==1 and F.stops[1].reason=="charged" and F.stops[1].localExpiry,
        "Native4s branch did not call its original local-expiry stop exactly once")
    F:close()
end)

case("patching a live renderer also repairs future factory copies",function()
    local F=fixture() F:begin() F:scan()
    F:advanceTo(F.state.rushStarted.value+1.5) check(F.guard(),"First manual charge unavailable")
    F:advanceTo(F.state.chargeStarted.value+3.05) F.renderer(.05)
    check(F.state.active.value,"Existing renderer timer was not patched")
    F:serverStop("wall") F:advanceTo(clock+1)
    F:begin()
    F:advanceTo(F.state.rushStarted.value+1.5) check(F.guard(),"Second manual charge unavailable")
    F:advanceTo(F.state.chargeStarted.value+3.05) F.renderer(.05)
    check(F.state.active.value and F.velocity.VectorVelocity.Magnitude>21.9,
        "Old renderer patch was mistaken for a durable factory-timing change")
    F:close()
end)

case("four-second native renderer stops at the actual boundary",function()
    local F=fixture() F:begin() F:scan()
    F:advanceTo(F.state.rushStarted.value+1.5) check(F.guard(),"Native Charge unavailable")
    local charged=F.state.chargeStarted.value
    F:advanceTo(charged+3.99) F.renderer(.01)
    check(F.state.active.value and F.velocity.Parent==F.root,"Native burst stopped before4s")
    F:advanceTo(charged+4) F.renderer(.01) F.renderer(.01)
    check(#F.stops==1 and F.stops[1].reason=="charged" and near(F.stops[1].burstAge,4),"Native duration branch failed exact boundary/once-only behavior")
    check(#F.sent==1,"Four-second duration was implemented by additional Charge requests")
    F:close()
end)

case("native stun-ready indicator and callbacks remain three seconds despite early boost",function()
    local F=fixture() F:scan() F:begin() local began=F.state.rushStarted.value
    F:advanceTo(began+1.5)
    local indicator,fov,animation=false,false,false
    for _,cue in ipairs(F.cues) do
        indicator=indicator or cue.kind=="indicator"
        fov=fov or cue.kind=="fov"
        animation=animation or cue.kind=="animation"
    end
    check(not indicator and not fov and not animation,
        "Native stun-ready visual or callback incorrectly finished at boost input time")
    check(F.guard() and #F.sent==1,"Separate manual boost input did not become ready at1.5s")
    F:advanceTo(began+3.02)
    for _,cue in ipairs(F.cues) do
        indicator=indicator or cue.kind=="indicator"
        fov=fov or cue.kind=="fov"
        animation=animation or cue.kind=="animation"
    end
    check(indicator and animation,
        "Native stun indicator and ready-animation callback must finish at stock three seconds")
    check(not fov,
        "FOV native callback must stay suppressed after the separate early Charge was activated")
    F.resumeAnims()
    check(F.cues[#F.cues].kind=="resume-ready","Native resume callback did not preserve three seconds")
    check(F.serverStuns==0,"Client UI manufactured server stun evidence")
    F:close()
end)

case("late patch never rewrites an already scheduled readiness callback",function()
    local F=fixture() F:begin() local began=F.state.rushStarted.value
    F:advanceTo(began+.2) F:scan() F:advanceTo(began+1.51)
    local animation=false for _,cue in ipairs(F.cues) do animation=animation or cue.kind=="animation" end
    check(not animation,"Patching a closure retroactively changed an existing native delay")
    F:advanceTo(began+3.01)
    for _,cue in ipairs(F.cues) do animation=animation or cue.kind=="animation" end
    check(animation,"Existing valid native readiness callback was erased")
    F:close()
end)

case("stale same-character guard cannot inherit active clock ownership",function()
    local F=fixture() F:begin()
    local staleStart=cell(F.state.rushStarted.value-1)
    local stale=F:add(F.makeGuard(staleStart))
    F:scan() F:advanceTo(F.state.rushStarted.value+.5)
    check(not stale() and #F.sent==0,"Different native clock passed as this attempt's1.5s guard")
    F:advanceTo(F.state.rushStarted.value+1.5)
    check(F.guard() and #F.sent==1,"Clock identity guard rejected the real native controller")
    F:close()
end)

case("foreign factory identity never changes future burst behavior",function()
    local F=fixture()
    debug.setupvalue(F.factory,25,{})
    F:scan() F:begin()
    F:advanceTo(F.state.rushStarted.value+3) check(F.guard(),"Native default Charge unavailable")
    F:advanceTo(F.state.chargeStarted.value+3) F.renderer(.016)
    check(not F.state.active.value and near(F.stops[1].burstAge,3),"Wrong WallContact factory was accepted as the owned native controller")
    F:close()
end)

case("unload restores future native factory behavior without remote replay",function()
    local F=fixture() F:scan() F:begin() F:scan() F:serverStop("wall")
    F:close() F.hub.shieldCharge=nil F:advanceTo(clock+1)
    F.state.sequence.value+=1 F.state.active.value=false F.state.chargeStarted.value=nil F.factory()
    local began=F.state.rushStarted.value
    F:advanceTo(began+1.5) check(not F.guard(),"Unload left early native input guard installed")
    F:advanceTo(began+3) check(F.guard(),"Restored native3s input guard never passed")
    F:advanceTo(F.state.chargeStarted.value+3) F.renderer(.016)
    check(not F.state.active.value and near(F.stops[#F.stops].burstAge,3),"Future renderer retained modified duration after unload")
    check(#F.sent==1,"Cleanup emitted synthetic/replayed gameplay requests")
end)

case("independent strict server model cannot be changed by local timers",function()
    local F=fixture({strictServer=true}) F:scan() F:begin() F:scan()
    F:advanceTo(F.state.rushStarted.value+1.5) check(F.guard(),"Native1.5 input gate failed")
    check(F.serverChargeStarted==nil,"Fixture treated a local request as server acceptance")
    F:advanceTo(F.state.rushStarted.value+1.6)
    check(not F:strictContact() and F.serverStuns==0,"Local readiness patch manufactured an early accepted stun")
    check(F.motion.eligibleEarlyStunReceipts==0 and F.motion.serverStunCount==0,"Client patch readback was counted as actual stun")
    F:advanceTo(F.state.rushStarted.value+3.01)
    check(F:strictContact() and F.serverStuns==1,"Explicit independent acceptance oracle was bypassed or disabled")
    F:close()
end)

case("two 2.8-second receipts do not count toward the selected 1.5-second evidence window",function()
    local F=fixture()
    for _=1,2 do
        F:begin() F:scan()
        F:advanceTo(F.requestAt+2.8) F:serverStop("killerstun")
        F:advanceTo(clock+1)
    end
    local status=F.motion:status()
    local selected=status.selectedTargetStunReceipts
    if selected==nil then selected=F.motion.eligibleEarlyStunReceipts end
    check(selected==0,"Under-3s receipts counted toward the selected 1.5s evidence window")
    check(not status.nativeEarlyGradientEnabled,"Under-3s receipt count unlocked a 1.5s native gradient")
    F:close()
end)

print(string.format("VD_RC35_TIMING_CONTRACT=%s cases_passed=%d cases_failed=%d assertions=%d",
    failed==0 and "PASS" or "FAIL",passed,failed,assertions))
if failed>0 then error("Native timing contract failures: "..failed) end

local clock=0
local os={clock=function() return clock end}
local cases=0
local function check(value,label)
    assert(value,label)
    cases+=1
end
local vectorMeta={}
local Vector3={}
function Vector3.new(x,y,z) return setmetatable({X=x,Y=y,Z=z},vectorMeta) end
vectorMeta.__index=function(v,key)
    if key=="Magnitude" then return math.sqrt(v.X*v.X+v.Y*v.Y+v.Z*v.Z) end
    if key=="Unit" then local n=v.Magnitude return Vector3.new(v.X/n,v.Y/n,v.Z/n) end
    if key=="Dot" then return function(a,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end end
    if key=="Lerp" then return function(a,b,t) return a+(b-a)*t end end
end
vectorMeta.__add=function(a,b) return Vector3.new(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
vectorMeta.__sub=function(a,b) return Vector3.new(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
vectorMeta.__mul=function(a,b)
    if type(a)=="number" then a,b=b,a end
    return Vector3.new(a.X*b,a.Y*b,a.Z*b)
end
local Enum={ActuatorRelativeTo={World="world"},VelocityConstraintMode={Vector="vector"},
    CameraType={Scriptable="scriptable"},RaycastFilterType={Exclude="Exclude"},
    KeyCode={Q="Q",LeftAlt="LeftAlt"}}
local RaycastParams={new=function() return {} end}
local introspection={}
local debug={
    getinfo=function(fn) return {source=introspection[fn].source} end,
    getconstants=function(fn) return introspection[fn].constants end,
    getupvalues=function(fn) return introspection[fn].upvalues end,
    getupvalue=function(fn,index) return introspection[fn].upvalues[index] end,
    setupvalue=function(fn,index,value)
        local data=introspection[fn]
        data.writes=data.writes or {}
        data.writes[#data.writes+1]=index
        data.upvalues[index]=value
    end,
}
local function require(module)
    assert(type(module)=="table" and module.nativeValues,"fixture only supports native shield module")
    return module.nativeValues
end
-- @MODULES@

local function scope()
    local s={tasks={},children={},alive=true}
    function s:child() local child=scope() self.children[#self.children+1]=child return child end
    function s:add(fn) self.tasks[#self.tasks+1]=fn end
    function s:connect(signal,fn) return signal:Connect(fn) end
    function s:destroy()
        if not self.alive then return end
        self.alive=false
        for _,child in ipairs(self.children) do child:destroy() end
        for i=#self.tasks,1,-1 do self.tasks[i]() end
    end
    return s
end
local function folder(children)
    return {children=children or {},FindFirstChild=function(self,name) return self.children[name] end}
end
local function signal()
    local s={listeners={}}
    function s:Connect(fn)
        self.listeners[#self.listeners+1]=fn
        return {Disconnect=function() end}
    end
    function s:Fire(...)
        for _,fn in ipairs(self.listeners) do fn(...) end
    end
    return s
end
local function makeHub()
    local character=folder()
    character.Parent={}
    character.attrs={}
    function character:GetAttribute(name) return self.attrs[name] end
    function character:FindFirstChildOfClass(name) return name=="Humanoid" and self.children.Humanoid or nil end
    local root=folder()
    root.Parent=character root.Anchored=false
    root.Position=Vector3.new(0,0,0)
    root.AssemblyLinearVelocity=Vector3.new(0,0,-10)
    root.CFrame={LookVector=Vector3.new(0,0,-1)}
    function root:GetChildren() return {} end
    character.children.HumanoidRootPart=root
    character.children.Humanoid={Health=100,MoveDirection=Vector3.new(0,0,-1)}
    character.children["Riot Shield"]={}
    local player={Character=character}
    function player:FindFirstChildOfClass() return nil end
    function player:GetAttribute() return nil end
    local charge,wallContact,tween={},{},{}
    local remotes=folder({Charge=charge,WallContact=wallContact})
    local nativeValues={STUN_READY_TIME=3,RAMP_TIME=4,CHARGE_TIME=3,START_SPEED=10,RUSH_SPEED=17,CHARGE_SPEED=22}
    local nativeModule={nativeValues=nativeValues,IsA=function(_,kind) return kind=="ModuleScript" end}
    local hub={scope=scope(),player=player,active=true,inputBlocked=false,
        cfg={assist={shieldCharge=true,shieldChargeSeconds=1.5,shieldMotion=true,
            shieldFastRamp=true,shieldRampSeconds=2,shieldSteer=true,
            shieldHoming=true,shieldHomingRange=160,shieldHomingTurnRate=160},menuVisible=false},
        events={},heap={},round=true}
    hub.S={Replicated=folder({Remotes=folder({Items=folder({["Riot Shield"]=remotes})}),
        Modules=folder({Items=folder({RiotShield=folder({RiotShieldHitbox=nativeModule})})})}),
        Tween=tween,Input={
            GetFocusedTextBox=function() return nil end,
            InputBegan=signal(),InputEnded=signal(),WindowFocusReleased=signal(),
            testKey=false,IsKeyDown=function(self,key) return key=="LeftAlt" and self.testKey end},
        Workspace={CurrentCamera=nil,Raycast=function() return nil end},
        Players={GetPlayers=function() return {player} end}}
    function hub:record(kind,data) self.events[#self.events+1]={kind=kind,data=data} end
    function hub:cover() end
    function hub:roundActive() return self.round end
    function hub:isFocused() return true end
    function hub:api(name) if name=="getgc" then return function() return self.heap end end end
    hub.shieldSteer=ShieldSteer.mount(hub)
    hub.shieldHoming=ShieldHoming.mount(hub)
    hub.shieldCharge=ShieldMotion.mount(hub)
    hub.shieldCharge:patch(clock)
    return hub,character,root,charge,wallContact,tween
end
local function constraint(root,speed)
    local data={Parent=root,Name="RushVelocity",VectorVelocity=Vector3.new(0,0,-speed),
        RelativeTo="world",VelocityConstraintMode="vector",writes=0}
    local object=setmetatable({}, {
        __index=function(_,key)
            if key=="IsA" then return function(_,kind) return kind=="LinearVelocity" end end
            if key=="IsDescendantOf" then return function(_,parent) return root.Parent==parent end end
            if key=="Destroy" then return function(selfObject)
                data.Parent=nil
                if root.children.RushVelocity==selfObject then root.children.RushVelocity=nil end
            end end
            return data[key]
        end,
        __newindex=function(_,key,value)
            if key=="VectorVelocity" then data.writes+=1 end
            data[key]=value
        end,
    })
    root.children.RushVelocity=object
    return object,data
end
local guardConstants={"clock","FireServer","charge","startup","transition","loop","Back","Out","Set","IsPlaying","Stop","Play"}
local renderConstants={"VectorVelocity","AssemblyAngularVelocity","charged","MoveDirection","clock","Raycast","Terrain",
    "FireServer","task","delay","GetValue","AdjustSpeed","CFrame","lookAt","Angles",3}
local cueConstants={"Clone","Frame","element","UIGradient","Offset","Create","TweenInfo","Play"}
local stopConstants={"RushVelocity","RushAttachment","overridelookscript","Destroy","charged","wall","killerstun"}
local function copy(t) local c={} for k,v in pairs(t) do c[k]=v end return c end
-- The native renderer owns its heading separately from VectorVelocity.
-- Fixture callers choose when to render so tests can detect one-frame
-- sideways drift or a correction overwritten by the next native render.
local function nativeRenderer(hub,character,root,velocity,sequence,speed)
    local remotes=hub.S.Replicated.children.Remotes.children.Items.children["Riot Shield"]
    local upvalues={[1]=true,[2]=root,[5]=velocity,[7]=hub.shieldCharge.rush.ackAt,[8]=4,[9]=10,[10]=17,[12]=3,[15]=22,
        [16]=character.children.Humanoid,[17]=root.CFrame.LookVector,
        [28]=remotes.children.WallContact,[29]=character,[30]=sequence}
    local render=function()
        if not upvalues[1] or velocity.Parent~=root then return end
        if upvalues[4] then velocity.VectorVelocity=Vector3.new(0,0,0) return end
        root.CFrame={LookVector=upvalues[17]}
        velocity.VectorVelocity=upvalues[17]*speed
    end
    introspection[render]={source="RiotShieldClient",constants=renderConstants,upvalues=upvalues}
    hub.heap[#hub.heap+1]=render
    local now=math.max(clock,hub.shieldCharge.rush.ackAt+.001)
    hub.shieldCharge:observeConstraint(now)
    hub.shieldCharge.scanHeap=nil hub.shieldCharge.scanRequested=true
    hub.shieldCharge.nextGc=0 hub.shieldCharge.nextSlice=0
    hub.shieldCharge:patchNativeClosures(now)
    return render,upvalues
end

check(ShieldMotion.stopReason("wall")=="wall","native wall reason preserved")
check(ShieldMotion.stopReason("future-native-reason")=="future-native-reason","new native reason preserved")
check(ShieldMotion.stopReason(false)=="unknown","invalid reason not invented")
check(ShieldMotion.cooldownSeconds(50)==50,"server cooldown retained")
check(ShieldMotion.cooldownSeconds(0)==0,"zero cooldown valid")
check(ShieldMotion.cooldownSeconds(-1)==nil and ShieldMotion.cooldownSeconds(601)==nil,"invalid cooldown rejected")
check(ShieldMotion.cooldownSeconds(0/0)==nil and ShieldMotion.cooldownSeconds(math.huge)==nil,"nonfinite cooldown rejected")
check(ShieldMotion.burstEvidence(3.147)=="receipt-before-requested-window","short receipt does not identify stop origin")
check(ShieldMotion.burstEvidence(4.05)=="receipt-interval-only","long receive interval is not timer proof")
check(ShieldMotion.referenceAge({requestAt=5,ackAt=5.12,ended=false},6.2)>1.19
    and ShieldMotion.referenceAge({ackAt=5,ended=true},6)==nil,
    "native reference progress uses request age and never extends after stop")
check(ShieldMotion.selectBurstTimerConstant(renderConstants,"RiotShieldClient")==nil,"terrain raycast constant never patched")
check(not ShieldMotion.nativeProfile({STUN_READY_TIME=2,RAMP_TIME=4,CHARGE_TIME=3,
    START_SPEED=10,RUSH_SPEED=17,CHARGE_SPEED=22}),"changed native defaults do not inherit captured timing layout")

local hub,char,root,charge,wallContact,tween=makeHub()
check(hub.shieldCharge.config.STUN_READY_TIME==3 and hub.shieldCharge.config.RAMP_TIME==2
    and hub.shieldCharge.config.CHARGE_TIME==4,"real native table patch applies distinct requested timings")
local c,data=constraint(root,10)
local refs={character=char,root=root,constraint=c,charge=charge,wallContact=wallContact,tween=tween,sequence=3,rushStartedAt=0}
local gu={[1]=true,[4]=0,[5]=3,[6]=charge,[7]=char,[8]=3}
local slots=ShieldMotion.selectNativeSlots(guardConstants,"RiotShieldClient",gu,refs)
check(slots and #slots==1 and slots[1].index==5,"readiness slot selected when serial ALSO equals three")
gu[5]=1.5
slots=ShieldMotion.selectNativeSlots(guardConstants,"RiotShieldClient",gu,refs)
check(slots and slots[1].index==5,"serial three never becomes timing slot after readiness patched")
gu[6]={}
check(ShieldMotion.selectNativeSlots(guardConstants,"RiotShieldClient",gu,refs)==nil,"wrong native remote fails closed")
gu[6]=charge
check(ShieldMotion.selectNativeSlots(guardConstants,"UnrelatedClient",gu,refs)==nil,"wrong script fails closed")
local ru={[1]=true,[2]=root,[5]=c,[8]=4,[9]=10,[10]=17,[12]=3,[15]=22,[28]=wallContact,[29]=char,[30]=3}
slots=ShieldMotion.selectNativeSlots(renderConstants,"RiotShieldClient",ru,refs)
check(slots and #slots==2 and slots[1].index==8 and slots[2].index==12,"separate real ramp and burst slots")
local wrong=copy(ru) wrong[5]={}
check(ShieldMotion.selectNativeSlots(renderConstants,"RiotShieldClient",wrong,refs)==nil,"wrong motion constraint fails closed")
wrong=copy(ru) wrong[29]={}
check(ShieldMotion.selectNativeSlots(renderConstants,"RiotShieldClient",wrong,refs)==nil,"other character fails closed")
local cu={[4]=root,[5]=3,[6]=tween}
slots=ShieldMotion.selectNativeSlots(cueConstants,"RiotShieldClient",cu,refs)
check(slots and slots[1].kind=="cue" and slots[1].index==5,"native billboard timing independently fingerprinted")

clock=1
hub.shieldCharge:onOutgoing("rush",{char,1})
hub.shieldSteer:step(clock)
check(data.writes==0 and hub.shieldSteer.stats.rushes==0,"unaccepted native constraint never corrected")
clock=1.1
check(hub.shieldCharge:onResult(true,50,char,1,clock),"fresh request accepted")
-- Native startRushVisual removes an existing coast then creates a fresh
-- constraint only after this matching acceptance.
c:Destroy()
c,data=constraint(root,10)
clock=1.14 hub.shieldSteer:step(clock)
check(data.writes>0 and hub.shieldSteer.stats.rushes==1,"accepted attempt owns first native constraint")
local writes=data.writes
clock=1.16
check(not hub.shieldCharge:onStop("wall",{},1,clock),"other player stop ignored")
check(not hub.shieldCharge:onStop("wall",char,99,clock),"stale serial stop ignored")
check(not hub.shieldCharge.rush.ended,"unmatched signals cannot revoke active attempt")
check(hub.shieldCharge:onStop("wall",char,1,clock),"matching native wall stop accepted")
check(data.writes==writes and not hub.shieldSteer.active,"synchronous stop performs zero velocity restoration writes")
clock=1.3 hub.shieldSteer:step(clock)
check(data.writes==writes and hub.shieldSteer.stats.rushes==1,"lingering constraint cannot restart attempt")
c.Parent=nil
local coast,coastData=constraint(root,22)
clock=1.4 hub.shieldSteer:step(clock)
check(coastData.writes==0 and hub.shieldSteer.stats.rushes==1,"post-stop coast never adopted")
check(not hub.shieldCharge:onResult(true,50,char,1,1.5),"duplicate acceptance after stop cannot reopen")
check(not hub.shieldCharge:onStop("killerstun",char,1,1.5),"duplicate stop not counted")
check(hub.shieldCharge.lastStopReason=="wall" and hub.shieldCharge.stoppedRushes==1,"exact wall reason and once-only count")

clock=51.5 hub.shieldCharge:onOutgoing("rush",{char,2})
hub.shieldCharge:onResult(true,50,char,2,51.55)
coast.Parent=nil
local second,secondData=constraint(root,12)
clock=51.6 hub.shieldSteer:step(clock)
check(secondData.writes>0 and hub.shieldSteer.stats.rushes==2,"new matched acceptance opens exactly one epoch")
second.Parent=nil
clock=51.7 hub.shieldSteer:step(clock)
local earlyCoast,earlyCoastData=constraint(root,22)
clock=51.8 hub.shieldSteer:step(clock)
check(earlyCoastData.writes==0 and hub.shieldSteer.stats.rushes==2,"coast before server-stop delivery is also excluded")
clock=52 hub.shieldCharge:onOutgoing("charge",{char,2})
clock=55.147 hub.shieldCharge:onStop("charged",char,2,clock)
local status=hub.shieldCharge:status()
check(math.abs(status.observedBurstSeconds-3.147)<.00001,"burst interval measured from matched native Charge")
check(status.requestedBurstSeconds==4 and status.burstVerifiedByServer==false,"requested four seconds never fakes confirmation")
check(status.burstEvidence=="receipt-before-requested-window","short receipt status does not invent its cause")

local testHub,testChar,testRoot,testCharge,testWall,testTween=makeHub()
local native,nativeData
local guardFn=function() return "guard" end
local renderFn=function() return "render" end
local cueFn=function() return "cue" end
local cleanupCalls=0
local stopFn
stopFn=function(reason)
    check(reason=="wall","native cleanup gets exact received reason")
    cleanupCalls+=1
    native.Parent=nil testRoot.children.RushVelocity=nil
    introspection[stopFn].upvalues[6]=false
end
introspection[guardFn]={source="RiotShieldClient",constants=guardConstants,
    upvalues={[1]=true,[4]=100.05,[5]=3,[6]=testCharge,[7]=testChar,[8]=3}}
introspection[renderFn]={source="RiotShieldClient",constants=renderConstants,
    upvalues={[1]=true,[2]=testRoot,[3]=stopFn,[5]=native,[7]=100.05,[8]=4,[9]=10,[10]=17,[12]=3,[15]=22,
        [16]=testChar.children.Humanoid,[17]=testRoot.CFrame.LookVector,
        [28]=testWall,[29]=testChar,[30]=3}}
introspection[cueFn]={source="RiotShieldClient",constants=cueConstants,upvalues={[4]=testRoot,[5]=3,[6]=testTween}}
introspection[stopFn]={source="RiotShieldClient",constants=stopConstants,upvalues={[2]=testChar,[6]=true,[21]=testRoot}}
testHub.heap={guardFn,renderFn,cueFn,stopFn}
clock=100 testHub.shieldCharge:onOutgoing("rush",{testChar,3})
testHub.shieldCharge:onResult(true,50,testChar,3,100.05)
native,nativeData=constraint(testRoot,10)
introspection[renderFn].upvalues[5]=native
clock=100.1 testHub.shieldSteer:step(clock)
testHub.shieldCharge:patchNativeClosures(clock)
check(introspection[guardFn].upvalues[5]==1.5 and introspection[guardFn].upvalues[8]==3,"real patch changes gate without contaminating attempt serial")
check(introspection[renderFn].upvalues[8]==2 and introspection[renderFn].upvalues[12]==4,"real patch changes native ramp without shortening the stock stun clock")
check(introspection[renderFn].upvalues[30]==3 and renderConstants[#renderConstants]==3,"serial and terrain probe constant remain unchanged")
check(testHub.shieldCharge:status().nativeBurstPatched,"local timing readback exposed separately")
local cachedBefore=testHub.shieldCharge.cachedNativeChecks
clock=100.18
testHub.shieldCharge.scanRequested=true
testHub.shieldCharge.scanHeap=nil
testHub.shieldCharge.nextGc=clock
testHub.shieldCharge:patchNativeClosures(clock)
check(testHub.shieldCharge.cachedNativeChecks>cachedBefore,
    "cached exact RiotShieldClient closures are revisited before full heap scans")
clock=100.24 testHub.shieldCharge:step(clock)
check(testHub.shieldCharge.constraintRetests==1 and
    testHub.shieldCharge:status().constraintRetests==1,
    "first original RushVelocity identity triggers exactly one native timing rescan")
local patchState=testHub.shieldCharge:status()
check(patchState.readyPatchElapsedFromAck and patchState.readyPatchElapsedFromAck>=0
    and patchState.readyPatchElapsedFromAck<.2,"readiness patch latency is measured from native RushResult")
check(patchState.burstPatchElapsedFromAck and patchState.burstPatchElapsedFromAck>=0
    and patchState.burstPatchElapsedFromAck<.2,"burst patch latency is measured independently")
local beforeStop=nativeData.writes
clock=101 testHub.shieldCharge:onStop("wall",testChar,3,clock)
local sawPatchEvidence=false
for _,evt in ipairs(testHub.events) do
    if evt.kind=="shield.early-stop" and evt.data.earlyClientGateInstalled==true
        and evt.data.readyPatchElapsedFromAcceptance~=nil
        and evt.data.note=="client patch timing is not server stun eligibility" then
        sawPatchEvidence=true
    end
end
check(sawPatchEvidence,"real server-stop event distinguishes native client patch timing from stun result")
clock=101.1 testHub.shieldCharge:cleanupStopped(clock)
check(cleanupCalls==0,"native stop handler given bounded cleanup grace")
clock=101.3 testHub.shieldCharge:cleanupStopped(clock)
check(cleanupCalls==1 and native.Parent==nil,"only verified active native stop retries stuck constraint cleanup")
check(nativeData.writes==beforeStop,"native cleanup fallback introduces zero correction writes")
clock=101.6 testHub.shieldCharge:cleanupStopped(clock)
check(cleanupCalls==1,"native cleanup at most once per matched stop")
introspection[guardFn].upvalues[5]=1.25
testHub.scope:destroy()
check(introspection[guardFn].upvalues[5]==1.25,"unload never overwrites a foreign timing change")
check(introspection[renderFn].upvalues[8]==4 and introspection[renderFn].upvalues[12]==3,"unload restores owned native timers")
check(introspection[renderFn].upvalues[30]==3,"unload preserves native protocol serial")

local denied,dc,dr=makeHub()
clock=200 denied.shieldCharge:onOutgoing("rush",{dc,1})
check(not denied.shieldCharge:onResult(false,50,dc,1,200.1),"native rejection remains rejected")
local deniedVelocity,deniedData=constraint(dr,10)
clock=200.2 denied.shieldSteer:step(clock)
check(deniedData.writes==0 and denied.shieldCharge.acceptedRushes==0,"rejected attempt never writes motion")
local unknown={character=dc,sequence=2,ackAt=200,ended=false}
check(not ShieldMotion.canApply(unknown,{},201) and not ShieldMotion.canApply(unknown,dc,238),"character changes and stale leases fail closed")
local stalled,sc,sr=makeHub()
clock=300 stalled.shieldCharge:onOutgoing("rush",{sc,1})
stalled.shieldCharge:onResult(true,50,sc,1,300.05)
local stallConstraint,stallData=constraint(sr,17)
sr.AssemblyLinearVelocity=Vector3.new(0,0,-1)
clock=300.7 stalled.shieldSteer:step(clock)
clock=300.85 stalled.shieldSteer:step(clock)
check(stalled.shieldSteer.stats.stalledMovementObservations==1
    and stalled.shieldSteer.stats.speedCorrections>=1,
    "physical stall only records contact; forward boost remains active before native stop")
local stallWrites=stallData.writes
clock=301.1 stalled.shieldSteer:step(clock)
check(stallData.writes>=stallWrites and stalled.shieldSteer.stats.preCollisionSpeedSuppression==0,
    "physical stall never triggers preemptive shield assistance shutdown")
stalled.shieldCharge:onStop("wall",sc,1,301.2)
local stopWrites=stallData.writes
clock=301.3 stalled.shieldSteer:step(clock)
check(stallData.writes==stopWrites,"server wall ends all correction writes immediately")
local manual,mc,mr=makeHub()
manual.cfg.assist.shieldCharge=false manual.cfg.assist.shieldMotion=false
    manual.cfg.assist.shieldFastRamp=false
clock=400 manual.shieldCharge:patch(clock)
check(manual.shieldCharge.profileVerified and manual.shieldCharge.hitbox.STUN_READY_TIME==3
    and manual.shieldCharge.hitbox.CHARGE_TIME==3,"timing options OFF restore native values while retaining safe manual steering")
manual.shieldCharge:onOutgoing("rush",{mc,1})
manual.shieldCharge:onResult(true,50,mc,1,400.05)
local manualConstraint,manualData=constraint(mr,12)
clock=400.1 manual.shieldSteer:step(clock)
check(manualData.writes>0,"manual shield handling remains independent of experimental timer toggles")
manual.cfg.menuVisible=true
clock=400.2 manual.shieldSteer:step(clock)
local pausedWrites=manualData.writes
clock=400.3 manual.shieldSteer:step(clock)
check(manualData.writes==pausedWrites,"menu pauses shield corrections after releasing owned adjustment")
manual.scope:destroy() stalled.scope:destroy()
local safetyHub,safetyChar,safetyRoot=makeHub()
local wallQueries=0
safetyHub.S.Workspace.Raycast=function()
    wallQueries+=1
    return {Distance=1.5,Normal=Vector3.new(0,0,1)}
end
clock=610 safetyHub.shieldCharge:onOutgoing("rush",{safetyChar,12})
safetyHub.shieldCharge:onResult(true,50,safetyChar,12,610.05)
local dangerConstraint,dangerData=constraint(safetyRoot,17)
local _,dangerRenderer=nativeRenderer(safetyHub,safetyChar,safetyRoot,dangerConstraint,12,17)
-- Even with a wall straight ahead, keep forward assistance and directional
-- correction while the game still owns an acknowledged, running rush.
safetyChar.children.Humanoid.MoveDirection=Vector3.new(1,0,0)
clock=610.12 safetyHub.shieldSteer:step(clock)
check(wallQueries==0 and dangerData.writes>0,
    "no pre-impact wall raycast may disable forward speed or emergency steering")
check(dangerRenderer[17].X>0 and dangerConstraint.VectorVelocity.X==0
    and dangerConstraint.VectorVelocity.Magnitude>17,
    "manual turn reaches native body heading without premature sideways velocity at a wall")
local beforeBoost=dangerConstraint.VectorVelocity.Magnitude
safetyRoot.AssemblyLinearVelocity=Vector3.new(0,0,-1)
clock=610.70 safetyHub.shieldSteer:step(clock)
clock=610.86 safetyHub.shieldSteer:step(clock)
check(safetyHub.shieldSteer.stats.stalledMovementObservations==1
    and safetyHub.shieldSteer.active and dangerConstraint.VectorVelocity.Magnitude>=beforeBoost-.1,
    "even actual physical contact retains directional assistance pending server stop")
clock=610.95 safetyHub.shieldCharge:onStop("wall",safetyChar,12,clock)
local countBefore=dangerData.writes
clock=611.10 safetyHub.shieldSteer:step(clock)
check(dangerData.writes==countBefore and not safetyHub.shieldSteer.active,
    "server wall stop must revoke all owned writes synchronously")
-- Right-to-left input of 180 degrees remains a bounded, non-instantaneous
-- rotation, not a discarded input while steering through a corridor.
local reverseHub,reverseChar,reverseRoot=makeHub()
clock=620 reverseHub.shieldCharge:onOutgoing("rush",{reverseChar,13})
reverseHub.shieldCharge:onResult(true,50,reverseChar,13,620.05)
local reverseConstraint,reverseData=constraint(reverseRoot,17)
nativeRenderer(reverseHub,reverseChar,reverseRoot,reverseConstraint,13,17)
reverseChar.children.Humanoid.MoveDirection=Vector3.new(0,0,1)
clock=620.13 reverseHub.shieldSteer:step(clock)
check(reverseData.writes>0 and reverseHub.shieldSteer.stats.emergencyTurnCorrections>0,
    "180-degree escape input no longer disables manual shield steering")
reverseHub.scope:destroy()
local staleHub,staleChar,staleRoot=makeHub()
clock=650 staleHub.shieldCharge:onOutgoing("rush",{staleChar,14})
staleHub.shieldCharge:onResult(true,50,staleChar,14,650.05)
local staleConstraint,staleData=constraint(staleRoot,10)
clock=650.12 staleHub.shieldSteer:step(clock)
clock=650.2 staleHub.shieldCharge:onStop("wall",staleChar,14,clock)
clock=650.48 staleHub.shieldCharge:cleanupStopped(clock)
check(staleConstraint.Parent==staleRoot,"native stop still owns first cleanup grace")
clock=650.9 staleHub.shieldCharge:cleanupStopped(clock)
check(staleConstraint.Parent==nil and staleHub.shieldCharge.staleVelocityRemoved==1,
    "stale same-attempt velocity removed after server wall stop and grace interval")
check(staleData.writes>=0,"cleanup never invents a hit")
local coastConstraint,coastData=constraint(staleRoot,22)
clock=651.1 staleHub.shieldCharge:cleanupStopped(clock)
check(coastConstraint.Parent==staleRoot and coastData.writes==0,
    "new coast constraint is not destroyed by prior attempt")
-- A low-speed movement lock after a server stop must be observable
-- even if the optional steering module was disabled for the whole rush.
local independentHub,independentChar,independentRoot=makeHub()
independentHub.cfg.assist.shieldSteer=false
clock=800 independentHub.shieldCharge:onOutgoing("rush",{independentChar,53})
independentHub.shieldCharge:onResult(true,50,independentChar,53,800.05)
local independentConstraint=constraint(independentRoot,10)
clock=800.14 independentHub.shieldCharge:observeConstraint(clock)
check(independentHub.shieldCharge.rush.constraint==independentConstraint
    and independentHub.shieldCharge.independentVelocityObservations==1,
    "accepted rush tracks native velocity even without optional steering")
clock=800.3 independentHub.shieldCharge:onStop("wall",independentChar,53,clock)
clock=800.6 independentHub.shieldCharge:cleanupStopped(clock)
check(independentConstraint.Parent==independentRoot,
    "grace period preserves game-owned velocity before fallback")
clock=801.05 independentHub.shieldCharge:cleanupStopped(clock)
check(independentConstraint.Parent==nil and independentHub.shieldCharge.staleVelocityRemoved==1,
    "server stopped same-identity velocity safely removed when steering disabled")
local slowHum=independentChar.children.Humanoid
slowHum.WalkSpeed=2
slowHum.MoveDirection=Vector3.new(0,0,-1)
independentRoot.AssemblyLinearVelocity=Vector3.new(0,0,-1)
clock=801.2 independentHub.shieldCharge:observePostStopSlow(clock)
for i=1,6 do clock=801.2+i*.11 independentHub.shieldCharge:observePostStopSlow(clock) end
check(independentHub.shieldCharge.postStopSlowReports==1,
    "walking slowly after a matched stop receives a shield-specific observation")
clock=802.2 independentHub.shieldCharge:observePostStopSlow(clock)
check(independentHub.shieldCharge.postStopSlowReports==1,
    "slow recovery log emitted once per stopped attempt")
local sawSlow=false
for _,event in ipairs(independentHub.events) do
    if event.kind=="shield.poststop-slow" then
        sawSlow=event.data.walkSpeed==2 and event.data.physicalSpeed==1
            and not event.data.nativeVelocityPresent and event.data.stopReason=="wall"
    end
end
check(sawSlow,"slow evidence records physical speed, walk speed, and cleared native velocity")
independentHub.scope:destroy()
local carryHub,carryChar,carryRoot=makeHub()
clock=700 carryHub.shieldCharge:onOutgoing("rush",{carryChar,21})
carryHub.shieldCharge:onResult(true,50,carryChar,21,700.05)
local carried={Parent={},attrs={IsCarried=true}}
function carried:GetAttribute(attr) return self.attrs[attr] end
carryHub.shieldCharge.rush.carried[carried]=true
clock=700.4 carryHub.shieldCharge:onStop("wall",carryChar,21,clock)
carried.attrs.IsCarried=false
clock=701.25 carryHub.shieldCharge:observeRelease(clock)
local carry=carryHub.shieldCharge:status()
check(carry.serverStunCount==0 and carry.lastCarryOutcome.released==1
    and carry.lastCarryOutcome.subThreeSecondCandidate,
    "early carry drop tracked separately from server-registered killerstun")
check(carry.earlyCarryDropsObserved==1,"early dropped-survivor clue counted, not declared stun")
local carryNo=makeHub()
-- A result that contains no carried player must not claim a save.
clock=701.5 carryNo.shieldCharge:onOutgoing("rush",{carryNo.player.Character,44})
carryNo.shieldCharge:onResult(true,50,carryNo.player.Character,44,701.55)
clock=705 carryNo.shieldCharge:onStop("killerstun",carryNo.player.Character,44,clock)
clock=705.9 carryNo.shieldCharge:observeRelease(clock)
check(carryNo.shieldCharge.serverStunCount==1
    and carryNo.shieldCharge:status().lastCarryOutcome.released==0,
    "real stun receipt is distinct from a rescue")
carryHub.scope:destroy() carryNo.scope:destroy() staleHub.scope:destroy() safetyHub.scope:destroy()

-- Latched booleans and under-three receipts outside the selected window never
-- substitute for current native readback or authorize a competing GUI writer.
local timingHub,timingChar,timingRoot=makeHub()
clock=900 timingHub.shieldCharge:onOutgoing("rush",{timingChar,81})
timingHub.shieldCharge:onResult(true,50,timingChar,81,900.05)
local first=timingHub.shieldCharge.rush
first.readyPatched=true first.readyPatchAt=900.17
clock=901.90 timingHub.shieldCharge:onStop("killerstun",timingChar,81,clock)
check(timingHub.shieldCharge:status().eligibleEarlyStunReceipts==0
    and timingHub.shieldCharge:status().underThreeStunReceipts==1
    and not timingHub.shieldCharge:status().nativeEarlyGradientEnabled,
    "a 1.9-second receipt does not certify the selected 1.5-second window")
clock=910 timingHub.shieldCharge:onOutgoing("rush",{timingChar,82})
timingHub.shieldCharge:onResult(true,50,timingChar,82,910.05)
local secondEarly=timingHub.shieldCharge.rush
secondEarly.readyPatched=true secondEarly.readyPatchAt=910.11
clock=911.8 timingHub.shieldCharge:onStop("killerstun",timingChar,82,clock)
check(timingHub.shieldCharge:status().eligibleEarlyStunReceipts==0
    and timingHub.shieldCharge:status().underThreeStunReceipts==2
    and not timingHub.shieldCharge:status().nativeEarlyGradientEnabled,
    "repeating out-of-window receipts cannot promote selected timing evidence")
clock=920 timingHub.shieldCharge:onOutgoing("rush",{timingChar,83})
timingHub.shieldCharge:onResult(true,50,timingChar,83,920.05)
local late=timingHub.shieldCharge.rush
late.readyPatched=true late.readyPatchAt=921.8
clock=922.2 timingHub.shieldCharge:onStop("killerstun",timingChar,83,clock)
check(timingHub.shieldCharge:status().eligibleEarlyStunReceipts==0
    and not timingHub.shieldCharge:status().lastTimingOutcome.patchedBeforeTarget,
    "patch after 1.5 seconds cannot be credited with a shorter native stun")
clock=930 timingHub.shieldCharge:onOutgoing("rush",{timingChar,84})
timingHub.shieldCharge:onResult(true,50,timingChar,84,930.05)
local burstAttempt=timingHub.shieldCharge.rush
burstAttempt.burstPatched=true burstAttempt.burstPatchAt=930.3
clock=931 timingHub.shieldCharge:onOutgoing("charge",{timingChar,84})
clock=935.12 timingHub.shieldCharge:onStop("charged",timingChar,84,clock)
check(timingHub.shieldCharge:status().extendedBurstCandidates==0
    and timingHub.shieldCharge:status().burstVerifiedByServer==false,
    "a 4-second receipt with only a latched patch flag is not active burst evidence")
clock=940 timingHub.shieldCharge:onOutgoing("rush",{timingChar,85})
timingHub.shieldCharge:onResult(true,50,timingChar,85,940.05)
local untimelyBurst=timingHub.shieldCharge.rush
clock=941 timingHub.shieldCharge:onOutgoing("charge",{timingChar,85})
untimelyBurst.burstPatched=true untimelyBurst.burstPatchAt=941.5
clock=945.1 timingHub.shieldCharge:onStop("charged",timingChar,85,clock)
check(timingHub.shieldCharge:status().extendedBurstCandidates==0
    and not timingHub.shieldCharge:status().lastBurstPatchReady,
    "a burst patched after native Charge cannot count as genuine extended evidence")
timingHub.scope:destroy()

-- Hold-Left-Alt killer pursuit: it cannot write a direction until a matching
-- native RushResult is accepted *and* the original RushVelocity exists.
local raceHub,raceChar,raceRoot=makeHub()
clock=844 raceHub.shieldCharge:onOutgoing("rush",{raceChar,68})
raceHub.shieldCharge:onResult(true,50,raceChar,68,844.05)
local raceNative,raceNativeData=constraint(raceRoot,12)
clock=844.09 raceHub.shieldCharge:observeConstraint(clock)
check(raceHub.shieldCharge.rush.constraint==raceNative
    and raceHub.shieldSteer.velocity==nil,
    "native motion monitor can observe original rush before 45Hz steering")
clock=844.15 raceHub.shieldSteer:step(clock)
check(raceHub.shieldSteer.active and raceNativeData.writes>0,
    "steering safely adopts original same-identity constraint after monitor first")
raceHub.scope:destroy()
local qHub,qChar,qRoot=makeHub()
local killerChar=folder()
killerChar.Parent={}
killerChar.attrs={IsCarrying=false}
function killerChar:GetAttribute(name) return self.attrs[name] end
function killerChar:FindFirstChildOfClass(name)
    return name=="Humanoid" and self.children.Humanoid or nil
end
local killerRoot=folder()
killerRoot.Parent=killerChar
killerRoot.Position=Vector3.new(21,0,-35)
killerRoot.AssemblyLinearVelocity=Vector3.new(8,0,0)
killerChar.children.HumanoidRootPart=killerRoot
killerChar.children.Humanoid={Health=100}
local killer={Character=killerChar,Name="ActualKiller",Team={Name="Killer"}}
function killer:GetAttribute() return nil end
qHub.S.Players.GetPlayers=function() return {qHub.player,killer} end
qHub.S.Input.testKey=true
qHub.S.Input.InputBegan:Fire({KeyCode="Q"},false)
check(not qHub.shieldHoming.held,"Old Q key must not trigger Left Alt pursuit")
qHub.S.Input.InputBegan:Fire({KeyCode="LeftAlt"},false)
check(qHub.shieldHoming.held and qHub.shieldHoming:direction(qRoot,850,17)==nil,
    "holding Q without server-accepted rush has no targeting effect")
local prediction,horizon=ShieldHoming.predict(qRoot.Position,killerRoot.Position,
    killerRoot.AssemblyLinearVelocity,17,nil,0)
check(prediction.X>killerRoot.Position.X and horizon<=.32,
    "killer movement prediction is bounded and leads a lateral juke")
local reversed,reverseHorizon=ShieldHoming.predict(qRoot.Position,killerRoot.Position,
    Vector3.new(-8,0,0),17,Vector3.new(8,0,0),.01)
check(reverseHorizon<=.045 and reversed.X<killerRoot.Position.X,
    "sudden killer direction reversal reduces aim lead promptly")
clock=850.20 qHub.shieldCharge:onOutgoing("rush",{qChar,71})
qHub.shieldCharge:onResult(true,50,qChar,71,850.25)
local qNative,qData=constraint(qRoot,17)
local qRender,qNativeState=nativeRenderer(qHub,qChar,qRoot,qNative,71,17)
clock=850.32 qHub.shieldSteer:step(clock)
check(qData.writes>0 and qNativeState[17].X>0 and qNative.VectorVelocity.X==0,
    "Q steers native body heading while forward boost stays on rendered course")
qRender()
check(qNative.VectorVelocity.X>0 and qRoot.CFrame.LookVector.X>0,
    "next native renderer applies Q heading to velocity and facing together")
check(qHub.shieldHoming:status().tracking and not qHub.shieldHoming:status().carrying,
    "Q acquires killer when they are NOT carrying anyone")
killerChar.attrs.IsCarrying=true
clock=850.45 qHub.shieldSteer:step(clock)
check(qHub.shieldHoming:status().tracking and qHub.shieldHoming:status().carrying,
    "Q continues tracking a killer carrying a survivor")
local beforeJukes=qHub.shieldHoming.stats.predictedJukes
killerRoot.AssemblyLinearVelocity=Vector3.new(-8,0,0)
clock=850.49 qHub.shieldSteer:step(clock)
check(qHub.shieldHoming.stats.predictedJukes>beforeJukes,
    "Q tracking updates as killer sharply jukes in the opposite direction")
local velocityBeforeWall=qNative.VectorVelocity.Magnitude
qHub.S.Workspace.Raycast=function() return {Distance=4} end
clock=850.56 qHub.shieldSteer:step(clock)
check(not qHub.shieldHoming:status().tracking
    and qHub.shieldHoming:status().state=="LINE OF SIGHT BLOCKED",
    "obscured killer releases auto aim rather than steering into walls")
check(qNative.VectorVelocity.Magnitude>=velocityBeforeWall-.2,
    "losing Q lock never removes ongoing manual forward shield boost")
qHub.S.Input.testKey=false
qHub.S.Input.InputEnded:Fire({KeyCode="LeftAlt"})
check(not qHub.shieldHoming.held and qHub.shieldHoming:status().target==nil,
    "Q key-up immediately releases killer lock")
clock=850.62 qHub.shieldSteer:step(clock)
local beforeStop=qData.writes
clock=850.65 qHub.shieldCharge:onStop("wall",qChar,71,clock)
clock=850.70 qHub.shieldSteer:step(clock)
check(qData.writes==beforeStop and not qHub.shieldHoming:status().tracking,
    "server RushStop permanently revokes Q steering on stopped native constraint")
qHub.scope:destroy()
local processedHub,processedChar,processedRoot=makeHub()
processedHub.S.Input.testKey=true
processedHub.S.Input.InputBegan:Fire({KeyCode="LeftAlt"},true)
check(not processedHub.shieldHoming.held,
    "gameProcessed Q before a real shield rush is never intercepted")
clock=870 processedHub.shieldCharge:onOutgoing("rush",{processedChar,72})
processedHub.shieldCharge:onResult(true,50,processedChar,72,870.05)
local nativeProcessed=constraint(processedRoot,12)
clock=870.14 processedHub.shieldSteer:step(clock)
processedHub.S.Input.InputBegan:Fire({KeyCode="LeftAlt"},true)
check(processedHub.shieldHoming.held
    and nativeProcessed.Parent==processedRoot,
    "native-processed Q remains usable during the same accepted real rush")
processedHub.scope:destroy()
local qFocusHub,qFocusChar,qFocusRoot=makeHub()
qFocusHub.S.Input.testKey=true
qFocusHub.S.Input.InputBegan:Fire({KeyCode="LeftAlt"},false)
qFocusHub.S.Input.WindowFocusReleased:Fire()
check(not qFocusHub.shieldHoming.held,
    "alt-tab or lost window focus releases Q even if InputEnded never arrives")
qFocusHub.cfg.menuVisible=true
qFocusHub.S.Input.InputBegan:Fire({KeyCode="LeftAlt"},false)
check(not qFocusHub.shieldHoming.held,
    "Q cannot activate over open hub UI")
qFocusHub.scope:destroy()
hub.scope:destroy() denied.scope:destroy()
print("VD_RC33_SHIELD_BEHAVIOR=PASS_"..cases)

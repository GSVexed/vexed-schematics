local count=0
local function check(value,message) count+=1 if not value then error(message,2) end end
local function near(a,b) return math.abs(a-b)<.00001 end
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
local function vec(x,y,z) return setmetatable({X=x or 0,Y=y or 0,Z=z or 0,_type="Vector3"},vector) end
vector.__index=function(v,k)
    if k=="Magnitude" then return math.sqrt(v.X*v.X+v.Y*v.Y+v.Z*v.Z) end
    if k=="Unit" then return v/v.Magnitude end
    if k=="Dot" then return function(a,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end end
    if k=="Lerp" then return function(a,b,t) return a+(b-a)*t end end
end
vector.__add=function(a,b) return vec(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
vector.__sub=function(a,b) return vec(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
vector.__mul=function(a,b)
    if type(a)=="number" then a,b=b,a end
    if type(b)=="table" then return vec(a.X*b.X,a.Y*b.Y,a.Z*b.Z) end
    return vec(a.X*b,a.Y*b,a.Z*b)
end
vector.__div=function(a,b) return a*(1/b) end
local cframe={}
local function cf(x,y,z)
    return setmetatable({Position=type(x)=="table" and x or vec(x,y,z),LookVector=vec(0,0,-1),_type="CFrame"},cframe)
end
cframe.__mul=function(a,b) return cf(a.Position+b.Position) end
cframe.__index={PointToObjectSpace=function(a,b) return b-a.Position end,VectorToObjectSpace=function(_,b) return b end}
local function node(class,name,parent)
    local n={ClassName=class,Name=name,Parent=parent,children={},attributes={},tags={},AttributeChanged=signal(),OnClientEvent=signal(),
        CharacterRemoving=signal(),CharacterAdded=signal(),InputBegan=signal(),InputEnded=signal(),WindowFocusReleased=signal(),
        Position=vec(),CFrame=cf(),Size=vec(2,2,2),Health=100,WalkSpeed=17,Transparency=0,AssemblyLinearVelocity=vec(),Enabled=true}
    if parent then parent.children[#parent.children+1]=n end
    function n:IsA(want) return want==self.ClassName or want=="BasePart" and self.ClassName=="Part" end
    function n:FindFirstChild(want,recursive)
        for _,c in ipairs(self.children) do if c.Parent==self then
            if c.Name==want then return c end
            if recursive then local found=c:FindFirstChild(want,true) if found then return found end end
        end end
    end
    function n:FindFirstChildOfClass(want) for _,c in ipairs(self.children) do if c.Parent==self and c:IsA(want) then return c end end end
    function n:FindFirstAncestorOfClass(want) local p=self.Parent while p do if p:IsA(want) then return p end p=p.Parent end end
    n.FindFirstAncestorWhichIsA=n.FindFirstAncestorOfClass
    function n:IsDescendantOf(ancestor) local p=self.Parent while p do if p==ancestor then return true end p=p.Parent end return false end
    function n:GetChildren() local result={} for _,c in ipairs(self.children) do if c.Parent==self then result[#result+1]=c end end return result end
    function n:GetAttribute(key) return self.attributes[key] end
    function n:SetAttribute(key,value) self.attributes[key]=value self.AttributeChanged:Fire(key) end
    function n:HasTag(key) return self.tags[key]==true end
    n._type="Instance"
    return n
end
local now,timers=10,{}
local env=setmetatable({Vector3={new=vec},CFrame={new=cf,lookAt=cf},Vector2={new=vec},
    typeof=function(v) return type(v)=="table" and v._type or type(v) end,
    RaycastParams={new=function() return {} end},Enum={RaycastFilterType={Exclude="Exclude"},KeyCode={LeftShift="LeftShift"},UserInputType={MouseButton1="MouseButton1",MouseButton2="MouseButton2",MouseButton3="MouseButton3"}},
    os={clock=function() return now end},task={delay=function(_,fn) timers[#timers+1]=fn end,spawn=function(fn) fn() end},
    Rules={role=function(p) return p.role end}}, {__index=getfenv()})
local function load(source) local f=assert(loadstring(source)) setfenv(f,env) return f() end
local Assist,Pallet,Parry,Scope=load(ASSIST),load(PALLET),load(PARRY),load(SCOPE)
env.Pallet=Pallet
local item,character,other={},{},{}
local shots={{item=item,character=character,at=9,hitReceipt=false}}
check(Assist.matchShot(shots,item,character,10,5,"hitReceipt")==shots[1],"Unique item receipt not correlated")
check(Assist.matchShot(shots,{},character,10,5,"hitReceipt")==nil,"Wrong item correlated")
check(Assist.matchShot(shots,item,other,10,5,"hitReceipt")==nil,"Respawn shot correlated")
check(Assist.matchShot(shots,item,character,20,5,"hitReceipt")==nil,"Expired shot correlated")
check(Assist.matchShot(shots,item,character,8,5,"hitReceipt")==nil,"Negative-age shot correlated")
shots[2]={item=item,character=character,at=9.5}
local result,candidates=Assist.matchShot(shots,item,character,10,5,"hitReceipt")
check(result==nil and candidates==2,"Ambiguous two-shot hit assigned to newest")
shots[1].hitReceipt=true
check(Assist.matchShot(shots,item,character,10,5,"hitReceipt")==shots[2],"Already satisfied receipt reused")
shots[2].outcomeLogged=true
check(Assist.matchShot(shots,item,character,10,5,"hitReceipt")==nil,"Finished outcome reopened")
for _,kind in ipairs({"generator","healing","special"}) do
    local c={kind=kind,character=character,at=9}
    check(Assist.skillKind(c,character,kind~="healing",kind=="healing",10)==kind,"Supported challenge rejected")
end
check(Assist.skillKind({kind="new-mode",character=character,at=9},character,true,false,10)==nil,"Unsupported skill type accepted")
check(Assist.skillKind(nil,character,true,false,10)==nil,"GUI alone treated as supported challenge")
check(Assist.skillKind({kind="generator",character=character,at=-30},character,true,false,10)==nil,"Stale challenge accepted")
check(Assist.skillKind({kind="generator",character=other,at=9},character,true,false,10)==nil,"Other character challenge accepted")
check(Assist.skillKind({kind="healing",character=character,at=9},character,true,false,10)==nil,"Challenge/context mismatch accepted")
local snap={sprinting=true,blocked=false,allowedSpeed=17,axis=vec(0,0,-1),intent=vec(0,0,-1),facing=vec(0,0,-1)}
check(Assist.vaultEligible(snap,true),"Valid sprint vault rejected")
check(not Assist.vaultEligible(snap,false),"Shift-up turned a slow vault fast")
snap.blocked=true check(not Assist.vaultEligible(snap,true),"Locked vault forced") snap.blocked=false
snap.allowedSpeed=12 check(not Assist.vaultEligible(snap,true),"Native slowdown bypassed") snap.allowedSpeed=17
snap.facing=vec(0,0,1) check(not Assist.vaultEligible(snap,true),"Facing away forced fast") snap.facing=vec(0,0,-1)
snap.intent=vec() check(not Assist.vaultEligible(snap,true),"No directional input forced fast")
local function state(extra)
    local s={available=true,height=0,maxHeight=3.5,x=0,z=0,hx=2,hz=2,vx=0,vz=0,delay=.15,confidence=.95,reversed=false,
        insideFor=.1,history=.2,speed=0,attacking=false,facing=true,distance=4,relativeClosing=0}
    for k,v in pairs(extra or {}) do s[k]=v end return s
end
check(Pallet.decide(state()),"rc26 deep contact regression")
local early=state({x=0,z=-3.5,vz=12,hx=1.5,hz=1.5,delay=.57,speed=13,attacking=true,distance=11,hitTime=.28,relativeClosing=12})
local yes,reason=Pallet.decide(early)
check(yes and reason=="committed-attack-early-prearm","Committed early swing lost")
early.reversed=true check(not Pallet.decide(early),"Reversal still forced defensive drop") early.reversed=false
local incoming=state({x=3.813,z=-1.162,hx=2.32,hz=3.264,vx=-27.546,vz=7.713,delay=.287,confidence=.934,history=.5,speed=28.605,insideFor=0,attacking=true,distance=9.483,hitTime=.1394,relativeClosing=26})
check(Pallet.decide(incoming),"Feasible imminent attack lost")
check(not Pallet.decide(state({x=4,vx=1,speed=1,attacking=true,hitTime=.06})),"Outside retreating killer wasted pallet")
check(not Pallet.decide(state({x=4,vx=-12,speed=12,attacking=true,hitTime=.06,reversed=true,relativeClosing=12})),"Reversing attack bypassed feint gate")
check(not Pallet.decide(state({height=8})),"Different floor triggered")
check(not Pallet.decide(state({obstructed=true})),"Wall approach triggered")
check(not Pallet.decide(state({reachable=false})),"Unreachable interaction triggered")
check(not Pallet.decide(state({vx=0/0})),"NaN motion triggered")
check(not Pallet.decide(state({delay=-1})),"Negative timing triggered")
check(not Pallet.decide(state({delay=math.huge})),"Infinite timing triggered")
check(not Pallet.decide(state({hx=0})),"Zero hitbox triggered")
local summary=Pallet.latencySummary({.161,.418,.2,.3})
check(summary.count==4 and near(summary.mean,.26975) and summary.p95==.418 and summary.p50==.2,"Latency summary wrong")
check(Pallet.latencySummary({})==nil,"Empty latency summary fabricated")
for _,value in ipairs({0,1.4,50,600}) do check(Parry.cooldown(value)==value,"Valid cooldown rejected") end
for _,value in ipairs({-1,0/0,math.huge,601,"50"}) do check(Parry.cooldown(value)==nil,"Malformed cooldown accepted") end
local world=node("Workspace","Workspace")
local players=node("Players","Players")
local player=node("Player","Local",players) player.role="survivors"
local killer=node("Player","Killer",players) killer.role="killer"
local own=node("Model","Survivor",world) local enemy=node("Model","Killer",world)
local root=node("Part","HumanoidRootPart",own) local eroot=node("Part","HumanoidRootPart",enemy)
local hum=node("Humanoid","Humanoid",own) local ehum=node("Humanoid","Humanoid",enemy)
local context=node("LocalScript","CheckInterractable",own)
player.Character,killer.Character=own,enemy
eroot.Position=vec(0,0,-4) eroot.CFrame=cf(eroot.Position)
function players:GetPlayers() return {player,killer} end
function players:GetPlayerFromCharacter(c) if c==own then return player elseif c==enemy then return killer end end
local replicated=node("ReplicatedStorage","ReplicatedStorage")
local remotes=node("Folder","Remotes",replicated)
local items=node("Folder","Items",remotes)
local gunFolder=node("Folder","Twist of Fate",items)
local fire=node("RemoteEvent","Fire",gunFolder)
local bullet=node("RemoteEvent","VisualizeBullet",gunFolder)
local parryFolder=node("Folder","Parrying Dagger",items)
local parryResult=node("RemoteEvent","parryResult",parryFolder)
local input=node("Input","Input")
function input:GetFocusedTextBox() return self.text end
function input:IsKeyDown(key) return self.shift and key=="LeftShift" end
function input:IsMouseButtonPressed() return false end
local records,coverage={},{}
local hub={S={Players=players,Replicated=replicated,Workspace=world,Input=input},scope=Scope.new(),player=player,env={},active=true,
    cfg={menuVisible=false,assist={skillCheck=true,gun=true,flashlight=true,parry=false,fastVault=true},camera={}},inputBlocked=false}
function hub:roundActive() return true end
function hub:isFocused() return self.focus~=false end
function hub:api() return nil end
function hub:record(kind,data) records[#records+1]={kind=kind,data=data} end
function hub:cover(key,status) coverage[key]=status end
function hub:report(key,err) error(key..": "..tostring(err)) end
function hub:module() return nil end
local presses,releases={},{}
hub.inputs={next=0,held={}}
function hub.inputs:acquire(owner,key)
    if self.held[key] then return nil end
    self.next+=1 self.held[key]={owner=owner,token=self.next}
    presses[#presses+1]={owner=owner,key=key,token=self.next} return self.next
end
function hub.inputs:release(owner,key,token)
    local value=self.held[key]
    releases[#releases+1]={owner=owner,key=key,token=token}
    if value and value.owner==owner and (not token or value.token==token) then self.held[key]=nil return true end return false
end
function hub.inputs:releaseOwner(owner)
    for key,v in pairs(self.held) do if v.owner==owner then self:release(owner,key,v.token) end end
end
local assist=Assist.mount(hub) hub.assist=assist
check(assist:pulse("Space","skillCheck"),"Broker skill pulse failed")
check(presses[1].owner=="skillCheck" and presses[1].key=="Space","Skill bypassed common ownership")
check(not assist:pulse("Space","parry"),"Other owner stole held key")
check(assist:pulse("MouseButton2","parry"),"Configured mouse item pulse unsupported")
assist:release("skillCheck")
check(hub.inputs.held.Space==nil and hub.inputs.held.MouseButton2.owner=="parry","Disabled skill released parry input")
for _,fn in ipairs(timers) do fn() end table.clear(timers)
check(hub.inputs.held.MouseButton2==nil,"Scheduled item release missing")
hub.inputBlocked=true check(not assist:pulse("Space"),"Blocked UI admitted synthetic pulse") hub.inputBlocked=false
input.text={} check(not assist:pulse("Space"),"Text focus admitted synthetic pulse") input.text=nil
local casts,queue={},{}
function world:Blockcast(frame,size,delta,params)
    casts[#casts+1]={frame=frame,size=size,delta=delta,filter=params.FilterDescendantsInstances}
    local result=table.remove(queue,1)
    return result~=false and result or nil
end
function world:Raycast(origin,delta,params) self.lastRay={origin=origin,delta=delta,params=params} return self.rayHit end
local wall=node("Part","Wall",world) wall.Position=vec(0,0,-1)
queue={{Instance=wall,Position=vec(.2,.4,-1),Distance=1}}
local origin=assist:gunOrigin(own,root)
check(near(casts[1].size.X,.5) and near(casts[1].size.Y,.5) and near(casts[1].size.Z,.5),"Gun muzzle used a thin ray")
check((origin-vec(.7,1.373,-2.5)).Magnitude>.1,"Wall did not clamp native origin")
local transparent=node("Part","Pane",world) transparent.Transparency=.5
queue={{Instance=transparent,Position=vec(0,0,-1),Distance=1},{Instance=wall,Position=vec(0,0,-2),Distance=1}}
check(assist:gunCast(vec(),vec(0,0,-10),own).Instance==wall,"Native transparent-part filtering lost")
local ally=node("Model","Ally",world) ally.tags.Survivor=true local allyPart=node("Part","Torso",ally)
queue={{Instance=allyPart,Position=vec(0,0,-1),Distance=1},false}
check(assist:gunCast(vec(),vec(0,0,-10),own)==nil,"Native survivor pass-through blocked")
queue={{Instance=eroot,Position=vec(0,0,-4),Distance=4}}
check(assist:gunDirectionClear({origin=vec(),distance=4,character=enemy},vec(0,0,-1),own),"Killer contact misclassified obstruction")
queue={{Instance=wall,Position=vec(0,0,-2),Distance=2}}
check(not assist:gunDirectionClear({origin=vec(),distance=4,character=enemy},vec(0,0,-1),own),"Solid near wall accepted gun direction")
queue={} for _=1,10 do queue[#queue+1]={Instance=transparent,Position=vec(0,0,-1),Distance=.1} end
check(assist:gunCast(vec(),vec(0,0,-10),own).budgetExceeded,"Native penetration budget became clear path")
local gun=node("Model","Twist of Fate",own)
now=20 local shot=assist:newGunShot(gun,3)
gun:SetAttribute("tofHitAt",1)
check(shot.hitReceipt,"Unique native gun marker not recorded")
now=21 local shot2=assist:newGunShot(gun,3)
now=21.2 local shot3=assist:newGunShot(gun,3)
gun:SetAttribute("tofHitAt",2)
check(not shot2.hitReceipt and not shot3.hitReceipt,"Ambiguous marker fabricated shot success")
fire.OnClientEvent:Fire()
check(not shot2.fireAcknowledged and not shot3.fireAcknowledged,"Ambiguous fire feedback attached to last shot")
bullet.OnClientEvent:Fire(vec(),vec(0,0,-20),800,"normal",gun)
check(not shot2.bulletVisualized and not shot3.bulletVisualized,"Ambiguous projectile visual attached to last shot")
now=27 assist:observeOutcome(now)
check(shot2.outcomeLogged and shot3.outcomeLogged,"Unconfirmed shot outcome missing")
local pallet=Pallet.mount(hub) hub.pallet=pallet
local model=node("Model","Pallet",world) local box=node("Part","hitbox",model) box.Size=vec(4,4,4)
local point=node("Part","PalletPoint",model) point.Position=vec(0,-1.4,0)
local ctx={character=own,humanoidRootPart=root,humanoid=hum}
check(pallet:clearPaths(ctx,point,{character=enemy,root=eroot},model,box),"Clear native approach rejected")
world.rayHit={Instance=wall}
check(not pallet:clearPaths(ctx,point,{character=enemy,root=eroot},model,box),"Killer behind wall admitted") world.rayHit=nil
point.Position=vec(0,8,0)
check(not pallet:clearPaths(ctx,point,{character=enemy,root=eroot},model,box),"Different-floor drop point admitted") point.Position=vec(0,-1.4,0)
now=100 model:SetAttribute("PalletState","Upright")
pallet.pending={at=now,recognizedAt=99.99,id="rc26-replay",character=own,model=model,enemy={character=enemy},humanoid=hum,health=100,healthAtRequest=100,delay=.1513}
hub.actionOwner={kind="pallet",untilAt=102}
pallet.pending.owner=hub.actionOwner
now=100.0743 model:SetAttribute("PalletState","Dropped") pallet:observe(now)
now=100.161 enemy:SetAttribute("IsStunned",true) pallet:observe(now)
now=101.7 pallet:observe(now)
check(pallet.pending==nil and hub.actionOwner==nil,"Pallet lifecycle did not release")
check(pallet.stats.accepted==1 and pallet.stats.stuns==1 and pallet.stats.trades==0,"rc26 nontrade replay changed outcome")
check(near(pallet.stats.latency.drop.mean,.0743) and near(pallet.stats.latency.stun.p95,.161),"Measured receipt latencies wrong")
local dagger=node("Model","ParryingDagger",own)
local parry=Parry.mount(hub) hub.parry=parry
now=110 parry:step(now)
check(parry.tool==dagger,"Dagger not recognized")
parry.pending={at=now,character=own,humanoid=hum,tool=dagger,health=100,lands=0}
parryResult.OnClientEvent:Fire(true,50,false,false,enemy)
check(parry.pending.result==nil,"Other character parry result assigned")
parryResult.OnClientEvent:Fire(true,50,false,true,own)
check(parry.pending.result==nil and parry.nextReady==0,"Cooldown reset fabricated parry success")
parryResult.OnClientEvent:Fire(true,50,false,false,own)
check(parry.pending.result==true and parry.nextReady==160,"Native parry receipt/cooldown not preserved")
parry:finish("test")
local oldLease={kind="parry",untilAt=now+1.4}
local newerLease={kind="parry",untilAt=now+4}
parry.pending={at=now,character=own,humanoid=hum,tool=dagger,health=100,lands=0,owner=oldLease}
hub.actionOwner=newerLease
parry:finish("old-outcome")
check(hub.actionOwner==newerLease,"Old parry outcome cleared a newer parry ownership token")
hub.actionOwner=nil
dagger.Parent=nil now=111 parry:step(now)
dagger.Parent=own now=112 parry:step(now)
check(parry.nextReady==160,"Unequip/re-equip reset known cooldown")
parryResult.OnClientEvent:Fire(false,math.huge,false,false,own)
check(parry.unknown and parry.nextReady==now,"Infinite cooldown did not fail closed")
assist:pulse("Space","skillCheck")
hub.scope:destroy()
check(hub.inputs.held.Space==nil,"Unload left owned skill key held")
check(parry.remoteScope.alive==false,"Parry receipt connection scope leaked")
print("VD_RC27_COMBAT_BEHAVIOR=PASS_"..tostring(count))

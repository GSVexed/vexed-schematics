-- Vexed Walls collector v1.0.0; read-only game capture; no in-game decompilation.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId~=10771328092 then return end
local Core=(function()
local Core={}
function Core.finite(v) return type(v)=="number" and v==v and math.abs(v)<1e15 end
function Core.new(http,clock,output)
    local self={http=http,clock=clock,output=output,rows={},first=1,last=0,sequence=0,acknowledged=0,bytes=0,lastSent=-10,
        maxBytes=2*1024*1024,maxRows=4096,maxPacket=12000,dropped=0,encodeErrors=0,fragmentSerial=0,nextEncode=-1}
    function self:emit(kind,data)
        if self.clock()<self.nextEncode then return nil end
        if self.bytes>=self.maxBytes or self.last-self.first+1>=self.maxRows then self.dropped+=1 return nil end
        local row={n=self.sequence+1,t=math.floor(self.clock()*1000)/1000,kind=kind,data=data}
        local ok,raw=pcall(self.http.JSONEncode,self.http,row)
        if not ok or type(raw)~="string" then self.encodeErrors+=1 self.nextEncode=self.clock()+5 return nil end
        if #raw>self.maxPacket-512 then
            local parts=math.ceil(#raw/3072)
            if #raw>512*1024 or self.bytes+#raw*2>self.maxBytes or self.last-self.first+parts>self.maxRows then
                self.dropped+=1
                return self:emit("oversize_gap",{originalKind=kind,id=type(data)=="table" and data.id or nil,bytes=#raw})
            end
            self.fragmentSerial+=1 local group=self.fragmentSerial local last
            for i=1,parts do
                last=self:emit("fragment",{group=group,part=i,parts=parts,data=Core.base64(raw:sub((i-1)*3072+1,i*3072))})
                if not last then return nil end
            end
            return last
        end
        self.sequence=row.n self.last+=1 self.rows[self.last]={row=row,raw=raw}
        self.bytes+=#raw
        return row.n
    end
    function self:ack(n)
        if not Core.finite(n) or n<self.acknowledged or n>self.sequence then return false end
        self.acknowledged=math.floor(n)
        while self.rows[self.first] and self.rows[self.first].row.n<=self.acknowledged do
            self.bytes-=#self.rows[self.first].raw self.rows[self.first]=nil self.first+=1
        end
        if self.first>self.last then self.rows={} self.first=1 self.last=0 end
        return true
    end
    function self:send(header,force)
        if self.sending or not force and self.clock()-self.lastSent<0.5 then return false end
        self.sending=true self.lastSent=self.clock()
        local fragments,total={},0
        for i=self.first,self.last do
            local item=self.rows[i]
            if not item or #fragments>=48 or total+#item.raw>self.maxPacket-768 then break end
            fragments[#fragments+1]=item.raw total+=#item.raw+1
        end
        header.ack=self.acknowledged header.latest=self.sequence header.backlog=self.last-self.first+1
        header.dropped=self.dropped header.encodeErrors=self.encodeErrors
        local ok=pcall(function()
            local outer=self.http:JSONEncode(header)
            local message=outer:sub(1,-2)..',"rows":['..table.concat(fragments,",")..']}'
            if #message>self.maxPacket then error("Packet bound exceeded") end
            self.output("[VEXED WALLS CAPTURE] "..message)
        end)
        self.sending=false
        if not ok then self.lastSent=self.clock()+5 end
        return ok
    end
    return self
end
local alphabet="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
function Core.base64(raw)
    local out=table.create(math.ceil(#raw/3))
    for i=1,#raw,3 do
        local a,b,c=raw:byte(i,i+2) b=b or 0 c=c or 0
        local n=a*65536+b*256+c
        out[#out+1]=alphabet:sub(math.floor(n/262144)%64+1,math.floor(n/262144)%64+1)
            ..alphabet:sub(math.floor(n/4096)%64+1,math.floor(n/4096)%64+1)
            ..(i+1<=#raw and alphabet:sub(math.floor(n/64)%64+1,math.floor(n/64)%64+1) or "=")
            ..(i+2<=#raw and alphabet:sub(n%64+1,n%64+1) or "=")
    end
    return table.concat(out)
end
return Core

end)()
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId~=10771328092 then return end
local env=type(getgenv)=="function" and getgenv() or _G
local previous=env.VEXED_WALLS_CAPTURE
if type(previous)=="table" and previous.running then return previous end
local VERSION="2.0.0"
local Players=game:GetService("Players")
local World=game:GetService("Workspace")
local Run=game:GetService("RunService")
local Http=game:GetService("HttpService")
local Input=game:GetService("UserInputService")
local tagOk,Tags=pcall(game.GetService,game,"CollectionService")
local player=Players.LocalPlayer
if not player then return end
local function read(o,key) if not o then return nil end local ok,v=pcall(function() return o[key] end) if ok then return v end end
local function is(o,class) local ok,v=pcall(function() return o:IsA(class) end) return ok and v==true end
local function children(o) local ok,v=pcall(function() return o:GetChildren() end) return ok and v or {} end
local function find(o,name) return o and o:FindFirstChild(name) end
local started=os.clock()
env.VEXED_WALLS_SERIAL=(tonumber(env.VEXED_WALLS_SERIAL) or 0)+1
local state={version=VERSION,running=true,collecting=true,session="walls-"..os.time().."-"..string.format("%.0f",started*1e6).."-"..env.VEXED_WALLS_SERIAL,
    status="Waiting for PC saver",coverage={nodes=0,scripts=0,bytecode=0,bytecodeBytes=0,bytecodeFailed=0,oversize=0,removed=0,remoteEvents=0,
        callbackErrors=0,maxCallbackMs=0,unsupported={},redacted=0,truncated=0},connections={},lastAck=-1,focused=true,phase="starting"}
env.VEXED_WALLS_CAPTURE=state
local ledger=Core.new(Http,os.clock,env.print or print)
state.ledger=ledger
local function emit(kind,data) return ledger:emit(kind,data) end
local aliases,names,ids,serial={}, {},setmetatable({}, {__mode="k"}),0
local function objectId(o) if not o then return nil end if not ids[o] then serial+=1 ids[o]=serial end return ids[o] end
local function alias(p)
    if not aliases[p] then aliases[p]="P"..tostring(#names+1) names[#names+1]={name=p.Name,display=read(p,"DisplayName"),alias=aliases[p],userId=read(p,"UserId")} end
    return aliases[p]
end
for _,p in ipairs(Players:GetPlayers()) do alias(p) end
local function redact(text)
    text=tostring(text)
    for _,row in ipairs(names) do
        for _,name in ipairs({row.name,row.display}) do
            if type(name)=="string" and #name>=3 then text=text:gsub(name:gsub("([^%w])","%%%1"),row.alias) end
        end
    end
    return text
end
local function secret(name)
    name=tostring(name):lower()
    return name=="token" or name=="authorization" or name=="cookie" or name:find("csrf",1,true)
        or name:find("password",1,true) or name:find("script_key",1,true) or name:find("apikey",1,true) or name:find("api_key",1,true)
        or name:find("access_token",1,true) or name:find("authtoken",1,true) or name:find("licensekey",1,true) or name:find("credential",1,true)
end
local function limited(text,bytes)
    if #text<=bytes then return text end
    local ok,boundary=pcall(utf8.offset,text,0,bytes+1)
    return text:sub(1,ok and boundary and boundary-1 or bytes)
end
local function scalar(v,depth,seen)
    local t=typeof(v)
    if v==nil then return nil elseif t=="boolean" then return v elseif t=="number" then return Core.finite(v) and v or nil
    elseif t=="string" then if #v>512 then state.coverage.truncated+=1 end return redact(limited(v,512))
    elseif t=="Instance" then return {ref=objectId(v),class=v.ClassName}
    elseif t=="EnumItem" then return tostring(v)
    elseif t=="Vector3" then return {v.X,v.Y,v.Z}
    elseif t=="Vector2" then return {v.X,v.Y}
    elseif t=="Color3" then return {v.R,v.G,v.B}
    elseif t=="CFrame" then return {v:GetComponents()}
    elseif t=="UDim2" then return {v.X.Scale,v.X.Offset,v.Y.Scale,v.Y.Offset}
    elseif t=="UDim" then return {v.Scale,v.Offset}
    elseif t=="BrickColor" then return {name=v.Name,number=v.Number}
    elseif t=="PhysicalProperties" then return {density=v.Density,friction=v.Friction,elasticity=v.Elasticity,frictionWeight=v.FrictionWeight,elasticityWeight=v.ElasticityWeight}
    elseif t=="Rect" then return {v.Min.X,v.Min.Y,v.Max.X,v.Max.Y}
    elseif t=="table" then
        depth=depth or 0 seen=seen or {}
        if depth>=3 or seen[v] then return "<table-limit>" end seen[v]=true
        seen.__count=(seen.__count or 0)+1
        if seen.__count>256 then state.coverage.truncated+=1 return "<table-budget>" end
        local out,n={},0
        for key,value in pairs(v) do
            if n>=32 then state.coverage.truncated+=1 break end
            if (type(key)=="string" or type(key)=="number") and not secret(key) then out[tostring(key):sub(1,80)]=scalar(value,depth+1,seen) n+=1 end
        end
        seen[v]=nil return out
    end
    return {type=t}
end
local function attributes(o)
    local ok,data=pcall(function() return o:GetAttributes() end)
    if not ok then return {} end
    local out,n={},0
    for key,value in pairs(data) do
        if n>=32 then state.coverage.truncated+=1 break end
        if secret(key) then state.coverage.redacted+=1 else
            if key:lower():find("userid",1,true) then
                for _,row in ipairs(names) do if row.userId==value then value=row.alias break end end
            end
            out[redact(key):sub(1,80)]=scalar(value) n+=1
        end
    end
    return out
end
local function connect(signal,name,fn)
    if not signal then return end
    local c=signal:Connect(function(...)
        if not state.running then return end
        local before=os.clock() local ok=pcall(fn,...)
        state.coverage.maxCallbackMs=math.max(state.coverage.maxCallbackMs,(os.clock()-before)*1000)
        if not ok then state.coverage.callbackErrors+=1 end
    end)
    state.connections[#state.connections+1]=c return c
end
local function excluded(o)
    local name=tostring(read(o,"Name") or ""):lower()
    return name:find("chat",1,true) or name:find("vexed",1,true) or secret(name) or is(o,"TextBox")
end
local propertySets={
    {"BasePart",{"CFrame","Size","Anchored","CanCollide","CanTouch","CanQuery","CollisionGroup","Massless","RootPriority","CustomPhysicalProperties","CurrentPhysicalProperties","Material","Shape","MeshId","TextureID","AssemblyRootPart"}},
    {"Model",{"PrimaryPart","ModelStreamingMode"}},
    {"VehicleSeat",{"MaxSpeed","Torque","TurnSpeed","Disabled","HeadsUpDisplay","AreHingesDetected","Occupant"}},
    {"Seat",{"Disabled","Occupant"}},
    {"Humanoid",{"Health","MaxHealth","Sit","SeatPart","WalkSpeed","JumpPower","HipHeight","MoveDirection"}},
    {"JointInstance",{"Part0","Part1","C0","C1","Enabled"}},
    {"Constraint",{"Enabled","Attachment0","Attachment1","ActuatorType","MotorMaxTorque","MotorMaxAcceleration","AngularVelocity","AngularSpeed","ServoMaxTorque","TargetAngle","LimitsEnabled","LowerAngle","UpperAngle","Stiffness","Damping","FreeLength","MinLength","MaxLength","MaxForce","MaxVelocity","VectorVelocity","VelocityConstraintMode","RelativeTo","Force","Torque","Responsiveness"}},
    {"BodyMover",{"MaxForce","MaxTorque","P","D","Velocity","AngularVelocity","Position","CFrame"}},
    {"Attachment",{"CFrame","Axis","SecondaryAxis"}},
    {"ValueBase",{"Value"}},
    {"GuiObject",{"Position","Size","AbsolutePosition","AbsoluteSize","AnchorPoint","Rotation","Visible","BackgroundColor3","BackgroundTransparency","Image","ImageColor3","ImageTransparency","ScaleType","Text","TextColor3","TextSize","TextScaled","ZIndex","CanvasPosition","CanvasSize","CurrentCamera"}},
    {"LayerCollector",{"Enabled","DisplayOrder","IgnoreGuiInset"}},
    {"Camera",{"CFrame","Focus","FieldOfView","ViewportSize","CameraType","CameraSubject"}},
    {"LuaSourceContainer",{"Enabled","Disabled","RunContext"}},
    {"Sound",{"SoundId","PlaybackSpeed","Volume","Looped","TimePosition","PlaybackLoudness"}},
    {"Tool",{"Enabled","CanBeDropped","RequiresHandle","Grip"}},
    {"Animation",{"AnimationId"}},
    {"ProximityPrompt",{"ActionText","ObjectText","HoldDuration","MaxActivationDistance","Enabled","KeyboardKeyCode"}},
    {"Beam",{"Enabled","Width0","Width1","Texture","TextureSpeed","FaceCamera"}},
    {"ParticleEmitter",{"Enabled","Rate","Lifetime","Speed","Texture"}},
    {"Highlight",{"Enabled","DepthMode","FillTransparency","OutlineTransparency","Adornee"}},
    {"Team",{"TeamColor","AutoAssignable"}},
}
local roots,rootSet,visited,stack={}, {},setmetatable({}, {__mode="k"}),{}
local scripts,scriptCursor,uiNodes,remoteCount={},1,{},0
local fastUi=setmetatable({}, {__mode="k"})
local watched=setmetatable({}, {__mode="k"})
local hookedTools=setmetatable({}, {__mode="k"})
local observedSeats=setmetatable({}, {__mode="k"})
local uiCursor,lastUiValues=nil,setmetatable({}, {__mode="k"})
local pending,queued,pendingFirst,pendingLast={},setmetatable({}, {__mode="k"}),1,0
local function enqueue(o)
    if o and not visited[o] and not queued[o] then
        if pendingLast-pendingFirst>=65536 then state.coverage.discoveryBackpressure=true return end
        pendingLast+=1 pending[pendingLast]=o queued[o]=true state.coverage.baselineComplete=false
    end
end
local function inRoots(o)
    local cursor=o
    for _=1,128 do if not cursor or excluded(cursor) then return false end if rootSet[cursor] then return true end cursor=cursor.Parent end
    return false
end
local function inspect(o)
    if ledger.bytes>1024*1024 then return false end
    local props={}
    for _,set in ipairs(propertySets) do if is(o,set[1]) then
        for _,key in ipairs(set[2]) do local v=read(o,key) if v~=nil then props[key]=scalar(v) end end
    end end
    local tagList
    if tagOk then local ok,v=pcall(Tags.GetTags,Tags,o) if ok then tagList=v end end
    local row={id=objectId(o),parent=objectId(o.Parent),name=limited(redact(o.Name),100),class=o.ClassName,attributes=attributes(o),properties=props,tags=tagList}
    if not emit("instance",row) then return false end
    visited[o]=true state.coverage.nodes+=1
    if is(o,"ModuleScript") or is(o,"LocalScript") or is(o,"Script") and tostring(read(o,"RunContext")):find("Client",1,true) then
        scripts[#scripts+1]={object=o,id=objectId(o)} state.coverage.scripts+=1
    end
    if is(o,"VehicleSeat") then observedSeats[o]=true end
    local lower=tostring(o.Name):lower()
    if is(o,"Tool") or lower:find("arrow",1,true) or lower:find("projectile",1,true)
        or lower:find("bow",1,true) or lower:find("wall",1,true) or lower:find("hitbox",1,true)
        or lower:find("weapon",1,true) or lower:find("damage",1,true) or lower:find("target",1,true)
        or lower:find("crate",1,true) or lower:find("loot",1,true) then watched[o]=true end
    if is(o,"GuiObject") then
        uiNodes[o]=true
        local a=o
        for _=1,8 do
            if not a then break end local name=a.Name:lower()
            if name:find("ammo",1,true) or name:find("arrow",1,true) or name:find("bow",1,true)
                or name:find("cross",1,true) or name:find("health",1,true) or name:find("round",1,true)
                or name:find("timer",1,true) or name:find("wall",1,true) or name:find("kill",1,true)
                or name:find("score",1,true) or name:find("cooldown",1,true) then fastUi[o]=true break end
            a=a.Parent
        end
    end
    if is(o,"RemoteEvent") or is(o,"UnreliableRemoteEvent") then
        if remoteCount<512 then
            remoteCount+=1
            connect(read(o,"OnClientEvent"),"remote",function(...)
                if state.collecting then emit("received_remote",{remote=objectId(o),arguments=scalar({...})}) state.coverage.remoteEvents+=1 end
            end)
        else state.coverage.remoteLimit=true end
    end
    return true
end
local function addRoot(root)
    if not root or rootSet[root] then return end
    rootSet[root]=true roots[#roots+1]=root enqueue(root)
    connect(root.DescendantAdded,"added",function(o) if state.collecting then enqueue(o) end end)
    connect(root.DescendantRemoving,"removed",function(o)
        if ids[o] and state.collecting then emit("removed",{id=ids[o]}) state.coverage.removed+=1 end
        visited[o]=nil queued[o]=nil uiNodes[o]=nil fastUi[o]=nil observedSeats[o]=nil watched[o]=nil hookedTools[o]=nil
        if uiCursor==o then uiCursor=nil end
    end)
end
for _,service in ipairs({"ReplicatedStorage","ReplicatedFirst","StarterPlayer","StarterGui","StarterPack","Teams","Lighting","SoundService"}) do
    local ok,root=pcall(game.GetService,game,service) if ok then addRoot(root) end
end
for _,name in ipairs({"PlayerScripts","PlayerGui","Backpack"}) do addRoot(find(player,name)) end
addRoot(World)
local function toolSnapshot(tool)
    return {id=objectId(tool),name=redact(tool.Name),attributes=attributes(tool),parent=objectId(tool.Parent)}
end
local function hookTool(tool)
    if not tool or hookedTools[tool] or not is(tool,"Tool") then return end
    hookedTools[tool]=true watched[tool]=true
    connect(read(tool,"Activated"),"tool_activated",function()
        if state.collecting then
            local camera=World.CurrentCamera
            emit("tool_activated",{tool=toolSnapshot(tool),camera=camera and scalar(read(camera,"CFrame")) or nil})
        end
    end)
    connect(read(tool,"Deactivated"),"tool_deactivated",function() if state.collecting then emit("tool_deactivated",toolSnapshot(tool)) end end)
    connect(read(tool,"Equipped"),"tool_equipped",function() if state.collecting then emit("tool_equipped",toolSnapshot(tool)) end end)
    connect(read(tool,"Unequipped"),"tool_unequipped",function() if state.collecting then emit("tool_unequipped",toolSnapshot(tool)) end end)
end
local function hookLocalTools(root)
    if not root then return end
    for _,o in ipairs(children(root)) do hookTool(o) end
    connect(root.ChildAdded,"local_tool_added",function(o) hookTool(o) end)
end
hookLocalTools(find(player,"Backpack"))
hookLocalTools(player.Character)
connect(player.CharacterAdded,"character",function(character)
    addRoot(character)
    hookLocalTools(character)
    emit("character_spawn",{id=objectId(character),attributes=attributes(character)})
end)
connect(player.ChildAdded,"local_root",function(o)
    if o.Name=="PlayerScripts" or o.Name=="PlayerGui" or o.Name=="Backpack" then
        addRoot(o)
        if o.Name=="Backpack" then hookLocalTools(o) end
    end
end)
connect(Players.PlayerAdded,"player_added",function(p) alias(p) end)
local function scan()
    local before=os.clock() local work=0
    while work<48 and (work==0 or os.clock()-before<0.0005) and ledger.bytes<1024*1024 do
        local frame=stack[#stack]
        if not frame then
            local object=pending[pendingFirst]
            if not object then break end queued[object]=nil frame={object=object} stack[1]=frame
            pending[pendingFirst]=nil pendingFirst+=1
        end
        work+=1 local o=frame.object
        if not frame.children then
            if visited[o] or excluded(o) or not inRoots(o) then table.remove(stack) continue end
            if not inspect(o) then break end
            frame.children=children(o) frame.cursor=1
        else
            local child=frame.children[frame.cursor]
            if not child then table.remove(stack) continue end
            frame.cursor+=1 stack[#stack+1]={object=child}
        end
    end
    if pendingFirst>pendingLast then pending={} pendingFirst=1 pendingLast=0 end
    state.coverage.lastScanWork=work state.coverage.baselineComplete=pendingFirst>pendingLast and #stack==0 and not state.coverage.discoveryBackpressure
end
local function vector(v) return v and {v.X,v.Y,v.Z} or nil end
local seat,vehicle,root,lastSample,previousVelocity,previousPosition,previousTime,lastInput=nil,nil,nil,nil,nil,nil,nil,started
local activeWheelNodes={}
local function occupancy()
    local character=player.Character local hum=character and character:FindFirstChildOfClass("Humanoid")
    local current=read(hum,"SeatPart")
    if current~=seat then
        seat=current root=read(seat,"AssemblyRootPart") or seat vehicle=nil activeWheelNodes={}
        local ancestor=seat
        for _=1,8 do
            if not ancestor or ancestor==World then break end
            if is(ancestor,"Model") then
                vehicle=vehicle or ancestor
                if find(ancestor,"Wheels") or find(ancestor,"Chassis") or find(ancestor,"A-Chassis Tune") then vehicle=ancestor break end
            end
            ancestor=ancestor.Parent
        end
        emit("vehicle_changed",{seat=objectId(seat),vehicle=objectId(vehicle),root=objectId(root),seatClass=seat and seat.ClassName or "none"})
        if root then
            local ok,owner=pcall(function() return root:GetNetworkOwner() end)
            emit("network_ownership",{supported=ok,owner=ok and (owner and alias(owner) or "server") or "unavailable",proofOfServerAcceptance=false})
        end
        if vehicle then
            local wheels=find(vehicle,"Wheels")
            if wheels then for _,wheel in ipairs(children(wheels)) do
                local part=is(wheel,"BasePart") and wheel or read(wheel,"PrimaryPart") or wheel:FindFirstChildWhichIsA("BasePart")
                if part and #activeWheelNodes<12 then activeWheelNodes[#activeWheelNodes+1]=part end
            end end
        end
        previousVelocity,previousPosition,previousTime=nil,nil,nil
    end
end
local function dynamics(now)
    occupancy()
    if not root then return end
    local velocity,angular,position,cf=read(root,"AssemblyLinearVelocity"),read(root,"AssemblyAngularVelocity"),read(root,"Position"),read(seat,"CFrame")
    if not velocity or not position then return end
    local speed=velocity.Magnitude
    local dt=previousTime and now-previousTime or nil
    local acceleration=dt and dt>0 and dt<1 and previousVelocity and (velocity-previousVelocity)/dt or nil
    local correction
    if dt and dt>0 and dt<1 and previousPosition and previousVelocity then
        correction=(position-(previousPosition+previousVelocity*dt)).Magnitude
        if correction>math.max(12,speed*dt*2) then emit("discontinuity_candidate",{errorStuds=correction,dt=dt,notProofOfServerCorrection=true}) end
    end
    local localVelocity
    if cf then local ok,v=pcall(function() return cf:VectorToObjectSpace(velocity) end) if ok then localVelocity=v end end
    emit("vehicle_sample",{seat=objectId(seat),vehicle=objectId(vehicle),root=objectId(root),position=vector(position),cframe=scalar(cf),
        velocity=vector(velocity),localVelocity=vector(localVelocity),angularVelocity=vector(angular),acceleration=vector(acceleration),speedStuds=speed,
        throttle=read(seat,"ThrottleFloat"),steer=read(seat,"SteerFloat"),mass=read(root,"AssemblyMass"),focused=state.focused})
    lastSample={speed=speed,at=now}
    previousVelocity,previousPosition,previousTime=velocity,position,now
end
local function contacts()
    if not root then return end
    local parameters=RaycastParams.new() parameters.FilterType=Enum.RaycastFilterType.Exclude parameters.FilterDescendantsInstances={vehicle or root,player.Character}
    local list={root}
    for _,wheel in ipairs(activeWheelNodes) do list[#list+1]=wheel end
    for _,part in ipairs(list) do
        local pos,size=read(part,"Position"),read(part,"Size")
        if pos and size then
            local distance=math.max(6,size.Y+4)
            local hit=World:Raycast(pos,Vector3.new(0,-distance,0),parameters)
            if hit then emit("contact",{part=objectId(part),hit=objectId(hit.Instance),material=tostring(hit.Material),normal=vector(hit.Normal),distance=hit.Distance,size=vector(size)}) end
        end
    end
end
local function roster()
    local list={}
    for _,p in ipairs(Players:GetPlayers()) do
        local character=p.Character local hum=character and character:FindFirstChildOfClass("Humanoid")
        local body=find(character,"HumanoidRootPart") local otherSeat=read(hum,"SeatPart")
        local roles={}
        for key,value in pairs(attributes(p)) do if key:lower():find("wanted") or key:lower():find("criminal") or key:lower():find("police") or key:lower():find("role") or key:lower():find("team") then roles[key]=value end end
        for _,folder in ipairs({p,find(p,"leaderstats")}) do if folder then for _,value in ipairs(children(folder)) do
            local name=value.Name:lower()
            if name:find("wanted") or name:find("criminal") or name:find("bounty") then roles[value.Name]=scalar(read(value,"Value")) end
        end end end
        list[#list+1]={id=objectId(p),player=alias(p),team=read(read(p,"Team"),"Name"),teamColor=scalar(read(p,"TeamColor")),neutral=read(p,"Neutral"),
            character=objectId(character),seat=objectId(otherSeat),occupancyKnown=otherSeat~=nil,position=body and vector(read(body,"Position")),roles=roles}
        if #list>=128 then state.coverage.playerLimit=true break end
    end
    emit("players",list)
    local vehicles={}
    for other in pairs(observedSeats) do
        if other.Parent then
            local assembly=read(other,"AssemblyRootPart") or other
            vehicles[#vehicles+1]={seat=objectId(other),parent=objectId(other.Parent),root=objectId(assembly),occupant=objectId(read(other,"Occupant")),
                position=vector(read(assembly,"Position")),velocity=vector(read(assembly,"AssemblyLinearVelocity")),steer=read(other,"SteerFloat"),throttle=read(other,"ThrottleFloat")}
            if #vehicles>=128 then state.coverage.vehicleSampleLimit=true break end
        end
    end
    emit("vehicle_roster",vehicles)
end
local function uiChanges()
    local function sample(node)
        if not node.Parent then return end
        local camera=read(node,"CurrentCamera")
        local values={visible=read(node,"Visible"),text=scalar(read(node,"Text")),position=scalar(read(node,"Position")),rotation=read(node,"Rotation"),
            colour=scalar(read(node,"ImageColor3") or read(node,"TextColor3")),camera=camera and scalar(read(camera,"CFrame"))}
        local raw=Http:JSONEncode(values)
        if lastUiValues[node]~=raw then lastUiValues[node]=raw emit("ui_changed",{id=objectId(node),values=values}) end
    end
    local prioritized=0
    for node in pairs(fastUi) do
        sample(node) prioritized+=1
        if prioritized>=64 then state.coverage.fastUiLimit=true break end
    end
    local work=0
    for _=1,32 do
        local node=next(uiNodes,uiCursor)
        if not node then uiCursor=nil break end uiCursor=node work+=1
        sample(node)
    end
end
local function wallsSample()
    local character=player.Character
    local hum=character and character:FindFirstChildOfClass("Humanoid")
    local root=character and find(character,"HumanoidRootPart")
    local tool
    if character then for _,o in ipairs(children(character)) do if is(o,"Tool") then tool=o break end end end
    local camera=World.CurrentCamera
    local tracks={}
    local animator=hum and find(hum,"Animator")
    if animator then
        local ok,list=pcall(function() return animator:GetPlayingAnimationTracks() end)
        if ok then for i,track in ipairs(list) do
            if i>8 then break end
            local animation=read(track,"Animation")
            tracks[#tracks+1]={name=redact(read(track,"Name") or ""),id=animation and read(animation,"AnimationId") or nil,
                speed=read(track,"Speed"),weight=read(track,"WeightCurrent"),time=read(track,"TimePosition")}
        end end
    end
    emit("local_combat",{character=objectId(character),health=read(hum,"Health"),maxHealth=read(hum,"MaxHealth"),
        walkSpeed=read(hum,"WalkSpeed"),jumpPower=read(hum,"JumpPower"),move=scalar(read(hum,"MoveDirection")),
        position=scalar(read(root,"Position")),velocity=scalar(read(root,"AssemblyLinearVelocity")),
        tool=tool and toolSnapshot(tool) or nil,camera=camera and scalar(read(camera,"CFrame")) or nil,
        fov=camera and read(camera,"FieldOfView") or nil,animations=tracks})
end
local function watchedSample()
    local out,n={},0
    for object in pairs(watched) do
        if object.Parent then
            local part=is(object,"BasePart") and object or read(object,"PrimaryPart") or object:FindFirstChildWhichIsA("BasePart")
            out[#out+1]={id=objectId(object),name=redact(object.Name),class=object.ClassName,parent=objectId(object.Parent),
                position=part and scalar(read(part,"Position")) or nil,velocity=part and scalar(read(part,"AssemblyLinearVelocity")) or nil,
                attributes=attributes(object)}
            n+=1 if n>=128 then state.coverage.watchedLimit=true break end
        end
    end
    emit("watched_objects",out)
end
local bytecode=env.getscriptbytecode or getscriptbytecode
local nativePending,binary,nextBytecode=nil,nil,started+8
local function quiet(now)
    return state.focused and not Input:GetFocusedTextBox() and now-lastInput>=6
end
local function bytecodes(now)
    if type(bytecode)~="function" or not state.collecting or now<nextBytecode or not quiet(now) or ledger.bytes>256*1024 then return end
    if binary then
        local chunk=binary.raw:sub(binary.offset,binary.offset+3071)
        local n=emit("bytecode_chunk",{id=binary.id,part=binary.part,parts=binary.parts,bytes=#binary.raw,data=Core.base64(chunk)})
        if not n then return end
        binary.offset+=#chunk binary.part+=1
        if binary.offset>#binary.raw then
            state.coverage.bytecode+=1 state.coverage.bytecodeBytes+=#binary.raw
            emit("bytecode_complete",{id=binary.id,bytes=#binary.raw,parts=binary.parts}) binary=nil nextBytecode=now+0.5
        end
        return
    end
    if not nativePending then
        local entry=scripts[scriptCursor]
        if not entry then return end
        local n=emit("bytecode_begin",{id=entry.id,source="client-visible game script",name=redact(entry.object.Name)})
        if n then scriptCursor+=1 nativePending={entry=entry,receipt=n} end
        return
    end
    -- Persist the pre-call marker on the PC before entering the native bytecode API.
    if ledger.acknowledged<nativePending.receipt then return end
    local entry=nativePending.entry nativePending=nil
    state.phase="reading_bytecode" state.activeScript=entry.id
    local before=os.clock() local ok,raw=pcall(bytecode,entry.object)
    state.activeScript=nil state.phase="recording" nextBytecode=os.clock()+(os.clock()-before>0.05 and 10 or 0.5)
    if ok and type(raw)=="buffer" and buffer then raw=buffer.tostring(raw) end
    if not ok or type(raw)~="string" or #raw==0 then state.coverage.bytecodeFailed+=1 emit("bytecode_failed",{id=entry.id,reason="native API returned no readable bytecode"}) return end
    if #raw>16*1024*1024 then state.coverage.oversize+=1 emit("bytecode_failed",{id=entry.id,reason="module exceeded 16 MiB",bytes=#raw}) return end
    binary={id=entry.id,raw=raw,offset=1,part=1,parts=math.max(1,math.ceil(#raw/3072))}
end
local frameCount,frameSeconds,worstFrame,lastFrame=0,0,0,nil
local holdUntil=0
connect(Run.RenderStepped,"frame",function(dt)
    local now=os.clock() local gap=lastFrame and now-lastFrame or dt lastFrame=now
    dt=math.max(dt,gap) frameCount+=1 frameSeconds+=dt worstFrame=math.max(worstFrame,dt)
    if dt>0.1 then holdUntil=now+3 end
end)
connect(Input.WindowFocusReleased,"blur",function() state.focused=false end)
connect(Input.WindowFocused,"focus",function() state.focused=true end)
connect(Input.InputBegan,"input",function(input)
    if Input:GetFocusedTextBox() then return end
    lastInput=os.clock()
    local key=tostring(read(input,"KeyCode"))
    local inputType=tostring(read(input,"UserInputType"))
    if key:match("%.([WASD])$") or key:match("%.(Space)$") or key:match("%.(LeftShift)$") or key:match("%.(LeftControl)$")
        or inputType:find("MouseButton1",1,true) or inputType:find("MouseButton2",1,true) then
        emit("gameplay_input",{key=key,inputType=inputType})
    end
end)
local lastDynamics,lastContacts,lastRoster,lastUi,lastWalls,lastWatched,lastReport=-10,-10,-10,-10,-10,-10,started
local pumping=false
local function header()
    return {schema="VEXED_WALLS_CAPTURE_V1",universe=game.GameId,place=game.PlaceId,version=VERSION,session=state.session,
        clock=os.clock(),at=os.time(),phase=state.phase,collecting=state.collecting,coverage=state.coverage}
end
function state.Acknowledge(session,sequence,saved)
    if session~=state.session or not state.running then return false end
    if saved==true and ledger:ack(sequence) then
        state.lastAck=os.clock() state.status="Autosaved on PC"
        if not state.confirmed then state.confirmed=true print("[VEXED WALLS] Autosaved on PC. Recording; raw client bytecode exports only while you are idle.") end
        return true
    end
    state.status="PC save unavailable · capture paused by backpressure" return false
end
function state.Stop(reason)
    if not state.collecting then return end state.collecting=false state.phase="draining"
    if type(reason)~="string" then reason="manual" end
    emit("footer",{reason=reason or "manual",coverage=state.coverage,scriptQueue=#scripts-scriptCursor+1})
    ledger:send(header(),true)
end
connect(player.OnTeleport,"teleport",function() state.Stop("teleport") end)
connect(Run.Heartbeat,"pump",function()
    if pumping then return end pumping=true
    local ok=pcall(function()
        local now=os.clock()
        if state.collecting then
            if now-lastDynamics>=0.1 then lastDynamics=now dynamics(now) end
            if now-lastContacts>=0.5 and now>=holdUntil then lastContacts=now contacts() end
            if now-lastRoster>=1 then lastRoster=now roster() end
            if now-lastUi>=0.5 and now>=holdUntil then lastUi=now uiChanges() end
            if now-lastWalls>=0.2 then lastWalls=now wallsSample() end
            if now-lastWatched>=0.5 and now>=holdUntil then lastWatched=now watchedSample() end
            if now>=holdUntil and (frameCount<20 or frameSeconds<=0 or frameCount/frameSeconds>=35) then scan() bytecodes(now) end
            if now-lastReport>=5 then
                emit("performance",{fps=frameCount/math.max(frameSeconds,0.001),worstMs=worstFrame*1000,coverage=state.coverage,
                    pendingRoots=pendingLast-pendingFirst+1,pendingDepth=#stack,scriptQueue=#scripts-scriptCursor+1+(nativePending and 1 or 0),activeScript=state.activeScript})
                lastReport=now frameCount,frameSeconds,worstFrame=0,0,0
            end
        end
        if now-state.lastAck>15 then state.status="Waiting for PC saver · bounded memory buffer" end
        ledger:send(header(),false)
        if not state.collecting and ledger.acknowledged>=ledger.sequence then
            state.running=false state.phase="stopped"
            for _,c in ipairs(state.connections) do c:Disconnect() end state.connections={}
        end
    end)
    pumping=false if not ok then state.coverage.callbackErrors+=1 end
end)
emit("header",{schema="WALLS_CLIENT_CAPTURE_V2",universe=game.GameId,place=game.PlaceId,placeVersion=game.PlaceVersion,version=VERSION,
    rootPlace=124550432477389,streaming=read(World,"StreamingEnabled"),bytecodeAvailable=type(bytecode)=="function",
    inGameDecompilation=false,gameplayWrites=false,remoteCalls=false,executorFileAccess=false,
    scope="client-visible game instances and scripts; raw client bytecode for offline analysis; tools/combat; streamed walls/projectiles; HUD; teams; passive received remotes",
    inaccessible={"private server code","unstreamed world","executor environment/credentials","chat and text entry","unreadable bytecode"},collectorUI=true})
state.phase="recording" ledger:send(header(),true)
-- Movable/closable collector-owned status panel; closing it does not stop capture.
local function makePanel()
    local pg=find(player,"PlayerGui") if not pg then return end
    local old=pg:FindFirstChild("VexedWallsCollectorPanel") if old then old:Destroy() end
    local gui=Instance.new("ScreenGui") gui.Name="VexedWallsCollectorPanel" gui.ResetOnSpawn=false gui.IgnoreGuiInset=false gui.Parent=pg
    local frame=Instance.new("Frame") frame.Name="Panel" frame.Size=UDim2.fromOffset(290,72) frame.Position=UDim2.new(1,-310,0,18)
    frame.BackgroundColor3=Color3.fromRGB(18,22,26) frame.BackgroundTransparency=0.08 frame.BorderSizePixel=0 frame.Active=true frame.Draggable=true frame.Parent=gui
    local corner=Instance.new("UICorner") corner.CornerRadius=UDim.new(0,9) corner.Parent=frame
    local title=Instance.new("TextLabel") title.BackgroundTransparency=1 title.Position=UDim2.fromOffset(10,7) title.Size=UDim2.fromOffset(235,20)
    title.Font=Enum.Font.GothamBold title.TextSize=12 title.TextXAlignment=Enum.TextXAlignment.Left title.TextColor3=Color3.fromRGB(232,239,236)
    title.Text="WALLS COLLECTOR · THOROUGH" title.Parent=frame
    local close=Instance.new("TextButton") close.BackgroundTransparency=1 close.Position=UDim2.fromOffset(254,4) close.Size=UDim2.fromOffset(30,28)
    close.Font=Enum.Font.GothamBold close.TextSize=16 close.Text="×" close.TextColor3=Color3.fromRGB(188,198,196) close.Parent=frame
    local detail=Instance.new("TextLabel") detail.BackgroundTransparency=1 detail.Position=UDim2.fromOffset(10,31) detail.Size=UDim2.fromOffset(270,32)
    detail.Font=Enum.Font.Gotham detail.TextSize=10 detail.TextWrapped=true detail.TextXAlignment=Enum.TextXAlignment.Left detail.TextYAlignment=Enum.TextYAlignment.Top
    detail.TextColor3=Color3.fromRGB(155,174,171) detail.Parent=frame
    connect(close.Activated,"panel_close",function() frame.Visible=false end)
    connect(Input.InputBegan,"panel_toggle",function(input,processed)
        if not processed and read(input,"KeyCode")==Enum.KeyCode.F7 then frame.Visible=not frame.Visible end
    end)
    task.spawn(function()
        while state.running and gui.Parent do
            detail.Text=tostring(state.status).."  |  nodes "..tostring(state.coverage.nodes).."  |  scripts "..tostring(state.coverage.scripts).."  |  bytecode "..tostring(state.coverage.bytecode).."\nF7 show/hide · drag anywhere · closing only hides this panel"
            task.wait(1)
        end
    end)
end
makePanel()
print("[VEXED WALLS] Thorough collector v"..VERSION.." started. Waiting for the PC save receipt.")
return state

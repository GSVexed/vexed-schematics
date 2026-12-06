-- Vexed Ink v4 feature package; compiled only on user activation.
if game.GameId~=7008097940 then return end
local U=(function()
local U={}
function U.get(object,key)
    if not object then return nil end
    local ok,value=pcall(function() return object[key] end)
    if ok then return value end
    return nil
end
function U.find(object,name,recursive)
    return object and object:FindFirstChild(name,recursive==true) or nil
end
function U.path(object,...)
    for _,name in ipairs({...}) do object=U.find(object,name) if not object then return nil end end
    return object
end
function U.visible(object,root)
    if not object or not object.Parent then return false end
    local node=object
    while node and node~=root do
        if node:IsA("GuiObject") and not node.Visible then return false end
        if node:IsA("LayerCollector") and not node.Enabled then return false end
        if node:IsA("CanvasGroup") and node.GroupTransparency>=0.99 then return false end
        node=node.Parent
    end
    return node==root
end
function U.weak() return setmetatable({}, {__mode="k"}) end
function U.finite(v) return type(v)=="number" and v==v and v>-math.huge and v<math.huge end
function U.children(root) return root and root:GetChildren() or {} end
function U.descendants(root,limit)
    local out,queue,cursor={},{root},1
    while queue[cursor] and #out<(limit or 4096) do
        local object=queue[cursor] cursor+=1
        for _,child in ipairs(object:GetChildren()) do
            out[#out+1]=child queue[#queue+1]=child
            if #out>=(limit or 4096) then break end
        end
    end
    return out
end
function U.part(object)
    if not object then return nil end
    if object:IsA("BasePart") then return object end
    return U.get(object,"PrimaryPart") or object:FindFirstChildWhichIsA("BasePart",true)
end
function U.number(text)
    if type(text)=="number" then return text end
    return type(text)=="string" and tonumber(text:match("%-?%d+%.?%d*")) or nil
end
function U.guiX(object)
    local pos,size=U.get(object,"AbsolutePosition"),U.get(object,"AbsoluteSize")
    return pos and size and pos.X+size.X/2 or nil
end
function U.key(text)
    if type(text)~="string" then return nil end
    local clean=text:gsub("<.->",""):upper()
    local token=clean:match("^%s*([A-Z0-9]+)%s*$") or clean:match("^%s*PRESS%s+%[?([A-Z0-9]+)%]?%s*!?%s*$") or clean:match("^%s*%[([A-Z0-9]+)%]%s*$")
    local alias=({["1"]="One",["2"]="Two",["3"]="Three",["4"]="Four",SPACE="Space",SPACEBAR="Space",
        BUTTONX="ButtonX",BUTTONY="ButtonY",BUTTONB="ButtonB",BUTTONA="ButtonA"})[token]
    if alias then return alias end
    return ({Q=true,E=true,R=true,F=true,G=true,A=true,D=true,W=true,S=true,X=true,Y=true,B=true})[token] and token or nil
end
function U.set(object,key,value)
    if object[key]~=value then object[key]=value return true end
    return false
end
return U

end)()
local Logic=(function()
local Logic={}
local healthColours={Color3.fromRGB(164,215,166),Color3.fromRGB(237,195,111),Color3.fromRGB(232,125,119)}
function Logic.angleError(angle,goal) return (angle-goal+180)%360-180 end
function Logic.angleHit(angle,goal,margin)
    return U.finite(angle) and U.finite(goal) and math.abs(Logic.angleError(angle,goal))<=margin
end
function Logic.inWindow(ratio,lower,upper)
    if not U.finite(ratio) or not U.finite(lower) or not U.finite(upper) or lower>=upper then return false end
    return ratio>=lower+(upper-lower)*0.12 and ratio<upper-(upper-lower)*0.04
end
function Logic.ringDuration(samples,started)
    if #samples<2 then return nil end
    local first,last=samples[1],samples[#samples]
    local dt=last.t-first.t
    if dt<0.008 or first.size<=last.size or last.size<0 then return nil end
    local slope=(last.size-first.size)/dt
    local duration=(last.t-started)-last.size/slope
    if not U.finite(duration) or duration<0.15 or duration>120 then return nil end
    local tolerance=math.max(first.size*0.012,0.00001)
    for _,sample in ipairs(samples) do
        if math.abs(sample.size-(first.size+slope*(sample.t-first.t)))>tolerance then return nil end
    end
    return duration
end
function Logic.roomScore(room,required,timeLeft,speed)
    if not room or not U.finite(required) or required<1 or not room.distance then return nil end
    if room.blocked then return nil end
    local eta=room.distance/math.max(1,speed or 16)+0.8
    if timeLeft and eta>=timeLeft then return nil end
    local count=room.count or 0
    local after=count+(room.localInside and 0 or 1)
    if after>required then return nil end
    local missing=required-after
    return 100-missing*17-room.distance*0.22-(room.doorKnown and 0 or 4),eta
end
function Logic.nearest(points,position,used)
    local best,distance
    for i,point in ipairs(points) do
        if not used or not used[i] then
            local d=(point-position).Magnitude
            if not distance or d<distance then best,distance=i,d end
        end
    end
    return best,distance
end
function Logic.health(health,maximum)
    local p=(tonumber(health) or 0)/math.max(1,tonumber(maximum) or 100)
    if p>0.65 then return healthColours[1] end
    if p>0.3 then return healthColours[2] end
    return healthColours[3]
end
function Logic.balanceKey(position,velocity)
    if not U.finite(position) or not U.finite(velocity) then return nil end
    local desired=math.clamp((0.5-position)*3,-0.6,0.6)
    local error=desired-velocity
    if error>0.18 then return "D" end
    if error< -0.2 then return "A" end
    return nil
end
return Logic

end)()
local Index=(function()
-- A live, bounded index. Tree walks resume across frames; settled trees are never re-walked.
local Index={}
Index.__index=Index
function Index.new(predicate,capacity)
    return setmetatable({predicate=predicate,capacity=capacity or 512,roots={},rootSet={},connections={},items={},order={},count=0,
        visited=U.weak(),pending={},queued=U.weak(),first=1,last=0,stack={},work=0,totalWork=0,maxWork=0,generation=0,complete=true},Index)
end
function Index:contains(object)
    local node=object
    while node do if self.rootSet[node] then return true end node=node.Parent end
    return false
end
function Index:remove(object)
    if self.items[object] then self.items[object]=nil self.count-=1 self.complete=false self.revision=(self.revision or 0)+1 end
    self.visited[object]=nil
end
function Index:inspect(object)
    local ok,matched=pcall(self.predicate,object)
    if ok and matched and not self.items[object] then
        if self.count>=self.capacity then self.capped=true return end
        self.items[object]=true self.count+=1 self.order[#self.order+1]=object self.revision=(self.revision or 0)+1
    end
end
function Index:enqueue(object)
    if self.queued[object] or self.visited[object] then return end
    if self.last-self.first>=4096 then self.rescan=true return end
    self.last+=1 self.pending[self.last]=object self.queued[object]=true self.complete=false
end
function Index:setRoots(roots)
    local same=#roots==#self.roots
    if same then for i,root in ipairs(roots) do if root~=self.roots[i] then same=false break end end end
    if same then return false end
    for _,connection in ipairs(self.connections) do connection:Disconnect() end
    self.connections={} self.roots=table.clone(roots) self.rootSet={}
    self.items={} self.order={} self.count=0 self.visited=U.weak() self.queued=U.weak()
    self.pending={} self.first=1 self.last=0 self.stack={} self.capped=false self.rescan=false self.generation+=1 self.revision=(self.revision or 0)+1 self.compact=nil
    for _,root in ipairs(roots) do
        self.rootSet[root]=true
        self.connections[#self.connections+1]=root.DescendantAdded:Connect(function(object)
            -- Keep change handling constant-time, and defer tree walking to the fixed budget.
            if self.rootSet[root] then self:inspect(object) self:enqueue(object) end
        end)
        self.connections[#self.connections+1]=root.DescendantRemoving:Connect(function(object) self:remove(object) end)
        self:enqueue(root)
    end
    self.complete=#roots==0
    return true
end
function Index:step(maxWork,budget)
    local started=os.clock()
    self.work=0
    while self.work<(maxWork or 64) and (self.work==0 or os.clock()-started<(budget or 0.0005)) do
        local frame=self.stack[#self.stack]
        if not frame then
            local object=self.pending[self.first]
            if not object then break end
            self.pending[self.first]=nil self.first+=1 self.queued[object]=nil
            frame={object=object} self.stack[1]=frame
        end
        self.work+=1
        local object=frame.object
        if not frame.children then
            if self.visited[object] or not self:contains(object) then table.remove(self.stack) continue end
            self.visited[object]=true self:inspect(object)
            frame.children=object:GetChildren() frame.cursor=1
        else
            local child=frame.children[frame.cursor]
            if not child then table.remove(self.stack) continue end
            frame.cursor+=1 self.stack[#self.stack+1]={object=child}
        end
    end
    if self.first>self.last and #self.stack==0 then
        self.pending={} self.first=1 self.last=0
        if self.rescan then
            self.rescan=false self.visited=U.weak()
            for _,root in ipairs(self.roots) do self:enqueue(root) end
        else self.complete=true end
        -- Compaction participates in the same work/time budget as discovery.
        if #self.order>self.count*2+128 and not self.compact then self.compact={source=self.order,cursor=1,out={}} end
        local compact=self.compact
        if compact then
            while compact.source[compact.cursor] and self.work<(maxWork or 64) and os.clock()-started<(budget or 0.0005) do
                local object=compact.source[compact.cursor] compact.cursor+=1 self.work+=1
                if self.items[object] then compact.out[#compact.out+1]=object end
            end
            if not compact.source[compact.cursor] then
                self.order=compact.out self.orderRevision=(self.orderRevision or 0)+1 self.compact=nil
            end
        end
        self.complete=self.first>self.last and #self.stack==0 and not self.compact and not self.rescan
    end
    self.totalWork+=self.work self.maxWork=math.max(self.maxWork,self.work)
    return self.work
end
function Index:Destroy() self:setRoots({}) end
return Index

end)()
local Sender=(function()
local Sender={}
Sender.__index=Sender
local VK={Q=81,E=69,R=82,F=70,G=71,A=65,D=68,W=87,S=83,Space=32,One=49,Two=50,Three=51,Four=52}
local PADS={ButtonX=true,ButtonY=true,ButtonA=true,ButtonB=true,ButtonR2=true}
local function dispatch(self,tag,fn,...)
    if self.dispatchBusy then return false end
    self.dispatchBusy=true self.injecting=true
    local boundary=self.telemetry and type(self.telemetry.beginBoundary)=="function" and self.telemetry:beginBoundary(tag)
    local ok=pcall(fn,...)
    if self.telemetry and type(self.telemetry.endBoundary)=="function" then self.telemetry:endBoundary(boundary,ok) end
    self.injecting=false self.dispatchBusy=false
    return ok
end
function Sender.new(env,input,gameObject,telemetry)
    local ok,manager=pcall(function() return gameObject:GetService("VirtualInputManager") end)
    local self=setmetatable({env=env,input=input,game=gameObject,manager=ok and manager or nil,telemetry=telemetry,
        held={},reservations={},blockedUntil={},lastFailure={},running=true,serial=0,mouseOwner=nil,mouseUntil=0,focused=true,focusVerified=false,
        focusProbe=env.isrbxactive or isrbxactive},Sender)
    if type(self.focusProbe)=="function" then
        local success,focused=pcall(self.focusProbe)
        if success and type(focused)=="boolean" then self.focused=focused self.focusVerified=true end
    end
    return self
end
function Sender:reserve(owner,keys,priority,untilTime)
    for _,key in ipairs(keys) do
        local old=self.reservations[key]
        if not old or old.untilTime<os.clock() or old.owner==owner or old.priority<=priority then
            self.reservations[key]={owner=owner,priority=priority,untilTime=untilTime}
        end
    end
end
function Sender:allowed(owner,key)
    if self.dispatchBusy or not self.running or not self.focused or self.input:GetFocusedTextBox() then return false end
    if self.blockedUntil[key] and self.blockedUntil[key]>os.clock() then return false end
    local lock=self.reservations[key]
    return not lock or lock.untilTime<os.clock() or lock.owner==owner
end
function Sender:_event(key,down,backend)
    if down and backend=="native" and not self.focusVerified then return false end
    if key=="Mouse1" or key=="Mouse2" then
        local second=key=="Mouse2"
        if not second then self.expectedButton={down=down,untilTime=os.clock()+0.15} end
        if backend=="virtual" then
            local p=self.input:GetMouseLocation()
            return dispatch(self,"virtual:"..key..(down and ":down" or ":up"),function() self.manager:SendMouseButtonEvent(p.X,p.Y,second and 1 or 0,down,self.game,0) end)
        end
        local press,release
        if second then press=self.env.mouse2press or mouse2press release=self.env.mouse2release or mouse2release
        else press=self.env.mouse1press or mouse1press release=self.env.mouse1release or mouse1release end
        if down and (type(press)~="function" or type(release)~="function") then return false end
        local fn=down and press or release
        return type(fn)=="function" and dispatch(self,"native:"..key..(down and ":down" or ":up"),fn)
    end
    if backend=="virtual" then return dispatch(self,"virtual:"..key..(down and ":down" or ":up"),function() self.manager:SendKeyEvent(down,Enum.KeyCode[key],false,self.game) end) end
    local press,release=self.env.keypress or keypress,self.env.keyrelease or keyrelease
    if down and (type(press)~="function" or type(release)~="function") then return false end
    local fn=down and press or release
    return type(fn)=="function" and VK[key] and dispatch(self,"native:"..key..(down and ":down" or ":up"),fn,VK[key])
end
function Sender:release(key)
    local row=self.held[key]
    if not row then return true end
    local ok=self:_event(key,false,row.backend)
    if ok then
        if row.releasePending and self.telemetry then self.telemetry:record(row.owner,"release_recovered",{key=key,retries=row.retries or 0}) end
        self.held[key]=nil
        if self.lastError=="Input release pending" then
            local pending=false for _,other in pairs(self.held) do if other.releasePending then pending=true end end
            if not pending then self.lastError=nil end
        end
    else
        row.releasePending=true row.retries=(row.retries or 0)+1 row.expires=os.clock()+0.05
        self.lastError="Input release pending"
        if self.telemetry and row.retries==1 then self.telemetry:record(row.owner,"release_failed",{key=key}) end
    end
    return ok==true
end
function Sender:releaseOwner(owner)
    local keys={}
    for key,row in pairs(self.held) do if row.owner==owner then keys[#keys+1]=key end end
    for _,key in ipairs(keys) do self:release(key) end
    if self.mouseOwner==owner then self.mouseOwner=nil end
end
function Sender:down(owner,key,lease)
    if not self:allowed(owner,key) or not (VK[key] or PADS[key] or key=="Mouse1" or key=="Mouse2") then return false end
    local old=self.held[key]
    if old then
        if old.owner~=owner or old.releasePending then return false end
        old.expires=os.clock()+(lease or 0.12) return true
    end
    if key=="Mouse1" or key=="Mouse2" then
        local button=key=="Mouse2" and Enum.UserInputType.MouseButton2 or Enum.UserInputType.MouseButton1
        if self.input:IsMouseButtonPressed(button) then return false end
    elseif self.input:IsKeyDown(Enum.KeyCode[key]) then return false end
    local backend=self.manager and "virtual" or "native"
    local ok=self:_event(key,true,backend)
    if not ok and backend=="virtual" and (VK[key] or key=="Mouse1" or key=="Mouse2") then backend="native" ok=self:_event(key,true,backend) end
    if not ok then
        self.lastError="Input backend unavailable" self.blockedUntil[key]=os.clock()+0.15
        if self.telemetry and os.clock()-(self.lastFailure[owner] or -10)>2 then
            self.lastFailure[owner]=os.clock() self.telemetry:record(owner,"input_unavailable",{key=key})
        end
        return false
    end
    self.serial+=1
    self.held[key]={owner=owner,backend=backend,expires=os.clock()+(lease or 0.12),serial=self.serial}
    self.lastError=nil
    return true
end
function Sender:pulse(owner,key)
    if self.held[key] then return false end
    if not self:down(owner,key,0.035) then return false end
    local serial=self.held[key].serial
    task.delay(0.035,function()
        local row=self.held[key]
        if row and row.serial==serial then self:release(key) end
    end)
    return true
end
function Sender:observe(event,phase)
    if self.injecting then return end
    local now=os.clock()
    if event.UserInputType==Enum.UserInputType.MouseMovement then
        local expected=self.expectedPointer
        local p=event.Position
        if expected and p and now<=expected.untilTime and math.abs(p.X-expected.x)<=3 and math.abs(p.Y-expected.y)<=3 then return end
    elseif event.UserInputType==Enum.UserInputType.MouseButton1 then
        local expected=self.expectedButton
        if expected and now<=expected.untilTime and expected.down==(phase=="begin") then self.expectedButton=nil return end
        if phase~="begin" then return end
    else return end
    self.pointerPauseUntil=now+0.4 self.manualPointer=true
    if self.held.Mouse1 then self:release("Mouse1") end
    self.mouseOwner=nil
end
function Sender:move(owner,x,y)
    local manual=self.pointerPauseUntil and os.clock()<self.pointerPauseUntil
        or self.input:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) and not self.held.Mouse1
    self.manualPointer=manual==true
    if manual then return false end
    if not self:allowed(owner,"Mouse1") or not U.finite(x) or not U.finite(y) then return false end
    if self.mouseOwner and self.mouseOwner~=owner and self.mouseUntil>os.clock() then return false end
    self.expectedPointer={x=math.floor(x),y=math.floor(y),untilTime=os.clock()+0.2}
    local ok=false
    if self.manager then ok=dispatch(self,"virtual:pointer",function() self.manager:SendMouseMoveEvent(math.floor(x),math.floor(y),self.game) end) end
    if not ok then
        local fn=self.env.mousemoveabs or mousemoveabs
        if type(fn)=="function" and self.focusVerified then ok=dispatch(self,"native:pointer",fn,math.floor(x),math.floor(y)) end
    end
    if ok then self.mouseOwner,self.mouseUntil=owner,os.clock()+0.15 else self.lastError="Pointer movement unavailable" end
    return ok
end
function Sender:tick()
    local now=os.clock()
    local release={}
    for key,row in pairs(self.held) do if row.expires<=now then release[#release+1]=key end end
    for _,key in ipairs(release) do self:release(key) end
    for key,row in pairs(self.reservations) do if row.untilTime<=now then self.reservations[key]=nil end end
    if self.mouseUntil<=now then self.mouseOwner=nil end
end
function Sender:setFocused(value)
    self.focused=value self.focusVerified=true
    if not value then for key in pairs(self.held) do self:release(key) end end
end
function Sender:Destroy()
    self.running=false self.reservations={}
    for key in pairs(self.held) do self:release(key) end
    if next(self.held) then
        task.spawn(function()
            local untilTime=os.clock()+1.5
            repeat task.wait(0.05) self:tick() until not next(self.held) or os.clock()>=untilTime
            if next(self.held) then warn("[INK] Input release still pending; release the affected key manually.") end
        end)
    end
end
return Sender

end)()
local Context=(function()
local Context={}
Context.__index=Context
local ALIAS={SkySquidGames="SkySquidGame",RedLightGreenLightHalloween="RedLightGreenLight",
    RedLightGreenLightChristmas="RedLightGreenLight",GlassSteppingStones="GlassBridge",
    HideNSeek="HideAndSeek",HideAndSeekHalloween="HideAndSeek"}
function Context.new(world,rep,players,player,http)
    return setmetatable({world=world,rep=rep,players=players,player=player,http=http,roster={},rosterRaw=nil},Context)
end
function Context:poll(allowCached)
    local clock=os.clock()
    if self.serverAnchor then self.serverNow=self.serverAnchor+clock-self.serverClock end
    if allowCached and self.lastPoll and clock-self.lastPoll<1/30 then return self end
    self.lastPoll=clock
    local values=U.find(self.world,"Values")
    local current=U.find(values,"CurrentGame")
    self.rawRound=tostring(current and current.Value or "")
    self.round=ALIAS[self.rawRound] or self.rawRound
    self.started=U.get(U.find(values,"GameStarted"),"Value")==true
    self.hardcore=U.get(U.find(values,"HardcoreMode"),"Value")==true
    self.pg=self.player:FindFirstChildOfClass("PlayerGui")
    self.character=self.player.Character
    self.humanoid=self.character and self.character:FindFirstChildOfClass("Humanoid")
    self.root=U.find(self.character,"HumanoidRootPart")
    self.alive=self.humanoid~=nil and self.humanoid.Health>0 and not U.find(self.character,"Dead") and self.player:GetAttribute("IsDead")~=true
    self.guard=self.player:GetAttribute("IsGuard")==true
    self.hider=self.player:GetAttribute("IsHider")==true
    self.hunter=self.player:GetAttribute("IsHunter")==true
    self.timeLeft=self.world:GetAttribute("CurrentGameTime")
    local raw=U.get(U.find(values,"CurrentPlayersAliveTBL"),"Value")
    if raw~=self.rosterRaw then
        self.rosterRaw=raw self.roster={} self.rosterKnown=false
        if type(raw)=="string" then
            local ok,list=pcall(function() return self.http:JSONDecode(raw) end)
            if ok and type(list)=="table" then
                self.rosterKnown=true
                for _,name in pairs(list) do if type(name)=="string" then self.roster[name]=true end end
            end
        end
    end
    self.participant=not self.guard and (not self.rosterKnown or self.roster[self.player.Name]==true)
    if not self.serverClock or clock-self.serverClock>=0.5 then
        local ok,now=pcall(function() return self.world:GetServerTimeNow() end)
        self.serverAnchor=ok and now or nil self.serverNow=self.serverAnchor self.serverClock=clock
    end
    return self
end
-- Centralized lobby recognition: Ink may use "Lobby" as a real round label.
-- The live match flag is authoritative for gating high-frequency assistance.
function Context:isLobby()
    return self.started~=true or self.round=="" or self.round=="Lobby"
end
function Context:living(person)
    local character=person.Character
    local hum=character and character:FindFirstChildOfClass("Humanoid")
    return hum and hum.Health>0 and not U.find(character,"Dead") and person:GetAttribute("IsDead")~=true
end
function Context:contestant(person)
    return self:living(person) and person:GetAttribute("IsGuard")~=true and (not self.rosterKnown or self.roster[person.Name]==true)
end
function Context:people()
    if not self.peopleAt or os.clock()-self.peopleAt>=0.25 then self.peopleList=self.players:GetPlayers() self.peopleAt=os.clock() end
    return self.peopleList
end
function Context:count()
    local n=0 for _,person in ipairs(self:people()) do if self:contestant(person) then n+=1 end end return n
end
return Context

end)()
local QTE=(function()
-- Passive GUI adapter. Never requires or modifies the native QTE module.
local QTE={}
QTE.__index=QTE
local PC={E=true,F=true,R=true,Q=true,G=true}
local PAD={X="ButtonX",Y="ButtonY",B="ButtonB",A="ButtonA"}
function QTE.new(sender,telemetry)
    return setmetatable({sender=sender,telemetry=telemetry,history=U.weak(),attempts=U.weak(),inputs=0,passes=0,failures=0},QTE)
end
function QTE:bind(impact)
    if self.impact==impact then return end
    for _,connection in ipairs(self.connections or {}) do connection:Disconnect() end
    self.impact=impact self.connections={} self.holders=U.weak()
    if not impact then return end
    -- Existing prompt can be looked up directly; do not allocate and scan thousands
    -- of unrelated UI descendants on the first QTE tick. New prompts are event-driven.
    local existing=impact:FindFirstChild("QTEHolder")
    if existing then self.holders[existing]=true end
    self.connections[1]=impact.ChildAdded:Connect(function(object) if object.Name=="QTEHolder" then self.holders[object]=true end end)
    self.connections[2]=impact.ChildRemoved:Connect(function(object) self.holders[object]=nil end)
end
function QTE:poll(context,enabled)
    local impact=U.find(context.pg,"ImpactFrames")
    self.busy=U.find(context.character,"ActiveQTE")~=nil self.status="Waiting for prompt"
    self:bind(impact)
    local now=tick()
    local seen={}
    if impact then for holder in pairs(self.holders) do
        if holder.Name~="QTEHolder" then continue end
        local outers={}
        local children=holder:GetChildren()
        for _,o in ipairs(children) do if o:IsA("GuiObject") and o.Name=="OuterRingTemplate" then outers[o.ZIndex]=o end end
        local latest,ambiguous={},{}
        for _,inner in ipairs(children) do
            local text=U.get(U.path(inner,"QTEMain","Button","Inner","Info"),"Text")
            local key=PC[text] and text or PAD[text]
            local started=inner:GetAttribute("StartedAt")
            if key and U.finite(started) then
                local previous=latest[key]
                if not previous or started>previous.started then latest[key]={inner=inner,started=started} ambiguous[key]=false
                elseif started==previous.started then ambiguous[key]=true end
            end
        end
        for _,inner in ipairs(children) do
            if not inner:IsA("GuiObject") then continue end
            local outer=outers[inner.ZIndex-1]
            local label=U.path(inner,"QTEMain","Button","Inner","Info")
            local text=U.get(label,"Text")
            local key=PC[text] and text or PAD[text]
            local started=inner:GetAttribute("StartedAt")
            if not outer or not key or not U.finite(started) then continue end
            seen[inner]=true
            local state=self.attempts[inner]
            if not state or state.started~=started then
                state={started=started,key=key,samples={},first=now}
                self.attempts[inner]=state
                self.telemetry:record("qte","detected",{key=key})
            end
            local failed=inner:GetAttribute("Failed")==true
            local pressed=outer:GetAttribute("PressedOnce")==true
            if failed or pressed then
                if not state.result then
                    state.result=state.sent and (failed and "local_fail" or "local_pass") or (failed and "unanswered_failure" or "other_input_observed")
                    if state.sent then if failed then self.failures+=1 else self.passes+=1 end end
                    self.telemetry:record("qte",state.result,{key=key})
                end
                continue
            end
            if inner:GetAttribute("Tweening") or not U.visible(inner,context.pg) or not U.visible(outer,context.pg) then continue end
            self.busy=true
            self.sender:reserve("qte",{key},100,os.clock()+0.12)
            local size=outer.Size.X.Scale
            local samples=state.samples
            if #samples==0 or now>samples[#samples].t then
                samples[#samples+1]={t=now,size=size}
                if #samples>7 then table.remove(samples,1) end
            end
            local duration=Logic.ringDuration(samples,started)
            if not duration then self.status="Reading prompt timing" continue end
            local ratio=(now-started)/duration
            self.status=enabled and "Timing matching keys" or "Manual prompt · helpers paused"
            if enabled and latest[key] and latest[key].inner==inner and not ambiguous[key] and context.alive and not (context.started and context.participant==false) and not state.sent and Logic.inWindow(ratio,1/2.15,1/1.75) then
                if self.sender:pulse("qte",key) then
                    state.sent=true self.inputs+=1
                    self.telemetry:record("qte","input_sent",{key=key,ratio=ratio,duration=duration})
                end
            end
        end
    end end
    for inner,state in pairs(self.attempts) do
        if not seen[inner] and not state.closed then
            state.closed=true
            if state.sent and not state.result then self.telemetry:record("qte","outcome_unknown",{key=state.key}) end
            if not state.sent and not state.result then self.telemetry:record("qte","unanswered_or_cancelled",{key=state.key}) end
        end
    end
    return self.busy
end
function QTE:Destroy() self:bind(nil) self.sender:releaseOwner("qte") self.attempts={} end
return QTE

end)()
local Cookie=(function()
-- Trace native remaining outline geometry through mouse input. No fake completion.
local Cookie={}
Cookie.__index=Cookie
function Cookie.new(world,rep,guiService,sender,telemetry)
    local self=setmetatable({world=world,rep=rep,guiService=guiService,sender=sender,telemetry=telemetry,
        lastScan=-10,outline=nil,target=nil,lastDone=0,status="Waiting for cookie",completed=0,cursor=1},Cookie)
    self.index=Index.new(function(object) return object:IsA("BasePart") and not object:GetAttribute("Done") end,8192)
    return self
end
function Cookie:stop(reason)
    self.sender:releaseOwner("cookie")
    self.target=nil self.settle=nil self.holding=false
    if reason then self.status=reason end
end
function Cookie:fear(context)
    local bar=U.path(context.pg,"DalgonaUI","Breathing","CrackProgressBar")
    local text=U.get(U.find(bar,"ChanceShadow"),"Text")
    return U.number(text) or (U.get(U.path(bar,"Holder","Fill"),"Size") and bar.Holder.Fill.Size.X.Scale*100) or 0
end
function Cookie:discover(context)
    if os.clock()-self.lastScan<0.7 then return end
    self.lastScan=os.clock()
    local effects=U.find(self.world,"Effects")
    local best,score
    for _,model in ipairs(U.children(effects)) do
        if not model:IsA("Model") and not model:IsA("Folder") then continue end
        if model.Name:sub(-7)~="Outline" then continue end
        local p=model:FindFirstChildWhichIsA("BasePart")
        if p then
            local distance=p and context.root and (p.Position-context.root.Position).Magnitude or math.huge
            if distance<12 and (not score or distance<score) then best,score=model,distance end
        end
    end
    if best and best~=self.outline then
        self:stop() self.outline=best self.initial=0 self.cursor=1 self.orderRevision=nil self.index:setRoots({best}) self.seenComplete=false self.lastDone=os.clock() self.stalls=0 self.blockedCount=nil
        self.telemetry:record("cookie","outline_found",{shape=best.Name,parts=self.initial})
    end
end
function Cookie:step(context,enabled,menuOpen,qteBusy)
    if not enabled then self:stop("Off") self.stalls=0 self.blockedCount=nil return end
    if context.round~="Dalgona" or not context.alive or context.guard then self:stop("Waiting for Dalgona") self.outline=nil self.index:setRoots({}) return end
    if menuOpen then self:stop("Close menu to trace · Right Ctrl") return end
    if qteBusy then self:stop("Paused for duel") return end
    local playing=U.find(context.player,"PlayingDalgonaCurrently") or context.character and context.character:GetAttribute("HasDalgonaFolders")
    local camera=self.world.CurrentCamera
    if not playing or not camera or camera.CameraType~=Enum.CameraType.Scriptable then self:stop("Waiting for active cookie") return end
    self:discover(context)
    local outline=self.outline
    if not outline or not outline.Parent then self:stop("Reading cookie geometry") return end
    self.index:step(48,0.00025)
    if self.index.orderRevision~=self.orderRevision then self.orderRevision=self.index.orderRevision self.cursor=1 end
    local remaining=self.index.count
    if self.index.complete and self.initial==0 then self.initial=remaining end
    if self.blockedCount then
        if remaining<self.blockedCount then self.blockedCount=nil self.stalls=0
        else self:stop("Trace paused · native progress needs checking") return end
    end
    if remaining==0 and self.index.capped then self:stop("Outline coverage capped · manual trace needed") return end
    if remaining==0 and self.index.complete then
        self:stop("Trace complete · awaiting game result")
        if not self.seenComplete then self.seenComplete=true self.completed+=1 self.telemetry:record("cookie","native_outline_completed",{shape=outline.Name}) end
        return
    end
    if self:fear(context)>=18 then self:stop("Breathing before continuing") return end
    if not self.target or self.target.Parent~=outline or self.target:GetAttribute("Done") then
        if self.target then self.lastDone=os.clock() self.stalls=0 end
        self:stop()
        -- Native outline order avoids an O(points) nearest-point search for every click.
        -- Work stays bounded even for custom cookies with thousands of points.
        local best
        local order=self.index.order
        for _=1,32 do
            local point=order[self.cursor]
            if not point then break end self.cursor+=1
            if point.Parent~=outline or point:GetAttribute("Done") then self.index:remove(point) continue end
            local pixel,visible=camera:WorldToScreenPoint(point.Position)
            if visible and pixel.Z>0 then best=point break end
        end
        if not best and self.index.complete and self.cursor>#order and self.index.count>0 then self.cursor=1 end
        self.target=best self.targetSince=os.clock()
        if not best then self.status=self.index.complete and "Waiting for visible outline points" or "Reading cookie points" return end
    end
    local target=self.target
    local worldPoint=target.CFrame:PointToWorldSpace(Vector3.new(0,target.Size.Y/2,0))
    local pixel,onScreen=camera:WorldToScreenPoint(worldPoint)
    if not onScreen or pixel.Z<=0 then self:stop("Waiting for cookie camera") return end
    -- Native obj.Mouse subtracts GuiInset before ScreenPointToRay. Undo that offset.
    local inset=self.guiService:GetGuiInset()
    local x,y=pixel.X+inset.X,pixel.Y+inset.Y
    local viewport=camera.ViewportSize
    if x<2 or x>viewport.X-2 or y<2 or y>viewport.Y-2 then self:stop("Cookie point outside viewport") return end
    self.sender:reserve("cookie",{"Mouse1"},80,os.clock()+0.12)
    if not self.sender:move("cookie",x,y) then self:stop(self.sender.manualPointer and "Manual pointer · trace paused" or "Pointer input unavailable") return end
    if not self.settle then self.settle=os.clock() return end
    if os.clock()-self.settle<0.035 then return end
    if os.clock()-self.targetSince>0.65 then
        self.stalls=(self.stalls or 0)+1
        if self.stalls>=3 then self.blockedCount=remaining end
        self:stop("Trace stalled · waiting for native progress")
        self.retryAt=os.clock()+0.5
        self.telemetry:record("cookie","point_stalled",{remaining=remaining})
        return
    end
    if self.retryAt and os.clock()<self.retryAt then return end
    if self.sender:down("cookie","Mouse1",0.12) then
        self.holding=true self.status=("Tracing %s · %d left"):format(outline.Name:gsub("Outline$",""),remaining)
    end
end
function Cookie:Destroy() self.index:Destroy() self:stop() self.outline=nil end
return Cookie

end)()
local Checks=(function()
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
    if not enabled or busy or not context.alive then return end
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
    local info=value and ("Power %.0f%% · aim slightly off-centre"):format(value*100)
        or "Aim a little off-centre · favour yellow power"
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

end)()
local Assists=(function()
local Assists={}
Assists.__index=Assists
function Assists.new(world,rep,sender,telemetry,actions)
    return setmetatable({world=world,rep=rep,sender=sender,telemetry=telemetry,actions=actions,
        balance=U.weak(),lastBreath=-10,red=nil,redAt=-10,braking=false,status={},lastJump=-10},Assists)
end
function Assists:effect(packet)
    if type(packet)~="table" then return end
    if packet.EffectName=="TrafficLight" then
        if packet.RedLight then self.red=true self.redAt=os.clock() end
        if packet.GreenLight or packet.Over or packet.Setup then self.red=false self.redAt=os.clock() end
    end
    if typeof(packet.Rope)=="Instance" and U.find(packet.Rope,"Yowut") then self.rope=packet.Rope self.previousRope=nil end
end
function Assists:brake(value)
    if self.braking==value then return end self.braking=value
    if value then
        self.actions:BindActionAtPriority("VexedInkBrakeV2",function() return Enum.ContextActionResult.Sink end,false,5000,
            Enum.PlayerActions.CharacterForward,Enum.PlayerActions.CharacterBackward,Enum.PlayerActions.CharacterLeft,
            Enum.PlayerActions.CharacterRight,Enum.PlayerActions.CharacterJump,Enum.KeyCode.Q,Enum.KeyCode.LeftShift)
    else self.actions:UnbindAction("VexedInkBrakeV2") end
end
function Assists:manual(key)
    if key==Enum.KeyCode.Q then self.manualBreath=os.clock() end
end
function Assists:step(context,config,qteBusy,cookie,checks)
    self.status.breathing=config.breathing and "Waiting for Dalgona" or "Off"
    self.status.balance=config.balance and "Waiting for Jump Rope" or "Off"
    self.status.jump=config.jump and "Waiting for rope trajectory" or "Off"
    self.status.redlight=config.redlight and "Waiting for traffic signal" or "Off"
    local impact=U.find(context.pg,"ImpactFrames")
    if context.round~=self.previousRound then
        if context.round~="RedLightGreenLight" then self.red=nil self.redAt=-10 end
        self.previousRound=context.round
    end
    if context.round=="RedLightGreenLight" then
        local indicator=U.find(impact,"TrafficLightEmpty")
        local images=U.path(self.rep,"Effects","Images","TrafficLights")
        if indicator and images and U.visible(indicator,context.pg) then
            local red,green=U.find(images,"RedLight"),U.find(images,"GreenLight")
            if red and indicator.Image==red.Image then self.red=true self.redAt=os.clock()
            elseif green and indicator.Image==green.Image then self.red=false self.redAt=os.clock() end
        end
    end
    local stop=config.redlight and context.round=="RedLightGreenLight" and context.alive and context.started and self.red==true and os.clock()-self.redAt<12
    self:brake(stop)
    if stop then
        context.humanoid:Move(Vector3.zero,false)
        local velocity=context.root and context.root.AssemblyLinearVelocity
        self.status.redlight=velocity and Vector3.new(velocity.X,0,velocity.Z).Magnitude>0.5 and "Input held · motion still detected" or "Red · movement input held"
    end
    if not context.alive or qteBusy then return end
    if context.round=="Dalgona" and config.breathing then
        local breathing=U.path(context.pg,"DalgonaUI","Breathing")
        if breathing and U.visible(breathing,context.pg) then
            local fear=cookie:fear(context)
            if self.lastFear and fear<self.lastFear-2 then self.lastBreath=os.clock() self.breathPending=nil end
            self.lastFear=fear
            local since=math.max(self.lastBreath,self.manualBreath or -10,self.breathPending or -10)
            if fear>=config.fearTarget and os.clock()-since>=2.08 then
                if self.sender:pulse("breathing","Q") then self.breathPending=os.clock() self.telemetry:record("breathing","input_sent",{fear=fear}) end
            end
            self.status.breathing=("Fear %.0f%% · breath backup"):format(fear)
        end
    end
    local activeBalance=false
    if context.round=="JumpRope" and config.balance and impact and U.find(context.character,"PlayingJumpRope") then
        for indicator in pairs(checks.index.items) do
            if indicator.Name~="Indicator" then continue end
            local panel=indicator.Parent
            if not panel then continue end
            if not indicator or not U.find(panel,"ArrowLeft") or not U.find(panel,"ArrowRight") or not U.visible(panel,context.pg) then continue end
            if checks.balanceActive==false then continue end
            local row=self.balance[panel]
            if not row then row={sign=indicator.Rotation>0 and 1 or -1,last=-10,started=os.clock()} self.balance[panel]=row end
            if checks.balanceEnd and checks.balanceEnd>=row.started then continue end
            activeBalance=true
            self.status.balance="Correcting native balance prompt"
            if indicator.Rotation*row.sign<=0 then continue end
            if os.clock()-row.last>=0.15 then
                if self.sender:pulse("balance",row.sign>0 and "A" or "D") then row.last=os.clock() self.telemetry:record("balance","input_sent",{}) end
            end
        end
    end
    if config.jump and context.round=="JumpRope" and not activeBalance then self:jump(context) end
end
function Assists:jump(context)
    local rope=self.rope
    local part=rope and U.find(rope,"Yowut")
    if not part or not part.Parent or not part:IsA("BasePart") or not context.root then return end
    local now=os.clock() local current=part.CFrame
    local old=self.previousRope
    self.previousRope={cf=current,t=now}
    if not old or now-old.t<0.005 or now-old.t>0.15 then return end
    if not context.character:GetAttribute("JumpRopeZone") or not U.find(context.character,"PlayingJumpRope") or U.find(context.character,"Stun") then return end
    if context.humanoid.FloorMaterial==Enum.Material.Air or now-self.lastJump<0.65 then return end
    local dt=now-old.t
    local axis,angle=old.cf:ToObjectSpace(current):ToAxisAngle()
    if math.abs(angle)/dt>35 then self.status.jump="Rope movement discontinuity" return end
    local velocity=(current.Position-old.cf.Position)/dt
    if velocity.Magnitude<0.3 and math.abs(angle)<0.0001 then return end
    local feet=context.root.Position-Vector3.new(0,context.humanoid.HipHeight+context.root.Size.Y/2,0)
    for _,ahead in ipairs({0.18,0.24,0.3}) do
        local orientation=(current-current.Position)*CFrame.fromAxisAngle(axis,angle*ahead/dt)
        local predicted=orientation+(current.Position+velocity*ahead)
        local point=predicted:PointToObjectSpace(feet+context.root.AssemblyLinearVelocity*ahead)
        local size=part.Size/2
        if math.abs(point.X)<size.X+0.8 and math.abs(point.Z)<size.Z+0.8 and math.abs(point.Y)<size.Y+1 then
            if self.sender:pulse("jump","Space") then
                self.lastJump=now self.status.jump="Jump sent · prediction unverified"
                self.telemetry:record("jump","input_sent",{lead=ahead})
            end
            return
        end
    end
    self.status.jump="Watching native rope trajectory"
end
function Assists:Destroy()
    self:brake(false)
    for _,owner in ipairs({"breathing","balance","jump"}) do self.sender:releaseOwner(owner) end
end
return Assists

end)()
local Navigation=(function()
local Navigation={}
Navigation.__index=Navigation
function Navigation.new(world,telemetry)
    local self=setmetatable({world=world,telemetry=telemetry,roofs=U.weak(),doors=U.weak(),running=true,
        mingle={},hns={},cooldowns={},status={},connections={},last=-10},Navigation)
    self.index=Index.new(function(object)
        if object.Name=="InsideRoomRayCheck" and object:IsA("BasePart") then return true end
        if not object:IsA("Model") then return false end
        if object.Name=="FullDoorAnimated" then return true end
        -- The randomized Hide and Seek map can spawn differently named door models.
        -- Require native key/exit attributes rather than guessing from appearances.
        local name=string.lower(object.Name)
        return name:find("door",1,true)~=nil and (
            object:GetAttribute("KeyNeeded")~=nil or object:GetAttribute("CANESCAPE")~=nil
            or object:GetAttribute("UNLOCKED")~=nil or object:GetAttribute("ActuallyWorks")~=nil)
    end,512)
    return self
end
function Navigation:effect(packet)
    if type(packet)=="table" and packet.EffectName=="MingleGUI" and U.finite(packet.RoomAmountRequired) then
        self.required=packet.RoomAmountRequired
        local time=tonumber(packet.CountdownTime)
        self.mingleUntil=U.finite(time) and time>0 and (os.clock()+time) or nil
    end
end
local function belowRoof(roof,position)
    local p=roof.CFrame:PointToObjectSpace(position)
    return math.abs(p.X)<=roof.Size.X/2 and math.abs(p.Z)<=roof.Size.Z/2 and p.Y<=4 and p.Y>=-24
end
function Navigation:prepare(context,config)
    local isMingle=config.mingle and context.round=="Mingle"
    local isHns=config.hns and context.round=="HideAndSeek"
    local map=isMingle and U.find(self.world,"MingleMap") or isHns and U.find(self.world,"HideAndSeekMap") or nil
    if isHns and not map then
        -- Search only direct Workspace children, at the slow preparation cadence.
        -- Never scan the whole Workspace when the server randomizes its HNS map.
        for _,candidate in ipairs(U.children(self.world)) do
            local n=string.lower(candidate.Name)
            if (n:find("hide",1,true) and n:find("seek",1,true) or n:find("hns",1,true))
                and (candidate:IsA("Model") or candidate:IsA("Folder")) then
                map=candidate break
            end
        end
    end
    self.mapName=map and map.Name or nil
    local root=map and (isMingle and (U.find(map,"AllMingleDoors") or map)
        or isHns and (U.find(map,"NEWFIXEDDOORS") or U.find(map,"Doors") or map)) or nil
    self.index:setRoots(root and {root} or {})
    if not self.externalPump then self.index:step(64,0.0004) end
    -- Discovery changes can arrive in small batches. Rebuild only when the
    -- index revision changes; do not walk all 512 entries on every poll.
    if self.cacheRevision~=self.index.revision then
        self.cacheRevision=self.index.revision
        self.roofs=U.weak() self.doors=U.weak()
        for object in pairs(self.index.items) do
            if object.Name=="InsideRoomRayCheck" then self.roofs[object]=true else self.doors[object]=true end
        end
    end
end
function Navigation:update(context,config)
    self:prepare(context,config)
    if os.clock()-self.last<0.35 then return end self.last=os.clock()
    self.mingle={} self.hns={}
    self.status.mingle=config.mingle and "Waiting for Mingle" or "Off"
    self.status.hns=config.hns and "Waiting for Hide and Seek" or "Off"
    self.threat=nil self.cooldowns={}
    if not context.root then return end
    if config.mingle and context.round=="Mingle" then
        local required=self.required
        local gui=U.path(context.pg,"OtherUIHolder","Mingle")
        if not required and gui then
            local text=U.get(U.find(gui,"PlayersInRoom"),"Text")
            required=type(text)=="string" and tonumber(text:match("/%s*(%d+)")) or nil
        end
        local left=self.mingleUntil and self.mingleUntil-os.clock() or nil
        if left and left<=0 then self.status.mingle="Waiting for next room count" return end
        -- Hundreds of roof markers × 100 players used to cause a full
        -- room-player nested scan. Rank by proximity first; then inspect
        -- at most 24 reachable rooms with one cached contestant snapshot.
        local possible={}
        for roof in pairs(self.roofs) do
            if not roof.Parent then self.roofs[roof]=nil continue end
            local d=(roof.Position-context.root.Position).Magnitude
            if d<=config.distance then
                possible[#possible+1]={part=roof,object=roof.Parent,distance=d}
            end
        end
        table.sort(possible,function(a,b) return a.distance<b.distance end)
        local positions={}
        for _,person in ipairs(context:people()) do
            if context:contestant(person) then
                local c=person.Character
                local h=U.find(c,"BeingPowerHeld")
                local holder=h and U.get(h,"Value")
                local p=holder and U.find(holder,"HumanoidRootPart") or U.find(c,"HumanoidRootPart")
                if p then positions[#positions+1]=p.Position end
            end
        end
        local rooms={}
        local carried=U.find(context.character,"BeingPowerHeld")
        local owner=carried and U.get(carried,"Value")
        local personalRoot=owner and U.find(owner,"HumanoidRootPart") or context.root
        for i=1,math.min(24,#possible) do
            local item=possible[i]
            local roof=item.part
            local row={object=item.object,part=roof,count=0,distance=item.distance,localInside=false}
            row.localInside=belowRoof(roof,personalRoot.Position)
            for _,position in ipairs(positions) do
                if belowRoof(roof,position) then row.count+=1 end
            end
            local opened=row.object:GetAttribute("STATEOPENED")
            local closed=row.object:GetAttribute("STATECLOSED")
            row.doorKnown=opened~=nil or closed~=nil
            row.blocked=closed==true and opened~=true and not row.localInside
            if required then row.score,row.eta=Logic.roomScore(row,required,left,context.humanoid and context.humanoid.WalkSpeed or 16) end
            rooms[#rooms+1]=row
        end
        table.sort(rooms,function(a,b) return (a.score or -math.huge)>(b.score or -math.huge) end)
        local selected=0
        for _,row in ipairs(rooms) do
            if row.localInside or row.score and selected<2 then
                if not row.localInside then selected+=1 end
                row.recommended=not row.localInside and selected==1
                row.text=("%s %d/%s"):format(row.localInside and "HERE" or row.recommended and "ESTIMATE" or "BACKUP",row.count,tostring(required or "?"))
                row.good=required~=nil and row.count==required and (row.localInside or row.recommended)
                self.mingle[#self.mingle+1]=row
                if row.localInside and required then
                    local delta=required-row.count
                    self.status.mingle=delta==0 and "Room count matches · keep checking" or delta>0 and ("Need %d more"):format(delta) or ("Room overcrowded by %d"):format(-delta)
                end
            end
        end
        if self.status.mingle=="Waiting for Mingle" then
            self.status.mingle=required and (#self.mingle>0 and "Room suggestions are estimates" or "No reachable room classified") or "Waiting for required room count"
        end
    elseif context.round~="Mingle" then self.required=nil self.mingleUntil=nil end
    if config.hns and context.round=="HideAndSeek" then
        local keys=U.find(context.player,"CurrentKeys")
        for door in pairs(self.doors) do
            if not door.Parent then self.doors[door]=nil continue end
            local part=U.part(door)
            if not part then continue end
            local needed=door:GetAttribute("KeyNeeded")
            local unlocked=door:GetAttribute("UNLOCKED")==true
            local canEscape=door:GetAttribute("CANESCAPE")==true
            local working=door:GetAttribute("ActuallyWorks")==true
            local hasKey=needed and U.find(keys,tostring(needed))~=nil
            local usable=unlocked or hasKey or canEscape
            local d=(part.Position-context.root.Position).Magnitude
            if d<=config.distance then self.hns[#self.hns+1]={object=door,part=part,distance=d,good=usable,exit=canEscape or working,
                text=canEscape and "EXIT" or working and "EXIT · CHECK KEYS" or unlocked and "OPENABLE" or hasKey and "KEY MATCH" or needed and ("NEEDS "..tostring(needed)) or "DOOR"} end
        end
        table.sort(self.hns,function(a,b)
            if a.exit~=b.exit then return a.exit end
            if a.good~=b.good then return a.good end
            return a.distance<b.distance
        end)
        while #self.hns>12 do table.remove(self.hns) end
        self.status.hns=not self.mapName and "Current HNS map not yet streamed" or
            context.hider and ("Hider · %d nearby doors (live map)"):format(#self.hns)
            or context.hunter and ("Hunter · %d nearby doors (live map)"):format(#self.hns)
            or "Reading current role"
    end
    if config.threats and context.alive and context.root and ({LightsOut=true,Dinner=true,HideAndSeek=true,SkySquidGame=true,SquidGame=true,Rebel=true})[context.round] then
        local nearest
        for _,person in ipairs(context:people()) do
            local guard=person:GetAttribute("IsGuard")==true
            if person==context.player or not (context:contestant(person) or context.round=="Rebel" and guard and not context.guard and context:living(person)) then continue end
            local hostile=context.round~="HideAndSeek" or context.hider and person:GetAttribute("IsHunter")==true or context.hunter and person:GetAttribute("IsHider")==true
            local p=U.find(person.Character,"HumanoidRootPart")
            if hostile and p then
                local d=(p.Position-context.root.Position).Magnitude
                if d<22 and (not nearest or d<nearest.distance) then nearest={object=person.Character,part=p,distance=d,name=person.Name} end
            end
        end
        self.threat=nearest
    end
    if config.threats and context.serverNow and context.character then
        for _,tool in ipairs(context.character:GetChildren()) do
            local duration,start=tool:GetAttribute("CDTimer"),tool:GetAttribute("CDTimeTick")
            if U.finite(duration) and U.finite(start) then
                local remaining=start+duration-context.serverNow
                if remaining>0 and remaining<600 then self.cooldowns[#self.cooldowns+1]={name=tool.Name,remaining=remaining} end
            end
        end
    end
end
function Navigation:Destroy()
    self.running=false self.index:Destroy()
    for _,c in ipairs(self.connections) do c:Disconnect() end
    self.roofs={} self.doors={} self.mingle={} self.hns={}
end
return Navigation

end)()
local Glass=(function()
-- Only replicated evidence is classified. An absent flag alone never means safe.
local Glass={}
Glass.__index=Glass
function Glass.new(world)
    local self=setmetatable({world=world,rows={},status="Waiting for Glass Bridge",shattered=U.weak()},Glass)
    self.index=Index.new(function(object)
        return object:IsA("Model") and object.Parent and object.Parent.Name:match("^ClonedPanel%d+$")~=nil
    end,256)
    return self
end
function Glass:effect(packet)
    if type(packet)=="table" and packet.EffectName=="GlassShatter" and typeof(packet.GlassPart)=="Instance" then self.shattered[packet.GlassPart]=true end
end
function Glass:prepare(context,config)
    local holder=context.round=="GlassBridge" and config.overlays~=false and config.glass>0 and U.path(self.world,"GlassBridge","GlassHolder") or nil
    self.index:setRoots(holder and {holder} or {}) self.holder=holder
end
function Glass:update(context,config)
    self.rows={} self.nextPart=nil
    if not self.holder then self.status=config.glass==0 and "Off" or "Waiting for Glass Bridge" return end
    local grouped,ids={},{}
    for model in pairs(self.index.items) do
        if not model.Parent or model.Parent.Parent~=self.holder then continue end
        local row=model.Parent
        local number=tonumber(row.Name:match("^ClonedPanel(%d+)$"))
        local group=grouped[row]
        if not group then group={id=number,tiles={}} grouped[row]=group end
        local part=model.PrimaryPart
        if part then group.tiles[#group.tiles+1]={object=model,part=part,flag=part:GetAttribute("exploitingisevil")==true,
            delayed=part:GetAttribute("DelayedBreaking")==true,killing=part:GetAttribute("ActuallyKilling")==true,
            intact=part.Parent~=nil and part.CanCollide==true and not self.shattered[part]} end
        if number then
            if ids[number]==nil then ids[number]=group elseif ids[number]~=group then ids[number]=false end
        end
    end
    local pity=self.world:GetAttribute("GlassBridgePityEnabled")==true
    local clear,unknown=0,0
    for _,group in pairs(grouped) do
        local tiles=group.tiles
        local modified=pity
        for _,tile in ipairs(tiles) do if tile.delayed then modified=true end end
        local pair=not modified and #tiles==2 and tiles[1].intact and tiles[2].intact and tiles[1].flag~=tiles[2].flag
        for _,tile in ipairs(tiles) do
            if not tile.intact then tile.kind="broken" tile.text="BROKEN"
            elseif modified then
                tile.kind="modified" tile.text=tile.flag and "BREAK FLAG · MODIFIED" or "UNKNOWN · MODIFIED"
            elseif tile.flag then tile.kind="break" tile.text="BREAK FLAG"
            elseif pair then tile.kind="clear" tile.text="CLEAR FLAG" group.clear=tile clear+=1
            else tile.kind="unknown" tile.text="UNKNOWN" unknown+=1 end
            self.rows[#self.rows+1]=tile
        end
    end
    self.status=("%d clear flags · %d unknown · %s"):format(clear,unknown,self.index.complete and "replicated evidence" or "reading bridge")
    if not config.glassGuide or not context.root or not context.humanoid or context.humanoid.FloorMaterial==Enum.Material.Air then return end
    if not self.rayParams then self.rayParams=RaycastParams.new() self.rayParams.FilterType=Enum.RaycastFilterType.Include end
    local modern=pcall(function() self.rayParams.IncludeInstances={self.holder} end)
    if not modern then self.rayParams.FilterDescendantsInstances={self.holder} end
    local result=self.world:Raycast(context.root.Position,Vector3.new(0,-7,0),self.rayParams)
    local part=result and result.Instance
    local model=part and part.Parent
    local standing=model and grouped[model.Parent]
    local nextRow=standing and standing.id and ids[standing.id+1]
    if nextRow and nextRow.clear then
        self.nextPart=nextRow.clear.part nextRow.clear.next=true nextRow.clear.text="NEXT · CLEAR FLAG"
        self.status=("Next row %d · clear flag · watch modifiers"):format(nextRow.id)
    elseif standing and standing.id then self.status=("Next row %d · unverified"):format(standing.id+1) end
end
function Glass:Destroy() self.index:Destroy() self.rows={} end
return Glass

end)()
local Visuals=(function()
local green,red,yellow=Color3.fromRGB(174,218,154),Color3.fromRGB(232,125,119),Color3.fromRGB(237,195,111)
local blue=Color3.fromRGB(133,194,230)
local Visuals={}
Visuals.__index=Visuals
function Visuals.new(world)
    local folder=Instance.new("Folder") folder.Name="VexedInkVisualsV3" folder.Parent=world
    return setmetatable({world=world,folder=folder,records={}},Visuals)
end
function Visuals:mark(object,part,text,colour,labels,seen,labelsOnly)
    if not object or not object.Parent then return end
    seen[object]=true
    local row=self.records[object]
    if not row then
        local h=not labelsOnly and Instance.new("Highlight")
        if h then h.Adornee=object h.FillTransparency=1 h.OutlineTransparency=0.08
        h.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop h.Parent=self.folder
        end
        row={highlight=h} self.records[object]=row
    end
    if row.highlight then U.set(row.highlight,"OutlineColor",colour) U.set(row.highlight,"Enabled",true) end
    row.showTag=labels==true
    if labels and part then
        if not row.tag then
            local tag=Instance.new("BillboardGui") tag.AlwaysOnTop=true tag.Size=UDim2.fromOffset(180,20) tag.StudsOffsetWorldSpace=Vector3.new(0,2.5,0) tag.LightInfluence=0 tag.MaxDistance=500
            tag.Parent=self.folder
            local label=Instance.new("TextLabel") label.Size=UDim2.fromScale(1,1) label.BackgroundTransparency=1 label.Font=Enum.Font.GothamMedium label.TextSize=12
            label.TextStrokeTransparency=0.35 label.TextStrokeColor3=Color3.new(0,0,0) label.Parent=tag row.tag=tag row.label=label
        end
        U.set(row.tag,"Adornee",part) U.set(row.tag,"Enabled",true) U.set(row.label,"Text",text) U.set(row.label,"TextColor3",colour)
    elseif row.tag then U.set(row.tag,"Enabled",false) end
end
function Visuals:update(context,config,navigation,glass)
    if self.suspended then return end
    local seen={}
    local inGame=context.round~="" and context.round~="Lobby" and context.alive~=false
    if config.players>0 and inGame then
        local nearby={}
        for _,person in ipairs(context:people()) do
            local part=U.find(person.Character,"HumanoidRootPart")
            if part then nearby[#nearby+1]={person=person,distance=context.root and (part.Position-context.root.Position).Magnitude or 0} end
        end
        table.sort(nearby,function(a,b) return a.distance<b.distance end)
        local shown=0
        for _,candidate in ipairs(nearby) do
            if shown>=(self.limit or config.visualLimit or 12) then break end
            local person=candidate.person
            local c=person.Character local part=U.find(c,"HumanoidRootPart")
            local guard=person:GetAttribute("IsGuard")==true
            local relevant=context:contestant(person) or config.guards and guard and context:living(person)
            local hunter=person:GetAttribute("IsHunter")==true
            local hider=person:GetAttribute("IsHider")==true
            if context.round=="HideAndSeek" and config.hnsFocus==1 then relevant=relevant and (context.hider and hunter or context.hunter and hider) end
            if person~=context.player and relevant and part and (not context.root or (part.Position-context.root.Position).Magnitude<=config.distance) then
                local hum=c:FindFirstChildOfClass("Humanoid")
                local colour=hum and Logic.health(hum.Health,hum.MaxHealth) or yellow
                if config.roleColours and context.round=="HideAndSeek" then
                    if hunter then colour=red elseif hider then colour=blue elseif guard then colour=yellow end
                end
                local names=(config.players==2 or context.round=="HideAndSeek" and config.hnsNames) and candidate.distance<=180 and shown<6
                shown+=1
                self:mark(c,U.find(c,"Head") or part,person.Name,colour,names,seen)
            end
        end
    end
    if glass and config.glass>0 then
        local nearest={}
        for _,tile in ipairs(glass.rows) do
            if tile.kind~="broken" and tile.part.Parent then
                tile.visualDistance=context.root and (tile.part.Position-context.root.Position).Magnitude or 0
                nearest[#nearest+1]=tile
            end
        end
        table.sort(nearest,function(a,b)
            if (a.next==true)~=(b.next==true) then return a.next==true end
            return a.visualDistance<b.visualDistance
        end)
        for i,tile in ipairs(nearest) do
            if i>(self.objectLimit or 18) then break end
            local colour=tile.kind=="clear" and green or tile.kind=="break" and red or yellow
            self:mark(tile.object,tile.part,tile.text,colour,config.glass==2 or tile.next==true,seen)
            local row=self.records[tile.object]
            if row and row.highlight then U.set(row.highlight,"OutlineTransparency",tile.next and 0 or 0.08) end
        end
    end
    for _,row in ipairs(navigation.mingle) do self:mark(row.object,row.part,row.text,row.good and green or yellow,true,seen,true) end
    for i,row in ipairs(navigation.hns) do if i>8 then break end self:mark(row.object,row.part,row.text,row.good and green or row.exit and yellow or red,config.objectNames,seen) end
    for object,row in pairs(self.records) do
        if not seen[object] or not object.Parent then if row.highlight then row.highlight:Destroy() end if row.tag then row.tag:Destroy() end self.records[object]=nil end
    end
end
function Visuals:suspend(paused)
    if self.suspended==paused then return end self.suspended=paused
    if not paused then return end
    for _,row in pairs(self.records) do
        if row.highlight then U.set(row.highlight,"Enabled",not paused) end
        if row.tag then U.set(row.tag,"Enabled",not paused and row.showTag==true) end
    end
end
function Visuals:Destroy() if self.folder then self.folder:Destroy() end self.records={} end
return Visuals

end)()
-- Ink Game v4 lazy engine. This module is not downloaded or compiled in SAFE mode.
-- All gameplay connections, indexes, simulated input and world visuals are opt-in and fully disposable.
local Engine={}
function Engine.start(host)
    if type(host)~="table" or type(host.settings)~="table" or type(host.publish)~="function" then
        return nil,"Invalid v4 host contract"
    end
    if game.GameId~=7008097940 or not host.alive then return nil,"Not current Ink Game" end
    local Players=game:GetService("Players")
    local World=game:GetService("Workspace")
    local Rep=game:GetService("ReplicatedStorage")
    local UserInput=game:GetService("UserInputService")
    local Run=game:GetService("RunService")
    local Actions=game:GetService("ContextActionService")
    local Http=game:GetService("HttpService")
    local player=Players.LocalPlayer
    if not player then return nil,"Local player unavailable" end
    local config=host.settings
    -- No disk writes, no background client console transport and no sync JSON encoding.
    -- Small bounded in-memory event counts for after-the-fact diagnosis.
    local events,byName={},{}
    local telemetry={enabled=true}
    function telemetry:record(name,event,details)
        local label=tostring(name)..":"..tostring(event)
        byName[label]=(byName[label] or 0)+1
        if #events>=64 then table.remove(events,1) end
        events[#events+1]={t=os.clock(),name=label}
    end
    function telemetry:beginBoundary() return nil end
    function telemetry:endBoundary() end
    function telemetry:snapshot() end

    local sender=Sender.new(type(getgenv)=="function" and getgenv() or _G,UserInput,game,telemetry)
    local context=Context.new(World,Rep,Players,player,Http)
    local qte=QTE.new(sender,telemetry)
    local cookie=Cookie.new(World,Rep,game:GetService("GuiService"),sender,telemetry)
    local checks=Checks.new(sender,telemetry)
    checks.externalPump=true
    local assists=Assists.new(World,Rep,sender,telemetry,Actions)
    local navigation=Navigation.new(World,telemetry)
    navigation.externalPump=true
    local glass=Glass.new(World)
    local visuals=nil
    local state={running=true,started=os.clock(),mode="idle",round="Lobby",events=events,counts=byName,
        errors={},quarantined={},tickCount=0,lastCost=0,lastFrameMs=0,maxFrameMs=0,maxCycleMs=0,slowCycles=0,peakAdapterMs=0,
        input=sender,config=config}
    local connections={}
    local function on(signal,callback)
        if not signal then return end
        local con=signal:Connect(callback)
        connections[#connections+1]=con
        return con
    end
    local lastContext,lastScheduler,lastAssist,lastChecks,lastCookie,lastQte=-20,-20,-20,-20,-20,-20
    local lastWorld,lastIndex,lastPrepare,lastCamera,lastPublish=-20,-20,-20,-20,-20
    local round,match=nil,false
    local pauseUntil=0
    local lastFrame=0
    local slowCounts,blocked={},{}
    local severeTimes={}
    local cycleBudget=0.0036
    local function rememberSevere()
        local now=os.clock()
        severeTimes[#severeTimes+1]=now
        while #severeTimes>0 and severeTimes[1]<now-10 do table.remove(severeTimes,1) end
        return #severeTimes
    end
    local workBudget={world=0.014,visuals=0.010,prepare=0.007,index=0.004,camera=0.005,
        assists=0.012,checks=0.009,cookie=0.011,qte=0.009}
    local noncritical={world=true,visuals=true,prepare=true,index=true,camera=true}
    local function call(name,callback,...)
        local now=os.clock()
        if blocked[name] and now<blocked[name] then return false end
        local before=now
        local ok,value=pcall(callback,...)
        local elapsed=os.clock()-before
        state.lastCost=elapsed*1000
        state.peakAdapterMs=math.max(state.peakAdapterMs,state.lastCost)
        if elapsed>(workBudget[name] or 0.014) then
            slowCounts[name]=(slowCounts[name] or 0)+1
            if elapsed>0.06 and rememberSevere()>=3 then
                state.emergency="Repeated long-running helper calls"
            end
            if noncritical[name] and slowCounts[name]>=2 then
                blocked[name]=os.clock()+8
                state.quarantined[name]=blocked[name]
                slowCounts[name]=0
                telemetry:record("scheduler","module_paused",{name=name})
            end
        else slowCounts[name]=math.max(0,(slowCounts[name] or 0)-1) end
        if not ok then
            state.errors[name]=(state.errors[name] or 0)+1
            blocked[name]=os.clock()+math.min(30,2*(state.errors[name]))
            telemetry:record("scheduler","module_failed",{name=name})
            return false
        end
        return true,value
    end
    local function release()
        assists:brake(false)
        for _,owner in ipairs({"qte","cookie","tug","recovery","pentathlon","breathing","balance","jump","antiidle"}) do
            sender:releaseOwner(owner)
        end
    end
    function state:pauseInput()
        if not self.running then return end
        release()
        cookie:stop("Menu or text focus · input paused")
        self.inputPaused=true
    end
    local function dropVisuals()
        if visuals then visuals:Destroy() visuals=nil end
    end
    local function leaveRound()
        release()
        cookie:stop("Idle until match")
        cookie.outline=nil
        cookie.index:setRoots({})
        qte:bind(nil)
        checks.index:setRoots({})
        checks.worldIndex:setRoots({})
        navigation.index:setRoots({})
        glass.index:setRoots({})
        dropVisuals()
        navigation.mingle={}
        navigation.hns={}
        glass.rows={}
        state.mode="idle"
    end
    function state:stop()
        if not self.running then return end
        self.running=false
        -- Cleanup must continue even if a game object was destroyed mid-match.
        pcall(leaveRound)
        for _,con in ipairs(connections) do pcall(function() con:Disconnect() end) end
        connections={}
        for _,part in ipairs({qte,cookie,checks,assists,navigation,glass}) do
            pcall(function() part:Destroy() end)
        end
        pcall(function() sender:Destroy() end)
        if state.zoomApplied and player.CameraMaxZoomDistance==state.zoomApplied then
            player.CameraMaxZoomDistance=state.zoomBefore
        end
        if state.camera and state.originalFov and state.camera.Parent and
          math.abs(state.camera.FieldOfView-state.appliedFov)<0.05 then
            state.camera.FieldOfView=state.originalFov
        end
        if host.engine==state then host.engine=nil end
        host.publish("safe",self.emergency or "Gameplay helpers unloaded")
    end
    local function cameraWork()
        -- Disabling a camera option restores only our own previously applied change.
        -- Do not disturb the game's cutscene camera or third-party preferences.
        if not config.zoom and state.zoomApplied then
            if player.CameraMaxZoomDistance==state.zoomApplied then
                player.CameraMaxZoomDistance=state.zoomBefore
            end
            state.zoomApplied=nil
            state.zoomBefore=nil
        end
        if not config.fovEnabled and state.camera and state.appliedFov then
            if state.camera.Parent and math.abs(state.camera.FieldOfView-state.appliedFov)<0.05 then
                state.camera.FieldOfView=state.originalFov
            end
            state.appliedFov=nil
            state.originalFov=nil
            state.camera=nil
        end
        if not config.zoom and not config.fovEnabled then return end
        local camera=World.CurrentCamera
        if not camera or camera.CameraType~=Enum.CameraType.Custom then return end
        local sharedEnv=type(shared)=="table" and shared or nil
        if sharedEnv and sharedEnv.IsInCutscene then return end
        if config.zoom then
            if not state.zoomApplied then state.zoomBefore=player.CameraMaxZoomDistance end
            local desired=math.max(state.zoomBefore or 40,512)
            if player.CameraMaxZoomDistance~=desired then player.CameraMaxZoomDistance=desired end
            state.zoomApplied=desired
        end
        if config.fovEnabled then
            if state.camera~=camera then
                state.camera=camera
                state.originalFov=camera.FieldOfView
                state.appliedFov=nil
            end
            if math.abs(camera.FieldOfView-config.fov)>0.05 then
                camera.FieldOfView=config.fov
                state.appliedFov=config.fov
            end
        end
    end
    local subscribed={}
    local function subscribe()
        for _,root in ipairs({U.find(Rep,"Remotes"),U.find(player.Character,"Remotes")}) do
            for _,name in ipairs({"Effects","EffectsUnreliable","LunchboxRecovery","JumpRopeRating"}) do
                local remote=U.find(root,name)
                if remote and not subscribed[remote] then
                    local signal=U.get(remote,"OnClientEvent")
                    if signal then
                        subscribed[remote]=true
                        on(signal,function(packet)
                            if not state.running or not host.alive then return end
                            call("feedback",function()
                                assists:effect(packet)
                                navigation:effect(packet)
                                glass:effect(packet)
                                checks:feedback(name,packet)
                            end)
                        end)
                    end
                end
            end
        end
    end
    on(player.CharacterAdded,function()
        task.defer(function() if state.running then subscribe() end end)
    end)
    on(UserInput.InputBegan,function(event)
        if not state.running then return end
        sender:observe(event,"begin")
        if not sender.injecting and event.KeyCode==Enum.KeyCode.Q then assists:manual(event.KeyCode) end
    end)
    on(UserInput.InputChanged,function(event) if state.running then sender:observe(event,"change") end end)
    on(UserInput.InputEnded,function(event) if state.running then sender:observe(event,"end") end end)
    on(UserInput.WindowFocusReleased,function()
        sender:setFocused(false)
        cookie:stop("Unfocused")
        assists:brake(false)
    end)
    on(UserInput.WindowFocused,function() sender:setFocused(true) end)
    on(player.Idled,function()
        if not state.running or not host.alive or not config.antiidle or not sender.focused
          or host.menuOpen or UserInput:GetFocusedTextBox() or qte.busy or cookie.holding then return end
        -- Never hold an injected mouse button during idle. The earlier hub's
        -- stuck-release path was a plausible contributor to its hangs.
        -- VirtualUser performs a bounded idle gesture without an owned key lease.
        local ok=pcall(function()
            local virtual=game:GetService("VirtualUser")
            virtual:CaptureController()
            virtual:ClickButton2(Vector2.new(0,0))
        end)
        if ok then telemetry:record("antiidle","idle_gesture",{}) end
    end)
    subscribe()
    local function indexWork()
        local indexes={checks.index,checks.worldIndex,navigation.index,glass.index}
        local processed=0
        for _,index in ipairs(indexes) do
            if not index.complete then
                index:step(20,0.00018)
                processed+=1
                if processed>=2 then break end
            end
        end
    end
    local function visualWork()
        if not config.overlays or (config.players==0 and config.glass==0 and not config.mingle and not config.hns) then
            dropVisuals()
            return
        end
        if not visuals then
            visuals=Visuals.new(World)
            visuals.limit=math.min(12,config.visualLimit or 8)
            visuals.objectLimit=12
        end
        visuals.limit=math.min(os.clock()<pauseUntil+6 and 6 or 12,config.visualLimit or 8)
        visuals:suspend(os.clock()<pauseUntil)
        if os.clock()>=pauseUntil then visuals:update(context,config,navigation,glass) end
    end
    on(Run.Heartbeat,function(dt)
        if not state.running or not host.alive or host.engine~=state then return end
        if state.emergency then state:stop() return end
        local cycleStarted=os.clock()
        local now=cycleStarted
        local function budgetAvailable()
            return os.clock()-cycleStarted < cycleBudget
        end
        state.tickCount+=1
        -- Retry pending releases at frame cadence while there is anything held;
        -- this is constant-time on the usual zero-input path.
        if next(sender.held) then sender:tick() end
        if type(dt)=="number" and dt>0 then
            state.lastFrameMs=dt*1000
            state.maxFrameMs=math.max(state.maxFrameMs,state.lastFrameMs)
            if dt>0.15 then
                pauseUntil=math.max(pauseUntil,now+8)
                state.mode="recovering"
                if visuals then visuals:suspend(true) end
                if dt>=0.45 and rememberSevere()>=3 then
                    state.emergency="Repeated severe frame stalls · safety unload"
                    state:stop()
                    return
                end
            end
        end
        -- Single scheduler callback; no RenderStepped hook, no per-frame console packets.
        local idle=not match
        if now-lastScheduler < (idle and 0.45 or 1/45) then return end
        lastScheduler=now
        local contextOK=call("context",context.poll,context,true)
        if not contextOK then
            if (state.errors.context or 0)>=5 then
                state.emergency="Repeated round-state errors · safe unload"
                state:stop()
            end
            return
        end
        local isMatch=context.started==true and context.round~="" and context.round~="Lobby"
        if isMatch~=match or (isMatch and round~=context.round) then
            leaveRound()
            match=isMatch
            round=isMatch and context.round or "Lobby"
            if match then state.mode="active" subscribe() end
        end
        state.round=round or "Lobby"
        -- All gameplay subsystems stay idle in the lobby, including ESP creation.
        if not match then
            if now-lastPublish>=1.5 then
                lastPublish=now host.publish("active","Waiting for the next round · no lobby scanning")
            end
            return
        end
        sender:tick()
        local interactionBlocked=host.menuOpen or UserInput:GetFocusedTextBox()~=nil
        if interactionBlocked then
            if not state.inputPaused then state:pauseInput() end
        else
            state.inputPaused=false
            -- Fast native checks take priority; lower-priority work is shed when
            -- this tick has already spent the configured CPU budget.
            if now-lastQte>=1/40 then
                lastQte=now
                call("qte",qte.poll,qte,context,config.qte)
            end
            if context.round=="Dalgona" then
                if now-lastCookie>=1/30 and budgetAvailable() then
                    lastCookie=now
                    call("cookie",cookie.step,cookie,context,config.cookie,false,qte.busy)
                end
            else cookie:stop("Waiting for Dalgona") end
            if now-lastChecks>=1/30 and budgetAvailable() then
                lastChecks=now
                call("checks",checks.step,checks,context,config,qte.busy,false)
            end
            if now-lastAssist>=1/30 and budgetAvailable() then
                lastAssist=now
                call("assists",assists.step,assists,context,config,qte.busy,cookie,checks)
            end
        end
        if not interactionBlocked and now-lastPrepare>=0.4 and budgetAvailable() then
            lastPrepare=now
            call("prepare",function() navigation:prepare(context,config);glass:prepare(context,config) end)
        end
        if not interactionBlocked and now-lastIndex>=0.04 and now>=pauseUntil and budgetAvailable() then
            lastIndex=now call("index",indexWork)
        end
        if not interactionBlocked and now-lastWorld>=0.75 and now>=pauseUntil and budgetAvailable() then
            lastWorld=now
            call("world",function() navigation:update(context,config); glass:update(context,config) end)
            if budgetAvailable() then call("visuals",visualWork) end
        end
        if now-lastCamera>=1 and budgetAvailable() then
            lastCamera=now call("camera",cameraWork)
        end
        local cycleCost=os.clock()-cycleStarted
        state.maxCycleMs=math.max(state.maxCycleMs,cycleCost*1000)
        if cycleCost>cycleBudget then state.slowCycles+=1 end
        if now-lastPublish>=1 then
            lastPublish=now
            state.mode=now<pauseUntil and "recovering" or "active"
            -- The compact match HUD should say what matters now, not only report
            -- a frame time. All cues come from observed client state and are hints,
            -- never declarations of a server-accepted result.
            local hint="Monitoring native round state"
            if qte.busy then hint="QTE · "..tostring(qte.status or "Reading the prompt")
            elseif context.round=="Dalgona" then
                hint=tostring(cookie.status or "Reading cookie").." · "..tostring(assists.status.breathing or "Fear status unknown")
            elseif context.round=="TugOfWar" then hint=tostring(checks.status.tug or "Watching native checks")
            elseif context.round=="Pentathlon" then hint=tostring(checks.status.pentathlon or "Watching minigame")
            elseif context.round=="JumpRope" then hint=tostring(assists.status.balance or "Watching rope balance")
            elseif context.round=="GlassBridge" then hint=tostring(glass.status or "Classifying replicated panels")
            elseif context.round=="Mingle" then hint=tostring(navigation.status.mingle or "Reading room occupancy")
            elseif context.round=="HideAndSeek" then hint=tostring(navigation.status.hns or "Reading live doors")
            elseif context.round=="RedLightGreenLight" then hint=tostring(assists.status.redlight or "Read the traffic light") end
            if navigation.threat and context.root then
                local d=math.floor(navigation.threat.distance+0.5)
                if context.round~="Dalgona" and context.round~="GlassBridge" then
                    hint=("Nearby threat %d studs · %s"):format(d,hint)
                end
            end
            host.publish(now<pauseUntil and "recovering" or "active",
                (tostring(context.round).." · "..hint):sub(1,112))
        end
    end)
    -- Public in-memory diagnostics; no network or disk transport.
    function state:diagnostics()
        local held=0
        for _ in pairs(sender.held) do held+=1 end
        local function clean(text)
            if type(text)~="string" then return "Waiting" end
            return text:sub(1,115)
        end
        return {
            status=self.mode,round=self.round,maxFrameMs=self.maxFrameMs,
            maxCycleMs=self.maxCycleMs,slowCycles=self.slowCycles,
            peakAdapterMs=self.peakAdapterMs,lastCostMs=self.lastCost,
            errors=self.errors,quarantined=self.quarantined,
            events=self.counts,ticks=self.tickCount,input=held.." held key(s)",
            qte={status=clean(qte.status),detected=qte.inputs,passes=qte.passes,
                 failures=qte.failures,busy=qte.busy==true},
            cookie={status=clean(cookie.status),completed=cookie.completed},
            checks={tug=clean(checks.status.tug),recovery=clean(checks.status.recovery),
                    pentathlon=clean(checks.status.pentathlon),ddakji=clean(checks.status.ddakjiGuide)},
            assists={breathing=clean(assists.status.breathing),balance=clean(assists.status.balance),
                     jump=clean(assists.status.jump),redlight=clean(assists.status.redlight)},
            navigation={mingle=clean(navigation.status.mingle),hns=clean(navigation.status.hns),
                        map=clean(navigation.mapName),threat=navigation.threat and
                        math.floor(navigation.threat.distance+0.5) or nil},
            glass={status=clean(glass.status),nextVerified=glass.nextPart~=nil},
            world={visuals=visuals~=nil,playerLimit=visuals and visuals.limit or 0,
                   cookieIndex=cookie.index.count,hnsIndex=navigation.index.count,
                   glassIndex=glass.index.count}
        }
    end
    host.publish("active","Helpers activated · waiting for current round")
    return state
end
return Engine

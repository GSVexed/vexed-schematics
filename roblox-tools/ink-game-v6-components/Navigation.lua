-- Vexed Ink V6 module Navigation / 6.1.0.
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
local Checks=deps.Checks
local Assists=deps.Assists
local Glass=deps.Glass
local Visuals=deps.Visuals
local Engine=deps.Engine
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
end

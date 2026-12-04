-- Visual only: current KillerConfig threshold plus KillerProximity eligibility.
-- killercarry identifies a pickup track, not a fixed animation/server duration.
local ShieldGuide={}
local function number(n) return type(n)=="number" and n==n and math.abs(n)<math.huge end
local function flat(v) return Vector3.new(v.X,0,v.Z) end
function ShieldGuide.bodyState(character,threshold)
    if not character or not character.Parent or character:GetAttribute("IsHooked") then return nil end
    local hum,root=character:FindFirstChildOfClass("Humanoid"),character:FindFirstChild("HumanoidRootPart")
    local progress=character:GetAttribute("HookedProgress")
    if not hum or not root or not root:IsA("BasePart") or not number(hum.Health) or hum.Health<=0
        or (progress~=nil and (not number(progress) or progress<2)) then return nil end
    if character:GetAttribute("IsCarried")==true then return "CARRIED",root end
    if number(threshold) and threshold>0 and hum.Health<=threshold then return "BODY",root end
end
function ShieldGuide.carrier(body,killers)
    local found=nil
    for _,name in ipairs({"HumanoidRootPart","UpperTorso","LowerTorso","Torso"}) do
        local part=body:FindFirstChild(name)
        if part and part:IsA("BasePart") then
            local ok,joints=pcall(part.GetJoints,part)
            if ok then for index,joint in ipairs(joints) do
                if index>24 then break end
                if joint:IsA("JointInstance") or joint:IsA("WeldConstraint") then
                    local other=joint.Part0==part and joint.Part1 or joint.Part1==part and joint.Part0
                    if other then for _,candidate in ipairs(killers) do
                        if candidate.character:GetAttribute("IsCarrying")==true
                            and other:IsDescendantOf(candidate.character) then
                            if found and found~=candidate then return nil end
                            found=candidate
                        end
                    end end
                end
            end end
        end
    end
    return found
end
function ShieldGuide.pickup(character)
    local raw=character:GetAttribute("killercarry")
    local id=raw and tostring(raw):match("(%d+)$")
    local hum=character:FindFirstChildOfClass("Humanoid")
    local animator=hum and hum:FindFirstChildOfClass("Animator")
    if not id or not animator then return false end
    for index,track in ipairs(animator:GetPlayingAnimationTracks()) do
        if index>16 then break end
        if track.IsPlaying and track.Looped~=true and number(track.Speed) and track.Speed>0 and track.Animation
            and tostring(track.Animation.AnimationId):match("(%d+)$")==id then
            local remaining=number(track.Length) and track.Length>0 and number(track.TimePosition)
                and track.TimePosition>=0 and track.TimePosition<=track.Length
                and (track.Length-track.TimePosition)/track.Speed or nil
            return true,remaining
        end
    end
    return false
end
-- Compare two observed/local clocks, never invent a shorter server stun gate.
-- The margin covers our measured one-way ping plus a small observation budget;
-- it is not the killer's unknown latency or a guaranteed release window.
function ShieldGuide.pickupWindow(remaining,age,arrival,ping)
    if not number(remaining) or remaining<0 or remaining>10 then return "UNKNOWN",nil,nil end
    age=number(age) and age>=0 and age<37 and age or 0
    local ready=math.max(0,3-age)
    local contact=number(arrival) and arrival>=0 and arrival<=10 and arrival or 0
    local margin=.12+(number(ping) and math.clamp(ping,0,.45) or .06)
    local available=math.max(0,remaining-margin)
    local impact=math.max(ready,contact)
    if impact>available then
        return "PRECHARGE NEEDED",impact-available,ready
    end
    return contact>0 and "CONTACT WINDOW ESTIMATE" or "READY WINDOW ESTIMATE",available-impact,ready
end
-- Before a carry weld exists, associate only a real playing pickup beside one
-- unique downed body. Two nearby bodies are deliberately ambiguous.
function ShieldGuide.nearbyPickup(body,killers,bodies)
    local found,left
    for _,killer in ipairs(killers) do
        local delta=killer.root.Position-body.root.Position
        if flat(delta).Magnitude<=7 and math.abs(delta.Y)<=3.5 then
            local seen,remaining=ShieldGuide.pickup(killer.character)
            if seen and number(remaining) and remaining>0 then
                for _,other in ipairs(bodies) do
                    if other~=body and other.kind=="BODY"
                        and (other.root.Position-killer.root.Position).Magnitude<=7 then return nil end
                end
                if found then return nil end
                found,left=killer,remaining
            end
        end
    end
    return found,left
end
-- Three-second run-up is a placement heuristic, not an early stun.
-- Using the captured 10 -> 17 studs/s native client speed profile:
-- 4s ramp -> ~37.875 studs by 3s, 3s -> 40.5, 2s -> 44.
-- These are ideal local straight-line integrals, not server acceptance.
function ShieldGuide.rampTravel(seconds,ramp)
    if not number(seconds) or seconds<0 or seconds>35 then return nil end
    ramp=number(ramp) and math.clamp(ramp,1.5,4) or 4
    local active=math.min(seconds,ramp)
    return 10*active+7*active*active/(2*ramp)
        +math.max(0,seconds-ramp)*17
end
function ShieldGuide.estimate(origin,target,relativeVelocity,blocked)
    local delta=target-origin
    local distance=flat(delta).Magnitude
    if not number(distance) or not number(delta.Y) then return "PATH UNKNOWN" end
    if math.abs(delta.Y)>3.5 then return "HEIGHT MISMATCH",nil,distance,delta.Y end
    if blocked==nil then return "PATH UNKNOWN",nil,distance,delta.Y end
    if blocked then return "ROUTE BLOCKED",nil,distance,delta.Y end
    local closing=distance>.1 and flat(relativeVelocity):Dot(flat(delta)/distance) or 0
    local eta=number(closing) and closing>1 and closing<=65 and distance/closing<=10 and distance/closing or nil
    return "STRAIGHT-LINE ESTIMATE",eta,distance,delta.Y
end
-- Integrate the remaining normal ramp, calibrated to measured movement.
-- No assumed percentage buff, unrequested boost or four-second burst.
-- The target's radial movement and bounded turn time remain estimates.
function ShieldGuide.arrival(distance,awaySpeed,age,ramp,physical,headingDot,turnRate)
    if not number(distance) or distance<0 or distance>120 or not number(awaySpeed)
        or not number(age) or age<0 or not number(ramp) then return nil end
    ramp=math.clamp(ramp,1.5,4)
    local initial=10+7*math.clamp(age/ramp,0,1)
    local ratio=number(physical) and physical>=3 and math.clamp(physical/initial,.35,1.07) or 1
    local charged=number(physical) and physical>=20 and physical<=24
    local turn=number(headingDot) and math.acos(math.clamp(headingDot,-1,1))
        /math.rad(number(turnRate) and math.clamp(turnRate,80,240) or 160) or 0
    local left=math.max(0,distance-3)
    if left==0 then return 0 end
    for step=1,120 do
        local t=step*.05
        local speed=charged and physical or (10+7*math.clamp((age+t)/ramp,0,1))*ratio
        local alignment=turn>0 and math.clamp(t/turn,0,1) or 1
        local closing=speed*alignment-math.clamp(awaySpeed,-24,24)
        left-=closing*.05
        if left<=0 then return t end
    end
    return nil
end
function ShieldGuide.mount(hub)
    local scope,S=hub.scope:child(),hub.S
    local self={next=0,nextLog=0,stage="waiting-shield",target=nil,scope=scope,config=nil,serverConfirmed=false,
        runupReference=ShieldGuide.rampTravel(3,4)}
    local params=RaycastParams.new()
    params.FilterType,params.IgnoreWater,params.RespectCanCollide=Enum.RaycastFilterType.Exclude,true,true
    function self:mountModule() self.config=hub:module("Killers.KillerConfig") end
    function self:clear(stage)
        if self.gui then self.gui:Destroy() self.gui,self.label=nil,nil end
        self.stage,self.target,self.targetKind,self.route,self.eta,self.readiness=stage,nil,nil,nil,nil,nil
        self.nativeRushAge,self.stockReferenceRemaining,self.localCueReady=nil,nil,nil
        self.pickupRemaining,self.arrivalBasis=nil,nil
    end
    function self:status()
        return {stage=self.stage,targetKind=self.targetKind,route=self.route,eta=self.eta,
            readiness=self.readiness,runupReference=self.runupReference,serverConfirmed=false,
            nativeRushAge=self.nativeRushAge,stockReferenceRemaining=self.stockReferenceRemaining,
            localCueReady=self.localCueReady,
            pickupRemaining=self.pickupRemaining,arrivalBasis=self.arrivalBasis,
            advice="Pre-charge at least three seconds before impact; early server stun unverified"}
    end
    function self:pickupWindow(remaining,arrival,now)
        local rush=hub.shieldCharge and hub.shieldCharge.rush
        local character=hub.player.Character
        local age
        if rush and rush.character==character and rush.ackAt and not rush.ended then
            age=math.max(0,now-rush.ackAt)
            if type(hub.shieldCharge.readNativeTiming)=="function" then
                local ok,state=pcall(hub.shieldCharge.readNativeTiming,hub.shieldCharge,rush,now)
                if ok and type(state)=="table" and number(state.rushAge) and state.rushAge>=0 and state.rushAge<37 then
                    age=state.rushAge
                end
            end
        end
        local ok,ping=pcall(hub.player.GetNetworkPing,hub.player)
        local state,slack,ready=ShieldGuide.pickupWindow(remaining,age,arrival,ok and ping or nil)
        return state,slack,ready,age
    end
    function self:step(now)
        if not scope.alive or now<self.next then return end
        self.next=now+.2 -- Five Hz; one selected route, no workspace/NPC scan.
        local character=hub.player.Character
        local root=character and character:FindFirstChild("HumanoidRootPart")
        local shield=character and character:FindFirstChild("Riot Shield")
        if not hub.cfg.assist.shieldGuide then self:clear("disabled") return end
        if not root or not shield or not hub:roundActive() or Rules.role(hub.player)~="survivors" then
            self:clear("waiting-shield") return
        end
        local rush=hub.shieldCharge and hub.shieldCharge.rush
        local locked=rush and rush.character==character and rush.ackAt and not rush.ended
            and now>=rush.ackAt and now-rush.ackAt<=37
        local candidates,killers={},{}
        local threshold=self.config and self.config.SURVIVOR_HEALTH_THRESHOLD
        for _,player in ipairs(S.Players:GetPlayers()) do
            local c=player.Character
            if player~=hub.player and c and c.Parent and not player:GetAttribute("IsDead")
                and not player:GetAttribute("HasEscaped") then
                local role=Rules.role(player)
                if role=="survivors" then
                    local kind,anchor=ShieldGuide.bodyState(c,threshold)
                    if kind and (anchor.Position-root.Position).Magnitude<=120 then
                        candidates[#candidates+1]={character=c,root=anchor,kind=kind}
                    end
                elseif role=="killer" then
                    local anchor=c:FindFirstChild("HumanoidRootPart")
                    if anchor then killers[#killers+1]={character=c,root=anchor} end
                end
            end
        end
        local selected,nearest=nil,math.huge
        for _,candidate in ipairs(candidates) do
            if candidate.character==self.target then selected=candidate break end
            local distance=(candidate.root.Position-root.Position).Magnitude
            if (not locked or not self.target) and distance<nearest then selected,nearest=candidate,distance end
        end
        if not selected then
            local previous=self.target
            self:clear(locked and previous and "target-lost" or "waiting-body")
            if locked then self.target=previous end -- Never jump bodies mid-rush.
            return
        end
        self.target=selected.character
        local carrier=selected.kind=="CARRIED" and ShieldGuide.carrier(selected.character,killers) or nil
        local anchor=carrier and carrier.root or selected.root
        local pickupSeen,pickupRemaining=false,nil
        if carrier then pickupSeen,pickupRemaining=ShieldGuide.pickup(carrier.character) end
        if not carrier and selected.kind=="BODY" then
            local pickupKiller,left=ShieldGuide.nearbyPickup(selected,killers,candidates)
            if pickupKiller then carrier,pickupSeen,pickupRemaining=pickupKiller,true,left anchor=carrier.root end
        end
        self.targetKind=pickupSeen and "PICKUP OBSERVED" or selected.kind
        self.pickupRemaining=pickupRemaining
        self.stage=self.targetKind=="BODY" and "body" or self.targetKind=="CARRIED" and "carried" or "pickup-observed"
        params.FilterDescendantsInstances={character,selected.character,carrier and carrier.character or selected.character}
        local delta=flat(anchor.Position-root.Position)
        local ok,hit=pcall(S.Workspace.Raycast,S.Workspace,root.Position,delta,params)
        local blocked=ok and hit~=nil or not ok and nil
        self.route,self.eta,self.distance,self.height=ShieldGuide.estimate(root.Position,anchor.Position,
            root.AssemblyLinearVelocity-anchor.AssemblyLinearVelocity,blocked)
        local selectedRamp=hub.cfg.assist.shieldFastRamp
            and (hub.cfg.assist.shieldRampSeconds or 2) or 4
        self.runupReference=ShieldGuide.rampTravel(3,selectedRamp)
        self.readiness="3s native reference; server stun unverified"
        self.nativeRushAge,self.stockReferenceRemaining,self.localCueReady=nil,nil,nil
        if hub.shieldCharge and hub.shieldCharge.profileVerified then
            -- Use the exact live client rush start when its native controller
            -- can be read. RushResult arrival is ~80-110ms later in the
            -- recorded rc40 match, so ACK age is only a fallback estimate.
            -- Neither clock is a measured authoritative server stun timer.
            local native
            if locked and type(hub.shieldCharge.readNativeTiming)=="function" then
                local ok,state=pcall(hub.shieldCharge.readNativeTiming,hub.shieldCharge,rush,now)
                if ok and type(state)=="table" and number(state.rushAge)
                    and state.rushAge>=0 and state.rushAge<37 then native=state end
            end
            local age=locked and (native and native.rushAge
                or math.max(0,now-rush.ackAt)) or nil
            if self.route=="STRAIGHT-LINE ESTIMATE" and delta.Magnitude>.1
                and root.CFrame and root.CFrame.LookVector then
                local physical=flat(root.AssemblyLinearVelocity).Magnitude
                local away=flat(anchor.AssemblyLinearVelocity):Dot(delta.Unit)
                local look=flat(root.CFrame.LookVector)
                local facing=look.Magnitude>.1 and look.Unit:Dot(delta.Unit) or nil
                self.eta=ShieldGuide.arrival(delta.Magnitude,away,age or 0,selectedRamp,
                    locked and physical or nil,facing,hub.cfg.assist.shieldHomingTurnRate)
                self.arrivalBasis=locked and physical>=3 and "observed-speed-and-native-ramp"
                    or "planned-native-ramp"
            else self.arrivalBasis=nil end
            local localTarget=locked and number(rush.target)
                and math.clamp(rush.target,1,3) or 3
            local remaining=age and math.max(0,3-age) or 3
            self.nativeRushAge=native and native.rushAge or nil
            self.stockReferenceRemaining=age and remaining or nil
            self.localCueReady=age and age>=localTarget or nil
            if age then
                if remaining<=0 then
                    self.readiness="3s native reference elapsed; stun unverified"
                elseif self.localCueReady and localTarget<3 then
                    self.readiness=string.format("BOOST INPUT %.1fs local; STUN REF 3s in ~%.1fs",
                        localTarget,remaining)
                elseif self.eta and self.eta+.15<remaining then
                    self.readiness=string.format("3s native reference ~%.1fs; contact may be early",
                        remaining)
                else
                    self.readiness=string.format("3s native reference ~%.1fs (estimate)",remaining)
                end
            elseif self.targetKind=="PICKUP OBSERVED" then
                self.readiness="Pickup seen; 3s rush reference needs earlier start"
            else
                self.readiness=string.format("3s native reference; ~%.0f-stud run-up; stun unverified",
                    self.runupReference)
            end
        end
        local parent=hub.player:FindFirstChildOfClass("PlayerGui")
        if not parent then return end
        if not self.gui then
            local gui,label=Instance.new("BillboardGui"),Instance.new("TextLabel")
            gui.Name,gui.AlwaysOnTop,gui.LightInfluence,gui.MaxDistance="VD_ShieldSaveGuide",true,0,120
            gui.Size,gui.StudsOffsetWorldSpace=UDim2.fromOffset(360,64),Vector3.new(0,3.5,0)
            label.Size,label.BackgroundTransparency,label.BorderSizePixel=UDim2.fromScale(1,1),1,0
            label.Font,label.TextSize,label.TextStrokeTransparency=Enum.Font.GothamMedium,12,.35
            label.TextColor3=Color3.fromRGB(242,204,132)
            label.Parent,gui.Parent=gui,parent
            self.gui,self.label=gui,label
        end
        self.gui.Adornee=anchor
        local eta=self.eta and string.format(" | ~%.1fs approach",self.eta) or ""
        local pickupNote=self.pickupRemaining and string.format(" | pickup ~%.1fs",self.pickupRemaining) or ""
        if self.pickupRemaining and self.eta and self.eta>self.pickupRemaining then
            pickupNote..="; may finish first"
        end
        local carry=self.targetKind=="CARRIED" and not carrier and " (carrier unknown)" or ""
        if pickupSeen then
            local state,slack=self:pickupWindow(pickupRemaining,self.eta,now)
            if state=="PRECHARGE NEEDED" then
                self.readiness=string.format("PICKUP MAY FINISH FIRST | ~%.1fs earlier charge needed",slack)
            elseif state~="UNKNOWN" then self.readiness=state.." | 3s reference; drop can cancel save" end
        elseif selected.kind=="BODY" and not locked and self.route=="STRAIGHT-LINE ESTIMATE" then
            for _,killer in ipairs(killers) do
                if (killer.root.Position-selected.root.Position).Magnitude<=10 then
                    self.readiness="PRE-CHARGE | killer near body; stun unverified"
                    break
                end
            end
        end
        self.label.Text=self.targetKind..carry..string.format(" | %.0f studs",self.distance or 0)
            .."\n"..self.route..eta..pickupNote.."\n"..self.readiness
        local key=self.stage..":"..self.route
        if key~=self.lastLog and now>=self.nextLog then
            self.lastLog,self.nextLog=key,now+1
            hub:record("shield.guide",{state=self.stage,route=self.route,distance=self.distance,height=self.height,
                approachEstimate=self.eta,carrierLinked=carrier~=nil,serverConfirmed=false,
                nativeRushAge=self.nativeRushAge,stockReferenceRemaining=self.stockReferenceRemaining,
                localCueReady=self.localCueReady,
                pickupRemaining=self.pickupRemaining,arrivalBasis=self.arrivalBasis,
                note="3s original stun reference is not a proven server timer"},false)
        end
        hub:cover("shieldGuide",self.stage)
    end
    scope:connect(hub.player.CharacterRemoving,function() self:clear("waiting-shield") end)
    scope:add(function() self:clear("disabled") end)
    return self
end
return ShieldGuide

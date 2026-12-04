-- Passive pickup warning from the killer's real, matching playing track.
-- No carrying flag is required: that flag can arrive after pickup starts.
local ShieldPickup={}
local function finite(n) return type(n)=="number" and n==n and math.abs(n)<math.huge end
function ShieldPickup.trackInfo(character,track)
    local raw=character and character:GetAttribute("killercarry")
    local id=raw and tostring(raw):match("(%d+)$")
    if not id or not track or not track.IsPlaying or track.Looped==true
        or not finite(track.Speed) or track.Speed<=0 or not track.Animation
        or tostring(track.Animation.AnimationId):match("(%d+)$")~=id then return nil end
    local left=finite(track.Length) and track.Length>0 and finite(track.TimePosition)
        and track.TimePosition>=0 and track.TimePosition<=track.Length
        and (track.Length-track.TimePosition)/track.Speed or nil
    return {remaining=left,time=finite(track.TimePosition) and track.TimePosition or nil}
end
function ShieldPickup.mount(hub)
    local scope,S=hub.scope:child(),hub.S
    local self={scope=scope,next=0,nextBindings=0,bindings={},active={},state="WAITING",count=0}
    local function eligible()
        local character=hub.player.Character
        local humanoid=character and character:FindFirstChildOfClass("Humanoid")
        local root=character and character:FindFirstChild("HumanoidRootPart")
        return hub.active and hub.cfg.assist.shieldGuide and hub:roundActive()
            and Rules.role(hub.player)=="survivors" and humanoid and humanoid.Health>0
            and not hub.player:GetAttribute("IsDead") and not hub.player:GetAttribute("HasEscaped")
            and not character:GetAttribute("IsCarried") and not character:GetAttribute("IsHooked")
            and not character:GetAttribute("IsDowned") and not character:GetAttribute("Dying")
            and character:FindFirstChild("Riot Shield") and root and root:IsA("BasePart") and root or nil
    end
    local function valid(player,character,animator)
        local humanoid=character and character:FindFirstChildOfClass("Humanoid")
        local root=character and character:FindFirstChild("HumanoidRootPart")
        return player~=hub.player and Rules.role(player)=="killer"
            and player.Character==character and character and character.Parent
            and not player:GetAttribute("IsDead") and not player:GetAttribute("HasEscaped")
            and not character:GetAttribute("IsDead") and humanoid and humanoid.Health>0
            and humanoid:FindFirstChildOfClass("Animator")==animator
            and root and root:IsA("BasePart") and root
    end
    function self:clear(why)
        self.selected,self.remaining,self.distance=nil,nil,nil
        self.state=why or "WAITING"
        if self.gui then self.gui.Enabled=false end
    end
    local function endPickup(player,entry,reason)
        if self.active[player]~=entry then return end
        self.active[player]=nil entry.scope:destroy()
        if reason=="native-track-stopped" or reason=="pickup-observation-timeout" or reason=="new-matching-track" then
            entry.binding.retired[entry.track]=true
        end
        hub:record("shield.pickup-ended",{reason=reason,observedSeconds=math.max(0,os.clock()-entry.at),
            authoritativePickupTime=false},false)
        if self.selected==entry then self:clear("PICKUP ENDED") end
    end
    local function observe(binding,track,source,now)
        local ownRoot=eligible()
        local root=valid(binding.player,binding.character,binding.animator)
        local info=root and ShieldPickup.trackInfo(binding.character,track)
        if not ownRoot or not info or (root.Position-ownRoot.Position).Magnitude>300 then return end
        if source=="native-animation-played" then binding.retired[track]=nil
        elseif binding.retired[track] then return end
        local current=self.active[binding.player]
        if current and current.track==track then return end
        if current and source=="playing-track-backfill" and ShieldPickup.trackInfo(binding.character,current.track) then return end
        if current then endPickup(binding.player,current,"new-matching-track") end
        local entry={player=binding.player,character=binding.character,animator=binding.animator,
            root=root,track=track,at=now,scope=binding.scope:child(),source=source,binding=binding}
        self.active[binding.player]=entry self.count+=1
        binding.pickupAt=now binding.lastCarrying=binding.character:GetAttribute("IsCarrying")==true
        if track.Stopped then entry.scope:connect(track.Stopped,function()
            endPickup(binding.player,entry,"native-track-stopped")
        end) end
        hub:record("shield.pickup-started",{source=source,remaining=info.remaining,
            trackLength=track.Length,playbackSpeed=track.Speed,
            carrying=binding.character:GetAttribute("IsCarrying")==true,
            distance=math.floor((root.Position-ownRoot.Position).Magnitude),
            authoritativePickupTime=false,automaticRush=false},true)
        self.next=0
    end
    local function dropBinding(player,why)
        local binding=self.bindings[player]
        if not binding then return end
        if self.active[player] then endPickup(player,self.active[player],why) end
        binding.scope:destroy() self.bindings[player]=nil
    end
    function self:bindingsStep(now)
        if now<self.nextBindings then return end self.nextBindings=now+.25
        for player,binding in pairs(self.bindings) do
            if not valid(player,binding.character,binding.animator) then dropBinding(player,"character-or-role-ended") end
        end
        local bound=0
        for index,player in ipairs(S.Players:GetPlayers()) do
            if index>64 or bound>=8 then break end
            local character=player.Character
            local humanoid=character and character:FindFirstChildOfClass("Humanoid")
            local animator=humanoid and humanoid:FindFirstChildOfClass("Animator")
            if animator and valid(player,character,animator) then
                bound+=1
                if not self.bindings[player] then
                    local binding={player=player,character=character,animator=animator,scope=scope:child(),
                        retired=setmetatable({},{__mode="k"})}
                    self.bindings[player]=binding
                    if animator.AnimationPlayed then binding.scope:connect(animator.AnimationPlayed,function(track)
                        observe(binding,track,"native-animation-played",os.clock())
                    end) end
                    if type(character.GetAttributeChangedSignal)=="function" then
                        binding.scope:connect(character:GetAttributeChangedSignal("killercarry"),function()
                            self.next=0
                        end)
                    end
                end
            end
        end
    end
    local function draw(entry,info,distance)
        local parent=hub.player:FindFirstChildOfClass("PlayerGui")
        if not parent then return end
        if not self.gui then
            local gui=Instance.new("ScreenGui")
            gui.Name,gui.ResetOnSpawn,gui.IgnoreGuiInset,gui.DisplayOrder="VD_ShieldPickupCue",false,true,26
            local label=Instance.new("TextLabel")
            label.Name="PickupWarning"
            label.AnchorPoint=Vector2.new(.5,0)
            label.Position,label.Size=UDim2.new(.5,0,0,82),UDim2.fromOffset(360,72)
            label.BackgroundColor3=Color3.fromRGB(25,28,34)
            label.BackgroundTransparency,label.BorderSizePixel=.15,0
            label.Font,label.TextSize=Enum.Font.GothamMedium,13
            label.TextColor3,label.TextStrokeTransparency=Color3.fromRGB(242,204,132),.65
            local corner=Instance.new("UICorner") corner.CornerRadius=UDim.new(0,8) corner.Parent=label
            label.Parent,gui.Parent=gui,parent
            self.gui,self.label=gui,label
        end
        local left=info.remaining and string.format("~%.1fs animation left",info.remaining) or "Pickup animation observed"
        local advice="Pre-charge before pickup; 3s stun reference"
        if hub.shieldGuide and type(hub.shieldGuide.pickupWindow)=="function" then
            local state,slack=hub.shieldGuide:pickupWindow(info.remaining,nil,os.clock())
            if state=="PRECHARGE NEEDED" then advice=string.format("PICKUP MAY FINISH FIRST | need ~%.1fs earlier charge",slack)
            elseif state~="UNKNOWN" then advice="3s reference elapsed in time; contact still required" end
        end
        self.label.Text=string.format("KILLER PICKING UP\n%s  |  %.0f studs\n%s",left,distance,advice)
        self.gui.Enabled=hub:isFocused()
    end
    function self:step(now)
        if not scope.alive or now<self.next then return end self.next=now+.1
        local ownRoot=eligible()
        if not ownRoot then
            for player in pairs(self.bindings) do dropBinding(player,"helper-unavailable") end
            self:clear("WAITING") return
        end
        self:bindingsStep(now)
        for _,binding in pairs(self.bindings) do
            local carrying=binding.character:GetAttribute("IsCarrying")==true
            if binding.pickupAt and carrying~=binding.lastCarrying and now-binding.pickupAt<=10 then
                local active=self.active[binding.player]
                local info=active and ShieldPickup.trackInfo(binding.character,active.track)
                local _,_,ready,age
                if hub.shieldGuide and type(hub.shieldGuide.pickupWindow)=="function" then
                    _,_,ready,age=hub.shieldGuide:pickupWindow(info and info.remaining or 0,nil,now)
                end
                hub:record("shield.pickup-carry-transition",{carrying=carrying,
                    secondsSincePickupObserved=now-binding.pickupAt,pickupTrackPlaying=info~=nil,
                    nativeRushAge=age,threeSecondReferenceRemaining=ready,saveConfirmed=false},true)
            end
            binding.lastCarrying=carrying
            local ok,tracks=pcall(binding.animator.GetPlayingAnimationTracks,binding.animator)
            if ok then for index,track in ipairs(tracks) do
                if index>16 then break end observe(binding,track,"playing-track-backfill",now)
            end end
        end
        local chosen,chosenInfo,distance=nil,nil,math.huge
        local limit=math.clamp(hub.cfg.assist.shieldHomingRange or 160,40,300)
        for player,entry in pairs(self.active) do
            local root=valid(player,entry.character,entry.animator)
            local info=root and ShieldPickup.trackInfo(entry.character,entry.track)
            if not info or now-entry.at>8 then
                endPickup(player,entry,now-entry.at>8 and "pickup-observation-timeout" or "native-pickup-unavailable")
            else
                local d=(root.Position-ownRoot.Position).Magnitude
                if d<=limit and (not chosen or entry==self.selected or chosen~=self.selected and d<distance) then
                    chosen,chosenInfo,distance=entry,info,d
                end
            end
        end
        if not chosen then self:clear("WAITING") return end
        self.selected,self.remaining,self.distance=chosen,chosenInfo.remaining,distance
        self.state="PICKUP OBSERVED"
        draw(chosen,chosenInfo,distance)
    end
    function self:status()
        return {state=self.state,remaining=self.remaining,distance=self.distance,observations=self.count,
            source=self.selected and self.selected.source,serverSaveConfirmed=false}
    end
    scope:add(function()
        for player in pairs(self.bindings) do dropBinding(player,"unloaded") end
        if self.gui then self.gui:Destroy() self.gui,self.label=nil,nil end
    end)
    return self
end
return ShieldPickup

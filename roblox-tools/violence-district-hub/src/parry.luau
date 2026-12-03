-- One item-aware saved switch. Never instantiate a second native item client.
local Parry={}
function Parry.cooldown(value)
    return type(value)=="number" and value==value and value>=0 and value<=600 and value or nil
end
function Parry.mount(hub)
    local S,scope=hub.S,hub.scope:child()
    local self={next=0,motion={history={}},controllers=setmetatable({},{__mode="k"}),attempts=setmetatable({},{__mode="k"}),stats={attempts=0,results=0,success=0,damage=0},itemStates=setmetatable({},{__mode="k"})}
    local busy={"isVaulting","isSliding","isDroppingPallet","isRepairing","isHealing","isUnhooking","isExiting"}
    local function item()
        local character=hub.player.Character
        if not character then return nil end
        if self.tool and self.tool.Parent==character then return self.tool end
        for _,object in ipairs(character:GetChildren()) do
            local name=object.Name:lower():gsub("[%s_%-]","")
            if name=="parryingdagger" or object:FindFirstChild("parrying_dagger",true) then return object end
        end
    end
    function self:mountModule()
        if not scope.alive or not hub:roundActive() then return end
        local module=hub:module("Items.ParryingDagger.ParryClient")
        if not scope.alive or not module or self.module==module then return end
        if type(module.CanUse)~="function" or type(module.Parry)~="function" then return end
        self.module=module local original=module.CanUse
        scope:patch(module,"CanUse",function(controller,...)
            if scope.alive and controller.player==hub.player and controller.character==hub.player.Character then self.controllers[controller.tool]=controller end
            return original(controller,...)
        end)
        self.capable=true hub:cover("parry","adapter-available")
    end
    function self:remotes()
        local root=S.Replicated:FindFirstChild("Remotes") local items=root and root:FindFirstChild("Items")
        local folder=items and items:FindFirstChild("Parrying Dagger")
        local remote=folder and folder:FindFirstChild("parryResult")
        if remote==self.boundRemote then return end
        if self.remoteScope then self.remoteScope:destroy() self.remoteScope=nil end
        self.boundRemote=nil
        if not remote or not remote:IsA("RemoteEvent") then return end
        local observer=scope:child() self.remoteScope,self.boundRemote=observer,remote
        observer:connect(remote.OnClientEvent,function(success,cooldown,permanent,reset,character)
            if character~=hub.player.Character or not item() then return end
            local duration=Parry.cooldown(cooldown)
            local pending=self.pending
            local correlated=pending~=nil and pending.character==character and pending.tool==self.tool
                and os.clock()-pending.at<=6 and reset~=true
            self.stats.results+=1
            if success==true and correlated then self.stats.success+=1 end
            if reset==true then self.locked=false self.nextReady=0 self.unknown=false
            else
                self.locked=permanent==true
                self.nextReady=os.clock()+(duration or 0)
                self.unknown=duration==nil and not self.locked
            end
            hub:record("parry.server-result",{success=success,cooldown=duration,validCooldown=duration~=nil,
                permanent=permanent,reset=reset,pending=correlated},true)
            if correlated then pending.result=success pending.resultAt=os.clock() end
        end)
    end
    function self:finish(reason)
        local a=self.pending if not a then return end self.pending=nil
        local character=a.character local hum=a.humanoid
        local same=hub.player.Character==character
        local lands=same and (character:GetAttribute("ParryLands") or 0)>a.lands or false
        local damage=hum and hum.Health<a.health or false
        if damage then self.stats.damage+=1 end
        hub:record("parry.outcome",{reason=reason,serverSuccess=a.result,lands=lands,damage=damage,
            damagePrevented="unverified-counterfactual",elapsed=os.clock()-a.at},true)
        if hub.inputs then hub.inputs:releaseOwner("parry") end
        -- A completed attempt must never clear a newer action's ownership.
        -- Match the same exact lease discipline used by auto pallet.
        if a.owner and hub.actionOwner==a.owner then hub.actionOwner=nil end
    end
    function self:step(now)
        if now<self.next then return end self.next=now+(hub.cfg.assist.parry and self.tool and 1/45 or .2)
        local tool=item()
        if tool~=self.tool then
            self:finish("item-changed")
            if self.tool then self.itemStates[self.tool]={nextReady=self.nextReady,locked=self.locked,unknown=self.unknown} end
            self.tool=tool
            local saved=tool and self.itemStates[tool]
            self.nextReady=saved and saved.nextReady or 0 self.locked=saved and saved.locked or false self.unknown=saved and saved.unknown or false
            self.attempts=setmetatable({},{__mode="k"})
            hub:record("parry.item",{equipped=tool~=nil,item=tool},false)
        end
        if self.pending then
            if self.pending.character~=hub.player.Character or not tool then self:finish("character-or-item-changed")
            elseif now-self.pending.at>(self.pending.nativeRunning and 6 or 1.4) then
                if self.pending.result==nil and not self.controllers[tool] then self.unknown=true end
                self:finish("observation-complete")
            end
        end
        local function blocked(reason) hub:cover("parry",reason) end
        if not hub.cfg.assist.parry then blocked("disabled") return end
        if not tool then blocked("not-equipped") return end
        if not hub:roundActive() or hub.cfg.menuVisible or hub.inputBlocked or S.Input:GetFocusedTextBox() or not hub:isFocused() then blocked("input-or-round-blocked") return end
        if self.pending or self.locked or now<(self.nextReady or 0) or self.unknown then blocked("cooldown-or-resolving") return end
        if hub.actionOwner and hub.actionOwner.untilAt>now then blocked("another-action") return end
        local character=hub.assist.validCharacter() local root=character and character:FindFirstChild("HumanoidRootPart")
        local hum=character and character:FindFirstChildOfClass("Humanoid")
        if not root or not hum or root.Anchored or root:HasTag("doing action") or character:HasTag("Silenced") then blocked("character-state") return end
        local context=character:FindFirstChild("CheckInterractable")
        for _,name in ipairs(busy) do if context and context:GetAttribute(name) then blocked(name) return end end
        local controller=self.controllers[tool]
        if controller then
            local ok,ready=pcall(self.module.CanUse,controller)
            if not ok or not ready then blocked("native-not-ready") return end
        end
        local enemy=hub.pallet.nearest(self.motion,{humanoidRootPart=root},now)
        if not enemy or enemy.stunned then blocked("no-eligible-killer") return end
        local animator=enemy.humanoid:FindFirstChildOfClass("Animator")
        if animator~=self.animator then
            if self.actorScope then self.actorScope:destroy() self.actorScope=nil end
            self.animator=animator
            if animator then
                self.actorScope=scope:child()
                self.actorScope:connect(animator.AnimationPlayed,function(track) self.attempts[track]=nil end)
            end
        end
        local cue=enemy.attackCue or Pallet.cue(enemy.character)
        if not cue.attacking or not cue.track or cue.speed<=0 or cue.time/math.max(cue.speed,.1)>.4 then blocked("no-supported-attack-cue") return end
        local toOwn=root.Position-enemy.root.Position
        if math.abs(toOwn.Y)>3.5 or toOwn.Magnitude<.01 then blocked("height") return end
        local direction=Vector3.new(toOwn.X,0,toOwn.Z)
        local look=Vector3.new(enemy.root.CFrame.LookVector.X,0,enemy.root.CFrame.LookVector.Z)
        if direction.Magnitude<.01 or look.Magnitude<.01 or look.Unit:Dot(direction.Unit)<.4 then blocked("attack-facing-away") return end
        local closing=enemy.velocity:Dot(direction.Unit)
        local reach=7+math.clamp(closing,0,30)*math.clamp(hub.pallet.ping,.015,.12)
        if enemy.distance>reach or closing < -3 or self.attempts[cue.track] then blocked("outside-threat-window") return end
        self.rayParams=self.rayParams or RaycastParams.new()
        local params=self.rayParams params.FilterType=Enum.RaycastFilterType.Exclude params.FilterDescendantsInstances={character,enemy.character} params.IgnoreWater=true
        params.RespectCanCollide=true
        if S.Workspace:Raycast(root.Position,enemy.root.Position-root.Position,params) then blocked("obstructed") return end
        self.attempts[cue.track]=true
        local owner={kind="parry",untilAt=now+1.4}
        hub.actionOwner=owner
        self.pending={at=now,character=character,humanoid=hum,tool=tool,health=hum.Health,
            lands=character:GetAttribute("ParryLands") or 0,owner=owner}
        self.nextReady=now+1.4
        local ok,result
        if controller then
            -- Scheduling preserves the native animation's yields and cleanup.
            local attempt=self.pending
            attempt.nativeRunning=true
            task.spawn(function()
                if not scope.alive or self.pending~=attempt or self.tool~=tool or hub.player.Character~=character
                    or not hub.cfg.assist.parry or hub.inputBlocked or hub.cfg.menuVisible or S.Input:GetFocusedTextBox() then
                    if self.pending==attempt then self:finish("native-start-cancelled") end
                    return
                end
                local good,err=pcall(self.module.Parry,controller)
                attempt.nativeRunning=false
                if not good then
                    hub:report("parry-native",err)
                    if self.pending==attempt then self:finish("native-call-error") end
                end
            end)
            ok,result=true,true
        else
            local key=hub.player:GetAttribute("kb_item") or "MouseButton2"
            ok,result=pcall(hub.assist.pulse,hub.assist,key,"parry")
        end
        if not ok or not result then self:finish("input-unavailable") blocked("input-unavailable") return end
        self.stats.attempts+=1
        hub:record("parry.attempt",{cue=cue.id,time=cue.time,distance=enemy.distance,closing=closing,route=controller and "native-controller" or "native-item-input"},true)
    end
    scope:connect(hub.player.CharacterRemoving,function()
        self:finish("character-removing") self.tool,self.animator=nil,nil
        if self.actorScope then self.actorScope:destroy() self.actorScope=nil end
        self.nextReady,self.locked,self.unknown=0,false,false
        table.clear(self.itemStates)
    end)
    self:remotes()
    scope:add(function() self:finish("unload") end)
    return self
end
return Parry

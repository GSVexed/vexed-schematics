-- Adaptive Evade rc28. Survivor-only, physical hold Q; no remote, position or speed writes.
-- Local path estimates are not server hit validation. Original native controller
-- movement is returned on release, uncertainty or loss of ownership.
local Evade = {}
local TAU = math.pi * 2
local function finite(n) return type(n)=="number" and n==n and math.abs(n)<math.huge end
local function unit(x,z)
    local m=math.sqrt(x*x+z*z)
    if not finite(m) or m<.0001 then return 0,0,0 end
    return x/m,z/m,m
end
local function rotate(x,z,a)
    local c,s=math.cos(a),math.sin(a)
    return x*c-z*s,x*s+z*c
end
local function modeHeading(mode,manual,away,phase)
    local ax,az=away.x,away.z
    local mx,mz=manual.x,manual.z
    if mode=="manual" then return mx,mz end
    if mode=="escape" then return ax,az end
    local left=mode:sub(-4)=="left"
    local sign=left and 1 or -1
    if mode:sub(1,4)=="step" then return rotate(ax,az,sign*math.pi*.50) end
    if mode:sub(1,3)=="arc" then
        return rotate(ax,az,sign*(.35+math.min(math.max(phase,0),.4)*3))
    end
    if mode:sub(1,4)=="spin" then
        return rotate(ax,az,sign*TAU*math.min(math.max(phase,0)/.66,1))
    end
    if mode:sub(1,10)=="feint-spin" then
        -- "feint-spin-right" = sell LEFT, then rotate RIGHT; mirror for left.
        -- Return to outward travel after one circle rather than looping forever.
        local t=math.max(0,phase)
        if t<.12 then return rotate(ax,az,-sign*(.45+t*7)) end
        return rotate(ax,az,sign*(TAU*math.min((t-.12)/.72,1)))
    end
    if mode:sub(1,5)=="feint" then
        -- Sell one direction briefly, then rotate in the other direction.
        -- Use a bounded 0.11s fake; aim commitment is observational only.
        local t=math.max(0,phase)
        if t<.11 then return rotate(ax,az,sign*(.55+t*8)) end
        return rotate(ax,az,-sign*math.min(2.6,.70+(t-.11)*8))
    end
    if mode:sub(1,7)=="reverse" then
        return rotate(ax,az,sign*(phase<.16 and 1.4 or -.85))
    end
    return ax,az
end
Evade.heading=modeHeading
-- Angular slew limitation is applied only while Q owns movement. This avoids
-- impossible same-frame direction flips without rotating the camera.
function Evade.steer(previous,desired,elapsed,maxRadians)
    if type(desired)~="table" then return nil end
    local dx,dz,dm=unit(desired.x or 0,desired.z or 0)
    if dm==0 then return nil end
    local px,pz,pm=0,0,0
    if type(previous)=="table" then px,pz,pm=unit(previous.x or 0,previous.z or 0) end
    if pm==0 then return {x=dx,z=dz} end
    local angle=math.atan2(px*dz-pz*dx,px*dx+pz*dz)
    local limit=math.clamp(finite(elapsed) and elapsed or 0,0,.075)
        * math.clamp(finite(maxRadians) and maxRadians or 9,1,14)
    local rotated=math.clamp(angle,-limit,limit)
    local x,z=rotate(px,pz,rotated)
    return {x=x,z=z}
end
local MODES={"escape","manual","step-left","step-right","arc-left","arc-right",
    "reverse-left","reverse-right","feint-left","feint-right",
    "feint-spin-left","feint-spin-right","spin-left","spin-right"}
-- Short-term, opponent-scoped repetition penalty. It is a bounded tie-breaker,
-- NOT permission to choose an obstructed route or a high-risk novelty move.
-- One recorded commitment per manoeuvre; never per planning frame.
function Evade.patternPenalty(mode,history,now)
    if type(mode)~="string" or type(history)~="table" or not finite(now)
        or mode=="escape" or mode=="manual" then return 0 end
    local family=mode:match("^[^-]+") or mode
    local side=mode:sub(-4)=="left" and "left" or mode:sub(-5)=="right" and "right" or nil
    local penalty=0
    local recent={}
    for i=math.max(1,#history-7),#history do
        local entry=history[i]
        if type(entry)=="table" and type(entry.mode)=="string" and finite(entry.at) then
            local age=now-entry.at
            if age>=0 and age<=12 then
                recent[#recent+1]=entry.mode
                local weight=math.clamp(1-age/12,0,1)
                if entry.mode==mode then penalty+=1.4*weight
                elseif entry.mode:match("^[^-]+")==family then penalty+=.4*weight end
                if side and (entry.mode:sub(-#side)==side) then penalty+=.25*weight end
            end
        end
    end
    if #recent>=2 and recent[#recent]==mode and recent[#recent-1]==mode then
        penalty+=2.5
    end
    -- ABAB habits can be as readable as repeating the exact same feint.
    if #recent>=3 and recent[#recent]==recent[#recent-2]
        and recent[#recent-1]~=recent[#recent] and mode==recent[#recent-1] then
        penalty+=1.8
    end
    return math.min(6,penalty)
end
function Evade.remember(history,mode,now)
    history=type(history)=="table" and history or {}
    if type(mode)~="string" or not finite(now) or mode=="manual"
        or mode=="escape" then return history end
    local last=history[#history]
    if not last or last.mode~=mode or now-last.at>.9 then
        history[#history+1]={mode=mode,at=now}
    end
    while #history>8 do table.remove(history,1) end
    return history
end
-- Pure, deterministic route evaluator. Probe callbacks must never run inside
-- the native GetMoveVector hook. All comparisons use bounded 2-D positions.
function Evade.choose(ctx, blocked, grounded)
    if type(ctx)~="table" or type(ctx.player)~="table" or type(ctx.killer)~="table"
        or not finite(ctx.player.x) or not finite(ctx.player.z)
        or not finite(ctx.killer.x) or not finite(ctx.killer.z) then return nil,"invalid-observation" end
    local towardsX,towardsZ,distance=unit(ctx.killer.x-ctx.player.x,ctx.killer.z-ctx.player.z)
    if distance<.1 or distance>38 then return nil,"no-immediate-threat" end
    local away={x=-towardsX,z=-towardsZ}
    local manual=ctx.manual or {}
    local mx,mz,magnitude=unit(manual.x or 0,manual.z or 0)
    if magnitude<.08 then mx,mz=away.x,away.z end
    local preferred={x=mx,z=mz}
    local velocity=ctx.velocity or {}
    local vx,vz=unit(velocity.x or 0,velocity.z or 0)
    local speed=finite(ctx.speed) and math.clamp(ctx.speed,5,21) or 12
    local kspeed=finite(velocity.x) and finite(velocity.z) and math.min(math.sqrt(velocity.x^2+velocity.z^2),36) or 0
    vx,vz=vx*kspeed,vz*kspeed
    local reach=(ctx.windup==true and 10.5 or 8.5)+math.clamp(ctx.latency or .08,0,.3)*math.min(kspeed+speed,35)
    local count=4
    local candidates={}
    -- A last-resort juke is justified by proximity + likely aim alignment,
    -- not by a demand to complete an arbitrary circle.
    local facing=ctx.facing or {}
    local fx,fz,fm=unit(facing.x or 0,facing.z or 0)
    local alignment=fm>.1 and fx*away.x+fz*away.z or 0
    -- Opponent look direction points toward the survivor, opposite 'away'.
    local aimed=fm>.1 and alignment<-.42
    local close=distance<math.min(13,reach+4)
    local followDot=fm>.1 and (fx*away.x+fz*away.z) or 0
    local facingReliable=fm>.1
    local spinAppropriate=facingReliable and close and (ctx.windup or (ctx.closing or 0)>3)
    local turning=finite(ctx.turnRate) and math.clamp(ctx.turnRate,-8,8) or 0
    -- Only a committed opponent orientation changes the near-term risk.
    -- While the enemy can still turn freely, no blind-side guarantee exists.
    local orientationWeight=ctx.windup and .55 or .2
    local imminent=close and (ctx.windup==true or aimed or (ctx.closing or 0)>4)
    local lastResort=imminent and (ctx.openEscape~=true)
    local pastMode=type(ctx.previous)=="string" and ctx.previous or ""
    local committedSpin=pastMode:sub(1,4)=="spin" and (ctx.phase or 0)<.62
    local committedFeint=pastMode:sub(1,5)=="feint"
        and (ctx.phase or 0)<(pastMode:sub(1,10)=="feint-spin" and .78 or .31)
    -- A feint is not a magic button. Prefer it only when the killer is
    -- tracking the survivor or has shown a consistent turn response.
    local turnReaction=finite(ctx.turnReaction) and math.clamp(ctx.turnReaction,-1,1) or 0

    local continuing=ctx.previous
    for _,mode in ipairs(MODES) do
        if not ((mode:sub(1,4)=="spin" or mode:sub(1,10)=="feint-spin")
            and (ctx.spinCooldown or 0)>0 and continuing~=mode) then
            local phase=(mode==continuing and (ctx.phase or 0) or 0)
            local x,z=ctx.player.x,ctx.player.z
            local score=0
            local segments={}
            for step=1,count do
                local t=step*.1
                local dx,dz=modeHeading(mode,preferred,away,phase+t)
                local nx,nz=x+dx*speed*.080,z+dz*speed*.080
                local kx,kz=ctx.killer.x+vx*t,ctx.killer.z+vz*t
                local separation=math.sqrt((nx-kx)^2+(nz-kz)^2)
                local danger=math.max(0,(reach+5-separation)/(reach+5))
                local rx,rz=unit(nx-kx,nz-kz)
                local predictedX,predictedZ=rotate(fx,fz,turning*math.min(t,.12))
                local inFront=math.max(0,predictedX*rx+predictedZ*rz)
                local facingHazard=facingReliable and (1-orientationWeight+orientationWeight*inFront) or 1
                -- Facing is a *risk modifier*, never proof of a missed
                -- hitbox. Killer positional reach remains the base cost.
                score+=20*danger*danger*facingHazard*(step<=2 and 1.4 or 1)
                segments[#segments+1]={x=x,z=z,nx=nx,nz=nz}
                x,z=nx,nz
            end
            local endDistance=math.sqrt((x-(ctx.killer.x+vx*.4))^2+(z-(ctx.killer.z+vz*.4))^2)
            score-=math.min(35,endDistance)*.21
            local dx,dz=modeHeading(mode,preferred,away,phase+.1)
            score+=math.max(0,1-(mx*dx+mz*dz))*(ctx.hasManual and 1.5 or .35)
            if mode:sub(1,4)=="spin" then
                score+=lastResort and -2.2 or 9
                if aimed and close and ctx.windup then score-=2.4 end
                if not close and not committedSpin then score+=12 end
            end
            if mode:sub(1,5)=="feint" then
                score+=lastResort and (turnReaction>.20 and -4.0 or -1.2) or 8
                if not aimed and not committedFeint then score+=3 end
                if mode:sub(1,10)=="feint-spin" then
                    -- Longer committed turn requires an actual pressured chase.
                    score+=lastResort and (turnReaction>.25 and .25 or 2.5) or 10
                end
            end
            -- Facing matters most when an attack is committed. Its value
            -- remains heuristic; never pretend this is the server hitbox.
            if aimed and ctx.windup and mode=="escape" and close then score+=2 end
            -- A juking manoeuvre has limited value against a killer who is
            -- no longer aiming at us or is already moving away.
            if not spinAppropriate and mode:sub(1,4)=="spin" then score+=4 end
            if not spinAppropriate and mode:sub(1,5)=="feint" then score+=3 end
            if (ctx.closing or 0)<-2 and mode=="escape" then score-=4 end
            if committedSpin and mode==continuing then score-=8 end
            if committedFeint and mode==continuing then score-=7 end
            -- Route changes too soon waste acceleration and can create a
            -- repeated left/right oscillation during close-range pursuit.
            if continuing and mode~=continuing and (ctx.phase or 0)<.14 then
                score+=3.5
            end
            if mode:sub(1,7)=="reverse" then score+=.75 end
            if continuing==mode then score-=.55 end
            if continuing~=mode then
                score+=Evade.patternPenalty(mode,ctx.history,ctx.now or 0)
            end
            candidates[#candidates+1]={mode=mode,score=score,segments=segments,
                endX=x,endZ=z,phase=phase,away=away,manual=preferred,distance=distance}
        end
    end
    table.sort(candidates,function(a,b)
        if a.score==b.score then return a.mode<b.mode end
        return a.score<b.score
    end)
    local best,queries=nil,0
    local evaluated=0
    -- Only the top four plus the last committed route are geometrically checked.
    local checked={}
    for index,entry in ipairs(candidates) do
        -- Include committed path even when its score is temporarily worse.
        if evaluated>=4 and entry.mode~=continuing then continue end
        checked[entry.mode]=true
        evaluated+=1
        local pass=true
        if type(blocked)=="function" then
            for _,segment in ipairs(entry.segments) do
                if queries>=20 then pass=false break end
                queries+=1
                if blocked(segment.x,segment.z,segment.nx,segment.nz)~=false then
                    pass=false break
                end
            end
        end
        if pass and type(grounded)=="function" then
            if queries>=20 then pass=false else
                queries+=1
                pass=grounded(entry.endX,entry.endZ)==true
            end
        end
        if pass and (not best or entry.score<best.score) then best=entry end
    end
    if not best then return nil,"no-clear-route",queries end
    local dx,dz=modeHeading(best.mode,best.manual,best.away,best.phase)
    best.direction={x=dx,z=dz}
    best.queries=queries
    return best,nil,queries
end
-- Identity-safe adapter: an inherited method must be restored as inherited,
-- and a foreign replacement must never be overwritten on unload.
function Evade.attach(controller,provider)
    if type(controller)~="table" or type(provider)~="function" then return nil end
    local original=controller.GetMoveVector
    if type(original)~="function" then return nil end
    local owned=rawget(controller,"GetMoveVector")
    local alive=true
    local wrapper=function(receiver,...)
        local native=original(receiver,...)
        if not alive then return native end
        local ok,candidate=pcall(provider,native)
        if ok and candidate~=nil then return candidate end
        return native
    end
    local ok=pcall(function() controller.GetMoveVector=wrapper end)
    if not ok or rawget(controller,"GetMoveVector")~=wrapper then return nil end
    local function restore()
        if not alive then return end
        alive=false
        if rawget(controller,"GetMoveVector")==wrapper then
            pcall(function() rawset(controller,"GetMoveVector",owned) end)
        end
    end
    return restore,wrapper,original
end
local function down(input,key)
    local ok,value=pcall(input.IsKeyDown,input,key)
    return ok and value==true
end
local ACTION_FLAGS={"isVaulting","isSliding","isDroppingPallet","isRepairing","isHealing",
    "isUnhooking","isExiting","isInteracting","isStunned"}
local function blockedAction(character)
    local context=character:FindFirstChild("CheckInterractable")
    for _,source in ipairs({character,context}) do
        if source then
            for _,flag in ipairs(ACTION_FLAGS) do
                if source:GetAttribute(flag)==true then return flag end
            end
        end
    end
    if character:GetAttribute("Crouching")==true or character:GetAttribute("Crouchingserver")==true then return "crouching" end
    if character:GetAttribute("IsCarried")==true or character:GetAttribute("IsHooked")==true
        or character:GetAttribute("Trapped")==true then return "restrained" end
    return nil
end
local function goodPart(x)
    return x and x.Parent and x:IsA("BasePart")
end
function Evade.mount(hub)
    local S,scope=hub.S,hub.scope:child()
    local self={scope=scope,enabled=false,down=false,nextAt=0,nextBind=0,
        output=nil,worldOutput=nil,outputAt=0,statusText="Armed",reason="idle",lastStatus="",
        controls=nil,controller=nil,restore=nil,scanning=false,track=nil,
        mode=nil,modeAt=0,spinCooldownAt=0,root=nil,damageConnection=nil,
        patternHistory={},patternKiller=nil,
        stats={holds=0,decisions=0,obstacleQueries=0,blocked=0,damageDuringHold=0,modes={}}}
    local function emit(stage,detail)
        if self.lastStatus~=stage then
            self.lastStatus=stage
            hub:record("evade.state",{state=stage,detail=detail},false)
        end
    end
    local function neutral(reason,requirePress)
        if self.mode and os.clock()-self.modeAt>=.14 then
            Evade.remember(self.patternHistory,self.mode,os.clock())
        end
        self.output,self.worldOutput,self.outputAt=nil,nil,0
        self.lastSteerAt=nil
        self.mode,self.modeAt=nil,0
        self.reason=reason or "idle"
        self.statusText=(reason=="idle" and "Armed" or "Paused: "..self.reason)
        if requirePress then self.down=false end
        emit(self.statusText)
    end
    function self:detach(reason,requirePress)
        if self.restore then self.restore() end
        self.restore,self.controller,self.nativeGetter=nil,nil,nil
        neutral(reason,requirePress)
    end
    local function focusReady()
        return hub.active and hub.cfg.assist.adaptiveEvade and hub:roundActive()
            and Rules.role(hub.player)=="survivors" and hub:isFocused()
            and not hub.cfg.menuVisible and not hub.inputBlocked
            and not S.Input:GetFocusedTextBox() and not (hub.ui and hub.ui.capturing)
            and not (hub.cursor and hub.cursor.nativeMenu and hub.cursor.nativeMenu())
            and hub.cfg.menuKey~="Q"
    end
    local function isBusy(character,root,humanoid)
        if not focusReady() then return "input-or-role" end
        if not self.down or not down(S.Input,Enum.KeyCode.Q) then return "not-held" end
        if not character or not character.Parent or not goodPart(root) or not humanoid
            or humanoid.Health<=0 or humanoid.Sit or humanoid.PlatformStand then return "character" end
        if root.Anchored then return "anchored" end
        if humanoid.FloorMaterial==Enum.Material.Air then return "airborne" end
        local state=humanoid:GetState()
        if state==Enum.HumanoidStateType.Dead or state==Enum.HumanoidStateType.Physics
            or state==Enum.HumanoidStateType.Ragdoll or state==Enum.HumanoidStateType.Seated then return "native-motion" end
        local a=hub.actionOwner
        if a and a.untilAt>os.clock() then return "action-"..tostring(a.kind) end
        if hub.pallet and hub.pallet.pending then return "pallet" end
        if hub.parry and hub.parry.pending then return "parry" end
        if hub.abyssCrouch and (hub.abyssCrouch.ownPress or hub.abyssCrouch.startedByHub) then return "crouch-assist" end
        if hub.player:GetAttribute("TofAimZoom")==true or hub.assist and hub.assist.flashPart then return "aiming" end
        local rush=hub.shieldCharge and hub.shieldCharge.rush
        if (rush and not rush.ended) or root:FindFirstChild("RushVelocity") then return "shield" end
        return blockedAction(character)
    end
    local basis
    local function getControls()
        if self.scanning or not scope.alive then return end
        self.scanning=true
        task.spawn(function()
            local scripts=hub.player:FindFirstChild("PlayerScripts")
            local module=scripts and scripts:FindFirstChild("PlayerModule")
            if module and module:IsA("ModuleScript") then
                local ok,playerModule=pcall(require,module)
                if ok and type(playerModule)=="table" and type(playerModule.GetControls)=="function" then
                    local got,controls=pcall(playerModule.GetControls,playerModule)
                    if got and type(controls)=="table" then self.controls=controls end
                end
            end
            self.scanning=false
        end)
    end
    function self:attachCurrent(now)
        local controls=self.controls
        if not controls then
            if now>=self.nextBind then self.nextBind=now+1 getControls() end
            return false
        end
        local controller=controls.activeController
        if type(controller)~="table" or type(controller.GetMoveVector)~="function"
            or S.Input.KeyboardEnabled~=true then return false end
        -- Never wrap a gamepad/touch controller. Keyboard identity is verified
        -- when exposed; otherwise physical Q and keyboard availability gate use.
        local registry=controls.controllers
        if type(registry)=="table" then
            local keyboard=registry[Enum.UserInputType.Keyboard] or registry.Keyboard
            if keyboard and keyboard~=controller then return false end
        end
        if self.controller~=controller then
            self:detach("controller-changed",self.controller~=nil)
            local restore,_,nativeGetter=Evade.attach(controller,function(original)
                if not self.down or not focusReady() or self.controller~=controller
                    or not self.worldOutput or os.clock()-self.outputAt>.15 then return nil end
                -- Camera stays 100% user-controlled. Reproject a stable world
                -- movement intention on every native read, so camera motion
                -- alone cannot rotate the chosen dodge.
                local b=basis()
                if not b then return nil end
                local dx,dz=self.worldOutput.x,self.worldOutput.z
                return Vector3.new(dx*b.rx+dz*b.rz,0,-(dx*b.fx+dz*b.fz))

            end)
            if not restore then return false end
            self.restore,self.controller,self.nativeGetter=restore,controller,nativeGetter
        end
        return true
    end
    local function target(now,localRoot)
        local nearest,nearestD=nil,38
        for _,p in ipairs(S.Players:GetPlayers()) do
            if p~=hub.player and Rules.role(p)=="killer" then
                local character=p.Character
                local root=character and character:FindFirstChild("HumanoidRootPart")
                local hum=character and character:FindFirstChildOfClass("Humanoid")
                if goodPart(root) and hum and hum.Health>0 then
                    local delta=root.Position-localRoot.Position
                    local d=Vector3.new(delta.X,0,delta.Z).Magnitude
                    if d<nearestD and math.abs(delta.Y)<9 then nearest,nearestD={character=character,root=root},d end
                end
            end
        end
        if not nearest then self.track=nil return nil end
        local position=nearest.root.Position
        local last=self.track
        local look=nearest.root.CFrame.LookVector
        local facingX,facingZ=unit(look.X,look.Z)
        local turnReaction,turnRate=0,0
        if last and last.root==nearest.root and now-last.at>.025 and now-last.at<.40 then
            -- Angular change is smoothed and bounded; low confidence cannot
            -- justify a prediction about an opponent's next mouse input.
            local cross=last.lookX*facingZ-last.lookZ*facingX
            if finite(cross) then
                turnReaction=math.clamp(math.abs(cross)*3,0,1)
                turnRate=math.clamp(math.asin(math.clamp(cross,-1,1))/(now-last.at),-8,8)
            end
        end
        local velocity=nearest.root.AssemblyLinearVelocity
        local vx,vz=velocity.X,velocity.Z
        if last and last.root==nearest.root and now-last.at>.025 and now-last.at<.4 then
            local elapsed=now-last.at
            local sx,sz=(position.X-last.x)/elapsed,(position.Z-last.z)/elapsed
            if finite(sx) and finite(sz) and sx*sx+sz*sz<3600 then
                vx,vz=(vx+sx)*.5,(vz+sz)*.5
            end
        end
        self.track={root=nearest.root,x=position.X,z=position.Z,
            lookX=facingX,lookZ=facingZ,at=now}
        if not finite(vx) or not finite(vz) then vx,vz=0,0 end
        local morph=nearest.character:GetAttribute("MorphedKiller")
        local windup=false
        if morph=="Abysswalker" and now>=(self.nextCue or 0) then
            self.nextCue=now+.1
            local hum=nearest.character:FindFirstChildOfClass("Humanoid")
            local animator=hum and hum:FindFirstChildOfClass("Animator")
            if animator then
                local ok,tracks=pcall(animator.GetPlayingAnimationTracks,animator)
                if ok then
                    for _,track in ipairs(tracks) do
                        local animation=track.Animation
                        local id=animation and tostring(animation.AnimationId):match("(%d+)$")
                        if id=="100014992013740" and track.IsPlaying then
                            self.cueUntil=now+.16 break
                        end
                    end
                end
            end
        end
        windup=(self.cueUntil or 0)>now and morph=="Abysswalker"
        local own=localRoot.Position
        local directionX,directionZ=unit(own.X-position.X,own.Z-position.Z)
        local closing=vx*directionX+vz*directionZ
        return {x=position.X,z=position.Z,vx=vx,vz=vz,morph=morph,windup=windup,
            facing={x=facingX,z=facingZ},closing=closing,
            turnReaction=turnReaction,turnRate=turnRate}
    end
    basis=function()
        local camera=S.Workspace.CurrentCamera
        if not camera then return nil end
        local right=camera.CFrame.RightVector
        local forward=camera.CFrame.LookVector
        local rx,rz,rm=unit(right.X,right.Z)
        local fx,fz,fm=unit(forward.X,forward.Z)
        if rm==0 or fm==0 then return nil end
        -- Orthogonal horizontal camera basis avoids pitch-induced slow vectors.
        fx,fz=-rz,rx
        if fx*forward.X+fz*forward.Z<0 then fx,fz=-fx,-fz end
        return {rx=rx,rz=rz,fx=fx,fz=fz}
    end
    local function geometry(character,root)
        local params=RaycastParams.new()
        params.FilterType=Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances={character}
        params.IgnoreWater=true
        pcall(function() params.RespectCanCollide=true end)
        local originY=root.Position.Y
        local queries=0
        local function obstruction(x,z,nx,nz)
            if queries>=20 then return true end
            queries+=1
            local delta=Vector3.new(nx-x,0,nz-z)
            if delta.Magnitude<.05 then return false end
            local ok,result=pcall(S.Workspace.Blockcast,S.Workspace,CFrame.new(x,originY,z),
                Vector3.new(2.2,3.8,2.2),delta,params)
            return not ok or result~=nil
        end
        local function floor(x,z)
            if queries>=20 then return false end
            queries+=1
            local ok,result=pcall(S.Workspace.Raycast,S.Workspace,
                Vector3.new(x,root.Position.Y+2,z),Vector3.new(0,-7,0),params)
            return ok and result~=nil
        end
        return obstruction,floor
    end
    function self:step(now)
        if not scope.alive or not hub.active then return end
        if not self.down then
            if self.controller then self:detach("idle") end
            self.statusText=hub.cfg.assist.adaptiveEvade and "Armed · hold Q" or "OFF"
            return
        end
        if not focusReady() then self:detach("input-or-role",true) return end
        local character=hub.player.Character
        local root=character and character:FindFirstChild("HumanoidRootPart")
        local hum=character and character:FindFirstChildOfClass("Humanoid")
        local why=isBusy(character,root,hum)
        if why=="shield" then self:detach("shield",true) return end
        if why then neutral(why) return end
        if not self:attachCurrent(now) then
            neutral("keyboard-controller-unavailable") return
        end
        if now<self.nextAt then return end
        self.nextAt=now+.05
        local controls=self.controls
        local native
        -- Call the original getter directly, not the wrapped getter.
        local controller=self.controller
        local restore=self.restore
        if not controller or not restore then neutral("controller") return end
        local ok,input=pcall(self.nativeGetter,self.controller)
        if not ok or typeof(input)~="Vector3" then neutral("native-input") return end
        native=input
        local b=basis()
        if not b then neutral("camera") return end
        local manual={x=b.rx*native.X-b.fx*native.Z,z=b.rz*native.X-b.fz*native.Z}
        local obs=target(now,root)
        if not obs then neutral("no-visible-killer") return end
        -- New opponent, new memory. Never use a previous killer's habits
        -- to decide which side of this killer to juke.
        if self.patternKiller~=self.track.root then
            self.patternHistory={}
            self.patternKiller=self.track.root
        end
        local lastMode=self.mode
        local previous=now-self.modeAt
        if lastMode and previous>(lastMode:sub(1,10)=="feint-spin" and .88 or .75) then
            if lastMode:sub(1,4)=="spin" or lastMode:sub(1,10)=="feint-spin" then
                self.spinCooldownAt=now+.65
            end
            lastMode=nil
        end
        local block,ground=geometry(character,root)
        local choice,reason,queries=Evade.choose({
            player={x=root.Position.X,z=root.Position.Z},
            killer={x=obs.x,z=obs.z},velocity={x=obs.vx,z=obs.vz},
            manual=manual,hasManual=math.sqrt(manual.x^2+manual.z^2)>.1,
            speed=math.min(math.max(5,
                Vector3.new(root.AssemblyLinearVelocity.X,0,root.AssemblyLinearVelocity.Z).Magnitude*.6+
                hum.WalkSpeed*.4),18),windup=obs.windup,
            facing=obs.facing,closing=obs.closing,turnReaction=obs.turnReaction,
            turnRate=obs.turnRate,history=self.patternHistory,now=now,
            previous=lastMode,phase=lastMode and previous or 0,
            spinCooldown=math.max(0,self.spinCooldownAt-now),latency=.075
        },block,ground)
        self.stats.obstacleQueries+=queries or 0
        if not choice then neutral(reason or "no-safe-route") self.stats.blocked+=1 return end
        if choice.mode~=self.mode then
            -- Record the previous manoeuvre only after a meaningful committed
            -- interval; a single speculative frame is not an opponent tactic.
            if self.mode and now-self.modeAt>=.14 then
                Evade.remember(self.patternHistory,self.mode,now)
            end
            self.mode=choice.mode self.modeAt=now
            self.stats.modes[choice.mode]=(self.stats.modes[choice.mode] or 0)+1
        end
        local away=choice.away
        local dx,dz=modeHeading(self.mode,choice.manual,away,now-self.modeAt)
        local current=self.worldOutput
        if not current then
            local v=root.AssemblyLinearVelocity
            local x,z,m=unit(v.X,v.Z)
            if m<2 then x,z=unit(manual.x,manual.z) end
            if x~=0 or z~=0 then current={x=x,z=z} end
        end
        local steered=Evade.steer(current,{x=dx,z=dz},
            self.lastSteerAt and now-self.lastSteerAt or .05,9)
        if not steered then neutral("no-steering-direction") return end
        dx,dz=steered.x,steered.z
        self.worldOutput=steered
        self.lastSteerAt=now
        self.output=Vector3.new(dx*b.rx+dz*b.rz,0,-(dx*b.fx+dz*b.fz))
        self.outputAt=now
        self.stats.decisions+=1
        local name=self.mode
        self.statusText=name=="escape" and "Escaping" or name=="manual" and "Manual route" or
            name:sub(1,5)=="feint" and "Feint + cut" or
            name:sub(1,4)=="spin" and "Last-resort 360" or
            name:find("left",1,true) and "Evading left" or "Evading right"
        self.reason=name
        emit(self.statusText,{mode=name,observedMorph=type(obs.morph)=="string" and obs.morph or "unknown",
            windup=obs.windup,opponentFacing=obs.facing,
            lastResort360=name:sub(1,4)=="spin" or name:sub(1,10)=="feint-spin",
            feint=name:sub(1,5)=="feint",
            turnReaction=obs.turnReaction,obstacleChecks=queries,
            recentJukes=#self.patternHistory})
    end
    function self:status()
        return {enabled=hub.cfg.assist.adaptiveEvade==true,held=self.down,mode=self.mode,
            state=self.statusText,reason=self.reason,experimental=true,stats=self.stats,
            controllerOwned=self.restore~=nil}
    end
    scope:connect(S.Input.InputBegan,function(input,processed)
        if input.KeyCode~=Enum.KeyCode.Q or self.down or not focusReady() then return end
        self.down=true self.nextAt=0 self.stats.holds+=1
        self.statusText="Preparing movement" emit(self.statusText)
    end)
    scope:connect(S.Input.InputEnded,function(input)
        if input.KeyCode==Enum.KeyCode.Q then self:detach("idle",true) end
    end)
    scope:connect(S.Input.WindowFocusReleased,function() self:detach("focus",true) end)
    scope:connect(hub.player.CharacterRemoving,function() self:detach("character",true) self.track=nil end)
    scope:connect(hub.player.CharacterAdded,function() self:detach("respawn",true) self.track=nil end)
    scope:add(function() self:detach("unload",true) end)
    return self
end
return Evade

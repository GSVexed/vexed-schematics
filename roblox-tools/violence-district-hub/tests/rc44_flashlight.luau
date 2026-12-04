local groups,failed=0,0
local function scenario(label,fn)
    groups+=1 local ok,err=pcall(fn)
    if not ok then failed+=1 print("FAIL "..label..": "..tostring(err)) end
end
local camera=node("Camera","Camera",world)
camera.CFrame=cf() camera.ViewportSize=vec(1280,720)
function camera:WorldToViewportPoint(p) return vec(640+p.X*4,360-p.Y*4,-p.Z),p.Z<0 end
world.CurrentCamera=camera hub.cfg.assist.radius=30
local head=node("Part","Head",enemy) head.Position=vec(0,2,-20)
local torso=node("Part","UpperTorso",enemy) torso.Position=vec(0,0,-20)
eroot.Position=torso.Position
local lamp=node("Part","Flashlight",own) lamp.Position=vec(0,1,0) lamp.attributes.remaining=20
assist.remotes.flashActivate=node("RemoteEvent","Activate")
assist.remotes.look=node("RemoteEvent","Look")
local blocker,lastParams,rays=nil,nil,0
function world:Raycast(_,_,params)
    rays+=1 lastParams=params
    return blocker
end
function world:Blockcast() return nil end
local function activate()
    hub.focus=true hub.cfg.menuVisible=false hub.inputBlocked=false input.text=nil
    hub.cfg.assist.flashlight=true lamp.Parent=own lamp.attributes.remaining=20
    killer.attributes.IsDead=nil killer.attributes.HasEscaped=nil enemy.attributes.IsDead=nil ehum.Health=100
    head.Parent=enemy head.Position=vec(0,2,-20) torso.Position=vec(0,0,-20) eroot.Position=torso.Position
    head.CFrame=cf() head.CFrame.LookVector=vec(0,0,1)
    eroot.CFrame=cf() eroot.CFrame.LookVector=vec(0,0,1)
    blocker=nil assist:intercept(assist.remotes.flashActivate,{lamp,true})
end
scenario("offscreen wide acquisition removes crosshair precision requirement",function()
    activate() head.Position=vec(20,2,20) torso.Position=vec(20,0,20) eroot.Position=torso.Position
    head.CFrame.LookVector=vec(0,0,-1) eroot.CFrame.LookVector=vec(0,0,-1)
    local target=assist:target("flashlight",true)
    check(target and target.part==head,"Magic flashlight cannot acquire offscreen around the player")
    check(target.direction:Dot((head.Position-lamp.Position).Unit)>.99999,"Auto-aim did not align the real beam to Head")
    check(assist:target("gun",true)==nil,"Wide flashlight mode leaked into gun selection")
end)
scenario("automatic beams exclude rear angles and recheck a turn immediately",function()
    activate()
    check(assist:target("flashlight")~=nil,"Frontal beam rejected")
    head.CFrame.LookVector=vec(0,0,-1) eroot.CFrame.LookVector=vec(0,0,-1)
    check(assist:target("flashlight")==nil and assist.targetAudit.reason=="rear-angle-excluded",
        "Cached target permitted a rear blind after killer turned away")
    local args={1,2,3,4,cf(),vec(0,0,-1)} local original=args[6]
    local _,changed=assist:intercept(assist.remotes.look,args)
    check(not changed and args[6]==original,"Rear-angle target modified a native beam submission")
    eroot.CFrame.LookVector=vec(0,0,1)
    check(assist:target("flashlight")==nil,"Rear-facing head borrowed a forward-facing body")
end)
scenario("wider front-side angle remains eligible while unknown facing is rejected",function()
    activate()
    local radians=math.rad(78)
    head.CFrame.LookVector=vec(math.sin(radians),0,math.cos(radians))
    eroot.CFrame.LookVector=head.CFrame.LookVector
    check(assist:target("flashlight")~=nil,"Front-side angle unnecessarily required exact head-on alignment")
    eroot.CFrame.LookVector=vec()
    check(assist:target("flashlight")==nil,"Unknown body facing permitted automatic back-angle assistance")
    check(not Assist.flashAngle(lamp.Position,nil,nil),"Missing facing data was accepted")
end)
scenario("head stays preferred over a more central torso",function()
    activate() head.Position=vec(3,2,-20)
    local target=assist:target("flashlight")
    check(target and target.part==head,"Torso centre score replaced an available head target")
end)
scenario("cached target rechecks a new obstruction within the same frame",function()
    activate() check(assist:target("flashlight")~=nil,"Clear initial flashlight target missing")
    local wall=node("Part","Wall",world)
    blocker={Instance=wall}
    check(assist:target("flashlight")==nil,"Sub-25ms cached direction crossed a new wall")
    check(assist.targetAudit.reason=="blocked-line-of-sight","Obstruction was not diagnosed")
end)
scenario("other survivors remain physical beam blockers",function()
    activate()
    local ally=node("Player","Ally",players) ally.role="survivors"
    local allyChar=node("Model","AllyBody",world) ally.Character=allyChar
    local allyPart=node("Part","Torso",allyChar)
    function players:GetPlayers() return {player,killer,ally} end
    blocker={Instance=allyPart}
    check(assist:target("flashlight")==nil,"Helper claimed a clear beam through another survivor")
    check(#lastParams.FilterDescendantsInstances==1 and lastParams.FilterDescendantsInstances[1]==own,
        "Other players were erased from beam visibility")
    function players:GetPlayers() return {player,killer} end
end)
scenario("beam submissions stay manual and report unconfirmed outcomes honestly",function()
    activate()
    local args={1,2,3,4,cf(),vec(0,0,-1)}
    local _,changed=assist:intercept(assist.remotes.look,args)
    check(changed and args[6]:Dot((head.Position-lamp.Position).Unit)>.99999,"Native Look submission was not retargeted")
    check(assist.flashBeam and assist.flashBeam.submissions==1,"Beam session not observed")
    now+=.4 assist:observeOutcome(now)
    local outcome
    for _,event in ipairs(records) do if event.kind=="aim.beam-outcome" then outcome=event.data end end
    check(outcome and outcome.classification=="blind-unconfirmed" and outcome.saveConfirmed==false,
        "A locally clear beam manufactured a server blind/save")
end)
scenario("replicated blind change is observed without claiming personal attribution",function()
    activate() enemy.attributes.Blindness=0
    assist:intercept(assist.remotes.look,{1,2,3,4,cf(),vec(0,0,-1)})
    enemy.attributes.Blindness=1 now+=.11 assist:observeOutcome(now)
    now+=.4 assist:observeOutcome(now)
    local outcome
    for _,event in ipairs(records) do if event.kind=="aim.beam-outcome" then outcome=event.data end end
    check(outcome and outcome.blindStateChanged and outcome.attribution=="observed-target-state-only"
        and not outcome.saveConfirmed,"Another player's blind was attributed as a confirmed personal save")
end)
for _,mode in ipairs({"empty","foreign-item","deactivated","focus","text","menu","dead","escaped","destroyed","range"}) do
    scenario("wide helper stops for "..mode,function()
        activate()
        if mode=="empty" then lamp.attributes.remaining=0
        elseif mode=="foreign-item" then lamp.Parent=enemy
        elseif mode=="deactivated" then assist:intercept(assist.remotes.flashActivate,{lamp,false})
        elseif mode=="focus" then hub.focus=false
        elseif mode=="text" then input.text={}
        elseif mode=="menu" then hub.cfg.menuVisible=true
        elseif mode=="dead" then ehum.Health=0
        elseif mode=="escaped" then killer.attributes.HasEscaped=true
        elseif mode=="destroyed" then head.Parent=nil torso.Parent=nil eroot.Parent=nil
        elseif mode=="range" then head.Position=vec(0,2,-90) end
        local args={1,2,3,4,cf(),vec(0,0,-1)} local old=args[6]
        local _,changed=assist:intercept(assist.remotes.look,args)
        check(not changed and args[6]==old,"Unavailable flashlight modified a native Look: "..mode)
        torso.Parent,eroot.Parent=enemy,enemy
    end)
end
scenario("owned arm is restored immediately when focus or fuel is lost",function()
    activate()
    local arm={} local restored,writes=0,0
    local originalPose=assist.flashlightPose
    function assist:flashlightPose(direction) return arm,{direction=direction} end
    function hub:writeOwned(object,key,pose) writes+=1 object[key]=pose end
    function hub:restoreOwned(object,key) restored+=1 object[key]=nil end
    assist:flashlightStep()
    check(writes==1 and assist.ownedArm==arm,"Active beam did not use the owned arm route")
    hub.focus=false assist:flashlightStep()
    check(restored==1 and not assist.ownedArm,"Focus loss retained an assisted arm pose")
    assist.flashlightPose=originalPose
end)
scenario("native facing uses wide target and releases on focus loss",function()
    activate() head.Position=vec(20,2,20)
    eroot.Position=vec(20,0,20)
    head.CFrame.LookVector=vec(0,0,-1) eroot.CFrame.LookVector=vec(0,0,-1)
    local received
    local facing={request=function(_,direction) received=direction end}
    function hub:module(name) if name=="Survivors.SurvivorFacing" then return facing end end
    assist:mountModules()
    local original=vec(0,0,-1)
    facing.request(root,original)
    check(received and received:Dot((head.Position-lamp.Position).Unit)>.99999,"Native facing and beam direction disagree")
    hub.focus=false facing.request(root,original)
    check(received==original,"Focus loss retained native facing correction")
end)
print("VD_RC44_FLASHLIGHT="..(failed==0 and "PASS" or "FAIL").." groups="..groups.." failed="..failed.." assertions="..count)
if failed>0 then error("rc44 flashlight regressions",0) end

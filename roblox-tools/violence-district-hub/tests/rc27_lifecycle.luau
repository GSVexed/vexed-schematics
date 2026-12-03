local cases=0
local function verify(ok,message) check(ok,message) cases+=1 end
local function makeHub(F)
    local scope=assert(F.env.loadstring(SCOPE))()
    local hub={active=true,round=false,scope=scope.new(),player=F.player,events={},assist={},
        cfg={assist={abyssCrouch=true},menuVisible=false},inputBlocked=false,recorder={closed=true},coverage={}}
    hub.S={Run=F.services.RunService,Input=F.services.UserInputService,Gui=F.services.GuiService,
        Replicated=F.services.ReplicatedStorage,Players=F.services.Players,Workspace=F.services.Workspace,
        VirtualInput=F.services.VirtualInputManager}
    function hub:roundActive() return self.round end
    function hub:isFocused() return F.focused end
    function hub:api() return nil end
    function hub:record(name,data) self.events[#self.events+1]={name=name,data=data} end
    function hub:cover() end
    function hub:report(_,problem) error(problem) end
    local inputs=assert(F.env.loadstring(INPUTS))()
    hub.inputs=inputs.mount(hub)
    return hub
end
local function count(hub,name)
    local result=0
    for _,event in ipairs(hub.events) do if event.name==name then result+=1 end end
    return result
end
local F=fixture()
local hub=makeHub(F)
F.character:FindFirstChildOfClass('Humanoid').Parent=nil
F.context.Parent=nil
local evidence=assert(F.env.loadstring(EVIDENCE))().mount(hub)
local human=F.create('Humanoid','Humanoid',F.character)
F.character.ChildAdded:Fire(human) F.character.ChildAdded:Fire(human)
human.Health=85
verify(count(hub,'movement.damage-observed')==1 and evidence.lastDamage.amount==15,
    'late Humanoid creates exactly one damage observer')
local context=F.create('LocalScript','CheckInterractable',F.character)
F.character.ChildAdded:Fire(context) F.character.ChildAdded:Fire(context)
context:SetAttribute('isVaulting',true)
verify(count(hub,'action.state')==1,'late action context creates exactly one attribute observer')
human.Parent=nil
local replacement=F.create('Humanoid','Humanoid',F.character)
F.character.ChildAdded:Fire(replacement)
human.Health=70 replacement.Health=90
verify(count(hub,'movement.damage-observed')==2 and evidence.lastDamage.amount==10,
    'replaced Humanoid disconnects old damage observer')
F.create('SpotLight','Beam',F.flash,{Enabled=true})
evidence:step(.1)
verify(hub.assist.flashPart==F.flash,'native equipped light becomes observed aim origin')
F.character.DescendantRemoving:Fire(F.flash)
verify(hub.assist.flashPart==nil and not evidence.flashCandidates[F.flash],
    'flashlight removal releases aim origin immediately')
F.character.DescendantAdded:Fire(F.flash) evidence:step(.3)
verify(hub.assist.flashPart==F.flash,'re-equipped native flashlight can be observed again')
F.flash.Parent=F.services.Workspace evidence:step(.5)
verify(hub.assist.flashPart==nil and not evidence.flashCandidates[F.flash],
    'fallback membership check clears dropped flashlight with a non-nil Parent')
hub.assist.flashPart=F.flash
local nextChar=F.create('Model','NextCharacter',F.services.Workspace)
evidence:attach(nextChar)
verify(hub.assist.flashPart==nil,'character replacement clears old flashlight origin')
replacement.Health=70 context:SetAttribute('isVaulting',false)
verify(count(hub,'movement.damage-observed')==2 and count(hub,'action.state')==1,
    'old character observers disconnect on replacement')
hub.scope:destroy()
verify(next(F.services.RunService.render)==nil,'evidence render observer disconnects on unload')

local C=fixture()
local crouchHub=makeHub(C) crouchHub.round=true
local crouch=assert(C.env.loadstring(AUTOCROUCH))().mount(crouchHub)
crouch.nextDiscover=math.huge
C.character:SetAttribute('Crouching',true) C.character:SetAttribute('Crouchingserver',true)
crouch.resetPulseCharacter=C.character crouch.resetPulseAt=0
crouch:step(0)
verify(crouch.ownPress and C.downKeys.LeftControl and crouchHub.actionOwner==crouch.actionLease,
    'toggle reset owns Ctrl and a matching short action lease')
verify(crouchHub.inputs:acquire('parry','Space')==nil,'reset pulse excludes another synthetic action')
C.time=.07 crouch:step(C.time)
verify(not C.downKeys.LeftControl and not crouch.ownPress and not crouchHub.actionOwner,
    'reset completion releases Ctrl and its own action lease')
C.time=.15 crouch.resetPulseAt=C.time crouch:step(C.time)
local foreign={kind='pallet',untilAt=1}
crouchHub.actionOwner=foreign
C.time=.23 crouch:step(C.time)
verify(crouchHub.actionOwner==foreign and not C.downKeys.LeftControl,
    'reset cleanup cannot clear another action owner')
crouchHub.actionOwner=nil
C.time=.3 crouch.resetPulseAt=C.time crouch:step(C.time)
crouchHub.cfg.menuVisible=true
C.time=.33 crouch:step(C.time)
verify(not C.downKeys.LeftControl and not crouchHub.actionOwner and not crouch.ownPress,
    'menu interruption releases the short reset lease and Ctrl')
crouchHub.scope:destroy()
verify(next(crouchHub.inputs.slots)==nil,'crouch lifecycle unload leaves no input ownership')
print('VD_RC27_LIFECYCLE_BEHAVIOR=PASS_'..cases)

local Evade = assert(loadstring(EVADE))()
local count=0
local function verify(ok,reason) check(ok,reason) count+=1 end
local function frame(kx,kz)
 return {player={x=0,z=0},killer={x=kx,z=kz},velocity={x=0,z=-2},
 manual={x=0,z=1},hasManual=true,speed=14,latency=.07}
end
local safe=function() return false end
local ground=function() return true end
verify(Evade.choose({})==nil,"invalid observations fail closed")
verify(Evade.choose(frame(0,70))==nil,"distant killer cannot drive movement")
local a=Evade.choose(frame(0,-9),safe,ground)
verify(a and type(a.direction)=="table","visible threat yields route")
verify(a.queries<=20,"spatial query budget")
local blockedLeft=function(x,z,nx,nz) return nx<-.02 end
local b=Evade.choose(frame(0,-9),blockedLeft,ground)
verify(b and b.queries<=20,"blocked side yields a safe route")
verify(not b.mode:find("left",1,true) or b.mode=="manual" or b.mode=="escape","blocked-left fallback")
local noFloor=function() return false end
verify(Evade.choose(frame(0,-9),safe,noFloor)==nil,"all ledge routes fail closed")
local alwaysWall=function() return true end
verify(Evade.choose(frame(0,-9),alwaysWall,ground)==nil,"all walls fail closed")
local headingX,headingZ=Evade.heading("spin-left",{x=0,z=1},{x=0,z=1},.66)
verify(math.abs(headingX)<.0001 and math.abs(headingZ-1)<.0001,"spin completes direction cycle")
local fakeX,fakeZ=Evade.heading("feint-left",{x=0,z=1},{x=0,z=1},.05)
local counterX,counterZ=Evade.heading("feint-left",{x=0,z=1},{x=0,z=1},.23)
verify(fakeX*counterX+fakeZ*counterZ<.8,"left feint reverses after the short fake")
local otherFakeX=select(1,Evade.heading("feint-right",{x=0,z=1},{x=0,z=1},.05))
verify(fakeX*otherFakeX<0,"mirror feints begin on opposite sides")
local chase=frame(0,-8)
chase.facing={x=0,z=1} chase.windup=true chase.closing=12 chase.turnReaction=.7
local last=Evade.choose(chase,safe,ground)
verify(last and last.queries<=20,"last-resort facing/windup decision stays bounded")
chase.previous="feint-left" chase.phase=.12
local heldRoute=Evade.choose(chase,safe,ground)
verify(heldRoute~=nil,"short feint commitment remains evaluable")
local smooth=Evade.steer({x=0,z=1},{x=0,z=-1},.05,9)
verify(smooth and smooth.z>.75,"180-degree flip cannot occur in one planning frame")
local repeated={x=0,z=1}
for i=1,12 do repeated=Evade.steer(repeated,{x=1,z=0},.05,9) end
verify(repeated.x>.95 and math.abs(repeated.z)<.3,"direction converges over consecutive updates")
verify(Evade.steer(nil,{x=1,z=0},.05,9).x==1,"unowned initial direction is accepted")
verify(Evade.steer({x=1,z=0},{x=0,z=0},.05,9)==nil,"zero desired direction fails closed")
local pattern={}
Evade.remember(pattern,"feint-left",1)
Evade.remember(pattern,"feint-left",1.1)
verify(#pattern==1,"one continuous held manoeuvre counts once")
Evade.remember(pattern,"feint-left",2)
Evade.remember(pattern,"feint-left",3.2)
verify(Evade.patternPenalty("feint-left",pattern,3.3)>Evade.patternPenalty("feint-right",pattern,3.3),
    "repeated left-feint is penalised more than a different safe side")
local repeatPenalty=Evade.patternPenalty("feint-left",pattern,3.3)
verify(Evade.patternPenalty("feint-left",pattern,30)==0,"old enemy history decays")
verify(Evade.patternPenalty("escape",pattern,3.3)==0,
    "necessary straight escape is never penalised for predictability")
local alternating={}
for index,mode in ipairs({"feint-left","feint-right","feint-left"}) do
    Evade.remember(alternating,mode,index)
end
verify(Evade.patternPenalty("feint-right",alternating,3.5)>
    Evade.patternPenalty("arc-right",alternating,3.5),
    "ABAB fakes are punished independently of same-side turn choice")
for index=1,16 do Evade.remember(pattern,index%2==0 and "spin-left" or "arc-right",40+index) end
verify(#pattern==8,"bounded short-term memory")
local novelty=frame(0,-8)
novelty.windup=true novelty.facing={x=0,z=1} novelty.closing=12
novelty.history=pattern novelty.now=55
local cautious=Evade.choose(novelty,safe,ground)
verify(cautious and cautious.queries<=20,"adaptation preserves geometric query budget")
verify(repeatPenalty>0,"repetition penalty actually registered")
local fakeLeftX=select(1,Evade.heading("feint-spin-right",{x=0,z=1},{x=0,z=1},.07))
local spinRightX=select(1,Evade.heading("feint-spin-right",{x=0,z=1},{x=0,z=1},.29))
verify(fakeLeftX<0 and spinRightX>0,"fake-left then spin-right has opposite turn phases")
local fakeRightX=select(1,Evade.heading("feint-spin-left",{x=0,z=1},{x=0,z=1},.07))
local spinLeftX=select(1,Evade.heading("feint-spin-left",{x=0,z=1},{x=0,z=1},.29))
verify(fakeRightX>0 and spinLeftX<0,"mirror fake-right then spin-left")
local fullX,fullZ=Evade.heading("feint-spin-right",{x=0,z=1},{x=0,z=1},.84)
verify(math.abs(fullX)<.0001 and math.abs(fullZ-1)<.0001,
    "feint spin finishes pointing outward instead of spinning forever")
local cooldown=frame(0,-7)
cooldown.facing={x=0,z=1} cooldown.windup=true cooldown.closing=12
cooldown.spinCooldown=.8
local cooled=Evade.choose(cooldown,safe,ground)
verify(cooled and cooled.mode:sub(1,4)~="spin" and cooled.mode:sub(1,10)~="feint-spin",
    "shared cooldown excludes repetitive full spins and feint-spins")
local c={GetMoveVector=function() return "W" end}
local wrapper,method=Evade.attach(c,function() return "evade" end)
verify(c:GetMoveVector()=="evade","wrapper feeds native consumer")
wrapper() verify(c:GetMoveVector()=="W","owned wrapper restores original")
local inherited=setmetatable({}, {__index={GetMoveVector=function() return "native" end}})
local undo=Evade.attach(inherited,function() return "assist" end)
verify(inherited:GetMoveVector()=="assist","inherited method may be wrapped")
undo()
verify(rawget(inherited,"GetMoveVector")==nil and inherited:GetMoveVector()=="native","inherited method restored without shadow")
local foreign={GetMoveVector=function() return "original" end}
local own=Evade.attach(foreign,function() return "wrapped" end)
foreign.GetMoveVector=function() return "foreign" end
own()
verify(foreign:GetMoveVector()=="foreign","foreign patch not overwritten")
local throwing={GetMoveVector=function() return "native" end}
local stop=Evade.attach(throwing,function() error("unavailable") end)
verify(throwing:GetMoveVector()=="native","provider failure returns original")
stop()
verify(Evade.attach({},function() end)==nil,"unsupported controller rejected")
print("VD_RC28_EVADE_BEHAVIOR=PASS_"..count)

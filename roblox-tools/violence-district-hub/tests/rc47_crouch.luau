local Scope=assert(loadstring(SCOPE))()
local passed,failed,checks=0,0,0
local function expect(ok,why) checks+=1 assert(ok,why) end
local function test(name,fn)
 local ok,err=pcall(fn)
 if ok then passed+=1 print("PASS "..name) else failed+=1 print("FAIL "..name..": "..tostring(err)) end
end
local function setup()
 local F=fixture()
 local h={active=true,scope=Scope.new(),player=F.player,cfg={assist={abyssCrouch=true},menuVisible=false},events={}}
 h.S={Input=F.services.UserInputService,Players=F.services.Players,VirtualInput=F.services.VirtualInputManager,Run=F.services.RunService}
 function h:roundActive()return self.round~=false end
 function h:isFocused()return F.focused end
 function h:api()return nil end
 function h:record(kind,data)self.events[#self.events+1]={kind=kind,data=data}end
 function h:report(_,why)error(why)end
 h.inputs=assert(F.env.loadstring(INPUTS))().mount(h)
 local M=assert(F.env.loadstring(AUTOCROUCH))()
 F.enemy:SetAttribute("MorphedKiller","Abysswalker")
 F.enemy.PrimaryPart.CFrame=cf(0,0,-10)
 local animator=F.create("Animator","Animator",F.enemy:FindFirstChildOfClass("Humanoid"))
 local track=F.create("AnimationTrack","DarkSeverance",nil,{IsPlaying=true,TimePosition=0,Speed=1,Length=3})
 track.Animation=F.create("Animation","Attack",nil,{AnimationId="rbxassetid://100014992013740"})
 animator.tracks={track}
 function animator:GetPlayingAnimationTracks()return self.tracks end
 local c=M.mount(h) h.abyssCrouch=c
 local function step(t,phase)
  F.time=t if phase~=nil then track.TimePosition=phase end c:step(t)
 end
 local function start(ack)
  step(0,0) step(.25,.25)
  expect(c.startedByHub and F.downKeys.LeftControl,"Native crouch did not begin")
  if ack~=false then F.character:SetAttribute("Crouchingserver",true) F.character:SetAttribute("Crouching",true) step(.36,.36) end
 end
 return F,h,c,track,step,start,animator,M
end
test("reliable strike cue protects past 1.25 without holding through all recovery",function()
 local F,h,c,t,step,start=setup() start()
 step(1.25,1.25) expect(c.startedByHub and F.downKeys.LeftControl,"Recorded phase 1.25 still uncrouches")
 step(1.7,1.7) expect(not c.startedByHub and not F.downKeys.LeftControl,"Reliable strike estimate unnecessarily held full recovery")
 expect(t.IsPlaying,"Fixture ended the animation instead of testing early recovery release")
 h.scope:destroy()
end)
test("late uncertain cue falls back to native recovery without guessing early end",function()
 local F,h,c,t,step=setup()
 step(0,.7) expect(c.startedByHub,"Late in-range cue did not start crouch")
 F.character:SetAttribute("Crouchingserver",true) step(.1,.8)
 step(1.7,2.4) expect(c.startedByHub,"Late uncertain cue guessed an early damage endpoint")
 F.time=2.3 t.TimePosition=3 t.IsPlaying=false t.Stopped:Fire()
 step(2.5) expect(c.startedByHub,"Recovery fallback skipped stop grace")
 step(2.8) expect(not c.startedByHub,"Recovery fallback never completed")
 h.scope:destroy()
end)
test("early stop and reset phase cannot bypass the real-time floor",function()
 local F,h,c,t,step,start=setup() start()
 F.time=.45 t.TimePosition=0 t.IsPlaying=false t.Stopped:Fire()
 step(.7) expect(c.startedByHub,"120ms interruption still ended duck")
 step(1.5) expect(c.startedByHub,"Early stop bypassed bounded ping grace")
 step(1.7) expect(not c.startedByHub,"Stopped attack never recovered")
 h.scope:destroy()
end)
test("accelerated playback cannot bypass wall-clock or recovery guards",function()
 local F,h,c,t,step,start=setup() t.Speed=2 start()
 step(.65,1.3) expect(c.startedByHub,"Fast playback caused early stand")
 F.time=1.5 t.TimePosition=3 t.IsPlaying=false t.Stopped:Fire()
 step(1.7) expect(c.startedByHub,"Fast playback bypassed stop grace")
 step(1.95) expect(not c.startedByHub,"Accelerated recovered attack retained crouch")
 h.scope:destroy()
end)
test("late acknowledgement is accepted without early key-up or second press",function()
 local F,h,c,t,step,start=setup() start(false)
 step(.7,.7) expect(c.startedByHub and F.downKeys.LeftControl,"Ack delay caused premature release")
 F.character:SetAttribute("Crouchingserver",true) step(.95,.95)
 expect(c.ownAck and c.stats.crouched==1,"Late real server crouch was not observed")
 local downs=0 for _,e in ipairs(F.keyEvents) do if e.pressed then downs+=1 end end
 expect(downs==1,"Delayed acknowledgement generated duplicate toggle input")
 h.scope:destroy()
end)
test("unacknowledged input stays bounded and never claims server crouch",function()
 local F,h,c,t,step,start=setup() start(false)
 step(1.3,1.3) expect(c.startedByHub and not c.ownAck,"Unacknowledged protection was cut short or fabricated")
 F.time=3 t.IsPlaying=false t.Stopped:Fire() step(3.4,3)
 expect(not c.startedByHub and c.stats.crouched==0,"Unacknowledged attempt became proof or leaked input")
 h.scope:destroy()
end)
test("late replicated hit extends post-stop quiet time",function()
 local F,h,c,t,step,start=setup() start()
 F.time=3 t.TimePosition=3 t.IsPlaying=false t.Stopped:Fire()
 F.time=3.2 F.enemy:SetAttribute("SlashHitAt",1)
 step(3.4) expect(c.startedByHub,"Late hit marker did not extend duck")
 step(3.7) expect(not c.startedByHub,"Late marker quiet time never ended")
 h.scope:destroy()
end)
test("missing Stopped event is backfilled from playing state",function()
 local F,h,c,t,step,start=setup() start()
 t.IsPlaying=false step(3,3) step(3.2)
 expect(c.startedByHub,"Playing-state backfill skipped grace")
 step(3.5) expect(not c.startedByHub,"Missing signal held crouch until failsafe")
 h.scope:destroy()
end)
test("stale stopped track cannot rearm but a real replay can",function()
 local F,h,c,t,step,start,animator=setup() start()
 F.time=3 t.IsPlaying=false t.Stopped:Fire() step(3.5,3)
 F.character:SetAttribute("Crouchingserver",false) F.character:SetAttribute("Crouching",false)
 t.IsPlaying=true
 for i=1,8 do step(3.5+i*.3,.3) end
 expect(c.stats.attempted==1,"Stale backfill replayed an already retired attack")
 F.time=7 t.TimePosition=0 animator.AnimationPlayed:Fire(t)
 step(7.25,.25) expect(c.stats.attempted==2 and c.startedByHub,"Real AnimationPlayed replay remained retired")
 h.scope:destroy()
end)
for _,kind in ipairs({"menu","focus","dead","disabled","round","morph"}) do
 test("real safety interruption still releases immediately: "..kind,function()
  local F,h,c,t,step,start=setup() start()
  if kind=="menu" then h.cfg.menuVisible=true
  elseif kind=="focus" then F.focused=false F.services.UserInputService.WindowFocusReleased:Fire()
  elseif kind=="dead" then F.character:FindFirstChildOfClass("Humanoid").Health=0
  elseif kind=="disabled" then h.cfg.assist.abyssCrouch=false
  elseif kind=="round" then h.round=false
  elseif kind=="morph" then F.enemy:SetAttribute("MorphedKiller","Other") end
  step(.5,.5)
  expect(not c.startedByHub and not F.downKeys.LeftControl and not h.actionOwner,"Safety interruption retained owned Ctrl")
  expect(c.resetPulseAt==nil,"Unsafe cancellation scheduled uncrouch toggle")
  h.scope:destroy()
 end)
end
test("missing recovery signal hits bounded failsafe without rearming stale track",function()
 local F,h,c,t,step,start=setup() start()
 step(4.3,.7) expect(not c.startedByHub and not F.downKeys.LeftControl,"Frozen animation retained Ctrl indefinitely")
 step(5.5,.7) expect(c.stats.attempted==1,"Frozen track repeated the failed action")
 h.scope:destroy()
end)
test("manual crouch remains owned by the player",function()
 local F,h,c,t,step,start=setup()
 F.downKeys.LeftControl=true step(0,0) step(.3,.3)
 expect(not c.startedByHub and #F.keyEvents==0 and F.downKeys.LeftControl,"Helper pressed or released the player's Ctrl")
 h.scope:destroy()
end)
print(string.format("VD_RC47_CROUCH=%s cases_passed=%d cases_failed=%d assertions=%d",failed==0 and "PASS" or "FAIL",passed,failed,checks))
if failed>0 then error("rc47 crouch regression failures",0)end

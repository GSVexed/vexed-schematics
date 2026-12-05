local k=fixture()
local h=k:load(BUNDLE)
assert(h and h.running)
h.ui:SetOpen(false)
local legacyCalls=0
function k.services.VirtualUser:CaptureController() legacyCalls+=1 error("Legacy capture path must not run") end
function k.services.VirtualUser:Button2Down() legacyCalls+=1 error("Untracked input must not run") end
-- Cross the real idle-delay boundary in the mock, then exercise the native event.
for _=1,120*60 do k:frame(1/60) end
k.player.Idled:Fire(120)
assert(k.mouse2Down and h.sender.held.Mouse2 and h.sender.held.Mouse2.owner=="antiidle","Idle input bypassed ownership tracking")
local count=#k.events
k.player.Idled:Fire(120)
assert(#k.events==count,"Repeated idle callback duplicated a held input")
k:advance(0.1) h.sender:tick()
assert(not k.mouse2Down and not h.sender.held.Mouse2 and h.idlePhase=="released","Idle input did not release through its lease")
assert(legacyCalls==0,"Anti-idle invoked VirtualUser capture")
-- Respect a real right-mouse hold, focus, typing and menu interactions.
k.physical.Mouse2=true count=#k.events k.player.Idled:Fire(150)
assert(#k.events==count,"Anti-idle replaced a physical right-mouse hold")
k.physical.Mouse2=false h.sender:setFocused(false) k.player.Idled:Fire(180)
assert(#k.events==count,"Unfocused idle input reached the backend")
h.sender:setFocused(true) k.focused={} k.player.Idled:Fire(210)
assert(#k.events==count,"Anti-idle injected while typing")
k.focused=nil h.ui:SetOpen(true) k.player.Idled:Fire(240)
assert(#k.events==count,"Anti-idle injected with the menu open")
h.ui:SetOpen(false) k.player.Idled:Fire(270)
assert(k.mouse2Down)
-- A camera disappearing or unload before the timer must still release input.
k.services.Workspace.CurrentCamera=nil h.unload()
assert(not k.mouse2Down and not h.sender.held.Mouse2,"Camera loss/unload left the anti-idle mouse button held")
k:advance(0.1)
assert(not k.mouse2Down and legacyCalls==0)
local banner=0 for _,line in ipairs(k.prints or {}) do if line:find("[VEXED INK BOOT] version=3.1.2",1,true) then banner+=1 end end
assert(banner==1,"Startup version could not be verified unambiguously")
print("PASS: delayed idle event, tracked right-button lease/release, duplicate suppression, physical holds, focus/typing/menu gates, camera loss and unload before timer; legacy capture never invoked.")
local f=fixture()
f.env.U=f:load(SOURCES.util)
local Sender=f:load(SOURCES.input)
local sender=Sender.new(f.env,f.services.UserInputService,f.game)
sender:setFocused(true) f.failDown=true
local downs,ups=0,0
f.env.mouse1press=function() downs+=1 end f.env.mouse1release=function() ups+=1 end
assert(not sender:pulse("antiidle","Mouse2") and downs==0 and ups==0,"Missing right-button backend accidentally clicked the left button")
f.env.mouse2press=function() downs+=1 end
f:advance(0.2)
assert(not sender:pulse("antiidle","Mouse2") and downs==0,"A native press without a release backend was accepted")
f.env.mouse2press=nil f.env.mouse2release=function() ups+=1 end
f:advance(0.2)
assert(not sender:pulse("antiidle","Mouse2") and ups==0,"A native release-only backend was reported as a successful press")
sender:Destroy()
print("PASS: native input requires matching press/release functions and never substitutes the other mouse button.")
-- Reproduce the old defect: a transient VirtualUser key-up failure is swallowed,
-- leaving a button held even after the old hub unloads.
local old=fixture()
old.camera.CFrame=old.cf(0,0,0)
function old.services.VirtualUser:CaptureController() end
function old.services.VirtualUser:Button2Down() old.mouse2Down=true end
function old.services.VirtualUser:Button2Up() error("Transient legacy key-up failure") end
local previous=old:load(LEGACY_BUNDLE)
previous.ui:SetOpen(false)
old.player.Idled:Fire(120)
assert(old.mouse2Down and not previous.sender.held.Mouse2)
old:advance(0.1)
previous.unload()
assert(old.mouse2Down,"Legacy failure no longer reproduces; reassess regression fixture")
local fixed=fixture()
local current=fixed:load(BUNDLE)
current.ui:SetOpen(false)
fixed.player.Idled:Fire(120)
fixed.failUp=true fixed:advance(0.1)
assert(current.sender.held.Mouse2 and current.sender.held.Mouse2.releasePending,"New path forgot a failed release")
fixed.failUp=false fixed:frame(0.1)
assert(not fixed.mouse2Down and not current.sender.held.Mouse2,"New path did not recover a transient key-up failure")
current.unload()
print("PASS: old delayed VirtualUser release failure reproduced; replacement retains ownership and retries the failed release.")

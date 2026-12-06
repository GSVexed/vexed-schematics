local kit=fixture()
local m=kit:load(MODULES)
local C=m.Core
-- New presets improve response/speed while old custom values round-trip exactly.
local saved=C.config({schema=1,menuScale=.85,profiles={volt={preset="Custom",acceleration=true,speedGain=7,response=1.03,strength=.9,handlingRevision=3}}})
local again=C.config(saved)
assert(again.menuScale==.85 and again.profiles.volt.speedGain==7 and again.profiles.volt.response==1.03 and again.profiles.volt.strength==.9)
assert(C.preset("Road").response==1.12 and C.preset("Pursuit").response==1.16)
assert(C.config({schema=1,menuScale=99}).menuScale==1.15)
-- Bounded acceleration across speeds, frame rates and enabled presets.
for _,preset in {"Road","Pursuit"} do
 local p=C.preset(preset)
 for _,hz in {30,60,144,240} do
  for _,speed in {0,10,49.14,120,250,500} do
   local s={driver=true,grounded=true,engine=true,blocked=false,park=false,up=1,forward=speed,lateral=0,gear=1,throttle=1,brake=0,steer=0,yaw=0,nativeCap=78}
   local a,l=C.acceleration(s,p,1/hz)
   assert(C.finite(a) and a>=0 and a<=7.26001 and l==0)
   s.brake=1; s.throttle=0
   local b=C.acceleration(s,p,1/hz)
   assert(b<=0 and speed+b/hz>=0)
   s.blocked=true;assert(C.acceleration(s,p,1/hz)==0)
  end
 end
end
kit:vehicle();kit:load(BUNDLE);kit:frames(30);kit:click("Road");kit:frames(60)
local wheel=kit.car.Wheels.FL
local old=wheel:FindFirstChild("#AV");old:Destroy()
local replacement=kit.object("BodyAngularVelocity","#AV",wheel)
local base=replacement.AngularVelocity
kit:frames(60)
assert(replacement.AngularVelocity.Magnitude>base.Magnitude,"Same-wheel motor replacement did not recover")
local force=kit.seat:FindFirstChild("VexedBVSForce")
assert(force.Force.Magnitude>0)
kit.raycast=function() error("fixture contact failure") end
kit.clock+=.2
kit.services.RunService.Heartbeat:Fire()
assert(force.Force.Magnitude==0 and not kit:report().faults.driving,"First contact error retained force or permanently disabled driving")
kit.raycast=nil;kit:frames(90)
assert(force.Force.Magnitude>0,"Transient contact failure failed to recover")
kit:click("Acceleration & higher speed")
assert(force.Force.Magnitude==0,"Disabling a feature did not cancel its existing force immediately")
kit:control():Invoke("unload")
assert(kit:connectionCount()==0 and kit.worldScans==0)
print("PASS all-round: bounded buffs, saved tuning, streamed motor recovery, first-error release and immediate toggle cleanup")

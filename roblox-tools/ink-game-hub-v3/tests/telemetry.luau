local k=fixture();k.env.U=k:load(SOURCES.util)
local Telemetry=k:load(SOURCES.telemetry)
local reads,writes=0,0
k.env.readfile=function() reads+=1 error("No native filesystem") end
k.env.writefile=function() writes+=1 error("No native filesystem") end
local t=Telemetry.new(k.env,k.services.HttpService,"3.2.0")
for i=1,1500 do t:record("qte","input_sent",{ratio=0.5}) end
for i=1,12 do t:snapshot("TugOfWar",{{name="CircleBase",rotation=i}}) end
assert(#t.rows==600 and t.sequence==1512 and #t.snapshots==8)
assert(t:flush(true)==false and reads==0 and writes==0)
local after=Telemetry.new(k.env,k.services.HttpService,"3.2.0",t)
assert(after.segment==2 and after.sequence==1512 and #after.rows==600)
local exports=0;after.export=function() exports+=1 return true end
assert(after:flush(true) and exports==1)
after.enabled=false;after:record("qte","input_sent",{})
assert(after.sequence==1512 and reads==0 and writes==0)
print("PASS: bounded events/snapshots, in-memory handoff, recording OFF, external export and zero filesystem fallback.")

local k=fixture()
local Runtime=k:load(SOURCES.Runtime)({})
local jobs={}
k.env.task.defer=function(fn) jobs[#jobs+1]=coroutine.create(fn) end
local calls,stalls=0,0
local runtime=Runtime.new(function()
 calls+=1
 coroutine.yield("native_call_pending")
end,nil,function() stalls+=1 end)
runtime:step(0.034)
assert(#jobs==1)
local ok,reason=coroutine.resume(jobs[1])
assert(ok and reason=="native_call_pending")
k.clock+=0.4
for _=1,200 do runtime:step(0.034) end
assert(#jobs==1 and calls==1 and runtime.skipped==200 and stalls==1,
 "A yielding native call accumulated overlapping gameplay workers")
assert(runtime:diagnostics().workerAgeMs>=400)
assert(coroutine.resume(jobs[1]))
runtime:step(0.034)
assert(#jobs==2,"A completed slow worker did not recover automatically")
runtime:stop()
assert(coroutine.resume(jobs[2]))
assert(calls==1,"A queued worker ran after unload")
print("PASS: 200 incoming frames create one worker, one stall report, automatic recovery and no queued work after unload")

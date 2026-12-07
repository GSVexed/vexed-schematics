local function setup(modify)
 local k=fixture()
 local sources=table.clone(SOURCES)
 if modify then modify(k,sources) end
 function k.game:HttpGet(url) return assert(sources[url:match("/(%w+)%.lua$")]) end
 local host=k:load(AUTOEXEC)
 for _=1,52 do k:frame(.35) end
 host.setMenu(false)
 k.round.Value="Dalgona"
 k.services.Workspace.Values.GameStarted.Value=true
 return k,host
end
-- Force an actual constructor failure, keeping all requested features ON.
local k,h=setup(function(k,sources)
 k.env.failSender=true
 sources.Sender=sources.Sender:gsub('function Sender.new%(env,input,gameObject,telemetry%)',
  'function Sender.new(env,input,gameObject,telemetry) if env.failSender then error("fixture_sender_failure") end')
end)
for _=1,10 do k:frame(.1) end
local d=h.engine:diagnostics()
assert(not d.adapters.sender and not d.adapters.assists and not d.adapters.cookie and not d.adapters.qte,
 "An input consumer initialized against the missing sender")
assert(h.settings.cookie and h.settings.breathing and h.settings.qte,"Recovery changed saved feature switches")
assert(d.lastAdapterFailure=="sender initialization" and d.lastAdapterError:find("fixture_sender_failure",1,true)
 and type(d.lastAdapterFailureAt)=="number","Constructor failure lost its original error and occurrence time")
k.env.failSender=false
for _=1,45 do k:frame(.1) end
d=h.engine:diagnostics()
assert(d.adapters.sender and d.adapters.cookie and d.adapters.assists and d.adapters.qte,"Constructor did not recover")
-- Drop focus before a replacement sender is constructed.
k.services.UserInputService.WindowFocusReleased:Fire()
h.settings.cookie=false h.settings.breathing=false h.settings.qte=false
for _=1,4 do k:frame(.05) end
assert(not h.engine:diagnostics().adapters.sender,"Disabled input adapters retained the sender")
h.settings.cookie=true h.settings.breathing=true
for _=1,12 do k:frame(.05) end
assert(h.engine.input.focused==false,"Late sender initialization forgot focus loss")
assert(not h.engine.input:pulse("breathing","Q"),"Unfocused late adapter sent input")
k.services.UserInputService.WindowFocused:Fire()
k:frame(.05)
assert(h.engine.input:pulse("breathing","Q"))
-- Turning a feature off cancels its input permission before the next worker.
h.settings.breathing=false
assert(not h.engine.input:pulse("breathing","Q"),"Disabled feature sent input")
for _=1,4 do k:frame(.05) end
assert(not h.engine:diagnostics().adapters.assists,"Unused assist adapter was not destroyed")
-- Current-round changes invalidate input synchronously even before context polling.
k.round.Value="RedLightGreenLight"
assert(not h.engine.input:pulse("cookie","Mouse1"),"Stale-round sender accepted input")
for _=1,5 do k:frame(.05) end
assert(next(h.engine:diagnostics().adapters)==nil,"Prior round retained live adapters")
h.shutdown()

-- Run real deferred work on a controllable queue and suspend construction.
local pending={}
local a,host=setup(function(k)
 local nativeService=k.game.GetService
 function k.game:GetService(name)
  if name=="VirtualInputManager" then coroutine.yield("constructor_wait") end
  return nativeService(self,name)
 end
end)
a.env.task.defer=function(fn) pending[#pending+1]=coroutine.create(fn) end
local suspended
local function pump()
 local jobs=pending pending={}
 for _,co in ipairs(jobs) do
  local ok,why=coroutine.resume(co)
  assert(ok,tostring(why))
  if why=="constructor_wait" then suspended=co
  else assert(coroutine.status(co)=="dead","Unexpected yielded fixture") end
 end
end
for _=1,12 do a:frame(.1) pump() end
assert(suspended,"Did not suspend a real adapter constructor")
-- The constructor returns into a different round and a different feature set.
a.round.Value="RedLightGreenLight"
host.settings.cookie=false host.settings.breathing=false
assert(coroutine.resume(suspended))
for _=1,8 do a:frame(.05) pump() end
assert(next(host.engine:diagnostics().adapters)==nil,"Late constructor escaped round cancellation")
a.round.Value="Dalgona" host.settings.cookie=true
for _=1,10 do a:frame(.05) pump() end
assert(coroutine.status(suspended)=="suspended")
host.shutdown()
assert(coroutine.resume(suspended))
for _=1,10 do a:frame(.05) pump() end
assert(not a.env.VEXED_INK_V5 and #a.events==0,"Queued work executed gameplay after full unload")
for _,c in ipairs(a.services.RunService.Heartbeat.handlers) do assert(not c.Connected) end
print("PASS: failed dependencies recover, settings/focus/round ownership survive late construction, and queued work cannot revive unload")

local k=fixture()
-- Simulate a previous Roblox freeze during the Cookie module's compilation.
-- The report must survive, but user settings remain automatically enabled.
k.files["VEXED_INK_V5_LAST_START.flag"]="pending"
k.files["VEXED_INK_V5_TRACE.txt"]="INK5|enter|Module_Cookie|compile|Lobby|1796389200"
local network=0
function k.game:HttpGet(url)
 network+=1
 local name=url:match("/(%w+)%.lua$")
 return assert(SOURCES[name])
end
local state=k:load(AUTOEXEC)
assert(state and state.settings.autoRun and state.priorInterrupted,"Previous interruption must be reported")
assert(not state.recoveryBlock,"The previous incident must not permanently disable features")
assert(state.freezeSuspect=="Module_Cookie","Previous incomplete module was not identified")
assert(state.freezeReport:find("Unfinished operation",1,true),"Diagnostic must distinguish suspected freeze from a raised error")
assert(k.files["VEXED_INK_V5_LAST_FAULT.txt"]==k.files["VEXED_INK_V5_TRACE.txt"],"Prior freeze evidence was not archived")
for _=1,48 do k:frame(0.35) end
assert(state.ready and network==13 and #k.services.RunService.Heartbeat.handlers==0,
  "The next join should prepare all modules automatically")
k.round.Value="RedLightGreenLight"
k.services.Workspace.Values.GameStarted.Value=true
for _=1,6 do k:frame(0.4) end
assert(state.engine and state.engine.running,"No manual activation should be needed on the next round")
assert(state.settings.autoRun,"Automatic operation changed the saved ON/OFF choice")
local diagnostics=state.diagnostics()
assert(diagnostics.auto and diagnostics.auto.previous
 and diagnostics.auto.previous.section=="Module_Cookie",
 "The recovered checkpoint is absent from the copyable diagnostic report")
state.shutdown()
for _,c in ipairs(k.services.RunService.Heartbeat.handlers) do
 assert(not c.Connected,"Shutdown left an active gameplay Heartbeat")
end
assert(k.files["VEXED_INK_V5_LAST_START.flag"]=="ok",
 "Clean shutdown should clear only the startup marker")

local foreign=fixture()
foreign.game.GameId=12345
assert(foreign:load(AUTOEXEC)==nil and #foreign.services.RunService.Heartbeat.handlers==0,
 "V5 autoexec touched another game")
print("PASS: prior unfinished component is recorded across sessions, automatic mode stays ON, no manual activation, and safe cleanup")

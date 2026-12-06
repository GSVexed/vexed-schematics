local k=fixture()
local failOnce=true
local bytes=0
function k.game:HttpGet(url)
 local symbol=url:match("/(%w+)%.lua$")
 if symbol=="QTE" and failOnce then failOnce=false error("Simulated component transport error") end
 return assert(SOURCES[symbol],"Unknown source")
end
local state=k:load(AUTOEXEC)
assert(state and state.settings.autoRun and state.alive)
assert(#k.services.RunService.Heartbeat.handlers==0 and #k.events==0,
 "Diagnostic recorder added gameplay work during SAFE lobby bootstrap")
for _=1,85 do k:frame(0.35) end
assert(state.ready and state.loadedParts==14,
 "A transient module-download failure should be retried without disabling any feature")
assert(state.settings.qte and state.settings.autoRun,
 "Diagnostic failure changed the user's saved ON switches")
local stored=k.files["VEXED_INK_V5_TRACE.txt"] or ""
local failed=k.files["VEXED_INK_V5_LAST_FAULT.txt"] or ""
assert(stored:find("INK5|ok|Module_Engine|initialize",1,true),
 "Final module completion was not committed to disk")
assert(failed:find("INK5|error|Module_QTE|download",1,true),
 "Actual raised module error was not archived for later investigation")
assert(state.freezeLastError:find("Module_QTE",1,true),
 "Raised module error was not distinguished from an unreturned call")
-- Simulate a single recorded gameplay callback failure after the round begins.
k.round.Value="RedLightGreenLight"
k.services.Workspace.Values.GameStarted.Value=true
for _=1,8 do k:frame(0.4) end
assert(state.engine and state.engine.running,"Auto runtime did not start")
local before=#k.writes
state.faultRecorder.enter("qte")
state.faultRecorder.leave("qte",false,0.006)
assert(#k.writes==before,"Recording an adapter error wrote through the executor during gameplay")
local live=state.diagnostics()
assert(live.auto and live.auto.trace and live.auto.trace.section=="Adapter_qte"
 and live.auto.trace.phase=="error","Copied diagnostics did not include failed callback name")
state.shutdown()
assert((k.files["VEXED_INK_V5_LAST_FAULT.txt"] or ""):find("INK5|error|Adapter_qte|callback",1,true),
 "Deferred callback error was not preserved on clean unload")

-- Crash reproduction: terminate the client immediately after entering an operation.
local restart=fixture()
restart.files=k.files
restart.files["VEXED_INK_V5_TRACE.txt"]="INK5|enter|Module_Cookie|compile|Lobby|1796389200"
function restart.game:HttpGet(url)
 return assert(SOURCES[url:match("/(%w+)%.lua$")])
end
local renewed=restart:load(AUTOEXEC)
assert(renewed.freezePrevious and renewed.freezePrevious.section=="Module_Cookie"
 and renewed.freezePrevious.phase=="enter","Restart did not recover the last unfinished operation")
assert(renewed.freezeReport:find("Unfinished operation",1,true),
 "Unreturned operation must not be claimed as a confirmed crash cause")
assert(renewed.settings.autoRun==true and not renewed.recoveryBlock,
 "Recovering the evidence permanently disabled the hub")
renewed.shutdown()
print("PASS: staged error archive, native adapter error detection, across-client freeze breadcrumbs, no forced disabling and lobby-safe I/O")

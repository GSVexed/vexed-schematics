local k=fixture()
k.files["VEXED_INK_V5_LAST_START.flag"]="pending"
local network=0
function k.game:HttpGet(url)
 network+=1
 local name=url:match("/(%w+)%.lua$")
 return assert(SOURCES[name])
end
local state=k:load(AUTOEXEC)
assert(state and state.recoveryBlock and state.settings.autoRun,"Crash latch must preserve chosen settings but hold engine")
for _=1,48 do k:frame(0.35) end
assert(state.ready and network==13 and #k.services.RunService.Heartbeat.handlers==0)
k.round.Value="RedLightGreenLight"
k.services.Workspace.Values.GameStarted.Value=true
for _=1,6 do k:frame(0.4) end
assert(not state.engine and state.recoveryBlock,"Unconfirmed previous crash restarted engine without user recovery")
-- The resume button may explicitly clear the latch after user has assessed a freeze.
local button=k.pg:FindFirstChild("VexedInkV4Safe"):FindFirstChild("Window"):FindFirstChild("MasterGameplay")
button.MouseButton1Click:Fire()
assert(not state.settings.autoRun,"Safety hold should support a first press to pause")
button.MouseButton1Click:Fire()
assert(state.settings.autoRun and not state.recoveryBlock,"Resuming must clear crash latch")
for _=1,5 do k:frame(0.4) end
assert(state.engine and state.engine.running,"A recovered session should allow automatic gameplay again")
state.shutdown()
for _,c in ipairs(k.services.RunService.Heartbeat.handlers) do assert(not c.Connected,"Crash-recovery shutdown leaked game Heartbeat") end
assert(k.files["VEXED_INK_V5_LAST_START.flag"]=="ok","Clean shutdown should reset pending startup marker")
local foreign=fixture()
foreign.game.GameId=12345
assert(foreign:load(AUTOEXEC)==nil and #foreign.services.RunService.Heartbeat.handlers==0,"V5 autoexec touched a foreign game")
print("PASS: incomplete prior startup safely quarantines future automatic gameplay, supports deliberate recovery and cleans up")

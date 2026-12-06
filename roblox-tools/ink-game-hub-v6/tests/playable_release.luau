-- The playable build must restore automatic matches without eagerness.
local k=fixture()
local fetched={}
function k.game:HttpGet(url)
 assert(url:find("1b601911e91f730a9655c674e75b5dcf4a1f2fbe",1,true),"Unexpected module pin")
 local name=url:match("/(%w+)%.lua$")
 assert(name and SOURCES[name],"Unexpected gameplay module download")
 fetched[#fetched+1]=name
 return SOURCES[name]
end
local state=k:load(AUTOEXEC)
assert(state and state.version=="6.2.0" and state.settings.autoRun==true,
 "Playable build must auto-enable helpers without user restoring SAFE")
assert(state.settings.qte and state.settings.cookie and state.settings.tug,
 "Core assistance feature preferences were removed")
assert(state.settings.redlight==false,
 "Experimental local brake must not silently override the saved OFF default")
assert(state.menuOpen,"Compact menu missing")
assert(#k.services.RunService.Heartbeat.handlers==0,"Lobby attached gameplay events")
for _=1,54 do k:frame(.35) end
assert(state.ready and state.loadedParts==14,"Modular progressive loading failed")
assert(state.engine==nil,"Lobby should never launch live gameplay adapters")
assert(#fetched==14,"Expected all 14 independent modules")
k.round.Value="RedLightGreenLight"
k.services.Workspace.Values.GameStarted.Value=true
for _=1,15 do k:frame(.18) end
assert(state.engine and state.engine.running,"Round startup failed")
local d=state.engine:diagnostics()
assert(d.adapters and next(d.adapters)==nil,
 "RLGL with brake OFF must not initialize any irrelevant input/visual adapters")
assert(#k.services.RunService.Heartbeat.handlers==1,"Multiple match workers detected")
k.round.Value="Lobby"
k.services.Workspace.Values.GameStarted.Value=false
for _=1,8 do k:frame(.35) end
assert(state.engine==nil,"Gameplay engine did not cleanly unload after round")
state.settings.redlight=true
k.round.Value="RedLightGreenLight"
k.services.Workspace.Values.GameStarted.Value=true
for _=1,15 do k:frame(.18) end
assert(state.engine and state.engine.running,"Requested RLGL engine did not restart")
d=state.engine:diagnostics()
assert(d.adapters.sender and d.adapters.assists,"RLGL brake missing required adapters")
assert(not d.adapters.cookie and not d.adapters.qte and not d.adapters.checks and
 not d.adapters.navigation and not d.adapters.glass,
 "RLGL loaded unrelated minigame adapters")
k.round.Value="Lobby"
k.services.Workspace.Values.GameStarted.Value=false
for _=1,8 do k:frame(.35) end
state.settings.redlight=false
k.round.Value="HideAndSeek"
k.services.Workspace.Values.GameStarted.Value=true
for _=1,15 do k:frame(.18) end
assert(state.engine and state.engine.running,"Hide and Seek startup failed")
d=state.engine:diagnostics()
assert(d.adapters.navigation,"HNS did not load navigation")
assert(not d.adapters.cookie and not d.adapters.checks and not d.adapters.assists and not d.adapters.glass,
 "HNS loaded unrelated cookie/check/world adapters")
state.shutdown()
assert(not k.env.VEXED_INK_V5,"Full unload did not release owned singleton")
for _,signal in ipairs(k.services.RunService.Heartbeat.handlers) do
 assert(not signal.Connected,"Unloaded hub left a live Heartbeat connection")
end
print("PASS: playable v6.2 enables all saved features on demand, avoids six irrelevant subsystems per round, and cleans up fully")

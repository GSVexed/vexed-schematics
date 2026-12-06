local k=fixture()
function k.game:HttpGet(url)
 local name=url:match("/(%w+)%.lua$")
 assert(name and SOURCES[name],"Unexpected module: "..tostring(url))
 return SOURCES[name]
end
local s=k:load(AUTOEXEC)
assert(s.version=="6.1.2" and s.isolationTier=="core","Isolation must default to CORE on next join")
assert(s.settings.autoRun and s.settings.qte,"Saved feature preferences were modified")
local menu=k.pg:FindFirstChild("VexedInkV4Safe")
assert(menu and s.menuOpen,"Compact UI did not load")
local window=menu:FindFirstChild("Window")
for _,tier in ipairs({"ui","core","assists","world","redlight","full"}) do
 assert(window:FindFirstChild("Isolation_"..tier),"Stage selector missing: "..tier)
end
assert(#k.services.RunService.Heartbeat.handlers==0,"Unexpected gameplay while in lobby")
for _=1,52 do k:frame(0.35) end
assert(s.ready and s.loadedParts==14,"All 14 modules must stage one at a time")
assert(s.engine==nil,"Gameplay started before round")
k.round.Value="RedLightGreenLight"
k.services.Workspace.Values.GameStarted.Value=true
for _=1,10 do k:frame(0.2) end
assert(s.engine and s.engine.running,"CORE runtime failed to start")
assert(s.engine.config.qte==false and s.engine.config.redlight==false
 and s.engine.config.overlays==false,"CORE ran gated features")
assert(s.settings.qte==true and s.settings.autoRun==true,
 "Isolation polluted saved feature switches")
assert(s.selectIsolationTier("full")==false,
 "Stage switched mid-round despite boundary guard")
k.services.Workspace.Values.GameStarted.Value=false
k.round.Value="Lobby"
for _=1,7 do k:frame(0.4) end
assert(s.engine==nil,"Runtime did not stop after match")
assert(s.selectIsolationTier("assists"),"Could not select minigames stage")
k.round.Value="RedLightGreenLight"
k.services.Workspace.Values.GameStarted.Value=true
for _=1,10 do k:frame(0.2) end
assert(s.engine and s.engine.running,"Minigame stage failed to start")
assert(s.engine.config.qte==true and s.engine.config.redlight==false
 and s.engine.config.players==0,"Minigames stage leaked world/redlight work")
k.services.Workspace.Values.GameStarted.Value=false
k.round.Value="Lobby"
for _=1,7 do k:frame(0.4) end
assert(s.selectIsolationTier("world"),"Could not select world stage")
k.round.Value="RedLightGreenLight"
k.services.Workspace.Values.GameStarted.Value=true
for _=1,10 do k:frame(0.2) end
assert(s.engine and s.engine.running and s.engine.config.qte==false
 and s.engine.config.overlays==true and s.engine.config.players>0,
 "World stage not isolated")
k.services.Workspace.Values.GameStarted.Value=false
k.round.Value="Lobby"
for _=1,7 do k:frame(0.4) end
assert(s.selectIsolationTier("redlight"),"Could not select redlight stage")
k.round.Value="RedLightGreenLight"
k.services.Workspace.Values.GameStarted.Value=true
for _=1,10 do k:frame(0.2) end
assert(s.engine and s.engine.running and s.engine.config.redlight==true
 and s.engine.config.qte==false,"Redlight stage not isolated")
k.services.Workspace.Values.GameStarted.Value=false
k.round.Value="Lobby"
for _=1,7 do k:frame(0.4) end
assert(s.selectIsolationTier("full"),"Could not select full stage")
k.round.Value="RedLightGreenLight"
k.services.Workspace.Values.GameStarted.Value=true
for _=1,10 do k:frame(0.2) end
assert(s.engine and s.engine.running and s.engine.config.qte==true
 and s.engine.config.redlight==false,
 "Full stage must honor original saved switches")
s.shutdown()
assert(not k.env.VEXED_INK_V5,"Shutdown must remove hub singleton")
print("PASS: tiered UI/core/assists/world/redlight/full, round barrier, and saved switch preservation")

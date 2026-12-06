local k=fixture()
function k.game:HttpGet(url) return assert(SOURCES[url:match("/(%w+)%.lua$")]) end
local h=k:load(AUTOEXEC)
for _=1,52 do k:frame(.35) end
h.setMenu(false)
h.settings.redlight=true h.settings.overlays=true h.settings.players=2 h.settings.glass=2
h.settings.jump=true h.settings.zoom=true h.settings.fovEnabled=true
local rounds={"RedLightGreenLight","Dalgona","TugOfWar","Pentathlon","JumpRope","Mingle","HideAndSeek","GlassBridge","LightsOut"}
local start=k.clock
local reads=k.treeReads or 0
local maximumLive=0
local respawns=0
for visit=1,360 do
 local round=rounds[(visit-1)%#rounds+1]
 k.round.Value=round k.services.Workspace.Values.GameStarted.Value=true
 for frame=1,600 do
  if frame==280 then
   k.services.UserInputService.WindowFocusReleased:Fire()
  elseif frame==285 then
   k.services.UserInputService.WindowFocused:Fire()
  elseif frame==420 then
   h.setMenu(true)
  elseif frame==425 then
   h.setMenu(false)
  end
  k:frame(1/30)
  local live=0
  for _,con in ipairs(k.services.RunService.Heartbeat.handlers) do if con.Connected then live+=1 end end
  maximumLive=math.max(maximumLive,live)
  assert(live<=1,"Long session accumulated workers")
 end
 local e=assert(h.engine)
 assert(e.running,"Engine stopped during long session")
 for adapter,count in pairs(e.errors) do assert(count==0,"Long session error in "..adapter) end
 if visit%18==0 then
  local old=k.character
  local fresh=k.object("Model","Character"..visit,k.services.Workspace)
  k.humanoid=k.object("Humanoid","Humanoid",fresh,{Health=100,MaxHealth=100,WalkSpeed=16,HipHeight=2,FloorMaterial=k.enum.Material.Plastic})
  k.root=k.object("Part","HumanoidRootPart",fresh)
  k.player.Character=fresh k.character=fresh
  k.player.CharacterAdded:Fire(fresh)
  old.Parent=nil respawns+=1
 end
 if visit%9==0 then
  k.services.Workspace.Values.GameStarted.Value=false k.round.Value="Lobby"
  for _=1,35 do k:frame(1/30) end
  assert(not h.engine,"Lobby retained gameplay runtime")
 end
end
h.shutdown()
for _=1,90 do k:frame(1/30) end
for _,signal in ipairs({k.services.RunService.Heartbeat,k.services.UserInputService.InputBegan,
 k.services.UserInputService.InputChanged,k.services.UserInputService.InputEnded,
 k.services.UserInputService.WindowFocusReleased,k.services.UserInputService.WindowFocused,k.player.CharacterAdded,k.player.Idled}) do
 for _,con in ipairs(signal.handlers) do assert(not con.Connected,"Long-session unload retained listener") end
end
assert(#k.delayed==0,"Unloaded long session retained scheduled callbacks")
assert(not k.pg:FindFirstChild("VexedInkDdakjiGuide") and not k.services.Workspace:FindFirstChild("VexedInkVisualsV3"))
print(("BENCHMARK: %.1f simulated minutes, 216000 frames, 360 round visits, %d respawns, max %d worker, %d tree snapshots; full cleanup"):format((k.clock-start)/60,respawns,maximumLive,(k.treeReads or 0)-reads))

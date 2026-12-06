local k=fixture()
function k.game:HttpGet(url) return assert(SOURCES[url:match("/(%w+)%.lua$")]) end
local state=k:load(AUTOEXEC)
for _=1,52 do k:frame(0.35) end
state.setMenu(false)
k.round.Value="RedLightGreenLight"
k.services.Workspace.Values.GameStarted.Value=true
for _=1,10 do k:frame(0.08) end
local engine=assert(state.engine)
local rounds={"RedLightGreenLight","LightsOut","Dalgona","TugOfWar","Pentathlon",
 "JumpRope","Mingle","HideAndSeek","GlassBridge"}
for _=1,12 do
 for _,round in ipairs(rounds) do
  k.round.Value=round
  for _=1,10 do k:frame(0.04) end
  assert(state.engine==engine and engine.running,"A round transition replaced or stopped the runtime")
  for adapter,count in pairs(engine.errors) do
   assert(count==0,"Round "..round.." raised errors in "..adapter)
  end
 end
end
for _=1,3 do k:frame(0.7) end
assert(state.engine==engine and engine.running and state.settings.autoRun,
 "External frame stalls permanently disabled the user's selected helpers")
local live=0
for _,con in ipairs(k.services.RunService.Heartbeat.handlers) do if con.Connected then live+=1 end end
assert(live==1,"Repeated round transitions accumulated engine connections")
state.shutdown()
assert(not engine.running and not next(engine.input.held))
print("PASS: 108 transitions through 9 round types keep one healthy engine and survive repeated external frame stalls")

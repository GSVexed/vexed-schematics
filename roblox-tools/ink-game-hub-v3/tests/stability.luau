-- Checks the boundaries that mattered in the actual stall report.
local k=fixture()
local focusCalls=0
k.env.isrbxactive=function() focusCalls+=1 return true end
for i=1,6000 do k.object("Frame","HiddenLobbyDecoration",k.pg.ImpactFrames) end
local unloaded={running=false}
k.env.VEXED_INK_BOOT={job=k.game.JobId,hub=unloaded}
k.env.VEXED_INK_CAPTURE={running=false,version="1.0.1"}
local h=k:load(BUNDLE)
assert(h and h.running and h.version=="3.2.0")
assert(k.env.VEXED_INK_BOOT.hub==h,"Bootstrap retained an unloaded hub")
assert(k.env.VEXED_INK_CAPTURE==nil and h.legacyCollectorReleased,"Finished collector retained its closure graph")
local writes=#(k.writes or {})
for _=1,1500 do k:frame(1/60) end
assert(#(k.writes or {})==writes,"Lobby profiling performed periodic disk writes")
assert((k.renderTreeReads or 0)==0,"A tree read remained in the render callback")
assert(focusCalls==1,"Native focus API was repeatedly polled")
for _,w in ipairs(k.writes or {}) do assert(w.phase~="render" and w.phase~="heartbeat","Startup or gameplay wrote a file from a frame callback") end
local folder=k.services.Workspace:FindFirstChild("VexedInkVisualsV3")
assert(folder and #folder:GetChildren()==0,"Lobby created player outlines")
-- The bounded player/tag budget must be respected in a real round.
k.players={k.player}
for i=1,30 do
    local p=k.object("Player","P"..i,k.services.Players)
    p.attributes.IsHunter=true
    p.Character=k.object("Model","Character"..i,k.services.Workspace)
    k.object("Humanoid","Humanoid",p.Character,{Health=100,MaxHealth=100})
    k.object("Part","HumanoidRootPart",p.Character,{Position=k.vector(i,0,0)})
    k.players[#k.players+1]=p
end
k.player.attributes.IsHider=true k.round.Value="HideAndSeek" k.services.Workspace.Values.GameStarted.Value=true
for _=1,70 do k:frame(1/60) end
local highlights,tags=0,0
for _,o in ipairs(folder:GetChildren()) do
    if o:IsA("Highlight") then highlights+=1 end
    if o:IsA("BillboardGui") then tags+=1 end
end
assert(highlights==12 and tags<=6,"Normal round exceeded its visual budget")
k:frame(0.402)
assert(h.performance.level==2,"One severe stall did not trigger immediate recovery")
for _,o in ipairs(folder:GetChildren()) do
    if o:IsA("Highlight") or o:IsA("BillboardGui") then assert(not o.Enabled,"Recovery kept an optional overlay active") end
end
-- QTE timing must keep working while optional work is suspended.
local holder=k.object("Frame","QTEHolder",k.pg.ImpactFrames)
local inner=k.object("CanvasGroup","InnerTemplate",holder,{ZIndex=-2})
local started=k.clock inner.attributes.StartedAt=started
local outer=k.object("Frame","OuterRingTemplate",holder,{ZIndex=-3,Size=k.dim(0.4,0,0.4,0)})
local main=k.object("Frame","QTEMain",inner)
local button=k.object("Frame","Button",main)
local middle=k.object("Frame","Inner",button)
k.object("TextLabel","Info",middle,{Text="E"})
local sent=0
for _=1,40 do
    local age=k.clock+1/60-started
    outer.Size=k.dim(0.4*(1-age),0,0.4,0)
    k:frame(1/60)
    for _,e in ipairs(k.events) do if e.key=="E" and e.down then sent+=1 end end
    if sent>0 then outer.attributes.PressedOnce=true break end
end
assert(sent==1 and h.performance.level==2,"Recovery disabled or duplicated a timing-sensitive prompt")
holder:Destroy()
assert(#(k.writes or {})==writes,"Active-round assistance performed periodic file writes")
-- Recovery ends gradually, without instantly restoring every old highlight.
for _=1,260 do k:frame(1/60) end
assert(h.performance.level==1,"Recovery did not pass through the reduced-budget phase")
local enabled=0
for _,o in ipairs(folder:GetChildren()) do if o:IsA("Highlight") and o.Enabled then enabled+=1 end end
assert(enabled<=4,"Recovery restored too many player outlines")
for _=1,300 do k:frame(1/60) end
assert(h.performance.level==0,"Healthy frames did not restore normal operation")
local beforeUnload=#(k.writes or {})
h.unload()
for i=beforeUnload+1,#(k.writes or {}) do assert(not k.writes[i].name:find("DIAGNOSTICS",1,true),"Emergency unload performed a diagnostic encode/write") end
assert(not next(h.sender.held),"Emergency unload retained input")
assert(not k.env.VEXED_INK_BOOT.hub,"Unload retained the bootstrap reference")
assert(#k.warnings==0,table.concat(k.warnings," | "))
print("PASS: single-stall recovery; zero render-tree reads; no periodic live disk I/O/focus probes; lobby suppression; 12-player/6-tag and reduced budgets; QTE during recovery; finished-collector/bootstrap cleanup; fast unload.")
-- A large stale-order cleanup must also obey the index budget.
local f=fixture()
f.env.U=f:load(SOURCES.util)
local Index=f:load(SOURCES.index)
local root=f.object("Folder","Root",f.services.Workspace)
local objects={}
for i=1,500 do objects[i]=f.object("Part","Point",root) end
local index=Index.new(function(o) return o:IsA("BasePart") end,600)
index:setRoots({root}) repeat index:step(32,0.001) until index.complete
for i=1,400 do objects[i].Parent=nil end
local cleanupBatches=0
repeat index:step(32,0.001) cleanupBatches+=1 assert(index.work<=32) until index.complete
assert(cleanupBatches>10 and #index.order==100,"Index compaction ran as an unbounded cleanup burst")
index:Destroy()
local Performance=f:load(SOURCES.performance)
local perf=Performance.new({record=function() end})
f:advance(1/60) perf:frame(1/60,true)
f:advance(3) perf:frame(1/60,true)
assert(perf.level==2 and perf.worstFrame>=3,"An executor callback gap disappeared from frame accounting")
print("PASS: bounded stale-index compaction and wall-clock freeze detection when engine delta omits the gap.")

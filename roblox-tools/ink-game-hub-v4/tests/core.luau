local k=fixture()
local beforeReads=k.treeReads or 0
local beforeWrites=#(k.writes or {})
local safe=k:load(CORE)
assert(safe and safe.version=="4.0.2" and safe.alive and safe.mode=="SAFE" and not safe.engine)
assert(safe.menuOpen and k.pg:FindFirstChild("VexedInkV4Safe"),"SAFE menu must appear on first join")
local bootReads=k.treeReads or 0 -- one-time menu construction may inspect its own UI
assert(#k.services.RunService.Heartbeat.handlers==0,"SAFE startup installed a frame listener")
assert(#k.services.RunService.RenderStepped.handlers==0,"SAFE startup installed a render listener")
assert(#k.events==0,"SAFE startup sent gameplay input")
assert(#(k.encodings or {})==0,"SAFE startup used synchronous JSON packets")
assert(#k.queued==0,"SAFE startup queued another teleport execution")
for _=1,1800 do k:frame(1/60) end
assert((k.treeReads or 0)==bootReads,"SAFE idle performed repeated world hierarchy scans")
assert(#(k.writes or {})==beforeWrites,"SAFE idle performed filesystem I/O")
assert(k:load(CORE)==safe,"Duplicate SAFE startup created second kernel")
assert(#k.services.UserInputService.InputBegan.handlers==1,"SAFE core leaked duplicate hotkeys")
k.services.UserInputService.InputBegan:Fire({KeyCode=k.enum.KeyCode.RightShift},false)
assert(safe.menuOpen,"Right Shift must not toggle the Ink hub (reserved for Roblox shift lock)")
k.services.UserInputService.InputBegan:Fire({KeyCode=k.enum.KeyCode.RightControl},false)
assert(not safe.menuOpen,"Right Ctrl did not close the auto-opened SAFE menu")
k.services.UserInputService.InputBegan:Fire({KeyCode=k.enum.KeyCode.RightControl},false)
assert(safe.menuOpen and k.pg:FindFirstChild("VexedInkV4Safe"),"Right Ctrl did not reopen v4 menu")
assert(safe.engine==nil,"Opening menu automatically enabled gameplay plugin")
k.services.UserInputService.InputBegan:Fire({KeyCode=k.enum.KeyCode.RightControl},false)
assert(not safe.menuOpen and k.services.UserInputService.MouseIconEnabled==false,"Closing v4 menu did not restore cursor")
safe.shutdown()
assert(not safe.alive and not safe.engine and k.pg:FindFirstChild("VexedInkV4Safe")==nil)
assert(k.env.VEXED_INK_V4==nil)
for _,con in ipairs(k.services.UserInputService.InputBegan.handlers) do assert(not con.Connected,"SAFE core leaked event handler") end
local foreign=fixture() foreign.game.GameId=99
assert(foreign:load(CORE)==nil and #foreign.services.UserInputService.InputBegan.handlers==0,"Foreign universe was modified")
local stale=fixture()
local first=stale:load(CORE)
stale.game.JobId="fresh-server"
local refreshed=stale:load(CORE)
assert(refreshed and refreshed~=first and refreshed.job=="fresh-server" and not first.alive,
    "Teleport reused an outdated running hub singleton")
assert(#stale.services.UserInputService.InputBegan.handlers==2,
    "Expected one disconnected and one live input listener after teleport")
local liveCount=0
for _,h in ipairs(stale.services.UserInputService.InputBegan.handlers) do
    if h.Connected then liveCount+=1 end
end
assert(liveCount==1,"Old hub left a live hotkey handler after teleport")
refreshed.shutdown()
local conflict=fixture()
conflict.env.VEXED_INK_HUB={running=true}
assert(conflict:load(CORE)==nil,"New hub silently overlapped an already-running older hub")
assert(#conflict.services.UserInputService.InputBegan.handlers==0,
    "Legacy collision added a second hotkey")
local corrupted=fixture()
corrupted.env.VEXED_INK_V4_PREFS={fov=math.huge,players=88,glass=-100,
 hnsFocus=55,visualLimit=-30,distance=999999,fearTarget=-200}
local valid=corrupted:load(CORE)
assert(valid and valid.alive and valid.settings.fov>=60 and valid.settings.fov<=110)
assert(valid.settings.players==2 and valid.settings.glass==0 and valid.settings.hnsFocus==1)
assert(valid.settings.visualLimit==4 and valid.settings.distance==2000 and valid.settings.fearTarget==2)
valid.shutdown()
print("PASS: corrupt or stale persisted in-memory numeric settings are clamped to safe UI and gameplay bounds.")
print("PASS: SAFE boot avoids old-hub overlap and restarts cleanly across new Ink server jobs.")
print("PASS: v4 SAFE kernel performs zero frame/render/world/disk/network work; auto-open menu, duplicate guard, hotkey, clean exit and foreign-game isolation.")

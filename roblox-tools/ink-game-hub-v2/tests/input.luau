local k=fixture()
k.env.U=k:load(SOURCES.util)
local Sender=k:load(SOURCES.input)
local s=Sender.new(k.env,k.services.UserInputService,k.game)
assert(s:pulse("qte","E"))
assert(not s:pulse("qte","E"),"Duplicate key-down")
k.failUp=true
k:advance(0.04)
assert(s.held.E and s.held.E.releasePending,"Failed release was forgotten")
k.failUp=false k:advance(0.06) s:tick()
assert(not s.held.E and not s.lastError,"A transient key-up failure did not recover")
s:reserve("qte",{"Q"},100,k.clock+1)
assert(not s:pulse("breathing","Q"),"Breathing consumed a reserved manual prompt")
assert(s:pulse("qte","Q"))
k:advance(0.04)
k.physical.A=true
assert(not s:pulse("balance","A"),"Replaced a physical hold")
k.physical.A=false k.focused={}
assert(not s:pulse("qte","F") and not s:move("cookie",400,300),"Injected input while typing")
k.focused=nil
assert(s:move("cookie",400,300) and s:down("cookie","Mouse1",0.12))
assert(k.mouseDown)
s:setFocused(false)
assert(not k.mouseDown and not next(s.held),"Focus loss left owned input held")
s:setFocused(true)
assert(s:down("cookie","Mouse1",0.12))
k:advance(0.14) s:tick()
assert(not k.mouseDown,"Mouse lease survived a stalled helper")
k.failDown=true
local nativeCalls={}
k.env.keypress=function(v) nativeCalls[#nativeCalls+1]={true,v} end
k.env.keyrelease=function(v) nativeCalls[#nativeCalls+1]={false,v} end
assert(s:pulse("qte","F") and nativeCalls[1][2]==70,"Native fallback unavailable")
k:advance(0.04)
assert(nativeCalls[2][1]==false,"Native fallback lost its release")
s:Destroy()
assert(not s:pulse("qte","E") and not next(s.held))
print("PASS: release failure recovery, priority reservations, physical holds, text focus, pointer leases, focus cleanup and native fallback.")

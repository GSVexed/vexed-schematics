local delayed={}
local pressed={}
local focused=false
local physical=false
local failVirtual=false
local keys=setmetatable({}, {__index=function(t,name) local k={Name=name} rawset(t,name,k) return k end})
local input={}
function input:GetFocusedTextBox() return focused and {} or nil end
function input:IsKeyDown() return physical end
local manager={}
function manager:SendKeyEvent(down,key)
    if failVirtual then error("input unavailable") end
    pressed[#pressed+1]={down=down,key=key.Name}
end
local env=setmetatable({Enum={KeyCode=keys},task={delay=function(_,fn) delayed[#delayed+1]=fn end}}, {__index=getfenv()})
local f=assert(loadstring(INPUT_SOURCE)) setfenv(f,env)
local Sender=f()
local game={GetService=function() return manager end}
local sender=Sender.new({},input,game)
assert(sender:pulse("E"))
assert(not sender:pulse("E"),"Pressed a key twice before release")
assert(#pressed==1 and pressed[1].down)
delayed[1]()
assert(#pressed==2 and not pressed[2].down,"Key release was lost")
focused=true
assert(not sender:pulse("Q"),"Injected game input into focused text")
focused=false physical=true
assert(not sender:pulse("A"),"Released or duplicated a physically held key")
physical=false
assert(sender:pulse("R"))
sender:Destroy()
assert(not pressed[#pressed].down and not sender:pulse("E"),"Unload left a key held or kept sending input")
failVirtual=true
local calls={}
local native=Sender.new({keypress=function(v) calls[#calls+1]={true,v} end,keyrelease=function(v) calls[#calls+1]={false,v} end},input,game)
assert(native:pulse("F") and calls[1][2]==70)
native:Destroy()
assert(calls[2][1]==false and calls[2][2]==70,"Native fallback did not release its own key")
print("PASS: input down/up, duplicate suppression, text focus, physical holds, native fallback and unload cleanup.")

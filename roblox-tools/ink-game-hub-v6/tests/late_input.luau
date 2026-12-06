local k=fixture()
local U=k:load(SOURCES.U)({})
local Sender=k:load(SOURCES.Sender)({U=U})
local sender=Sender.new(k.env,k.services.UserInputService,k.game)
local nativeButton=k.services.VirtualInputManager.SendMouseButtonEvent
function k.services.VirtualInputManager:SendMouseButtonEvent(x,y,button,down,...)
 if down then coroutine.yield("pending_mouse_down") end
 return nativeButton(self,x,y,button,down,...)
end
local result
local worker=coroutine.create(function() result=sender:down("cookie","Mouse1",0.12) end)
local ok,reason=coroutine.resume(worker)
assert(ok and reason=="pending_mouse_down")
sender:Destroy()
k.failUp=true
assert(coroutine.resume(worker))
assert(result==false and sender.held.Mouse1 and sender.held.Mouse1.releasePending,
 "A down-event completing after unload escaped owned release tracking")
k.failUp=false
k:advance(0.1)
assert(not k.mouseDown and not next(sender.held),
 "The late mouse-down remained held after unload")
print("PASS: a native mouse-down returning after End is rejected and its failed release recovers without a live engine")

local Assists=k:load(SOURCES.Assists)({U=U})
local a=Assists.new(k.services.Workspace,k.services.ReplicatedStorage,
 {releaseOwner=function() end},{record=function() end},k.services.ContextActionService)
local nativeIndex=getmetatable(k.humanoid).__index
getmetatable(k.humanoid).__index=function(object,key)
 if key=="Move" then return function(_,value)
  coroutine.yield("pending_native_move")
  object.props.lastMove=value
 end end
 return nativeIndex(object,key)
end
local movement=coroutine.create(function() a:brake(true,k.humanoid) end)
local active,step=coroutine.resume(movement)
assert(active and step=="pending_native_move")
a:Destroy()
assert(coroutine.resume(movement))
assert(k.humanoid.WalkSpeed==16 and not a.braking,
 "A delayed native brake assignment left movement stopped after unload")
print("PASS: a native brake call returning after End preserves restored movement")

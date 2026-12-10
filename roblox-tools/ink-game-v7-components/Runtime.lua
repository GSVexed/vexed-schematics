-- Vexed Ink Core 7 module Runtime / 7.0.0.
if game.GameId~=7008097940 then return end
return function(deps)
local U=deps.U
local Logic=deps.Logic
local Scope=deps.Scope
local Index=deps.Index
local Sender=deps.Sender
local Context=deps.Context
local QTE=deps.QTE
local Cookie=deps.Cookie
local Tug=deps.Tug
local Jump=deps.Jump
local Glass=deps.Glass
local HNS=deps.HNS
local Visuals=deps.Visuals
local Engine=deps.Engine
local Runtime={}
Runtime.__index=Runtime
function Runtime.new(worker,failed,stalled)
    return setmetatable({worker=worker,failed=failed,stalled=stalled,running=true,busy=false,serial=0,skipped=0,cycles=0,errors=0,nextAt=0,interval=1/40,maxDurationMs=0,stalls=0},Runtime)
end
function Runtime:step(dt)
    if not self.running then return end
    local now=os.clock()
    if self.busy then
        self.skipped+=1
        if not self.overdue and now-self.started>0.20 then
            self.overdue=true self.stalls+=1
            if self.stalled then pcall(self.stalled,now-self.started) end
        end
        return
    end
    if now<self.nextAt and not (type(dt)=="number" and dt>0.12) then return end
    self.busy=true self.started=now self.serial+=1
    local serial=self.serial
    task.defer(function()
        if not self.running or serial~=self.serial then self.busy=false return end
        local ok,reason=xpcall(self.worker,function(err) return debug.traceback(tostring(err),2):sub(1,1400) end,dt)
        local elapsed=os.clock()-self.started
        self.busy=false self.nextAt=self.started+self.interval self.cycles+=1
        self.maxDurationMs=math.max(self.maxDurationMs,elapsed*1000)
        if not self.running then return end
        if not ok then self.errors+=1 if self.failed then pcall(self.failed,reason) end end
        self.overdue=false
    end)
end
function Runtime:stop() self.running=false self.serial+=1 end
function Runtime:diagnostics()
    return {busy=self.busy,workerAgeMs=self.busy and (os.clock()-self.started)*1000 or 0,skipped=self.skipped,cycles=self.cycles,errors=self.errors,stalls=self.stalls,maxDurationMs=self.maxDurationMs}
end
return Runtime
end

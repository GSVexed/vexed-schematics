-- Vexed Ink V6 module Runtime / 6.1.0.
if game.GameId~=7008097940 then return end
return function(deps)
local U=deps.U
local Logic=deps.Logic
local Index=deps.Index
local Sender=deps.Sender
local Context=deps.Context
local QTE=deps.QTE
local Cookie=deps.Cookie
local Checks=deps.Checks
local Assists=deps.Assists
local Navigation=deps.Navigation
local Glass=deps.Glass
local Visuals=deps.Visuals
local Engine=deps.Engine
-- Only one gameplay worker may exist, even when an executor API yields.
-- Heartbeat requests work; it never queues an unbounded backlog of callbacks.
local Runtime={}
Runtime.__index=Runtime
function Runtime.new(worker,failed,stalled,recovered)
    return setmetatable({worker=worker,failed=failed,stalled=stalled,recovered=recovered,
        running=true,busy=false,serial=0,skipped=0,cycles=0,errors=0,
        blockedUntil=0,nextAt=0,interval=1/40,maxDurationMs=0,stallCount=0},Runtime)
end
function Runtime:step(dt)
    if not self.running then return end
    local now=os.clock()
    if self.busy then
        self.skipped+=1
        if not self.overdue and now-self.started>0.25 then
            self.overdue=true
            self.stallCount+=1
            if self.stalled then pcall(self.stalled,now-self.started) end
        end
        return
    end
    if now<self.blockedUntil then return end
    if now<self.nextAt and not (type(dt)=="number" and dt>0.15) then return end
    self.busy=true
    self.started=now
    self.serial+=1
    local serial=self.serial
    task.defer(function()
        if not self.running or serial~=self.serial then self.busy=false return end
        local ok,err=pcall(self.worker,dt)
        local elapsed=os.clock()-self.started
        self.maxDurationMs=math.max(self.maxDurationMs,elapsed*1000)
        self.busy=false
        self.nextAt=self.started+self.interval
        self.cycles+=1
        if not self.running then return end
        if not ok then
            self.errors+=1
            self.blockedUntil=os.clock()+math.min(2,0.1*self.errors)
            if self.failed then pcall(self.failed,err) end
        elseif self.errors>0 then self.errors-=1 end
        if self.overdue then
            self.overdue=false
            if self.recovered then pcall(self.recovered,elapsed) end
        end
    end)
end
function Runtime:stop()
    self.running=false
    self.serial+=1
end
function Runtime:diagnostics()
    return {busy=self.busy,workerAgeMs=self.busy and (os.clock()-self.started)*1000 or 0,
        skipped=self.skipped,cycles=self.cycles,errors=self.errors,
        stalls=self.stallCount,maxDurationMs=self.maxDurationMs}
end
return Runtime
end

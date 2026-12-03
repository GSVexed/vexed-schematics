local Inputs=require('../src/inputs')
local Metrics=require('../src/metrics')
local Crouch=require('../src/autocrouch')
local Hash=require('../src/sha256')
local Bootstrap=require('../src/bootstrap')
local Scope=require('../src/scope')
local Recorder=require('../src/recorder')
local Evidence=require('../src/evidence')
local checks=0
local function check(ok,why) checks+=1 assert(ok,why) end
local events,held,allowed={}, {},true
local broker=Inputs.new({allowed=function() return allowed end,held=function(key) return held[key] end,
    press=function(key) events[#events+1]=key..':down' return function() events[#events+1]=key..':up' end end})
local one=broker:acquire('skillCheck','Space')
check(one~=nil,'first acquisition')
check(broker:acquire('parry','Space')==nil,'exclusive key ownership')
check(not broker:release('parry','Space',one),'foreign release rejected')
check(broker:release('skillCheck','Space',one),'matching release')
local two=broker:acquire('skillCheck','Space')
check(two~=one and not broker:release('skillCheck','Space',one),'stale release cannot lift new press')
broker:releaseOwner('skillCheck') check(not broker:isOwned('Space'),'owner cleanup')
held.LeftControl=true check(broker:acquire('abyssCrouch','LeftControl')==nil,'manual key respected')
held.LeftControl=false allowed=false check(broker:acquire('abyssCrouch','LeftControl')==nil,'menu/focus gate')
allowed=true
local a,b=broker:acquire('abyssCrouch','LeftControl'),broker:acquire('parry','MouseButton2')
check(a and b,'independent inputs')
broker:releaseAll('respawn') check(next(broker.slots)==nil,'respawn releases every owned input')
broker:destroy() check(broker:acquire('skillCheck','Space')==nil,'destroyed input broker stays closed')
check(#events==8,'exactly one up for each successful down')
local invalid=Inputs.new({allowed=function()return true end,held=function()return false end,press=function()error('backend')end})
check(invalid:acquire('a','Space')==nil and next(invalid.slots)==nil,'failed press leaves no owner')
local interrupted
local paired=0
interrupted=Inputs.new({allowed=function()return true end,held=function()return false end,press=function()
    interrupted:releaseAll('focus-during-press') return function()paired+=1 end
end})
check(interrupted:acquire('a','Space')==nil and paired==1,'reentrant focus loss pairs keyup')
local inputNow,upAttempts,physicallyHeld=0,0,false
local retry=Inputs.new({clock=function()return inputNow end,allowed=function()return true end,
    held=function()return physicallyHeld end,press=function()
        physicallyHeld=true
        return function()
            upAttempts+=1
            if upAttempts==1 then return false end
            if upAttempts==2 then error('transient keyup failure') end
            physicallyHeld=false -- a normal API returns nil on success
        end
    end})
local retryToken=retry:acquire('abyssCrouch','LeftControl')
check(not retry:release('abyssCrouch','LeftControl',retryToken) and retry:isOwned('LeftControl')
    and physicallyHeld and retry.stats.released==0,'failed keyup retains ownership and paired backend')
check(retry:acquire('abyssCrouch','LeftControl')==nil,'pending keyup blocks reacquisition')
retry:retryPending(.049)
check(upAttempts==1,'pending keyup observes retry backoff')
retry:releaseAll('focus-lost')
check(upAttempts==2 and retry:isOwned('LeftControl'),'focus cleanup retries pending keyup despite prior failure')
inputNow=.05 retry:retryPending(inputNow)
check(upAttempts==3 and not physicallyHeld and not retry:isOwned('LeftControl') and retry.stats.released==1,
    'retry pairs successful nil-return keyup exactly once')
retry:retryPending(1) retry:releaseAll('again')
check(upAttempts==3,'successful keyup cannot be duplicated by later cleanup')
local persistentAttempts=0
local persistent=Inputs.new({clock=function()return inputNow end,allowed=function()return true end,
    held=function()return false end,press=function()return function()persistentAttempts+=1 return false end end})
local persistentToken=persistent:acquire('parry','MouseButton2')
persistent:release('parry','MouseButton2',persistentToken)
for i=1,100 do inputNow+=.1 persistent:retryPending(inputNow) end
check(persistentAttempts==4 and persistent:isOwned('MouseButton2') and persistent.stats.released==0,
    'persistent keyup failures have a bounded retry budget without false release')
persistent:destroy() persistent:destroy() persistent:retryPending(inputNow+1)
check(persistentAttempts==5 and persistent:isOwned('MouseButton2') and persistent.closed,
    'unload reserves one final paired keyup after retry exhaustion')
local interruptedRetry,interruptedUps=nil,0
interruptedRetry=Inputs.new({clock=function()return inputNow end,allowed=function()return true end,
    held=function()return false end,press=function()
        interruptedRetry:releaseAll('focus-during-press')
        return function()interruptedUps+=1 return interruptedUps>1 end
    end})
check(interruptedRetry:acquire('skillCheck','Space')==nil and interruptedRetry:isOwned('Space'),
    'revoked pending acquisition retains a failing paired keyup')
inputNow+=.1 interruptedRetry:retryPending(inputNow)
check(interruptedUps==2 and not interruptedRetry:isOwned('Space'),'revoked acquisition eventually pairs keyup')
local uncertainUps=0
local uncertain=Inputs.new({clock=function()return inputNow end,allowed=function()return true end,
    held=function()return false end,press=function()
        return function()uncertainUps+=1 return uncertainUps>1 end,false
    end})
check(uncertain:acquire('parry','MouseButton2')==nil and uncertain:isOwned('MouseButton2'),
    'partial failed press retains cleanup instead of claiming a new acquisition')
inputNow+=.1 uncertain:retryPending(inputNow)
check(uncertainUps==2 and not uncertain:isOwned('MouseButton2'),'partial press retries its own backend up')
local metrics=Metrics.new()
for i=1,1000 do metrics:frame(i<=950 and 1/60 or .1) metrics:observe('combat',.0001) end
local snap=metrics:snapshot()
check(snap.frameSamples==240 and #metrics.frames==240,'bounded frame ring')
check(snap.frameP50==1/60 and snap.frameP95==.1,'rolling percentiles')
check(snap.modules.combat.calls==1000 and snap.modules.combat.p95Upper==.0001,'module quantiles')
metrics:frame(0/0) metrics:observe('bad',math.huge)
check(metrics.frameCount==240 and metrics.modules.bad==nil,'nonfinite timing rejected')
check(Crouch.shouldDuck('Abysswalker','100014992013740',.3,20,.9,true),'exact native crouch cue')
check(not Crouch.shouldDuck('Slasher','100014992013740',.3,20,.9,true),'other morph rejected')
check(not Crouch.shouldDuck('Abysswalker','wrong',.3,20,.9,true),'other animation rejected')
check(not Crouch.shouldDuck('Abysswalker','100014992013740',.3,-1,.9,true),'negative distance rejected')
check(not Crouch.shouldDuck('Abysswalker','100014992013740',.3,54,.9,true),'unreachable crouch rejected')
check(not Crouch.safeToStand(1.3,false,.1) and Crouch.safeToStand(1.3,false,.3),'hit-marker stand margin')
check(Hash('')=='e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855','SHA empty')
check(Hash('abc')=='ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad','SHA abc')
check(Hash('abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq')=='248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1','SHA multiblock')
check(Hash(string.rep('a',1000000))=='cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0','SHA million a')
check(Bootstrap.make({ref='main',sha256=string.rep('0',64),version='2.0.0-rc.41'})==nil,'mutable bootstrap rejected')
local source=Bootstrap.make({ref=string.rep('a',40),sha256=string.rep('b',64),version='2.0.0-rc.41'})
check(source and loadstring(source)~=nil and not source:find('@COMMIT@',1,true),'immutable bootstrap compiles')
local scope=Scope.new() local restored=0 local object={f=function()return 1 end}
local original=object.f
scope:patch(object,'f',function()return 2 end)
local child=scope:child() child:add(function()restored+=1 end)
scope:destroy() scope:destroy()
check(restored==1 and object.f==original and next(scope.children)==nil,'scope idempotence and patch restore')
local clean=Recorder.clean({token='do-not-keep',nested={password='secret'},number=0/0})
check(clean.token=='<redacted>' and clean.nested.password=='<redacted>','recorder credential filtering')
local recoveryContext={
    serverStopped=true,stopAge=1.5,nativeConstraint=false,nativeSlow=false,
    locked=false,crouching=false,moving=true,actionBusy=false,
    walkSpeed=2,physicalSpeed=1
}
check(Evidence.canRepairPostShield(recoveryContext),
    'matched postshield 2 studs/s crawling is a native-controller recovery candidate')
local wallEarly=table.clone(recoveryContext)
wallEarly.stopReason="wall" wallEarly.stopAge=.95
check(Evidence.canRepairPostShield(wallEarly),
    'confirmed wall stop permits earlier native-controller recovery')
wallEarly.stopAge=.75
check(not Evidence.canRepairPostShield(wallEarly),
    'wall stop still enforces a bounded recovery grace')
wallEarly.stopAge=.95 wallEarly.nativeSlow=true
check(not Evidence.canRepairPostShield(wallEarly),
    'legitimate wall-impact slow remains authoritative')
for _,key in ipairs({'nativeConstraint','nativeSlow','locked','crouching','actionBusy'}) do
    local candidate=table.clone(recoveryContext)
    candidate[key]=true
    check(not Evidence.canRepairPostShield(candidate),
        'postshield recovery protects legitimate motion restriction: '..key)
end
for _,age in ipairs({.9,8.1}) do
    local candidate=table.clone(recoveryContext)
    candidate.stopAge=age
    check(not Evidence.canRepairPostShield(candidate),'postshield recovery bounded by stop age')
end
local free=table.clone(recoveryContext)
free.walkSpeed=10
check(not Evidence.canRepairPostShield(free),'normal walk speed not forcibly rewritten')
free.walkSpeed=2 free.physicalSpeed=7
check(not Evidence.canRepairPostShield(free),'actual moving survivor not slowed')
free.physicalSpeed=1 free.serverStopped=false
check(not Evidence.canRepairPostShield(free),'missing server stop never triggers movement recovery')
print('VD_RC41_CORE_BEHAVIOR=PASS_'..checks)

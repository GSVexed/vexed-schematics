-- Red Light regression: native speed latch is reversible, no CAS action trap.
local k=fixture()
local U=k:load(SOURCES.U)({})
local Assists=k:load(SOURCES.Assists)({U=U})
local records={}
local telemetry={record=function(_,name,event) records[#records+1]=name..":"..event end}
local checkpoints={}
local recorder={checkpoint=function(section,step,phase,round)
 checkpoints[#checkpoints+1]={section=section,step=step,phase=phase,round=round}
end}
local a=Assists.new(k.services.Workspace,k.services.ReplicatedStorage,
 {releaseOwner=function() end,pulse=function() return false end},
 telemetry,k.services.ContextActionService,recorder)
local context={round="RedLightGreenLight",alive=true,started=true,
 pg=k.pg,character=k.character,humanoid=k.humanoid,root=k.root}
local config={redlight=true,breathing=false,balance=false,jump=false,fearTarget=5}
local checks={index={items={}}}
local cookie={fear=function() return 0 end}
local before=k.humanoid.WalkSpeed
assert(before==16)
a:effect({EffectName="TrafficLight",RedLight=true})
a:step(context,config,false,cookie,checks)
assert(a.braking and k.humanoid.WalkSpeed==0,"Red light did not stop local speed")
assert(k.humanoid.props.lastMove and k.humanoid.props.lastMove.Magnitude==0,
 "Red brake did not clear the original movement input once")
assert(next(k.bound)==nil,"Red brake must not bind high-priority controls or shift lock")
assert(#checkpoints==6
 and checkpoints[1].step=="engage" and checkpoints[1].phase=="enter"
 and checkpoints[2].step=="WalkSpeed_zero" and checkpoints[2].phase=="enter"
 and checkpoints[3].step=="WalkSpeed_zero" and checkpoints[3].phase=="ok"
 and checkpoints[4].step=="Humanoid_Move_zero" and checkpoints[4].phase=="enter"
 and checkpoints[5].step=="Humanoid_Move_zero" and checkpoints[5].phase=="ok"
 and checkpoints[6].step=="engage" and checkpoints[6].phase=="ok",
 "Deep Red Light trace must isolate WalkSpeed and Humanoid Move boundaries")
local expected=#checkpoints
for _=1,90 do a:step(context,config,false,cookie,checks) end
assert(#checkpoints==expected,"Red brake repeatedly wrote to disk on every frame")
a:effect({EffectName="TrafficLight",GreenLight=true})
a:step(context,config,false,cookie,checks)
assert(not a.braking and k.humanoid.WalkSpeed==before,"Green signal did not restore original walking speed")
assert(#checkpoints==expected+4 and checkpoints[expected+2].step=="WalkSpeed_restore" and checkpoints[expected+3].phase=="ok","Green release did not isolate native speed restoration")
-- Respect user OFF, even with a replicated red signal.
config.redlight=false
a:effect({EffectName="TrafficLight",RedLight=true})
a:step(context,config,false,cookie,checks)
assert(k.humanoid.WalkSpeed==before and not a.braking,"Saved OFF choice was ignored")
-- Gameplay might replace humanoids after elimination/respawn.
config.redlight=true
a:step(context,config,false,cookie,checks)
local replacement=k.object("Humanoid","RespawnHumanoid",k.character,{Health=100,WalkSpeed=22})
context.humanoid=replacement
a:step(context,config,false,cookie,checks)
assert(k.humanoid.WalkSpeed==16 and replacement.WalkSpeed==0,
 "Respawn didn't restore the old humanoid and brake the replacement safely")
-- Native server/game speed updates during brake must not be overwritten.
replacement.WalkSpeed=9
a:effect({EffectName="TrafficLight",GreenLight=true})
a:step(context,config,false,cookie,checks)
assert(replacement.WalkSpeed==9,"Release overwrote native updated movement speed")
-- A fresh red state can still brake after the native update.
a:effect({EffectName="TrafficLight",RedLight=true})
a:step(context,config,false,cookie,checks)
assert(replacement.WalkSpeed==0)
a:Destroy()
assert(replacement.WalkSpeed==9,"Destroy failed to restore speed")
assert(next(k.bound)==nil,"Red Light brake left game controls bound after Destroy")
print("PASS: Red Light brake no CAS hooks, one-time movement stop, green/off/respawn restore, native speed ownership and bounded freeze breadcrumbs")

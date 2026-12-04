local k=fixture()
k.env.U=k:load(SOURCES.util) k.env.Index=k:load(SOURCES.index) k.env.Logic=k:load(SOURCES.logic)
assert(k.env.U.key("Press [SPACE]")=="Space" and k.env.U.key("NOT A KEY")==nil)
local Sender=k:load(SOURCES.input) local Checks=k:load(SOURCES.checks) local Assists=k:load(SOURCES.assists)
local telemetry={rows={},record=function(self,f,e) self.rows[#self.rows+1]={f=f,e=e} end}
local sender=Sender.new(k.env,k.services.UserInputService,k.game,telemetry)
local checks=Checks.new(sender,telemetry)
local ctx={pg=k.pg,character=k.character,alive=true,round="TugOfWar",serverNow=0,humanoid=k.humanoid,root=k.root}
local config={tug=true,recovery=true,pentathlon=true,balance=true,breathing=false,jump=false,redlight=false}
local panel=k.object("Frame","TugofWarRemake",k.pg.ImpactFrames)
local circle=k.object("Frame","CircleBase",panel)
local arrow=k.object("ImageLabel","Arrow",circle,{Rotation=0})
k.object("ImageLabel","Medium",circle,{Rotation=180})
local button=k.object("TextButton","TextButton",circle)
k.object("TextLabel","TextLabel",button,{Text="SPACE"})
local function downCount()
    local n=0 for _,e in ipairs(k.events) do if e.down then n+=1 end end return n
end
for _,angle in ipairs({20,90,150,176,178,180,182,185,190}) do
    k:advance(0.03) arrow.Rotation=angle sender:tick() checks:step(ctx,config,false,false)
end
assert(downCount()==1 and k.events[1].key=="Space","Tug circle missed or duplicated its centre input")
k:advance(0.3) sender:tick() circle.Medium.Rotation=260 arrow.Rotation=259
checks:step(ctx,config,false,false)
assert(downCount()==2,"New circle target was not rearmed")
k:advance(0.1) sender:tick()
ctx.round="Dalgona" checks:step(ctx,config,false,false)
assert(downCount()==2,"Tug acted in another round")
circle.Visible=false
local recovery=k.object("ScreenGui","LunchboxRecoveryCheck",k.pg)
recovery.attributes.StartsAt=10 recovery.attributes.GoalAngle=90 recovery.attributes.CheckId=1
ctx.serverNow=10.5 checks:step(ctx,config,false,false)
assert(downCount()==3,"Recovery check did not use server-time timing")
checks:step(ctx,config,false,false)
assert(downCount()==3,"Recovery check duplicated")
checks:feedback("LunchboxRecovery",{Action="Result",Success=true})
assert(checks.recoveryResults==1 and telemetry.rows[#telemetry.rows].e=="confirmed_success")
recovery:Destroy() k:advance(0.1) sender:tick()
ctx.round="JumpRope" ctx.started=true
k.object("Folder","PlayingJumpRope",k.character)
local balance=k.object("Frame","Main",k.pg.ImpactFrames)
k.object("ImageLabel","Indicator",balance,{Rotation=2})
k.object("ImageLabel","ArrowLeft",balance) k.object("ImageLabel","ArrowRight",balance)
local assists=Assists.new(k.services.Workspace,k.services.ReplicatedStorage,sender,telemetry,k.services.ContextActionService)
checks:feedback("JumpRopeRating",{Action="StartBalance"})
checks:step(ctx,config,false,false)
assists:step(ctx,config,false,{fear=function() return 0 end},checks)
assert(downCount()==4 and k.events[#k.events].key=="A","Balance used the wrong correction")
checks:feedback("JumpRopeRating",{Action="BalanceResult",Success=true})
k:advance(0.2) sender:tick()
assists:step(ctx,config,false,{fear=function() return 0 end},checks)
assert(downCount()==4,"Fading completed balance panel kept generating movement")
checks:Destroy() assists:Destroy() sender:Destroy()
print("PASS: adaptive Tug circle timing/debounce, wrong-round suppression, server-clock recovery/result tracking, balance direction and cancellation during UI fade.")

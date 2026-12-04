local simulations=0
for _,fps in ipairs({30,60,144}) do
    for _,initialX in ipairs({0.3,0.5,0.7}) do
        for _,initialVelocity in ipairs({-0.6,0,0.6}) do
            local k=fixture()
            k.env.U=k:load(SOURCES.util) k.env.Index=k:load(SOURCES.index) k.env.Logic=k:load(SOURCES.logic)
            local Sender=k:load(SOURCES.input) local Checks=k:load(SOURCES.checks)
            local sender=Sender.new(k.env,k.services.UserInputService,k.game)
            local c=Checks.new(sender,{record=function() end})
            local holder=k.object("ScreenGui","OtherUIHolder",k.pg)
            local top=k.object("Frame","SpinningTop",holder)
            local slider=k.object("Frame","SliderMinigame",top)
            local bar=k.object("Frame","MainBar",slider)
            local mover=k.object("Frame","PlayerMover",bar,{Position=k.dim(initialX,0,0,0)})
            local x,v,progress=initialX,initialVelocity,0
            function k.services.VirtualInputManager:SendKeyEvent(down,key)
                if not down then return end
                if key.Name=="D" then v+=v<0 and 0.4 or 0.2
                elseif key.Name=="A" then v-=v>0 and 0.4 or 0.2 end
            end
            local context={pg=k.pg,character=k.character,world=k.services.Workspace,alive=true,round="Pentathlon"}
            for frame=1,fps*8 do
                k:advance(1/fps) sender:tick()
                v-=1/fps x=math.clamp(x+v/fps,0,1)
                if x==0 or x==1 then v=0 end
                if math.abs(x-0.5)<=0.1 then progress+=1/fps end
                mover.Position=k.dim(x,0,0,0)
                c:step(context,{pentathlon=true,recovery=false,tug=false},false,false)
                if progress>=5 then break end
            end
            assert(progress>=5,"Spinning Top did not accumulate the native five-second balance objective at "..fps.." FPS")
            simulations+=1 sender:Destroy()
        end
    end
end
local k=fixture()
k.env.U=k:load(SOURCES.util) k.env.Index=k:load(SOURCES.index) k.env.Logic=k:load(SOURCES.logic)
local Sender=k:load(SOURCES.input) local Checks=k:load(SOURCES.checks)
local sender=Sender.new(k.env,k.services.UserInputService,k.game)
local checks=Checks.new(sender,{record=function() end})
local holder=k.object("ScreenGui","OtherUIHolder",k.pg)
local gonggi=k.object("Frame","Gonggi",holder)
local qte=k.object("Frame","QTEScreen",gonggi)
local bar=k.object("Frame","MainBar",qte)
local contents=k.object("Frame","ButtonContents",bar)
local inner=k.object("Frame","Inner",contents)
local seq={4,2,1,3,4} local nodes={}
for i,n in ipairs(seq) do
    local node=k.object("ImageLabel","Input",inner,{LayoutOrder=i,ImageTransparency=i==1 and 0 or 0.5})
    node.attributes.InputType=n nodes[i]=node
end
local expected,received=1,0
function k.services.VirtualInputManager:SendKeyEvent(down,key)
    if not down then return end
    local n=({One=1,Two=2,Three=3,Four=4})[key.Name]
    assert(n==seq[expected],"Gonggi sent an incorrect sequence key")
    nodes[expected].ImageTransparency=0.9 expected+=1 received+=1
    if nodes[expected] then nodes[expected].ImageTransparency=0 else qte.Visible=false end
end
local context={pg=k.pg,world=k.services.Workspace,character=k.character,alive=true,round="Pentathlon"}
for i=1,30 do k:advance(1/60) sender:tick() checks:step(context,{pentathlon=true,recovery=false,tug=false},false,false) end
assert(received==5,"Gonggi sequence was incomplete")
gonggi:Destroy()
local jegi=k.object("Frame","Jegi",holder)
local effects=k.object("Folder","Effects",k.services.Workspace)
local fake=k.object("Model",k.character.Name,effects)
k.object("Part","Right Leg",fake,{Position=k.vector()})
local ball=k.object("Part","Ball",effects,{Position=k.vector(0,-1,-0.5),Transparency=1})
k.object("Trail","Trail",ball,{Enabled=false})
local kicks=0
function k.services.VirtualInputManager:SendKeyEvent(down,key) if down and key.Name=="Space" then kicks+=1 end end
k:advance(1) sender:tick() checks:step(context,{pentathlon=true,recovery=false,tug=false},false,false)
assert(kicks==1,"Jegi did not start the native kick input")
k:advance(0.1) sender:tick() checks:step(context,{pentathlon=true,recovery=false,tug=false},false,false)
assert(kicks==1,"Jegi ignored the native attempt cooldown")
ball.Transparency=0 ball.Trail.Enabled=true ball.Position=k.vector(0,2,-0.5)
k:advance(0.8) sender:tick() checks:step(context,{pentathlon=true,recovery=false,tug=false},false,false)
ball.Position=k.vector(0,-0.8,-0.5)
k:advance(0.03) sender:tick() checks:step(context,{pentathlon=true,recovery=false,tug=false},false,false)
assert(kicks==2,"Jegi missed an observed descending kick window")
checks:Destroy() sender:Destroy()
print("PASS: "..simulations.." native-model Spinning Top control scenarios, ordinary-input Gonggi sequence completion and Jegi start/cooldown/descending-window inputs.")

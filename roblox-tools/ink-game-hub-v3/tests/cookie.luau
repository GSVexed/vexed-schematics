local total=0
for _,case in ipairs({{name="Triangle",n=12},{name="Star",n=32},{name="Umbrella",n=80},{name="Monalisa Figure",n=140},{name="UnseenCookieName",n=65}}) do
    local k=fixture()
    k.env.U=k:load(SOURCES.util) k.env.Index=k:load(SOURCES.index) k.env.Logic=k:load(SOURCES.logic)
    local Sender=k:load(SOURCES.input) local Cookie=k:load(SOURCES.cookie)
    local sender=Sender.new(k.env,k.services.UserInputService,k.game)
    local telemetry={record=function() end}
    local cookie=Cookie.new(k.services.Workspace,k.services.ReplicatedStorage,k.services.GuiService,sender,telemetry)
    local effects=k.object("Folder","Effects",k.services.Workspace)
    local outline=k.object("Model",case.name.."Outline",effects)
    local body=k.object("Model",case.name,effects)
    local points={}
    for i=1,case.n do
        local a=i/case.n*math.pi*2
        local radius=0.65+(i%3)*0.025
        local p=k.object("Part",tostring(i),outline,{Position=k.vector(math.cos(a)*radius,0,math.sin(a)*radius),Size=k.vector(0.02,0.01,0.02)})
        points[#points+1]=p
    end
    k.object("Folder","PlayingDalgonaCurrently",k.player)
    k.camera.CameraType=k.enum.CameraType.Scriptable
    local context={round="Dalgona",alive=true,guard=false,player=k.player,character=k.character,root=k.root,pg=k.pg}
    local done=0
    for frame=1,case.n*10+50 do
        k:advance(1/60) sender:tick() cookie:step(context,true,false,false)
        -- Native progress emulator: only an actual held input at a projected
        -- point can consume that point. The hub never changes Done/Parent.
        if k.mouseDown then
            for _,p in ipairs(points) do
                if p.Parent~=outline then continue end
                local screen=k.camera:WorldToScreenPoint(p.Position)
                if math.abs(k.mouse.X-screen.X)<=1 and math.abs(k.mouse.Y-(screen.Y+36))<=1 then
                    p.attributes.Done=true p.Parent=body done+=1 total+=1 break
                end
            end
        end
        if cookie.completed==1 then break end
    end
    assert(done==case.n and cookie.completed==1,"Did not trace all points for "..case.name)
    assert(not k.mouseDown,"Completion left the pointer pressed")
    cookie:Destroy() sender:Destroy()
end
local k=fixture()
k.env.U=k:load(SOURCES.util) k.env.Index=k:load(SOURCES.index)
local Sender=k:load(SOURCES.input) local Cookie=k:load(SOURCES.cookie)
local sender=Sender.new(k.env,k.services.UserInputService,k.game)
local cookie=Cookie.new(k.services.Workspace,k.services.ReplicatedStorage,k.services.GuiService,sender,{record=function() end})
local effects=k.object("Folder","Effects",k.services.Workspace)
local outline=k.object("Model","StarOutline",effects)
k.object("Part","1",outline,{Position=k.vector()})
k.object("Folder","PlayingDalgonaCurrently",k.player) k.camera.CameraType=k.enum.CameraType.Scriptable
local context={round="Dalgona",alive=true,guard=false,player=k.player,character=k.character,root=k.root,pg=k.pg}
for i=1,20 do k:advance(1/60) sender:tick() cookie:step(context,true,false,false) end
assert(k.mouseDown)
local count=#k.events cookie:step(context,true,true,false)
assert(not k.mouseDown and #k.events==count+1,"Opening the menu did not release the trace")
for i=1,360 do k:advance(1/60) sender:tick() cookie:step(context,true,false,false) end
assert(cookie.completed==0 and cookie.blockedCount==1 and not k.mouseDown,"Stalled tracing reported success or kept pressing indefinitely")
cookie:step(context,false,false,false)
assert(not cookie.blockedCount,"Off/on did not reset a blocked trace")
cookie:Destroy() sender:Destroy()
print("PASS: shape-independent tracing of "..total.." native-emulated points, inset projection, progress gating, menu release, stalled-trace limit and cleanup.")

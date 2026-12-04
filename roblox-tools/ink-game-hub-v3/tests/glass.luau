local k=fixture()
k.env.U=k:load(SOURCES.util) k.env.Index=k:load(SOURCES.index)
local Glass=k:load(SOURCES.glass)
local bridge=k.object("Model","GlassBridge",k.services.Workspace)
local holder=k.object("Folder","GlassHolder",bridge)
local function row(number,a,b)
    local r=k.object("Model","ClonedPanel"..number,holder)
    local function tile(name,flag)
        local m=k.object("Model",name,r)
        m.PrimaryPart=k.object("Part","Glass",m,{CanCollide=true})
        m.PrimaryPart.attributes.exploitingisevil=flag
        return m
    end
    return r,tile("Left",a),tile("Right",b)
end
local r1,a1,b1=row(1,true,false)
local r2,a2,b2=row(2,false,true)
local r3,a3,b3=row(3,false,false)
local glass=Glass.new(k.services.Workspace)
local ctx={round="GlassBridge",root=k.root,humanoid=k.humanoid}
local config={glass=2,glassGuide=true}
glass:prepare(ctx,config)
repeat glass.index:step(64,0.001) until glass.index.complete
glass:update(ctx,config)
local function entry(model)
    for _,v in ipairs(glass.rows) do if v.object==model then return v end end
end
assert(entry(a1).kind=="break" and entry(b1).kind=="clear","Distinct native break flags were not classified")
assert(entry(a3).kind=="unknown" and entry(b3).kind=="unknown","Two absent flags were invented as safe")
k.raycastResult={Instance=b1.PrimaryPart}
glass:update(ctx,config)
assert(glass.nextPart==a2.PrimaryPart and entry(a2).next,"Next tile did not follow the actual numbered standing row")
k.humanoid.FloorMaterial=k.enum.Material.Air
glass:update(ctx,config)
assert(not glass.nextPart,"Airborne state invented a standing row")
k.humanoid.FloorMaterial=k.enum.Material.Plastic
k.services.Workspace.attributes.GlassBridgePityEnabled=true
glass:update(ctx,config)
assert(entry(b1).kind=="modified" and not glass.nextPart,"Pity modifier still claimed a clear next tile")
k.services.Workspace.attributes.GlassBridgePityEnabled=false
a2.PrimaryPart.attributes.DelayedBreaking=true
glass:update(ctx,config)
assert(entry(a2).kind=="modified" and not glass.nextPart,"Delayed breaking was marked clear")
a2.PrimaryPart.attributes.DelayedBreaking=false
glass:effect({EffectName="GlassShatter",GlassPart=b2.PrimaryPart})
glass:update(ctx,config)
assert(entry(b2).kind=="broken" and entry(a2).kind=="unknown" and not glass.nextPart,"Broken/incomplete pair retained a safe recommendation")
a1.PrimaryPart.attributes.exploitingisevil=false
glass:update(ctx,config)
assert(entry(b1).kind=="unknown","Changed flags retained a stale clear classification")
b3.Parent=nil
glass:update(ctx,config)
assert(entry(a3).kind=="unknown","Streamed-out companion invented a safe tile")
ctx.round=""
glass:prepare(ctx,config) glass:update(ctx,config)
assert(#glass.rows==0 and glass.index.count==0 and not glass.nextPart,"Bridge evidence survived a round change")
glass:Destroy()
print("PASS: break/clear/unknown classification, actual standing-row guidance, airborne suppression, pity/delayed modifiers, shatter feedback, attribute changes, streaming and round cleanup.")

local k=fixture()
k.env.U=k:load(SOURCES.util) k.env.Index=k:load(SOURCES.index) k.env.Logic=k:load(SOURCES.logic)
local QTE=k:load(SOURCES.qte)
local context={pg=k.pg,character=k.character,alive=true}
local holder=k.object("Frame","QTEHolder",k.pg.ImpactFrames,{ZIndex=0})
local sent={}
local sender={reserve=function() end,releaseOwner=function() end,pulse=function(_,owner,key) sent[#sent+1]={owner=owner,key=key,t=k.clock} return true end}
local telemetry={record=function() end}
local function prompt(duration,start,width)
    holder.children={}
    local inner=k.object("CanvasGroup","InnerTemplate",holder,{ZIndex=-2}) inner.attributes.StartedAt=start
    local outer=k.object("Frame","OuterRingTemplate",holder,{ZIndex=-3,Size=k.dim(width,0,width,0)})
    local main=k.object("Frame","QTEMain",inner)
    local button=k.object("Frame","Button",main)
    local middle=k.object("Frame","Inner",button)
    k.object("TextLabel","Info",middle,{Text="E"})
    return inner,outer
end
local scenarios=0
for _,fps in ipairs({30,60,144}) do
    for _,duration in ipairs({0.5,0.7,1,2,5}) do
        for _,width in ipairs({0.12,0.2,0.4}) do
            for phase=0,7 do
                local adapter=QTE.new(sender,telemetry)
                local start=100
                local inner,outer=prompt(duration,start,width)
                sent={} k.clock=start+phase/(fps*8)
                while k.clock<start+duration/1.75 do
                    outer.Size=k.dim(width*(1-(k.clock-start)/duration),0,width,0)
                    adapter:poll(context,true)
                    if #sent>0 then
                        local age=sent[1].t-start
                        assert(age>=duration/2.15 and age<duration/1.75,"Answered outside native acceptance interval")
                        outer.attributes.PressedOnce=true
                    end
                    k.clock+=1/fps
                end
                assert(#sent==1,"Scaled prompt missed or duplicated")
                adapter:poll(context,true)
                assert(adapter.passes==1 and adapter.failures==0,"Local grading was not classified")
                scenarios+=1
            end
        end
    end
end
local adapter=QTE.new(sender,telemetry)
local inner,outer=prompt(2,300,0.4)
sent={} k.clock=301 outer.Size=k.dim(0.2,0,0.4,0)
adapter:poll(context,false)
k.clock=301.02 outer.Size=k.dim(0.196,0,0.4,0)
assert(adapter:poll(context,false) and #sent==0,"Manual prompt was not observed without answering")
inner.attributes.Failed=true adapter:poll(context,true)
assert(#sent==0,"Answered a failed prompt")
inner.Visible=false
adapter:poll(context,true)
assert(not adapter.busy,"Hidden prompt stayed active")
local stalled=0
for phase=0,39 do
    local candidate=QTE.new(sender,telemetry)
    local i,o=prompt(0.5,500,0.2)
    sent={} k.clock=500+phase/4000
    local step=0
    while k.clock<500+0.5/1.75 do
        o.Size=k.dim(0.2*(1-(k.clock-500)/0.5),0,0.2,0)
        candidate:poll(context,true)
        if #sent>0 then
            local age=sent[1].t-500
            assert(age>=0.5/2.15 and age<0.5/1.75,"Frame stall caused an unsafe early/late input")
            o.attributes.PressedOnce=true
        end
        step+=1 k.clock+=(step%5==phase%5) and 0.08 or 1/60
    end
    assert(#sent<=1,"Frame stall duplicated a prompt") stalled+=1
end
print("PASS: "..scenarios.." QTE timing cases plus "..stalled.." frame-stall scenarios; local results, manual observation and failed/hidden prompts.")
-- Native active prompts are keyed by letter: a newer prompt supersedes a stale one.
holder.children={}
local function duplicate(start,z)
    local i=k.object("CanvasGroup","InnerTemplate",holder,{ZIndex=z}) i.attributes.StartedAt=start
    local o=k.object("Frame","OuterRingTemplate",holder,{ZIndex=z-1,Size=k.dim(0.2,0,0.2,0)})
    local main=k.object("Frame","QTEMain",i)
    local button=k.object("Frame","Button",main)
    local middle=k.object("Frame","Inner",button)
    k.object("TextLabel","Info",middle,{Text="E"})
    return i,o
end
local oi,oo=duplicate(700,-2)
local ni,no=duplicate(700.25,-5)
local fresh=QTE.new(sender,telemetry)
sent={}
for frame=0,40 do
    k.clock=700.4+frame/60
    oo.Size=k.dim(0.4*(1-(k.clock-700)),0,0.4,0)
    no.Size=k.dim(0.4*(1-(k.clock-700.25)),0,0.4,0)
    fresh:poll(context,true)
    if #sent>0 then no.attributes.PressedOnce=true end
end
assert(#sent==1 and sent[1].t>=700.25+1/2.15,"Stale same-key prompt consumed a replacement prompt")
print("PASS: newest same-key prompt supersedes a stale prompt without duplicate input.")

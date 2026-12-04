local clock=0
local function check(value,message) if not value then error(message,2) end end
local methods={}
local function object(class,name,parent,properties)
    local self=properties or {}
    self.ClassName,self.Name,self.Parent=class,name,parent
    self.children,self.attributes={},{}
    if self.Visible==nil then self.Visible=true end
    self.Enabled=true
    setmetatable(self,{__index=function(_,key)
        if methods[key] then return methods[key] end
        error(key.." is not a valid member of "..class)
    end})
    if parent then parent.children[#parent.children+1]=self end
    return self
end
function methods:IsA(class)
    return self.ClassName==class or class=="GuiObject" and ({Frame=true,CanvasGroup=true,TextLabel=true})[self.ClassName]
        or class=="LayerCollector" and self.ClassName=="ScreenGui"
end
function methods:FindFirstChild(name) for _,x in ipairs(self.children) do if x.Name==name then return x end end end
function methods:FindFirstChildOfClass(class) for _,x in ipairs(self.children) do if x:IsA(class) then return x end end end
function methods:GetChildren() return self.children end
function methods:GetAttribute(name) return self.attributes[name] end
local env=setmetatable({tick=function() return clock end},{__index=getfenv()})
local f=assert(loadstring(QTE_SOURCE)) setfenv(f,env)
local QTE=f()
local Engine=assert(loadstring(ENGINE_SOURCE))()
local player=object("Player","Player")
local pg=object("PlayerGui","PlayerGui",player)
local impact=object("ScreenGui","ImpactFrames",pg)
local replicated=object("ReplicatedStorage","ReplicatedStorage")
local modules=object("Folder","Modules",replicated)
object("ModuleScript","HBGQTE",modules)
local native={ActiveButtons={}}
local loads=0
local qte=QTE.new(replicated,player,{},function() loads+=1 return native end)
local out,busy=qte:poll()
check(#out==0 and not busy and loads==0,"Loaded the game module before a QTE holder existed")
local holder=object("Frame","QTEHolder",impact,{ZIndex=0})
object("Folder","UnexpectedFolder",holder)
local function button(key,duration,started,count)
    local inner=object("CanvasGroup","InnerTemplate",holder,{ZIndex=-count})
    inner.attributes.StartedAt=started
    local outer=object("Frame","OuterRingTemplate",holder,{ZIndex=-count-1,Size={X={Scale=0.2}}})
    local main=object("Frame","QTEMain",inner,{ZIndex=0})
    local b=object("Frame","Button",main,{ZIndex=0})
    local middle=object("Frame","Inner",b,{ZIndex=0})
    object("TextLabel","Info",middle,{Text=key,ZIndex=0})
    return {Inner=inner,Outer=outer,Duration=duration,StartedAt=started,Count=count}
end
local checks=0
for _,fps in ipairs({30,60,144}) do
    for _,duration in ipairs({0.5,0.7,1,2,5}) do
        for phase=0,7 do
            holder.children={}
            local engine=Engine.new()
            local start=100
            local entry=button("E",duration,start,2)
            native.ActiveButtons={E=entry}
            local sent=0
            clock=start+phase/(fps*8)
            while clock<start+duration/1.75 do
                local prompts=qte:poll()
                for _,prompt in ipairs(prompts) do
                    local key=engine:qte(prompt,clock)
                    if key then
                        local age=clock-entry.StartedAt
                        check(age>=duration/2.15 and age<duration/1.75,"Input would fail the current HBGQTE timing rule")
                        check(key=="E","Wrong key")
                        sent+=1
                        entry.Outer.attributes.PressedOnce=true
                        native.ActiveButtons.E=nil
                    end
                end
                clock+=1/fps
            end
            check(sent==1,"Missed or duplicated a current HBGQTE prompt at "..fps.." FPS")
            checks+=1
        end
    end
end
holder.children={}
native.ActiveButtons={}
for i,key in ipairs({"E","F","R","Q"}) do native.ActiveButtons[key]=button(key,2,200,i*2) end
clock=201
out,busy=qte:poll()
check(busy and #out==4,"Overlapping independent key prompts were lost")
local engine=Engine.new()
local count=0
for _,p in ipairs(out) do if engine:qte(p,clock) then count+=1 end end
check(count==4,"Overlapping key timing failed")
impact.Enabled=false
out,busy=qte:poll()
check(#out==0 and not busy,"Disabled screen ancestor was ignored")
impact.Enabled=true
holder.children={}
native.ActiveButtons={}
local uiFolder=object("Folder","UI",replicated)
local templates=object("Folder","QTEs",uiFolder)
object("Frame","OuterRingTemplate",templates,{Size={X={Scale=0.2}}})
local fallback=button("F",2,300,2)
clock=300.98 fallback.Outer.Size.X.Scale=0.102
out,busy=qte:poll()
check(busy and #out==0,"Guessed a missing prompt duration")
clock=301 fallback.Outer.Size.X.Scale=0.1
out,busy=qte:poll()
check(#out==1 and out[1].key=="F" and math.abs(out[1].ratio-0.5)<0.00001,"Native linear-ring GUI fallback failed")
fallback.Inner.attributes.Failed=true
out,busy=qte:poll()
check(#out==0 and not busy,"A failed prompt was retried")
qte:Destroy()
out,busy=qte:poll()
check(#out==0 and not busy,"Adapter still ran after unload")
print("PASS: "..checks.." current HBGQTE timing simulations; overlapping keys, hidden ancestors, missing-duration fallback, failed prompts and unload.")

local passed=0
local function test(name,fn)
    fn()
    passed+=1
    print("PASS "..name)
end
local F=fixture()
local Config=assert(F.env.loadstring(CONFIG))()
local Scope=assert(F.env.loadstring(SCOPE))()
local Rules=assert(F.env.loadstring(RULES))()
F.env.Rules=Rules
local Ui=assert(F.env.loadstring(UI))()
local Visuals=assert(F.env.loadstring(VISUALS))()
local hub={cfg=Config.defaults(),scope=Scope.new(),S={Players=F.services.Players,
    Replicated=F.services.ReplicatedStorage,Workspace=F.services.Workspace,Tags=F.services.CollectionService,
    Input=F.services.UserInputService,Run=F.services.RunService},player=F.player,
    active=true,version="2.0.0-rc.33",build="20261203-rc33.1",errors={},events={},isRound=true,
    assist={capabilities={gun=true,flashFacing=true,haste=true,fastVault=true}},parry={capable=true}}
function hub:api() return nil end
function hub:roundActive() return self.isRound end
function hub:record(kind,data) self.events[#self.events+1]={kind=kind,data=data} end
function hub:cover() end
function hub:get(keys) local v=self.cfg for _,k in ipairs(keys) do v=v[k] end return v end
function hub:set(keys,value,deferred)
    local v=self.cfg
    for i=1,#keys-1 do v=v[keys[i]] end
    v[keys[#keys]]=value
    self.cfg=Config.sanitize(self.cfg)
    self.dirty=deferred==true
    if self.ui then self.ui:refresh() end
    if self.visuals then self.visuals.next=0 end
end
function hub:canEnable() return true end
function hub:save() self.dirty=false return true end
function hub:Destroy() self.active=false self.scope:destroy() end
local function advance(dt)
    F.time+=dt or .21
    hub.visuals:step(F.time)
end

test("schema migration preserves explicit OFF and custom geometry",function()
    for schema=1,6 do
        local c=Config.sanitize({schema=schema,page="Shield",size={w=1050,h=810},modes={killer=0},
            colours={killer="#12abef"},assist={shieldMotion=false,shieldGuide=false,abyssCrouch=false,skillCheck=false,generator=true},
            style={strength=.6,distance=3000,health=true}})
        check(c.schema==6 and c.page=="Shield" and c.modes.killer==0,"migration changed choice")
        local expectedW,expectedH=schema>=5 and 980 or 861,schema>=5 and 740 or 631.8
        check(math.abs(c.size.w-expectedW)<.01 and math.abs(c.size.h-expectedH)<.01
            and c.colours.killer=="12ABEF","custom size/colour migration lost")
        check(not c.assist.shieldMotion and not c.assist.shieldGuide and not c.assist.abyssCrouch and not c.assist.skillCheck,"explicit OFF lost")
        if schema>=3 then check(c.style.strength==.6 and c.style.distance==3000,"rc26 custom stock-like settings changed") end
    end
end)

test("legacy default migrates once into compact footprint, without touching features",function()
    local old=Config.sanitize({schema=4,size={w=830,h=650},
        page="Movement",menuKey="F4",assist={parry=true,shieldCharge=true,shieldMotion=true},
        colours={killer="12ABEF"}})
    check(old.size.w==650 and old.size.h==485,"old stock size did not become compact")
    check(old.page=="Movement" and old.menuKey=="F4" and old.assist.adaptiveEvade==nil
        and not old.assist.shieldCharge and not old.assist.shieldMotion and old.assist.parry and old.colours.killer=="12ABEF","non-visual preferences changed")
    local fresh=Config.sanitize(old)
    check(fresh.size.w==650 and fresh.size.h==485,"compact migration repeated")
    local custom=Config.sanitize({schema=6,size={w=710,h=525},
        assist={shieldCharge=true,shieldMotion=true,shieldHoming=false,
            shieldHomingRange=999,shieldHomingTurnRate=390}})
    check(custom.assist.shieldCharge and custom.assist.shieldMotion,
        "new opt-in timing tests must be retained")
    check(custom.assist.shieldHoming==false and custom.assist.shieldHomingRange==300
        and custom.assist.shieldHomingTurnRate==240,
        "Q OFF, target radius, and turn rate sanitized without changing other assists")
    local qDefaults=Config.sanitize({schema=6,assist={shieldSteer=true}})
    check(qDefaults.assist.shieldHoming==true and qDefaults.assist.shieldHomingRange==160
        and qDefaults.assist.shieldHomingTurnRate==160,
        "Q enabled by default on rc33 without needing destructive config migration")
    check(custom.size.w==710 and custom.size.h==525,"new custom dimensions were not retained")
    local original=Config.sanitize({schema=2,size={w=560,h=500}})
    check(original.size.w==650 and original.size.h==485,"old original stock not migrated")
end)

test("saved menu hotkey cannot steal native Left Ctrl crouch",function()
    check(Config.sanitize({schema=3,menuKey="LeftControl"}).menuKey=="RightShift","legacy Left Ctrl binding conflicts with crouch")
    check(Config.sanitize({schema=4,menuKey="F4"}).menuKey=="F4","valid custom key lost")
    check(Config.sanitize({schema=6,menuKey="LeftAlt"}).menuKey=="RightShift",
        "Left Alt must be reserved for shield pursuit, not the menu")
end)

test("save failure retains the previous valid recovery point",function()
    local files,snapshots={},{}
    local failFinal=false
    local io={encode=function(v) local s=json(v) snapshots[s]=copy(v) return s end,
        decode=function(s) return assert(snapshots[s]) end,
        write=function(path,s) if failFinal and path==Config.file then files[path]="partial" error("interrupted") end files[path]=s end,
        read=function(path) return assert(files[path],"missing") end}
    local first=Config.defaults() first.modes.killer=0
    check(Config.save(io,first),"first save failed")
    local second=Config.defaults() second.modes.killer=1
    failFinal=true
    check(not Config.save(io,second),"partial write reported success")
    local restored,path=Config.load(io)
    check(path==Config.file..".backup" and restored.modes.killer==0,"backup was overwritten by partial replacement")
    failFinal=false
    check(Config.save(io,second),"retry failed")
    check(Config.load(io).modes.killer==1,"retry not saved")
end)

test("slider text normalises steps and rejects nonfinite inputs",function()
    check(near(Ui.number("1.57 s",1,3,.1),1.6),"decimal step ignored")
    check(Ui.number("44 px",10,24,1)==24,"upper bound")
    check(Ui.number("bad",1,3,.1)==nil and Ui.number(math.huge,1,3,.1)==nil,"invalid accepted")
    check(Ui.number("-12",1,3,.1)==1,"lower bound")
end)

test("viewport geometry fits minimum and maximum sizes",function()
    for _,v in ipairs({{1280,720},{1920,1080},{800,600}}) do
        for _,size in ipairs({{w=610,h=465},{w=650,h=485},{w=980,h=740}}) do
            for _,position in ipairs({{x=.05,y=.05},{x=.95,y=.95},{x=.5,y=.5}}) do
                local g=Ui.geometry(v[1],v[2],size,position)
                check(g.x-g.width*g.scale/2>=7.9 and g.x+g.width*g.scale/2<=v[1]-7.9,"horizontal overflow")
                check(g.y-g.height*g.scale/2>=7.9 and g.y+g.height*g.scale/2<=v[2]-7.9,"vertical overflow")
            end
        end
    end
end)

hub.ui=Ui.mount(hub,Config)
test("native vs client timing bars stay separate and vanish after a server stop",function()
    check(hub.ui.timingHud and not hub.ui.timingHud.Visible,
        "new dual reference HUD must be hidden outside native rush")
    hub.cfg.assist.shieldCharge=true
    hub.cfg.assist.shieldChargeSeconds=1.5
    hub.ui.window.Visible=false
    local a={ackAt=1,requestAt=.9,character=F.player.Character,ended=false}
    local report={stunReferenceAge=1.1,observedNativeRushAge=1.2,
        selectedSeconds=1.5,normalRampTarget=2,observedNativeRampSeconds=2,
        observedPhysicalSpeed=12.2,
        currentNativeReadySeconds=1.5,nativeGateClockMatched=true,
        activeNativeGatePatched=true}
    hub.shieldCharge={rush=a,status=function() return report end}
    hub.ui:updateTimingHud()
    check(hub.ui.timingHud.Visible and hub.ui.timingTitle.Text:find("SHIELD",1,true),
        "dual reference indicator missing during native accepted shield rush")
    check(math.abs(hub.ui.timingNativeFill.Size.X.Scale-.4)<.001
        and math.abs(hub.ui.timingLocalFill.Size.X.Scale-.8)<.001,
        "native 3s and local 1.5s progress must never be represented as the same bar")
    check(hub.ui.timingCaption.Text:find("LOCAL",1,true)
        and hub.ui.timingCaption.Text:find("STUN CUE 3s",1,true)
        and hub.ui.timingCaption.Text:find("BOOST 1.5s",1,true),
        "input gate UI must disclose reference and local-only status")
    report.currentNativeReadySeconds=3
    hub.ui:updateTimingHud()
    check(hub.ui.timingCaption.Text:find("PENDING",1,true),
        "a native gate that still reads 3s must not claim the selected 1.5s is applied")
    report.currentNativeReadySeconds=1.5
    report.observedNativeRushAge=nil report.nativeGateClockMatched=false
    hub.ui:updateTimingHud()
    check(hub.ui.timingCaption.Text:find("PENDING",1,true)
        and hub.ui.timingTitle.Text:find("request age",1,true),
        "stale native clock must disclose fallback and never preserve a local-applied claim")
    report.observedNativeRushAge=1.2 report.nativeGateClockMatched=true
    hub.cfg.assist.shieldMotion=true
    report.activeBurstAge=2.0 report.observedNativeChargeAge=2.1
    report.currentNativeBurstSeconds=4
    hub.ui:updateTimingHud()
    check(hub.ui.timingTitle.Text:find("CHARGED BURST",1,true)
        and math.abs(hub.ui.timingNativeFill.Size.X.Scale-.7)<.001
        and math.abs(hub.ui.timingLocalFill.Size.X.Scale-.525)<.001,
        "charged burst local 4s request must remain separate from native 3s")
    a.ended=true hub.ui:updateTimingHud()
    check(not hub.ui.timingHud.Visible,
        "timing HUD must disappear on native RushStop and never imply continued stun readiness")
    hub.shieldCharge=nil
    hub.cfg.assist.shieldCharge=false hub.cfg.assist.shieldMotion=false
    hub.ui.window.Visible=true
end)
test("Q pursuit HUD is in-match-only, reflects lock and carry, and hides immediately",function()
    check(hub.ui.homingHud and hub.ui.homingHud.Visible==false,
        "Q HUD should never display before physical hold")
    hub.shieldHoming={status=function() return {
        held=true,tracking=true,target="ActualKiller",distance=21,carrying=false} end}
    hub.ui.window.Visible=false
    hub.ui:updateHomingHud()
    check(not hub.ui.homingHud.Visible,"Q HUD must stay invisible before a native rush")
    hub.shieldCharge={rush={ackAt=1,ended=false}}
    hub.shieldSteer={active=true}
    hub.ui:updateHomingHud()
    check(hub.ui.homingHud.Visible and hub.ui.homingHudStatus.Text:find("LEFT ALT",1,true)
        and hub.ui.homingHudStatus.Text:find("LOCK",1,true)
        and hub.ui.homingHudStatus.Text:find("ActualKiller",1,true),
        "active Q track status is not visible during closed-menu combat")
    hub.shieldHoming={status=function() return {
        held=true,tracking=true,target="ActualKiller",distance=10,carrying=true} end}
    hub.ui:updateHomingHud()
    check(hub.ui.homingHudStatus.Text:find("CARRY",1,true),
        "carry status missing from active shield lock feedback")
    hub.shieldHoming={status=function() return {held=false,tracking=false} end}
    hub.ui:updateHomingHud()
    check(hub.ui.homingHud.Visible==false,"Q HUD leaked after key release")
    hub.ui.window.Visible=true
    hub.shieldHoming=nil hub.shieldSteer=nil hub.shieldCharge=nil
end)
test("compact shell defaults and small controls stay in safe regions",function()
    check(hub.ui.window.Size.X.Offset==650 and hub.ui.window.Size.Y.Offset==485,"new default still oversized")
    check(hub.ui.body.Position.X.Offset==168 and hub.ui.body.Position.Y.Offset==96,"compact chrome not applied")
    check(hub.ui.body.Size.X.Offset>=455 and hub.ui.body.Size.Y.Offset>=330,"usable workspace too small")
    local nav=hub.ui.window:FindFirstChild("Navigation")
    check(nav and nav.Size.X.Offset==152,"sidebar is not compact")
    local pageButton=F:object("Page_Overview")
    check(pageButton.Size.Y.Offset==33,"navigation items not compact")
end)
local function page(name) F:object("Page_"..name).Activated:Fire() end
local function assertTextBounds()
    for _,o in ipairs(hub.ui.body:GetDescendants()) do
        if o:IsA("TextLabel") or o:IsA("TextBox") then
            local parent=o.Parent
            local parentW=parent.AbsoluteSize.X
            check(o.Size.X.Offset>=0,"negative text width")
            if o.Size.X.Scale==0 and o.Position.X.Scale==0 and parent~=hub.ui.body then
                check(o.Position.X.Offset+o.Size.X.Offset<=parentW+.1,"text escapes container: "..o.Text)
            end
        end
    end
end

test("all seven pages construct and fit at both target resolutions",function()
    for _,v in ipairs({{1280,720},{1920,1080}}) do
        F.camera.ViewportSize=vec(v[1],v[2],0,"Vector2")
        for _,size in ipairs({{w=610,h=465},{w=650,h=485},{w=980,h=740}}) do
            hub.cfg.size=size
            hub.ui:fit()
            for _,name in ipairs({"Overview","Visuals","Combat","Movement","Shield","Camera","Theme"}) do
                page(name)
                check(hub.cfg.page==name and hub.ui.body.CanvasSize.Y.Offset>0,"page missing")
                assertTextBounds()
                if v[2]==1080 and size.h==740 then check(not hub.ui.body.ScrollingEnabled,"large window still scrolls: "..name) end
            end
        end
    end
end)

test("Shield native timing experiments stay accessible without scrolling expanded page",function()
    hub.cfg.size={w=980,h=740}
    hub.ui:fit()
    hub.ui.shieldAdvanced=true
    page("Shield")
    check(not hub.ui.body.ScrollingEnabled,
        "expanded advanced Shield page should fit a large compact window")
    check(F:object("Toggle_shieldCharge") and F:object("Toggle_shieldMotion"),
        "advanced timing experiments lost their controls")
    hub.ui.shieldAdvanced=false
    page("Shield")
    check(not hub.ui.body.ScrollingEnabled
        and F:object("Toggle_shieldHoming") and F:object("Toggle_shieldSteer"),
        "main Q lock and manual steering must fit expanded Shield page")
end)

test("page switch releases stale pointer callback and hover",function()
    page("Theme")
    local used=false hub.ui.slider=function() used=true end
    page("Camera")
    check(hub.ui.slider==nil,"stale slider retained")
    F.services.UserInputService.InputChanged:Fire({UserInputType=enum.UserInputType.MouseMovement,Position=vec(100,100)})
    check(not used,"destroyed page slider invoked")
    F:object("Page_Visuals").MouseEnter:Fire()
    hub.ui:setVisible(false)
    check(not hub.ui.navItems.Visuals.hover,"hidden hover retained")
    hub.ui:setVisible(true)
end)

test("requested experimental settings never masquerade as confirmed",function()
    hub.cfg.assist.shieldMotion=true
    check(Ui.assistState(hub,{"assist","shieldMotion"})=="WAIT","missing module looked active")
    hub.shieldCharge={status=function() return {nativeBurstPatched=true,nativeReadyPatched=true,
        requestedBurstSeconds=4,observedBurstSeconds=3.147,lastStopReason="charged",lifecycleState="stopped",serverCooldownValue=50} end}
    check(Ui.assistState(hub,{"assist","shieldMotion"})=="TEST","local patch looked server confirmed")
    page("Shield") hub.ui:updateLive()
    check(hub.ui.shieldMotionLabel.Text:find("3.147",1,true)
        and hub.ui.shieldEvidenceLabel.Text:find("Server stuns: 0",1,true),
        "duration mistaken for actual server stun")
    check(hub.ui.shieldImpactLabel.Text:find("no verified",1,true),
        "unknown carry release wrongly marked successful")
    check(hub.ui.liveMetrics.burst.value.Text=="4s"
        and hub.ui.liveMetrics.burst.desc.Text=="Local phase target", "target metric falsely confirmed")
end)

hub.visuals=Visuals.mount(hub)
local generator=F.generator

test("all object categories use hollow highlights and explicit mode changes",function()
    for _,c in ipairs({"generators","pallets","hooks","exits","traps"}) do
        local object=c=="generators" and generator or F.create("Model","Test_"..c,F.services.Workspace)
        if object~=generator then F.create("Part","Main",object,{Size=vec(2,3,2)}) end
        hub.visuals.add(object,c)
        hub:set({"modes",c},2) advance()
        local e=hub.visuals.entries[object]
        check(e.highlight and e.highlight.FillTransparency==1 and e.billboard,"non-hollow/tag missing "..c)
        hub:set({"modes",c},1) advance()
        check(e.highlight and not e.billboard,"AURA retained label "..c)
        hub:set({"modes",c},0) advance()
        check(not e.highlight and not e.billboard,"OFF retained visual "..c)
        hub:set({"modes",c},2)
    end
end)

test("completed generator removes aura and tag and reset restores it",function()
    generator:SetAttribute("RepairProgress",100) advance()
    local e=hub.visuals.entries[generator]
    check(not e.highlight and not e.billboard,"completed generator retained view")
    generator:SetAttribute("RepairProgress",0) advance()
    check(e.highlight and e.billboard and e.label.Text=="0%","new round generator not restored")
end)

test("window outline uses only edge geometry and rejects giant vault parts",function()
    local model=F.create("Model","Window",F.services.Workspace)
    local surface=F.create("Part","Bottom",model,{Size=vec(6,.5,2),CFrame=cf(5,2,-10)})
    F:tag(model,"window") hub:set({"modes","windows"},2) advance()
    local e=hub.visuals.entries[model]
    check(e.aura and #e.edges==12 and not e.highlight,"window edge renderer missing")
    for _,edge in ipairs(e.edges) do
        local size=edge.Size
        check((size.X<=.035 and size.Y<=.035) or (size.X<=.035 and size.Z<=.035)
            or (size.Y<=.035 and size.Z<=.035),"window surface filled")
        check(edge.Adornee==surface,"wrong vault part")
    end
    hub:set({"modes","windows"},0) advance()
    check(not e.aura and not e.billboard,"window OFF survived")
    hub:set({"modes","windows"},2) advance()
    check(e.aura and e.edges[1].Size.X>0,"recreated edges lost geometry")
    surface.Size=vec(100,100,100) advance()
    check(not e.aura,"giant marker outlined")
    check(Visuals.windowEdges(vec(0,3,2))==nil,"degenerate geometry accepted")
end)

test("dormant zombies stay hidden; two walking samples wake; round reset clears memory",function()
    local model=F.create("Model","Zombie",F.services.Workspace)
    local human=F.create("Humanoid","Humanoid",model,{WalkSpeed=12,Health=100})
    local root=F.create("Part","HumanoidRootPart",model,{Size=vec(2,2,1),CFrame=cf(0,0,-20),Anchored=false,
        AssemblyLinearVelocity=vec(8,0,0)})
    model.PrimaryPart=root F:tag(model,"Zombie")
    model:SetAttribute("Dormant",true) advance()
    local e=hub.visuals.entries[model]
    check(e and not e.highlight,"dormant shown")
    model:SetAttribute("Dormant",false) advance()
    root.CFrame=cf(2,0,-20) advance()
    check(not e.highlight,"one displacement falsely awakened")
    root.CFrame=cf(4,0,-20) advance()
    check(e.highlight and e.billboard,"walking zombie not shown")
    hub.isRound=false advance()
    check(not e.highlight and not e.billboard and not e.zombieMotion,"round-end wake memory retained")
    hub.isRound=true advance()
    check(not e.highlight,"reused dormant rig woke next round")
end)

test("player ownership beats zombie tags and killer tag keeps morph",function()
    F.enemy:SetAttribute("MorphedKiller","Abysswalker")
    F:tag(F.enemy,"Zombie") F:tag(F.ally,"Zombie")
    advance()
    local e=hub.visuals.entries[F.enemy]
    local ally=hub.visuals.entries[F.ally]
    check(e.category=="killer" and e.label.Text=="ActualKiller [Abysswalker]","killer identity lost")
    check(ally.category=="survivors" and ally.label.Text=="ActualFriend","survivor misclassified")
    F.friend.Team={Name="Lobby"} advance()
    check(not ally.highlight and not ally.billboard,"lobby transition retained view")
    F.friend.Team={Name="Survivors"} F.friend:GetPropertyChangedSignal("Team"):Fire() advance()
    check(hub.visuals.entries[F.ally].category=="survivors","team return not restored")
end)

test("survivor aura self-heals late registration and brief team replication gaps",function()
    hub.visuals.remove(F.ally)
    check(not hub.visuals.entries[F.ally],"survivor removal fixture did not apply")
    advance()
    local recovered=hub.visuals.entries[F.ally]
    check(recovered and recovered.player==F.friend and recovered.highlight and recovered.billboard,
        "Current player character failed to reconstruct its outline")
    F.friend.Team=nil
    advance()
    check(recovered.category=="survivors" and recovered.highlight and recovered.billboard,
        "Brief missing team replication erased a living teammate")
    F.friend.Team={Name="Survivors"}
    advance()
    check(recovered.category=="survivors" and recovered.highlight,
        "Player aura did not recover after the role returned")
end)

test("tag removal disposes the final object source and despawn cleans scopes",function()
    local model=F.create("Model","BearTrap",F.services.Workspace)
    F.create("Part","Main",model,{Size=vec(2,1,2)}) F:tag(model,"BearTrap") advance()
    check(hub.visuals.entries[model],"trap missing")
    F.services.CollectionService:GetInstanceRemovedSignal("BearTrap"):Fire(model)
    check(not hub.visuals.entries[model],"removed tag retained registry entry")
    generator.Parent=nil advance()
    check(not hub.visuals.entries[generator],"despawn retained entry")
end)

test("steady visual updates reuse instances and bound window render cost",function()
    hub.cfg.modes.windows=1
    for i=1,30 do
        local model=F.create("Model","Window",F.services.Workspace)
        F.create("Part","Bottom",model,{Size=vec(5,.4,2),CFrame=cf(i,0,-10)})
        F:tag(model,"window")
    end
    advance()
    check(hub.visuals.windowInstances<=192,"window instances exceed budget")
    local created=#F.created
    for _=1,50 do advance() end
    check(#F.created==created,"steady ESP recreated views")
end)

test("health colour option preserves custom team colours and carry priority",function()
    hub.cfg.style.health=true
    local human=F.enemy:FindFirstChildOfClass("Humanoid")
    human.Health=30
    advance()
    local col=hub.visuals.entries[F.enemy].highlight.OutlineColor
    check(near(col.R,1) and near(col.G,104/255),"low health colour missing")
    F.enemy:SetAttribute("IsCarrying",true)
    hub.cfg.colours.carrying="12ABEF" advance()
    col=hub.visuals.entries[F.enemy].highlight.OutlineColor
    check(near(col.R,18/255) and near(col.G,171/255),"health overwrote carry cue")
    F.enemy:SetAttribute("IsCarrying",false)
    hub.cfg.style.health=false
    hub.cfg.colours.killer="ABCDEF" advance()
    col=hub.visuals.entries[F.enemy].highlight.OutlineColor
    check(near(col.R,171/255) and near(col.G,205/255),"custom category colour not restored")
end)

test("teammate visibility transitions are diagnosed without per-frame spam",function()
    local e=hub.visuals.entries[F.ally]
    local function visibilityEvents()
        local n=0
        for _,ev in ipairs(hub.events) do if ev.kind=="visual.player-visibility" then n+=1 end end
        return n
    end
    local before=visibilityEvents()
    hub:set({"modes","survivors"},0)
    advance()
    local hidden=visibilityEvents()
    check(hidden>before and not e.highlight,"Turning survivor outline OFF did not record a visibility change")
    advance()
    check(visibilityEvents()==hidden,"Unchanged hidden aura generated noisy repeated records")
    hub:set({"modes","survivors"},2)
    advance()
    check(visibilityEvents()>hidden and e.highlight,"Teammate restoration produced no visibility transition")
end)

test("overview identifies toggles as configured, not confirmed server effects",function()
    F:object("Page_Overview").Activated:Fire()
    hub.ui:updateLive()
    local metric=hub.ui.liveMetrics and hub.ui.liveMetrics.features
    check(metric and metric.box.Name=="Metric_Configured" and metric.desc.Text=="Assists configured ON",
        "Overview implies configured assists are proven active on the server")
end)

test("UI and visual lifecycle disposes all owned objects",function()
    hub:Destroy()
    check(not F.services.Workspace:FindFirstChild("VexedVD_Visuals"),"ESP folder survived unload")
    check(not F.services.CoreGui:FindFirstChild("VexedVD_Hub"),"UI survived unload")
    check(next(hub.visuals.entries)==nil and next(hub.scope.children)==nil,"scopes retained")
end)
print("VD_RC27_UI_VISUALS_BEHAVIOR=PASS_"..passed)

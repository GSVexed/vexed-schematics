local Config=assert(loadstring(CONFIG))()
local Scope=assert(loadstring(SCOPE))()
local passed,failed,assertions=0,0,0
local function expect(value,why) assertions+=1 assert(value,why) end
local function test(name,fn)
    local ok,err=pcall(fn)
    if ok then passed+=1 print("PASS "..name) else failed+=1 print("FAIL "..name..": "..tostring(err)) end
end
local function setup()
    local F=fixture()
    local rules=assert(F.env.loadstring(RULES))()
    F.env.Rules=rules
    local Visuals=assert(F.env.loadstring(VISUALS))()
    local hub={cfg=Config.defaults(),scope=Scope.new(),S={Players=F.services.Players,
        Workspace=F.services.Workspace,Tags=F.services.CollectionService},player=F.player,isRound=true,events={}}
    function hub:roundActive() return self.isRound end
    function hub:record(kind,data) self.events[#self.events+1]={kind=kind,data=data} end
    function hub:cover() end
    hub.visuals=Visuals.mount(hub)
    local function step(dt) F.time+=dt or .21 hub.visuals:step(F.time) end
    step()
    return F,hub,step
end
local function healthy(e,hub,character)
    local h=e and e.highlight
    return h~=nil and h.Parent==hub.visuals.folder and h.Adornee==character and h.Enabled==true
        and h.DepthMode==enum.HighlightDepthMode.AlwaysOnTop and h.FillTransparency==1
end

test("camera-only 5k/9k displacement preserves current nearby teammate aura",function()
    local F,h,step=setup()
    local e=h.visuals.entries[F.ally] local old=e.highlight
    for _,offset in ipairs({5000,9000,5000,0,9000,0}) do
        F.camera.CFrame=cf(offset,5,8) step()
        expect(healthy(e,h,F.ally),"Intro/spectator camera distance erased a nearby teammate")
        expect(e.highlight==old,"Camera transition churned an intact player Highlight")
    end
    h.scope:destroy()
end)
test("configured player distance uses local root and still hides genuinely far teammates",function()
    local F,h,step=setup() local e=h.visuals.entries[F.ally]
    h.cfg.style.playerDistance=10 step() expect(not e.highlight,"Explicit player range was ignored")
    h.cfg.style.playerDistance=3000 step() expect(healthy(e,h,F.ally),"Range restoration failed")
    F.character.PrimaryPart.CFrame=cf(5000,0,0) step()
    expect(not e.highlight,"Far player rendered despite the configured player distance")
    h.scope:destroy()
end)
test("disabled and wrongly targeted owned Highlight is repaired without replacement",function()
    local F,h,step=setup() local e=h.visuals.entries[F.ally] local old=e.highlight
    old.Enabled=false old.Adornee=F.enemy old.DepthMode=enum.HighlightDepthMode.Occluded old.FillTransparency=.3
    step()
    expect(healthy(e,h,F.ally),"Owned disabled/wrong-target Highlight was not repaired")
    expect(e.highlight==old,"Repair needlessly recreated a valid parented Highlight")
    h.scope:destroy()
end)
test("destroyed Highlight is recreated once with the same live character",function()
    local F,h,step=setup() local e=h.visuals.entries[F.ally] local old=e.highlight
    old:Destroy() step()
    expect(healthy(e,h,F.ally) and e.highlight~=old,"Destroyed Highlight reference blocked reconstruction")
    local repaired=e.highlight local count=#F.created
    for _=1,12 do step() end
    expect(e.highlight==repaired and #F.created==count,"Stable recovery recreated the player view repeatedly")
    h.scope:destroy()
end)
test("detached owned Highlight is recreated without touching foreign views",function()
    local F,h,step=setup() local e=h.visuals.entries[F.ally] local old=e.highlight
    local foreign=F.create("Highlight","NativeAura",F.ally,{Adornee=F.ally})
    old.Parent=nil step()
    expect(healthy(e,h,F.ally) and e.highlight~=old,"Detached Highlight did not recover")
    expect(foreign.Parent==F.ally and foreign.Adornee==F.ally,"Repair changed the game's own Highlight")
    h.scope:destroy()
end)
test("destroyed visual root reconstructs all owned live views",function()
    local F,h,step=setup() local old=h.visuals.folder
    old:Destroy() step()
    expect(h.visuals.folder~=old and h.visuals.folder.Parent==F.services.Workspace,"Destroyed root folder was reused")
    expect(healthy(h.visuals.entries[F.ally],h,F.ally),"Teammate failed root recovery")
    expect(healthy(h.visuals.entries[F.enemy],h,F.enemy),"Killer failed root recovery")
    h.scope:destroy()
    expect(h.visuals.folder.Parent==nil,"Recreated root escaped lifecycle cleanup")
end)
test("destroyed billboard/label is repaired independently of the outline",function()
    local F,h,step=setup() local e=h.visuals.entries[F.ally] local outline=e.highlight
    e.billboard:Destroy() step()
    expect(e.billboard and e.billboard.Parent==h.visuals.folder and e.label.Parent==e.billboard,"Destroyed teammate tag did not recover")
    e.label:Destroy() step()
    expect(e.label and e.label.Parent==e.billboard,"Missing label blocked tag recovery")
    expect(e.highlight==outline,"Tag repair churned the healthy outline")
    h.scope:destroy()
end)
test("explicit OFF, dead, escaped and spectator states survive repair",function()
    local F,h,step=setup() local e=h.visuals.entries[F.ally]
    for _,flag in ipairs({"IsDead","HasEscaped"}) do
        F.friend:SetAttribute(flag,true) step() expect(not e.highlight and not e.billboard,"Eliminated/escaped player was revived by repair")
        F.friend:SetAttribute(flag,false) step() expect(healthy(e,h,F.ally),"Live player did not recover")
    end
    F.friend.Team={Name="Spectator"} step() expect(not e.highlight and not e.billboard,"Spectator retained an aura")
    F.friend.Team={Name="Survivors"} step()
    h.cfg.modes.survivors=0 step() expect(not e.highlight and not e.billboard,"Explicit OFF was undone")
    h.scope:destroy()
end)
test("streamed out and returned exact character reacquires aura and identity",function()
    local F,h,step=setup() local original=h.visuals.entries[F.ally]
    local slot=original.playerSlot
    F.ally.Parent=nil step() expect(not h.visuals.entries[F.ally],"Removed character retained a live aura")
    F.ally.Parent=F.services.Workspace step()
    local returned=h.visuals.entries[F.ally]
    expect(healthy(returned,h,F.ally),"Streamed-in current character did not reconstruct")
    expect(type(slot)=="number" and returned.playerSlot==slot,"Reconstruction lost the anonymous player slot")
    h.scope:destroy()
end)
test("silent current-character replacement retires the previous model",function()
    local F,h,step=setup() local old=F.ally local oldEntry=h.visuals.entries[old]
    local replacement=F.create("Model",F.friend.Name,F.services.Workspace)
    local root=F.create("Part","HumanoidRootPart",replacement,{CFrame=cf(4,0,-12),Size=vec(2,2,1)})
    replacement.PrimaryPart=root F.create("Humanoid","Humanoid",replacement,{Health=100,MaxHealth=100})
    F.friend.Character=replacement step()
    expect(not h.visuals.entries[old] and not oldEntry.highlight,"Replaced model retained a stale player aura")
    local current=h.visuals.entries[replacement]
    expect(healthy(current,h,replacement),"Silent character replacement failed reconciliation")
    expect(current.playerSlot==oldEntry.playerSlot and current.characterEpoch>oldEntry.characterEpoch,"Character identity did not advance within the same anonymous player slot")
    h.scope:destroy()
end)
test("brief missing role survives but long gaps and explicit lobby clear the aura",function()
    local F,h,step=setup() local e=h.visuals.entries[F.ally]
    F.friend.Team=nil step(.21) expect(e.highlight,"Short missing team gap hid a living teammate")
    step(1.3) expect(not e.highlight,"Unbounded stale role survived")
    F.friend.Team={Name="Survivors"} step() expect(healthy(e,h,F.ally),"Restored team failed recovery")
    F.friend.Team={Name="Lobby"} step() expect(not e.highlight,"Explicit lobby reused stale role")
    h.scope:destroy()
end)
test("a former generic rig gains the current teammate identity on late ownership",function()
    local F,h,step=setup() local old=h.visuals.entries[F.ally]
    local rig=F.create("Model","LateRig",F.services.Workspace)
    local root=F.create("Part","HumanoidRootPart",rig,{CFrame=cf(5,0,-10),Size=vec(2,2,1)})
    rig.PrimaryPart=root F.create("Humanoid","Humanoid",rig,{Health=100,MaxHealth=100})
    h.visuals.add(rig,"zombies") step()
    expect(h.visuals.entries[rig].player==nil,"Rig prematurely became a player")
    F.friend.Character=rig step()
    local e=h.visuals.entries[rig]
    expect(e.player==F.friend and healthy(e,h,rig),"Late player ownership did not restore teammate aura")
    expect(e.playerSlot==old.playerSlot and e.characterEpoch>old.characterEpoch,"Late promotion lacked the current anonymous identity")
    h.scope:destroy()
end)
test("stable health telemetry is bounded and records a real repair without pixel claims",function()
    local F,h,step=setup() local e=h.visuals.entries[F.ally]
    local function count(kind) local n=0 for _,ev in ipairs(h.events) do if ev.kind==kind then n+=1 end end return n end
    local before=count("visual.player-health")
    for _=1,25 do step() end
    expect(count("visual.player-health")==before,"Steady players spammed health records")
    e.highlight.Enabled=false step()
    expect(count("visual.player-repair")>=1,"Real disabled-outline repair was not diagnosed")
    local found=false
    for _,ev in ipairs(h.events) do
        if ev.kind=="visual.player-repair" then
            expect(type(ev.data.playerSlot)=="number" and ev.data.pixelVisibility=="unobserved","Repair lacks anonymous identity or invents pixel visibility")
            found=true
        end
    end
    expect(found,"No teammate repair evidence")
    h.scope:destroy()
end)
print(string.format("VD_RC43_TEAMMATE_AURA=%s cases_passed=%d cases_failed=%d assertions=%d",failed==0 and "PASS" or "FAIL",passed,failed,assertions))
if failed>0 then error("Teammate aura regression failures: "..failed) end

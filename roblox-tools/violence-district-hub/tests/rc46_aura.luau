test("foreign same-character highlight activates independent hollow body edges",function()
    local F,h,step=setup() local e=h.visuals.entries[F.ally] local owned=e.highlight
    expect(not e.bodyAura,"Conflict-free player unexpectedly used fallback")
    local native=F.create("Highlight","NativeAura",F.ally,{Adornee=F.ally,Enabled=true})
    step()
    expect(healthy(e,h,F.ally) and e.highlight==owned,"Fallback disturbed healthy owned Highlight")
    expect(e.bodyAura and e.bodyEdgeCount==24,"Native overlap lacks independent body outline")
    for part,view in pairs(e.bodyEdges) do
        expect(part.Name=="Head" or part.Name=="Torso","Fallback included invisible root or equipment")
        for _,edge in ipairs(view.edges) do
            expect(edge:IsA("BoxHandleAdornment") and edge.AlwaysOnTop and edge.Adornee==part,"Body edge lacks native part or through-wall renderer")
            local s=edge.Size
            expect(s.X<.1 or s.Y<.1 or s.Z<.1,"Fallback created filled body block")
        end
    end
    expect(native.Parent==F.ally and native.Enabled and native.Adornee==F.ally,"Game highlight was changed")
    h.scope:destroy()
end)
test("external highlight targeting a body part also triggers fallback",function()
    local F,h,step=setup() local e=h.visuals.entries[F.ally]
    F.create("Highlight","External",F.services.Workspace,{Adornee=F.ally:FindFirstChild("Head")})
    step() expect(e.bodyAura,"External targeted Highlight was missed")
    h.scope:destroy()
end)
test("stable conflict reuses body edges and releases after the conflict ends",function()
    local F,h,step=setup() local e=h.visuals.entries[F.ally]
    local native=F.create("Highlight","NativeAura",F.ally,{Adornee=F.ally})
    step() local body=e.bodyAura expect(body,"Fallback missing")
    local count=#F.created
    for _=1,12 do step() end
    expect(e.bodyAura==body and #F.created==count,"Stable conflict churned adornments")
    native:Destroy() step(.8)
    expect(not e.bodyAura and healthy(e,h,F.ally),"Ended conflict leaked fallback or lost normal aura")
    h.scope:destroy()
end)
test("engine slot pressure has a body-outline path independent of Highlight",function()
    local F,h,step=setup() local e=h.visuals.entries[F.ally]
    for _=1,242 do F.create("Highlight","Other",F.services.Workspace,{Enabled=false}) end
    step() expect(e.bodyAura and h.visuals.bodyEdgeCount<=960,"Global disabled slot pressure lacks bounded fallback")
    h.scope:destroy()
end)
test("destroyed fallback folder and individual edges reconstruct once",function()
    local F,h,step=setup() local e=h.visuals.entries[F.ally]
    F.create("Highlight","NativeAura",F.ally,{Adornee=F.ally}) step()
    local body=e.bodyAura expect(body,"Fallback missing")
    body:Destroy() step() expect(e.bodyAura and e.bodyAura~=body,"Destroyed fallback was reused")
    for _,view in pairs(e.bodyEdges) do view.edges[1]:Destroy() break end
    step()
    for _,view in pairs(e.bodyEdges) do for _,edge in ipairs(view.edges) do expect(edge.Parent==e.bodyAura,"Detached body edge blocked recovery") end end
    h.scope:destroy()
end)
test("explicit OFF death distance and character removal clear fallback",function()
    local F,h,step=setup() local e=h.visuals.entries[F.ally]
    F.create("Highlight","NativeAura",F.ally,{Adornee=F.ally}) step()
    expect(e.bodyAura,"Fallback missing")
    h.cfg.modes.survivors=0 step() expect(not e.bodyAura and not e.highlight,"OFF retained body edges")
    h.cfg.modes.survivors=1 step() expect(e.bodyAura and not e.billboard,"Aura-only mode lost fallback or gained tag")
    F.friend:SetAttribute("IsDead",true) step() expect(not e.bodyAura,"Dead player kept fallback")
    F.friend:SetAttribute("IsDead",false) step()
    h.cfg.style.playerDistance=2 step() expect(not e.bodyAura,"Distance guard retained fallback")
    h.cfg.style.playerDistance=3000 step()
    F.ally.Parent=nil step() expect(not e.bodyAura,"Removed player leaked edges")
    h.scope:destroy()
end)
test("invisible body parts and weapons never become fallback geometry",function()
    local F,h,step=setup() local e=h.visuals.entries[F.ally]
    F.create("Highlight","NativeAura",F.ally,{Adornee=F.ally})
    F.create("Part","Weapon",F.ally,{Size=vec(15,15,15)})
    F.ally:FindFirstChild("Head").LocalTransparencyModifier=1 step()
    F.ally:FindFirstChild("Torso").LocalTransparencyModifier=1 step()
    expect(not e.bodyAura and e.bodyEdgeCount==0,"Invisible body or weapon received outline geometry")
    h.scope:destroy()
end)
print(string.format("VD_RC46_AURA=%s cases_passed=%d cases_failed=%d assertions=%d",failed==0 and "PASS" or "FAIL",passed,failed,assertions))
if failed>0 then error("rc46 aura regressions",0) end

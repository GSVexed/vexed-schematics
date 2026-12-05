local kit=fixture()
kit:minimap();kit:load(BUNDLE)
for i=1,40 do kit:target("Civilian"..i,"Civilian",kit.vec(i,0,0)) end
local police=kit:target("Officer","Police Officer",kit.vec(4000,0,0))
kit:frames(30)
local report=kit:report()
assert(report.policeOnTeam==1 and report.policeContacts==1)
local highlighted=false
for _,h in kit.services.Workspace:FindFirstChild("VexedBVSTargets"):GetChildren() do
    if h.Enabled and h.Adornee==police.Character then
        highlighted=true;assert(h.OutlineColor==police.Team.TeamColor.Color)
    end
end
assert(highlighted,"Distant police must not lose all outline slots to nearby civilians")
local tagged=false
for _,tag in kit.gui:GetChildren() do
    if tag:IsA("BillboardGui") and tag.Enabled and tag.Adornee==police.Character:FindFirstChild("HumanoidRootPart") then
        assert(string.find(tag:FindFirstChild("Role").Text,"POLICE",1,true))
        assert(tag:FindFirstChildOfClass("TextLabel").TextColor3==police.Team.TeamColor.Color)
        tagged=true
    end
end
assert(tagged)
-- Move into map bounds and verify the P marker uses the same actual team colour.
police.Character:FindFirstChild("HumanoidRootPart").Position=kit.vec(3,0,0)
kit:frames(30)
local markerRoot=kit.map.Parent:FindFirstChild("Blip Container"):FindFirstChild("VexedBVSMarkers")
local marked=false
for _,dot in markerRoot:GetChildren() do
    local glyph=dot:FindFirstChildOfClass("TextLabel")
    if glyph and glyph.Visible then marked=true;assert(dot.BackgroundColor3==police.Team.TeamColor.Color) end
end
assert(marked)
police.Team=kit.object("Team","Paramedic")
kit:frames(30)
assert(kit:report().policeOnTeam==0 and kit:report().policeContacts==0)
for _,dot in markerRoot:GetChildren() do
    local glyph=dot:FindFirstChildOfClass("TextLabel")
    if dot.Visible then assert(not glyph.Visible) end
end
kit:control():Invoke("unload")
assert(not kit.services.Workspace:FindFirstChild("VexedBVSTargets") and kit:connectionCount()==0)
print("PASS police: actual team colours, distant officer priority, role labels, P markers and team-change cleanup")

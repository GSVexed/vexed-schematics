local kit = fixture()
kit:minimap()
kit:load(BUNDLE)
local police = kit:target("PoliceA", "Police Officer", kit.vec(8, 0, 0))
local civilian = kit:target("CivilianA", "Civilian", kit.vec(5, 0, 0))
kit:frames(20)
local report = kit:report()
assert(report.streamedTargets == 2, "On-foot players must be visible while the local player is on foot")
assert(report.map == "Minimap layer ready")
local rootGui = kit.gui:FindFirstChild("VexedBVSHub")
local highlights, tags = {}, {}
local nodes = kit.gui:GetDescendants()
for _, n in kit.services.Workspace:FindFirstChild("VexedBVSTargets"):GetDescendants() do table.insert(nodes,n) end
for _, node in nodes do
    if node:IsA("Highlight") and node.Enabled then table.insert(highlights, node) end
    if node:IsA("BillboardGui") and node.Enabled then table.insert(tags, node) end
end
assert(#highlights == 2 and #tags == 1)
for _, node in highlights do assert(node.FillTransparency == 1 and node.DepthMode == kit.enum.HighlightDepthMode.AlwaysOnTop) end
assert(string.find(tags[1]:FindFirstChild("Role").Text, "POLICE", 1, true))
assert(not string.find(tags[1]:FindFirstChildOfClass("TextLabel").Text, "W?", 1, true), "Police labels should not show an irrelevant unknown wanted level")
for _, node in highlights do
    if node.Adornee == police.Character then assert(node.OutlineColor == police.Team.TeamColor.Color) end
    if node.Adornee == civilian.Character then assert(node.OutlineColor == civilian.Team.TeamColor.Color) end
end
police.Character:FindFirstChild("HumanoidRootPart"):Destroy()
kit:frames(20); assert(kit:report().streamedTargets == 1)
civilian.Team = kit.object("Team", "Police Officer")
kit:frames(20)
local enabledTags = 0
for _, node in kit.gui:GetDescendants() do if node:IsA("BillboardGui") and node.Enabled then enabledTags += 1 end end
assert(enabledTags == 1, "Role changes must recolor and update tags")
kit.services.Players.PlayerRemoving:Fire(civilian)
kit:frames(20); assert(kit:report().streamedTargets == 0)
-- Map replacement must dispose of the old marker pool and attach to the new map.
kit.map.Parent.Parent:Destroy()
kit:minimap()
kit:frames(330)
assert(kit:report().map == "Minimap layer ready")
assert(kit.worldScans == 0)
kit:control():Invoke("unload")
assert(kit:connectionCount() == 0)
print("PASS visuals: on-foot targets, outline-only rendering, unknown wanted, role changes and minimap replacement")

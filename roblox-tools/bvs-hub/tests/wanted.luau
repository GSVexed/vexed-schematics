local kit = fixture()
kit:minimap()
kit.player.Team = kit.object("Team", "Police Officer")
local wantedOne = kit:target("WantedOne", "Civilian", kit.vec(80, 0, 0), 1)
local wantedThree = kit:target("WantedThree", "Civilian", kit.vec(200, 0, 0), 3)
local clear = kit:target("ClearCivilian", "Civilian", kit.vec(10, 0, 0), 0)
local unknown = kit:target("UnknownCivilian", "Civilian", kit.vec(15, 0, 0))
kit:load(BUNDLE)
kit:frames(40)
local report = kit:report()
assert(report.wantedConfirmed == 2 and report.wantedLocated == 2, "Police wanted finder counts only known 1+ stars")
assert(string.find(report.wantedCue, "WANTED", 1, true), "Police HUD must identify nearest wanted target")
local tags = {}
for _, node in kit.gui:GetChildren() do
    if node:IsA("BillboardGui") and node.Enabled then
        local label = node:FindFirstChildOfClass("TextLabel")
        if label then tags[label.Text] = node end
    end
end
local foundOne, foundThree, foundClear = false, false, false
for text, tag in pairs(tags) do
    if string.find(text, "WantedOne", 1, true) then foundOne = true end
    if string.find(text, "WantedThree", 1, true) then foundThree = true end
    if string.find(text, "ClearCivilian", 1, true) then foundClear = true end
end
assert(foundOne and foundThree, "All confirmed wanted targets must be tagged")
assert(not foundClear, "Wanted-only police view must exclude clean civilians")
local markerRoot = kit.map.Parent:FindFirstChild("Blip Container"):FindFirstChild("VexedBVSMarkers")
local levels = {}
for _, dot in markerRoot:GetChildren() do
    local glyph = dot:FindFirstChildOfClass("TextLabel")
    if dot.Visible and glyph and glyph.Visible then levels[glyph.Text] = true end
end
assert(levels["1"] and levels["3"], "Police minimap must mark actual wanted star counts")
wantedOne:SetAttribute("WantedLevel", 0)
kit:frames(40)
assert(kit:report().wantedConfirmed == 1, "Cleared wanted stars must disappear")
kit:control():Invoke("unload")
assert(kit:connectionCount() == 0, "Wanted finder must clean up listeners")
print("PASS wanted: police 1+ stars, clean-civilian exclusion, star markers, live clearing and cleanup")

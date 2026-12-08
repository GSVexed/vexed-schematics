local kit = fixture()
local m = kit:load(MODULES)
local ctx = {config = m.Core.config(nil), services = kit.services, player = kit.player,
    guiParent = kit.gui, scope = m.Scope.new(), vehicle = {current = nil}}
local names = m.Nameplates.new(ctx)
local player = kit:target("Suspect", "Civilian", kit.vec(0, 0, -50), 2)
local char = player.Character
local head = kit.object("Part", "Head", char, {Position = kit.vec(0, 2, -50)})
local hum = char:FindFirstChildOfClass("Humanoid")
local group = {player = player, character = char, humanoid = hum}
kit.services.Workspace.Raycast = function() return nil end
assert(not names:visible(group, 0), "No native name means no guessed distance cutoff")
hum.DisplayDistanceType = kit.enum.HumanoidDisplayDistanceType.Subject
hum.NameDisplayDistance = 60
assert(names:visible(group, 0))
kit.services.Workspace.CurrentCamera.CFrame = kit.cf(kit.vec(0, 0, 100))
assert(not names:visible(group, 0), "Use camera distance, not local-player root distance")
kit.services.Workspace.CurrentCamera.CFrame = kit.cf()
hum.DisplayDistanceType = kit.enum.HumanoidDisplayDistanceType.Viewer
kit.humanoid.NameDisplayDistance = 20
assert(not names:visible(group, 0), "Viewer distance belongs to the local humanoid")
kit.humanoid.NameDisplayDistance = 70
assert(names:visible(group, 0))
local wall = kit.object("Part", "Wall", kit.services.Workspace)
kit.services.Workspace.Raycast = function() return {Instance = wall} end
hum.NameOcclusion = kit.enum.NameOcclusion.OccludeAll
assert(not names:visible(group, 0), "Keep ESP text when native text is occluded")
hum.DisplayDistanceType = kit.enum.HumanoidDisplayDistanceType.None
local board = kit.object("BillboardGui", "NativeName", head, {MaxDistance = 80, AlwaysOnTop = true})
local frame = kit.object("Frame", "Frame", board)
local label = kit.object("TextLabel", "Username", frame, {Text = "@Suspect"})
assert(names:visible(group, 2), "Late custom name labels are discovered")
frame.Visible = false; assert(not names:visible(group, 2))
frame.Visible = true; label.TextTransparency = 1; assert(not names:visible(group, 2))
label.TextTransparency = 0; board.Enabled = false; assert(not names:visible(group, 2))
board.Enabled = true; board.MaxDistance = 40; assert(not names:visible(group, 2))
board.MaxDistance = 80; label.Text = "★★"; assert(not names:visible(group, 2), "Wanted stars alone must not hide the ESP name")
label.Text = "@Suspect"; board.AlwaysOnTop = false; assert(not names:visible(group, 2))
kit.services.Workspace.Raycast = function() return {Instance = head} end
assert(names:visible(group, 2), "The target's own head is not a wall")
board:Destroy()
local screen = kit.object("ScreenGui", "NativeScreen", kit.gui)
board = kit.object("BillboardGui", "NativeName", screen, {Adornee = head, MaxDistance = 80, AlwaysOnTop = true})
label = kit.object("TextLabel", "Username", board, {Text = "Suspect"})
assert(names:visible(group, 3), "PlayerGui-hosted names use their Adornee")
screen.Enabled = false; assert(not names:visible(group, 3))
screen.Enabled = true; ctx.config.hideNativeTags = false; assert(not names:visible(group, 3))
ctx.config.hideNativeTags = true; char:Destroy(); assert(not names:visible(group, 3))
ctx.scope:close(); assert(kit:connectionCount() == 0 and kit.worldScans == 0)

-- Integration: hand over only the text, keep wanted tracking and outline.
kit = fixture(); kit.player.Team = kit.object("Team", "Police Officer")
player = kit:target("Suspect", "Civilian", kit.vec(0, 0, -50), 2)
head = kit.object("Part", "Head", player.Character, {Position = kit.vec(0, 2, -50)})
board = kit.object("BillboardGui", "NativeName", head, {MaxDistance = 80, AlwaysOnTop = true})
kit.object("TextLabel", "Username", board, {Text = "Suspect"})
kit:load(BUNDLE); kit:frames(20)
local tag
for _, node in kit.gui:GetChildren() do if node:IsA("BillboardGui") and node:GetAttribute("Owner") then tag = node end end
assert(tag and not tag.Enabled and kit:report().wantedLocated == 1)
local outline = kit.services.Workspace:FindFirstChild("VexedBVSTargets"):FindFirstChild("Outline")
assert(outline.Enabled)
board.Enabled = false; kit:frames(10); assert(tag.Enabled and outline.Enabled)
kit:frames(60); assert(tag.Enabled, "Our own label must never trigger handoff/flicker")
kit:control():Invoke("unload"); assert(kit:connectionCount() == 0)
print("PASS nameplates: camera distance, native/custom visibility, occlusion, late labels, GUI hosting and independent outlines")

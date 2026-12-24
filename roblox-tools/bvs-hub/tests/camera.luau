local kit = fixture()
local camera = kit.services.Workspace.CurrentCamera
local originalFrame = camera.CFrame
kit:load(BUNDLE)
assert(kit.player.CameraMaxZoomDistance == 750 and kit.player.CameraMinZoomDistance == 0.5)
assert(camera.CFrame == originalFrame and camera.FieldOfView == 70 and camera.CameraType == kit.enum.CameraType.Custom)
kit:click("Zoom unlocker")
assert(kit.player.CameraMaxZoomDistance == 50 and kit.player.CameraMinZoomDistance == 0.5)
kit:click("Zoom unlocker")
kit.player.CameraMaxZoomDistance, kit.player.CameraMinZoomDistance = 25, 25
kit:frames(20)
assert(kit.player.CameraMaxZoomDistance == 750 and kit.player.CameraMinZoomDistance == 0.5)
kit:click("Zoom unlocker")
assert(kit.player.CameraMaxZoomDistance == 25 and kit.player.CameraMinZoomDistance == 25, "Restore the game's latest vehicle zoom limits")
kit:click("Zoom unlocker")
camera.CameraType = kit.enum.CameraType.Scriptable
kit:frames(20)
assert(camera.CameraType == kit.enum.CameraType.Scriptable and camera.CFrame == originalFrame)
assert(kit.player.CameraMaxZoomDistance == 25 and kit.player.CameraMinZoomDistance == 25)
camera.CameraType = kit.enum.CameraType.Custom
kit:frames(20); assert(kit.player.CameraMaxZoomDistance == 750)
kit:control():Invoke("unload")
assert(kit.player.CameraMaxZoomDistance == 25 and kit.player.CameraMinZoomDistance == 25)
assert(kit:connectionCount() == 0)
print("PASS camera: wheel zoom range, vehicle resets, cutscene suspension, latest-limit restoration and unchanged camera transform")

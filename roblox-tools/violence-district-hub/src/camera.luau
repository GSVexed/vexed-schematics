-- Extend the observed native input module; keep its movement, sensitivity,
-- occlusion and character camera rather than assigning camera transforms.
local Camera = {}
function Camera.mount(hub)
    local S,scope = hub.S,hub.scope:child()
    local self = {scope = scope,wheel = 0,ready = false}
    local function canZoom()
        local camera = S.Workspace.CurrentCamera
        if not hub.active or not hub:roundActive() or not hub.cfg.camera.zoom or not hub:isFocused() or not camera or camera.CameraType == Enum.CameraType.Scriptable then return false end
        if S.Input:GetFocusedTextBox() or (S.Gui and S.Gui.MenuIsOpen) then return false end
        if hub.cfg.camera.preserveAim and hub.player:GetAttribute("TofAimZoom") then return false end
        return not hub.ui.window.Visible or (hub.cursor and hub.cursor:cameraHold())
    end
    scope:connect(S.Input.InputChanged,function(input,processed)
        if input.UserInputType ~= Enum.UserInputType.MouseWheel or processed or not canZoom() then return end
        local z = input.Position.Z
        if type(z) == "number" and z == z and math.abs(z) < 100 then self.wheel = math.clamp(self.wheel-z,-12,12) end
    end)
    scope:connect(S.Input.WindowFocusReleased,function() self.wheel = 0 end)
    function self:mountModule()
        if not hub:roundActive() then return end
        local scripts = hub.player:FindFirstChild("PlayerScripts")
        local module = scripts and hub:module("PlayerModule.CameraModule.CameraInput",scripts)
        if not module or type(module.getZoomDelta) ~= "function" or type(module.getRotationActivated) ~= "function"
            or type(module.resetInputForFrameEnd) ~= "function" then return end
        if self.module == module then return end
        if self.patchScope then self.patchScope:destroy() end
        local own = scope:child() self.patchScope,self.module = own,module
        local zoom,rotation,reset,panning = module.getZoomDelta,module.getRotationActivated,module.resetInputForFrameEnd,module.getPanning
        own:patch(module,"getZoomDelta",function(...)
            local amount = zoom(...)
            -- The captured survivor branch deliberately returns zero. Supply only
            -- this frame's genuine wheel input when the setting permits it.
            if canZoom() and Rules.role(hub.player) == "survivors" and amount == 0 then return self.wheel end
            return amount
        end)
        own:patch(module,"getRotationActivated",function(...)
            if hub.cursor and hub.cursor:cameraHold() then return true end
            return rotation(...)
        end)
        if type(panning) == "function" then
            own:patch(module,"getPanning",function(...)
                if hub.cursor and hub.cursor:cameraHold() then return true end
                return panning(...)
            end)
        end
        own:patch(module,"resetInputForFrameEnd",function(...)
            self.wheel = 0
            return reset(...)
        end)
        self.ready = true
        hub:record("camera.native-input-attached",{zoom = true,rightMouse = true},true)
    end
    return self
end
return Camera

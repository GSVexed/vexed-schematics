-- Native camera callbacks may run in a different script/security context.
-- Their wrappers read plain cached values only; all hub/UI/engine inspection
-- happens in our isolated pre-camera step, never inside the native update.
local Camera = {}
function Camera.mount(hub)
    local S,scope = hub.S,hub.scope:child()
    local self={scope=scope,wheel=0,ready=false,state={hold=false,zoom=false},stableSince=nil,lastCamera=nil}
    local function calculate()
        local camera=S.Workspace.CurrentCamera
        local character=hub.player.Character
        local root=character and character:FindFirstChild("HumanoidRootPart")
        local custom=camera and camera.CameraType~=Enum.CameraType.Scriptable
        local subject=camera and camera.CameraSubject
        if not hub.active or not hub:roundActive() or not custom or not subject or not subject.Parent or not root then
            self.stableSince=nil self.wheel=0 self.state.hold,self.state.zoom=false,false return
        end
        if self.lastCamera~=camera or self.lastCharacter~=character then
            self.lastCamera,self.lastCharacter,self.stableSince=camera,character,nil
        end
        self.stableSince=self.stableSince or os.clock()
        local focused=hub:isFocused()
        local menu=S.Gui and S.Gui.MenuIsOpen
        local typing=S.Input:GetFocusedTextBox()~=nil
        local aiming=hub.cfg.camera.preserveAim and hub.player:GetAttribute("TofAimZoom")==true
        self.state.hold=not menu and focused and hub.cursor and hub.cursor:cameraHold()==true or false
        self.state.zoom=hub.cfg.camera.zoom==true and Rules.role(hub.player)=="survivors" and focused
            and not menu and not typing and not aiming and (not hub.ui.window.Visible or self.state.hold)
        if not self.state.zoom then self.wheel=0 end
    end
    function self:update()
        local ok,err=pcall(calculate)
        if not ok then
            self.state.hold,self.state.zoom=false,false self.stableSince=nil self.wheel=0
            hub:report("camera-state",err)
        end
    end
    function self:canApply()
        return self.stableSince~=nil and os.clock()-self.stableSince>=1
    end
    scope:connect(S.Input.InputChanged,function(input,processed)
        if input.UserInputType~=Enum.UserInputType.MouseWheel or processed then return end
        self:update()
        if not self.state.zoom then return end
        local z=input.Position.Z
        if type(z)=="number" and z==z and math.abs(z)<100 then self.wheel=math.clamp(self.wheel-z,-12,12) end
    end)
    scope:connect(S.Input.WindowFocusReleased,function()
        self.wheel=0 self.state.hold,self.state.zoom=false,false
    end)
    local renderName="VexedVD_CameraState"
    S.Run:BindToRenderStep(renderName,Enum.RenderPriority.Camera.Value-2,function() self:update() end)
    scope:add(function()
        self.state.hold,self.state.zoom=false,false self.wheel=0
        S.Run:UnbindFromRenderStep(renderName)
    end)
    function self:mountModule()
        if not scope.alive or not self:canApply() then return end
        local scripts=hub.player:FindFirstChild("PlayerScripts")
        local module=scripts and hub:module("PlayerModule.CameraModule.CameraInput",scripts)
        if not scope.alive then return end
        if not module or type(module.getZoomDelta)~="function" or type(module.getRotationActivated)~="function"
            or type(module.resetInputForFrameEnd)~="function" then return end
        if self.module==module then return end
        if self.patchScope then self.patchScope:destroy() end
        local own=scope:child() self.patchScope,self.module=own,module
        local zoom,rotation,reset,panning=module.getZoomDelta,module.getRotationActivated,module.resetInputForFrameEnd,module.getPanning
        own:patch(module,"getZoomDelta",function(...)
            local amount=zoom(...)
            if self.state.zoom and amount==0 then return self.wheel end
            return amount
        end)
        own:patch(module,"getRotationActivated",function(...)
            if self.state.hold then return true end
            return rotation(...)
        end)
        if type(panning)=="function" then
            own:patch(module,"getPanning",function(...)
                if self.state.hold then return true end
                return panning(...)
            end)
        end
        own:patch(module,"resetInputForFrameEnd",function(...)
            self.wheel=0 return reset(...)
        end)
        self.ready=true
        hub:record("camera.native-input-attached",{cachedState=true,zoom=true,rightMouse=true},true)
    end
    return self
end
return Camera

local Camera = {}

function Camera.new(ctx)
    local player = ctx.player
    local api = {status = "Zoom ready"}
    local original, last = {}, {}
    local keys = {"CameraMinZoomDistance", "CameraMaxZoomDistance", "CameraMode"}
    local active = false
    local function observe()
        for _, key in keys do
            local value = player[key]
            if last[key] == nil or value ~= last[key] then original[key] = value; last[key] = nil end
        end
    end
    local function write(key, value)
        if player[key] ~= value then player[key] = value end
        last[key] = value
    end
    function api:restore()
        if not active then return end
        observe()
        for _, key in {"CameraMaxZoomDistance", "CameraMinZoomDistance", "CameraMode"} do
            if last[key] ~= nil and player[key] == last[key] and original[key] ~= nil then player[key] = original[key] end
        end
        table.clear(last)
        active = false
    end
    function api:update()
        if not ctx.config.zoom then self:restore(); self.status = "Native zoom range"; return end
        observe()
        active = true
        local camera = ctx.services.Workspace.CurrentCamera
        if camera and camera.CameraType == Enum.CameraType.Scriptable then
            self:restore()
            self.status = "Custom camera active · zoom resumes in normal view"
            return
        end
        write("CameraMinZoomDistance", 0.5)
        write("CameraMaxZoomDistance", ctx.config.zoomDistance)
        write("CameraMode", Enum.CameraMode.Classic)
        self.status = string.format("Zoom unlocked · %.0f studs", ctx.config.zoomDistance)
    end
    ctx.scope:add(function() api:restore() end)
    return api
end

return Camera

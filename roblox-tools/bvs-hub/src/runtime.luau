if not game:IsLoaded() then game.Loaded:Wait() end
local services = {}
for _, name in {"Players", "RunService", "UserInputService", "Workspace", "HttpService"} do
    services[name] = game:GetService(name)
end
local player = services.Players.LocalPlayer
if not player then warn("[VEXED BVS] Local player unavailable."); return end
local guiParent = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui", 10)
if not guiParent then warn("[VEXED BVS] PlayerGui unavailable."); return end
local previous = guiParent:FindFirstChild("VexedBVSHub")
if previous then
    if previous:GetAttribute("Owner") ~= Core.OWNER then
        warn("[VEXED BVS] Another interface has the same name.")
        return
    end
    local control = previous:FindFirstChild("Control")
    if control and control:IsA("BindableFunction") then
        local ok, status = pcall(function() return control:Invoke("status") end)
        if ok and type(status) == "table" and status.owner == Core.OWNER and status.running then
            if status.version == Core.VERSION then control:Invoke("show"); return status end
            local unloaded, result = pcall(function() return control:Invoke("unload") end)
            if not unloaded or result ~= true then warn("[VEXED BVS] Existing hub could not unload."); return end
        end
    end
    if previous.Parent then previous:Destroy() end
end

local dbg = debug or {}
local capabilities = {
    getsenv = if type(getsenv) == "function" then getsenv else nil,
    getupvalues = if type(getupvalues) == "function" then getupvalues else dbg.getupvalues,
    readfile = if type(readfile) == "function" then readfile else nil,
    writefile = if type(writefile) == "function" then writefile else nil,
    makefolder = if type(makefolder) == "function" then makefolder else nil,
    clipboard = if type(setclipboard) == "function" then setclipboard else nil,
    requireModule = require,
}
local settingsFile = "VexedBVS/settings-v1.json"
local rawSettings
if capabilities.readfile then
    local ok, text = pcall(capabilities.readfile, settingsFile)
    if ok and type(text) == "string" and #text <= 32768 then
        local decoded, data = pcall(function() return services.HttpService:JSONDecode(text) end)
        if decoded then rawSettings = data end
    end
end
local scope = Scope.new()
local ctx = {scope = scope, services = services, player = player, guiParent = guiParent,
    capabilities = capabilities, config = Core.config(rawSettings), now = os.clock,
    persistenceStatus = if capabilities.writefile then "settings ready" else "session settings",
    faults = {}, errors = {}, lastErrors = {}, dirty = false, saveAt = math.huge, focused = true, noticeUntil = 0,
    started = os.clock(), updates = 0, physics = 0, running = true}
local gui = scope:own(Instance.new("ScreenGui"))
gui.Name, gui.ResetOnSpawn, gui.ZIndexBehavior, gui.DisplayOrder = "VexedBVSHub", false, Enum.ZIndexBehavior.Sibling, 90
gui:SetAttribute("Owner", Core.OWNER)
gui:SetAttribute("Version", Core.VERSION)
gui.Parent, ctx.gui = guiParent, gui
local control = Instance.new("BindableFunction")
control.Name, control.Parent = "Control", gui

local function save()
    if not ctx.dirty or not capabilities.writefile then return end
    if capabilities.makefolder then pcall(capabilities.makefolder, "VexedBVS") end
    local ok = pcall(function()
        local encoded = services.HttpService:JSONEncode(Core.config(ctx.config))
        capabilities.writefile(settingsFile, encoded)
        if capabilities.readfile and capabilities.readfile(settingsFile) ~= encoded then error("Settings readback failed") end
    end)
    ctx.persistenceStatus = if ok then "settings saved" else "settings could not save"
    -- A failed write is retried only after another user change.
    ctx.dirty, ctx.saveAt = false, math.huge
end

function ctx.inputBlocked()
    if not ctx.focused or services.UserInputService:GetFocusedTextBox() then return true end
    local ok, focused = pcall(function()
        return game:GetService("TextChatService").ChatInputBarConfiguration.IsFocused
    end)
    return ok and focused == true
end
function ctx.changed()
    ctx.dirty, ctx.saveAt = true, ctx.now() + 0.7
    if ctx.vehicle then ctx.vehicle:refresh() end
    if ctx.camera then ctx.camera:update() end
end
function ctx.report()
    local v = ctx.vehicle
    return services.HttpService:JSONEncode({schema = 1, version = Core.VERSION,
        place = game.PlaceId, placeVersion = game.PlaceVersion, seconds = math.floor(ctx.now() - ctx.started),
        profile = v and v.key, vehicle = v and v.name, driver = v and v:isDriver(),
        speed = v and math.floor(v.speed * 10) / 10, grounded = v and v.ground,
        peakMph = v and v.peak, nativeWheelCapMph = v and v.nativeSpeed, speedTargetMph = v and v.targetSpeed,
        wheelTargetsAdjusted = v and v.motorAdjusted,
        steering = v and v.steeringStatus, state = v and v.status,
        assistAcceleration = v and math.floor(v.applied * 10) / 10,
        recoveries = v and v.recoveries, rebinds = v and v.rebinds,
        handlingGuard = v and v.status == "Handling stabilising - assist paused",
        map = ctx.visuals and ctx.visuals.mapStatus, streamedTargets = ctx.visuals and ctx.visuals.count,
        policeOnTeam = ctx.visuals and ctx.visuals.policeTotal, policeContacts = ctx.visuals and ctx.visuals.policeContacts,
        wantedConfirmed = ctx.visuals and ctx.visuals.wantedTotal, wantedLocated = ctx.visuals and ctx.visuals.wantedContacts,
        wantedCue = ctx.visuals and ctx.visuals.wantedCue,
        colours = "Actual team colours", zoom = ctx.camera and ctx.camera.status,
        profileSettings = v and Core.profile(v:profile()), faults = ctx.faults, errors = ctx.errors, lastErrors = ctx.lastErrors,
        updates = ctx.updates, physicsSteps = ctx.physics, saving = ctx.persistenceStatus,
        serverAcceptance = "unmeasured"})
end
function ctx.unload()
    if not ctx.running then return true end
    ctx.running = false
    save()
    scope:close()
    return true
end
local function guarded(name, callback)
    if ctx.faults[name] then return end
    local ok, message = pcall(callback)
    if not ok then
        ctx.lastErrors[name] = string.sub(tostring(message), 1, 180)
        if name == "driving" and ctx.vehicle then pcall(function() ctx.vehicle:halt() end) end
        ctx.errors[name] = (ctx.errors[name] or 0) + 1
        if ctx.errors[name] >= 3 then
            ctx.faults[name] = true
            if name == "driving" then
                if ctx.vehicle then pcall(function() ctx.vehicle:clear() end) end
                ctx.notice, ctx.noticeUntil = "Driving assistance paused after an error", ctx.now() + 10
            elseif name == "radar" and ctx.visuals then
                pcall(function() ctx.visuals:halt() end)
            end
            warn("[VEXED BVS] " .. name .. " paused: " .. string.sub(tostring(message), 1, 180))
        end
    end
end

local started, failure = pcall(function()
    ctx.vehicle = Vehicle.new(ctx)
    ctx.visuals = Visuals.new(ctx)
    ctx.camera = Camera.new(ctx)
    ctx.camera:update()
    ctx.ui = UI.new(ctx)
    control.OnInvoke = function(command)
        if command == "status" then return {owner = Core.OWNER, version = Core.VERSION, running = ctx.running, schema = 1}
        elseif command == "show" then ctx.ui:setOpen(true); return true
        elseif command == "report" then return ctx.report()
        elseif command == "unload" then return ctx.unload() end
        return nil
    end
    scope:connect(services.UserInputService.InputBegan, function(event, processed)
        if event.KeyCode == Enum.KeyCode.RightShift and not processed and not services.UserInputService:GetFocusedTextBox() then
            ctx.ui:setOpen(not ctx.ui.open)
        end
    end)
    scope:connect(services.UserInputService.WindowFocusReleased, function()
        ctx.focused = false
        ctx.vehicle:halt()
    end)
    scope:connect(services.UserInputService.WindowFocused, function() ctx.focused = true end)
    scope:connect(player.Idled, function()
        if not ctx.config.antiIdle then return end
        pcall(function()
            local virtual = game:GetService("VirtualUser")
            virtual:CaptureController()
            virtual:ClickButton2(Vector2.new(0, 0))
        end)
    end)
    local updateAt, menuAt, renderAt = 0, 0, 0
    scope:connect(services.RunService.Heartbeat, function()
        local now = ctx.now()
        if now >= ctx.saveAt then save() end
        -- Wheel contact is sampled at its own ~8 Hz cadence, not tied to the slower UI update.
        guarded("driving", function() ctx.vehicle:sampleGround(now) end)
        if now < updateAt then return end
        updateAt, ctx.updates = now + 0.1, ctx.updates + 1
        guarded("driving", function() ctx.vehicle:discover(now) end)
        guarded("radar", function() ctx.visuals:update(now) end)
        if now >= menuAt then
            menuAt = now + 0.2
            guarded("camera", function() ctx.camera:update() end)
            guarded("menu", function() ctx.ui:update() end)
        end
    end)
    scope:connect(services.RunService.PreSimulation, function(dt)
        ctx.physics += 1
        if not Core.finite(dt) or dt <= 0 or dt > 0.1 or ctx.faults.driving then ctx.vehicle:halt(); return end
        guarded("driving", function() ctx.vehicle:step(dt, ctx.now()) end)
    end)
    scope:connect(services.RunService.RenderStepped, function()
        local now = ctx.now()
        if now < renderAt then return end
        renderAt = now + 1 / 30
        guarded("radar", function() ctx.visuals:render() end)
    end)
    scope:connect(player.CharacterRemoving, function() ctx.vehicle:clear() end)
    scope:connect(gui.Destroying, function() if ctx.running then ctx.unload() end end)
end)
if not started then
    ctx.unload()
    warn("[VEXED BVS] Startup stopped: " .. string.sub(tostring(failure), 1, 180))
    return
end
print("[VEXED BVS] " .. Core.VERSION .. " ready. Right Shift opens the menu. Choose Road or Pursuit in Drive.")
return {owner = Core.OWNER, version = Core.VERSION, running = true, schema = 1}


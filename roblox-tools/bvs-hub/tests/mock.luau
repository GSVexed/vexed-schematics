local function fixture()
    local kit = {clock = 0, warnings = {}, prints = {}, files = {}, writes = {}, encoded = {}, connections = {}, worldScans = 0}
    local function signal()
        local event = {handlers = {}}
        function event:Connect(fn)
            local c = {Connected = true, fn = fn}
            function c:Disconnect() self.Connected = false end
            table.insert(self.handlers, c); table.insert(kit.connections, c)
            return c
        end
        function event:Fire(...)
            for _, c in table.clone(self.handlers) do if c.Connected then c.fn(...) end end
        end
        return event
    end
    kit.signal = signal
    local V = {}
    local function vec(x, y, z) return setmetatable({X = x or 0, Y = y or 0, Z = z or 0}, V) end
    V.__index = function(v, k)
        if k == "Magnitude" then return math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2) end
        if k == "Unit" then return v / math.max(v.Magnitude, 1e-9) end
        if k == "Dot" then return function(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end end
    end
    V.__add = function(a, b) return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
    V.__sub = function(a, b) return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
    V.__unm = function(a) return vec(-a.X, -a.Y, -a.Z) end
    V.__mul = function(a, b)
        if type(a) == "number" then a, b = b, a end
        return if type(b) == "number" then vec(a.X * b, a.Y * b, a.Z * b) else vec(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
    end
    V.__div = function(a, b) return vec(a.X / b, a.Y / b, a.Z / b) end
    kit.vec = vec
    local CF = {}; CF.__index = CF
    local function cf(position, yaw)
        local a = yaw or 0
        return setmetatable({Position = position or vec(), LookVector = vec(-math.sin(a), 0, -math.cos(a)),
            UpVector = vec(0, 1, 0), RightVector = vec(math.cos(a), 0, -math.sin(a))}, CF)
    end
    function CF:VectorToObjectSpace(p) return vec(p:Dot(self.RightVector), p:Dot(self.UpVector), -p:Dot(self.LookVector)) end
    function CF:PointToObjectSpace(p) return self:VectorToObjectSpace(p - self.Position) end
    kit.cf = cf
    local function dim(a, b, c, d) return {X = {Scale = a or 0, Offset = b or 0}, Y = {Scale = c or 0, Offset = d or 0}} end
    local baseParts = {Part = true, MeshPart = true, VehicleSeat = true, Seat = true}
    local guiObjects = {Frame = true, ScrollingFrame = true, TextLabel = true, TextButton = true, ViewportFrame = true}
    local nullable = {Parent = true, Adornee = true, Character = true, Team = true, Occupant = true, SeatPart = true, CurrentCamera = true, Value = true}
    local eventNames = {Activated = true, InputBegan = true, InputEnded = true, InputChanged = true, WindowFocusReleased = true,
        WindowFocused = true, Idled = true, CharacterRemoving = true, CharacterAdded = true, PlayerAdded = true,
        PlayerRemoving = true, Heartbeat = true, PreSimulation = true, RenderStepped = true, DescendantAdded = true,
        DescendantRemoving = true, Destroying = true, Loaded = true}
    local methods = {}
    local object
    local enum
    object = function(class, name, parent, props)
        local o = {props = props or {}, children = {}, attributes = {}, signals = {}}
        o.props.ClassName, o.props.Name = class, name or class
        if class == "Team" then
            local palette = {['Police Officer']={0.15,0.35,0.8},Civilian={0.85,0.65,0.1},Paramedic={0.1,0.7,0.3}}
            local c = palette[name] or {0.5,0.5,0.5}
            o.props.TeamColor = {Color = {R=c[1],G=c[2],B=c[3],kind="Color3"}}
        elseif class == "Humanoid" then
            o.props.DisplayDistanceType = o.props.DisplayDistanceType or enum.HumanoidDisplayDistanceType.None
            o.props.NameOcclusion = o.props.NameOcclusion or enum.NameOcclusion.OccludeAll
            o.props.NameDisplayDistance = o.props.NameDisplayDistance or 100
        elseif class == "Player" then
            o.props.DisplayName = o.props.DisplayName or name
            o.props.CameraMinZoomDistance, o.props.CameraMaxZoomDistance = 0.5, 50
        elseif class == "BodyAngularVelocity" then
            o.props.AngularVelocity, o.props.MaxTorque = o.props.AngularVelocity or vec(0,0,103.4), o.props.MaxTorque or vec(100,100,100)
        end
        if baseParts[class] then
            o.props.Transparency, o.props.LocalTransparencyModifier = o.props.Transparency or 0, o.props.LocalTransparencyModifier or 0
            o.props.Size, o.props.Position = o.props.Size or vec(2, 2, 2), o.props.Position or vec()
            o.props.CFrame, o.props.AssemblyLinearVelocity = o.props.CFrame or cf(o.props.Position), o.props.AssemblyLinearVelocity or vec()
            o.props.AssemblyAngularVelocity = o.props.AssemblyAngularVelocity or vec()
            o.props.AssemblyMass, o.props.Anchored = o.props.AssemblyMass or 35, o.props.Anchored == true
            o.props.ThrottleFloat, o.props.SteerFloat = 0, 0
        end
        if class == "BillboardGui" then o.props.MaxDistance, o.props.AlwaysOnTop = o.props.MaxDistance or 100, o.props.AlwaysOnTop == true end
        if class == "TextLabel" or class == "TextButton" then o.props.TextTransparency = o.props.TextTransparency or 0 end
        if guiObjects[class] or class == "ScreenGui" or class == "BillboardGui" then
            o.props.Size, o.props.Position = o.props.Size or dim(1, 0, 1, 0), o.props.Position or dim()
            o.props.Visible, o.props.Enabled = o.props.Visible ~= false, o.props.Enabled ~= false
        end
        setmetatable(o, {__index = function(_, key)
            if methods[key] then return methods[key] end
            if o.props[key] ~= nil then return o.props[key] end
            if nullable[key] then return nil end
            if key == "AbsoluteSize" then
                local size, p = o.props.Size or dim(1, 0, 1, 0), o.props.Parent
                local parentSize = if p then p.AbsoluteSize else vec(1920, 1080)
                return vec(size.X.Offset + size.X.Scale * parentSize.X, size.Y.Offset + size.Y.Scale * parentSize.Y)
            end
            if key == "AbsolutePosition" then
                local p, position = o.props.Parent, o.props.Position or dim()
                local parentSize = if p then p.AbsoluteSize else vec(1920, 1080)
                local origin = if p then p.AbsolutePosition else vec()
                return origin + vec(position.X.Offset + position.X.Scale * parentSize.X, position.Y.Offset + position.Y.Scale * parentSize.Y)
            end
            if eventNames[key] then o.signals[key] = o.signals[key] or signal(); return o.signals[key] end
            for _, child in o.children do if child.Name == key then return child end end
            error(tostring(key) .. " is not a valid member of " .. class)
        end, __newindex = function(_, key, value)
            if key == "Parent" then
                local old = o.props.Parent
                if old then
                    local ancestor = old
                    while ancestor do
                        if ancestor.signals.DescendantRemoving then ancestor.signals.DescendantRemoving:Fire(o) end
                        ancestor = ancestor.Parent
                    end
                    local i = table.find(old.children, o); if i then table.remove(old.children, i) end
                end
                o.props.Parent = value
                if value then table.insert(value.children, o) end
                local ancestor = value
                while ancestor do
                    if ancestor.signals.DescendantAdded then ancestor.signals.DescendantAdded:Fire(o) end
                    ancestor = ancestor.Parent
                end
            elseif key == "Position" and baseParts[class] then o.props.Position, o.props.CFrame = value, cf(value)
            elseif key == "CFrame" then o.props.CFrame, o.props.Position = value, value.Position
            else o.props[key] = value end
        end})
        o.Parent = parent
        return o
    end
    kit.object = object
    function methods:IsA(class)
        return class == self.ClassName or class == "BasePart" and baseParts[self.ClassName] == true
            or class == "GuiObject" and guiObjects[self.ClassName] == true
            or class == "ValueBase" and string.sub(self.ClassName, -5) == "Value"
    end
    function methods:GetChildren() return table.clone(self.children) end
    function methods:GetDescendants()
        if self.ClassName == "Workspace" then kit.worldScans += 1 end
        local out = {}
        local function visit(node) for _, child in node.children do table.insert(out, child); visit(child) end end
        visit(self); return out
    end
    function methods:FindFirstChild(name, recursive)
        for _, child in self.children do if child.Name == name then return child end end
        if recursive then for _, child in self.children do local found = child:FindFirstChild(name, true); if found then return found end end end
        return nil
    end
    function methods:FindFirstChildOfClass(class)
        for _, child in self.children do if child:IsA(class) then return child end end
        return nil
    end
    function methods:WaitForChild(name) return self:FindFirstChild(name) end
    function methods:GetAttribute(name) return self.attributes[name] end
    function methods:SetAttribute(name, value) self.attributes[name] = value end
    function methods:Destroy()
        if self.props.destroyed then return end
        if self.signals.Destroying then self.signals.Destroying:Fire() end
        for _, child in self:GetChildren() do child:Destroy() end
        for _, event in pairs(self.signals) do for _, c in event.handlers do c:Disconnect() end end
        self.Parent = nil; self.props.destroyed = true
    end
    function methods:Invoke(...) return self.OnInvoke(...) end
    function methods:ApplyImpulse(impulse) kit.impulses = kit.impulses or {}; table.insert(kit.impulses, impulse) end
    function methods:FireServer() error("Unexpected server remote call") end
    enum = setmetatable({}, {__index = function(t, key)
        local category = setmetatable({}, {__index = function(c, name) local value = {Name = name}; rawset(c, name, value); return value end})
        rawset(t, key, category); return category
    end})
    kit.enum = enum
    local game = object("DataModel", "game", nil, {PlaceId = 136884392693398, GameId = 10780119387, PlaceVersion = 10})
    function game:IsLoaded() return true end
    local services = {}
    for _, name in {"Players", "RunService", "UserInputService", "Workspace", "HttpService", "TextChatService", "VirtualUser"} do services[name] = object(name, name, game) end
    function game:GetService(name) return assert(services[name], "Unexpected service " .. name) end
    local camera = object("Camera", "Camera", services.Workspace, {CFrame = cf(), CameraType = enum.CameraType.Custom, FieldOfView = 70, ViewportSize = vec(1920, 1080)})
    function camera:WorldToViewportPoint(position)
        local p = self.CFrame:PointToObjectSpace(position)
        return vec(960 + p.X, 540 - p.Y, -p.Z), p.Z < 0
    end
    services.Workspace.CurrentCamera = camera
    local player = object("Player", "Joel", services.Players)
    player.CameraMode = enum.CameraMode.Classic
    local gui = object("PlayerGui", "PlayerGui", player)
    object("PlayerScripts", "PlayerScripts", player)
    local character = object("Model", "Character", services.Workspace)
    local humanoid = object("Humanoid", "Humanoid", character, {Health = 100})
    local root = object("Part", "HumanoidRootPart", character)
    player.Character = character
    player.Team = object("Team", "Civilian")
    services.Players.LocalPlayer = player
    kit.players = {player}
    function services.Players:GetPlayers() return table.clone(kit.players) end
    function services.UserInputService:GetFocusedTextBox() return kit.textbox end
    object("ChatInputBarConfiguration", "ChatInputBarConfiguration", services.TextChatService, {IsFocused = false})
    function services.HttpService:JSONEncode(data)
        table.insert(kit.encoded, data); return "fixture-json-" .. tostring(#kit.encoded)
    end
    function services.HttpService:JSONDecode(text)
        local index = tonumber(string.match(text, "^fixture%-json%-(%d+)$"))
        return assert(index and kit.encoded[index], "Malformed fixture JSON")
    end
    function services.VirtualUser:CaptureController() end
    function services.VirtualUser:ClickButton2() kit.idleClicks = (kit.idleClicks or 0) + 1 end
    function services.Workspace:Raycast(origin, direction, params)
        if kit.raycast then return kit.raycast(origin, direction, params) end
        if kit.airborne then return nil end
        if direction.Y < 0 then return {Position = vec(origin.X, -1, origin.Z), Normal = vec(0, 1, 0)} end
        return nil
    end
    local env = setmetatable({game = game, workspace = services.Workspace, Enum = enum,
        Instance = {new = function(class) return object(class) end},
        Color3 = {fromRGB = function(r, g, b) return {R = r / 255, G = g / 255, B = b / 255,kind="Color3"} end},
        Vector3 = {new = vec, zero = vec()}, Vector2 = {new = vec, zero = vec()},
        UDim = {new = function(a, b) return {Scale = a, Offset = b, kind = "UDim"} end},
        UDim2 = {new = dim, fromOffset = function(x, y) return dim(0, x, 0, y) end, fromScale = function(x, y) return dim(x, 0, y, 0) end},
        RaycastParams = {new = function() return {} end}, os = {clock = function() return kit.clock end},
        readfile = function(path) return assert(kit.files[path], "Missing fixture file") end,
        writefile = function(path, bytes)
            if kit.failWrite then error("Unavailable disk") end
            table.insert(kit.writes, {path = path, bytes = bytes}); kit.files[path] = bytes
        end,
        makefolder = function() end, setclipboard = function(text) kit.clipboard = text end,
        require = function(module) return assert(module.props.module, "Module unavailable") end,
        getsenv = function(script) return assert(script.props.environment, "Script environment unavailable") end,
        getupvalues = function(fn) return assert(kit.upvalues and kit.upvalues[fn], "Upvalues unavailable") end,
        print = function(t) table.insert(kit.prints, t) end, warn = function(t) table.insert(kit.warnings, t) end,
        typeof = function(v) return if type(v) == "table" and v.kind then v.kind else type(v) end,
    }, {__index = getfenv()})
    kit.env, kit.game, kit.services, kit.player, kit.gui, kit.humanoid, kit.root = env, game, services, player, gui, humanoid, root
    function kit:load(source)
        local chunk = assert(loadstring(source)); setfenv(chunk, env); return chunk()
    end
    function kit:frame(dt)
        self.clock += dt
        if self.native then self.native.Steering() end
        services.RunService.PreSimulation:Fire(dt)
        services.RunService.Heartbeat:Fire(dt)
        services.RunService.RenderStepped:Fire(dt)
    end
    function kit:frames(n, dt) for _ = 1, n do self:frame(dt or 1 / 60) end end
    function kit:control() return assert(gui:FindFirstChild("VexedBVSHub")):FindFirstChild("Control") end
    function kit:report()
        self:control():Invoke("report"); return self.encoded[#self.encoded]
    end
    function kit:click(text)
        local rootGui = assert(gui:FindFirstChild("VexedBVSHub"))
        for _, node in rootGui:GetDescendants() do
            if node:IsA("TextButton") and node.Text == text then node.Activated:Fire(); return end
            if node:IsA("TextLabel") and node.Text == text then
                local b = node.Parent:FindFirstChildOfClass("TextButton")
                if b then b.Activated:Fire(); return end
            end
        end
        error("Missing button: " .. text)
    end
    function kit:connectionCount()
        local n = 0; for _, c in self.connections do if c.Connected then n += 1 end end; return n
    end
    function kit:vehicle(name)
        local car = object("Model", name or "JavelinVolt_Car", services.Workspace)
        object("ModuleScript", "A-Chassis Tune", car)
        local data = object("Folder", "VehicleData", car)
        object("StringValue", "Driver", data, {Value = player.Name})
        local seat = object("VehicleSeat", "DriveSeat", car, {Position = vec(0, 1, 0), Occupant = humanoid})
        local wheels = object("Folder", "Wheels", car)
        for i, wheel in {"FL", "FR", "RL", "RR"} do
            local part = object("Part", wheel, wheels, {Size=vec(4.12,2,2),Position = vec(if i % 2 == 0 then 3 else -3, 0, if i < 3 then -4 else 4)})
            object("BodyAngularVelocity", "#AV", part)
        end
        humanoid.SeatPart = seat
        local interface = object("ScreenGui", "A-Chassis Interface", gui)
        object("ObjectValue", "Car", interface, {Value = car})
        object("BoolValue", "IsOn", interface, {Value = true})
        object("BoolValue", "ControlsOpen", interface, {Value = false})
        local values = object("Folder", "Values", interface)
        for key, value in pairs({Gear = 1, Throttle = 1, Brake = 0, PBrake = false, SteerT = 0}) do
            object(if type(value) == "boolean" then "BoolValue" else "NumberValue", key, values, {Value = value})
        end
        local tune = {Config = "FWD", Horsepower = 300, PeakRPM = 6000, Redline = 7000, FinalDrive = 0.8,
            FDMult = 1.07, Ratios = {17.641, 0, 17.641}, SteerSpeed = 0.03, ReturnSpeed = 0.125,
            MinSteer = 0, SteerDecay = 330, SteerInner = 40, SteerOuter = 40}
        local native = {Engine = function() end}
        native.Steering = function() self.nativeCalls = (self.nativeCalls or 0) + 1; self.lastIncrement = tune.SteerSpeed end
        object("LocalScript", "Drive", interface, {environment = native})
        self.upvalues = self.upvalues or {}; self.upvalues[native.Steering] = {tune}
        self.car, self.seat, self.values, self.tune, self.native, self.interface = car, seat, values, tune, native, interface
        return car, seat
    end
    function kit:target(name, team, position, level)
        local p = object("Player", name, services.Players)
        p.Team = object("Team", team)
        local char = object("Model", name, services.Workspace)
        object("Humanoid", "Humanoid", char, {Health = 100})
        object("Part", "HumanoidRootPart", char, {Position = position or vec(10, 0, 0)})
        p.Character = char
        if level ~= nil then p:SetAttribute("WantedLevel", level) end
        table.insert(self.players, p); services.Players.PlayerAdded:Fire(p)
        return p
    end
    function kit:minimap()
        local screen = object("ScreenGui", "Minimap", gui)
        local border = object("Frame", "MinimapBorder", screen, {Size = dim(0, 350, 0, 250)})
        local cam = object("Camera", "MinimapCamera", services.Workspace, {CFrame = cf(vec(0, 0, 10)), FieldOfView = 70})
        local map = object("ViewportFrame", "Map", border, {CurrentCamera = cam})
        object("Frame", "Blip Container", border)
        local scripts = player:FindFirstChild("PlayerScripts")
        local plum = object("Folder", "PlumsMinimap", scripts)
        object("ModuleScript", "Settings", plum, {module = {Divide = 8.665234375, Technical = {}, Gui = {mapCornerRoundness = {Scale = 0.06, Offset = 0, kind = "UDim"}}}})
        self.map = map
        return map
    end
    return kit
end
return fixture


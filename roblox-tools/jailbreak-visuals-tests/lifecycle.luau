-- SOURCE is injected by run_tests.py. Test the lifecycle with a simulated Roblox API.
local function check(value, message) if not value then error(message, 2) end end
local function signal()
    local self = {listeners = {}}
    function self:Connect(callback)
        local conn = {Connected = true, callback = callback}
        function conn:Disconnect() self.Connected = false end
        table.insert(self.listeners, conn)
        return conn
    end
    function self:Fire(...)
        for _, conn in ipairs(table.clone(self.listeners)) do if conn.Connected then conn.callback(...) end end
    end
    return self
end
local methods = {}
local function event(self, key)
    if not self._events[key] then self._events[key] = signal() end
    return self._events[key]
end
local function new(class, name, parent, props)
    local value = {_props = {ClassName = class, Name = name or class, Enabled = true,
        Text = "", DisplayDistanceType = "Viewer", Health = 100}, _children = {}, _events = {}, _attrs = {}}
    setmetatable(value, {
        __index = function(self, key)
            if methods[key] then return methods[key] end
            if key == "ChildAdded" or key == "ChildRemoved" or key == "AncestryChanged"
                or key == "HealthChanged" or key == "CharacterAdded" or key == "CharacterRemoving"
                or key == "PlayerAdded" or key == "PlayerRemoving" or key == "MouseButton1Down" then return event(self, key) end
            return self._props[key]
        end,
        __newindex = function(self, key, item)
            local old = self._props[key]
            local requested = item
            if key == "CameraMaxZoomDistance" then
                self._props.zoomWriteCount = (self._props.zoomWriteCount or 0) + 1
                if self._props.nativeZoomCap then item = math.min(item, self._props.nativeZoomCap) end
            end
            if old == item then
                if requested ~= item and self._props.notifyClampedWrites then event(self, "property:" .. key):Fire() end
                return
            end
            self._props[key] = item
            if key == "Parent" then
                if old then
                    local index = table.find(old._children, self)
                    if index then table.remove(old._children, index) end
                    old.ChildRemoved:Fire(self)
                end
                if item then table.insert(item._children, self) item.ChildAdded:Fire(self) end
                self.AncestryChanged:Fire(self, item)
            end
            event(self, "property:" .. key):Fire()
            if key == "Health" then self.HealthChanged:Fire(item) end
        end,
    })
    if props then for k, v in pairs(props) do value[k] = v end end
    value.Parent = parent
    return value
end
function methods:GetChildren() return table.clone(self._children) end
function methods:FindFirstChild(name)
    for _, v in ipairs(self._children) do if v.Name == name then return v end end
end
function methods:FindFirstChildOfClass(class)
    for _, v in ipairs(self._children) do if v:IsA(class) then return v end end
end
function methods:IsA(class)
    return self.ClassName == class or (class == "BasePart" and self.ClassName == "Part")
        or (class == "ValueBase" and (self.ClassName == "NumberValue" or self.ClassName == "StringValue"))
        or (class == "GuiButton" and (self.ClassName == "TextButton" or self.ClassName == "ImageButton"))
end
function methods:IsDescendantOf(parent)
    local value = self.Parent
    while value do if value == parent then return true end value = value.Parent end
    return false
end
function methods:GetPropertyChangedSignal(key) return event(self, "property:" .. key) end
function methods:GetAttributeChangedSignal(key) return event(self, "attribute:" .. key) end
function methods:GetAttribute(key) return self._attrs[key] end
function methods:SetAttribute(key, value) self._attrs[key] = value event(self, "attribute:" .. key):Fire() end
function methods:Destroy()
    for _, child in ipairs(self:GetChildren()) do child:Destroy() end
    self.Parent = nil
    for _, e in pairs(self._events) do for _, conn in ipairs(e.listeners) do conn:Disconnect() end end
end

local function setup(options)
    options = options or {}
    local pending, workers = {}, {}
    local env = setmetatable({}, {__index = getfenv()})
    env.getgenv = function() return env end
    env.Color3 = {fromRGB = function(r, g, b) return {R = r / 255, G = g / 255, B = b / 255} end}
    env.Vector2 = {new = function(x, y) return {X = x, Y = y} end}
    env.Vector3 = {new = function(x, y, z) return {X = x, Y = y, Z = z} end}
    env.UDim2 = {new = function(...) return {...} end, fromOffset = function(x, y) return {x, y} end}
    env.Enum = {HumanoidDisplayDistanceType = {None = "None"}, HighlightDepthMode = {AlwaysOnTop = "AlwaysOnTop"},
        Font = {GothamMedium = "GothamMedium"}, TextTruncate = {AtEnd = "AtEnd"}}
    env.Instance = {new = function(class) return new(class) end}
    env.task = {
        defer = function(fn) table.insert(pending, fn) end,
        wait = function() coroutine.yield() end,
        spawn = function(fn) local co = coroutine.create(fn) table.insert(workers, co) check(coroutine.resume(co), "Worker failed") end,
    }
    env.print = function() end
    local gameObject = {GameId = options.wrongGame and 1 or 245662005, PlaceId = options.wrongGame and 1 or 606849621}
    function gameObject:IsLoaded() return true end
    local services = {}
    for _, name in ipairs({"Players", "ReplicatedStorage", "Workspace", "HttpService"}) do services[name] = new(name, name) end
    function gameObject:GetService(name) return services[name] end
    env.game = gameObject
    local fixture = {env = env, services = services, pending = pending, workers = workers}
    fixture.rows = {{UserId = 2, Bounty = 12500}, {UserId = 3, Bounty = 9999}}
    function services.HttpService:JSONDecode(value)
        if value == "invalid" then error("Malformed snapshot") end
        return fixture.rows
    end
    local police = new("Team", "Police", nil, {TeamColor = {Color = env.Color3.fromRGB(13, 105, 172)}})
    local criminalTeam = new("Team", "Criminal", nil, {TeamColor = {Color = env.Color3.fromRGB(196, 40, 28)}})
    local prisoner = new("Team", "Prisoner", nil, {TeamColor = {Color = env.Color3.fromRGB(218, 133, 65)}})
    local function player(id, name, team)
        return new("Player", name, services.Players, {UserId = id, DisplayName = name,
            Team = team, TeamColor = team.TeamColor, Neutral = false, CameraMaxZoomDistance = 60})
    end
    local lp = player(1, "Local", police)
    if options.nativeZoomCap then lp.nativeZoomCap, lp.notifyClampedWrites = options.nativeZoomCap, true end
    local pg = new("PlayerGui", "PlayerGui", lp)
    local others = {player(2, "Raven", criminalTeam), player(3, "Officer", police), player(4, "Prisoner", prisoner)}
    fixture.players = {lp, others[1], others[2], others[3]}
    function services.Players:GetPlayers() return table.clone(fixture.players) end
    services.Players.LocalPlayer = lp
    local function character(p, noHead)
        local c = new("Model", p.Name, services.Workspace)
        new("Humanoid", "Humanoid", c)
        new("Part", "HumanoidRootPart", c, {Size = {Y = 2}})
        if not noHead then new("Part", "Head", c, {Size = {Y = 1}}) end
        p.Character = c
        return c
    end
    for _, p in ipairs(fixture.players) do character(p) end
    local source = new("StringValue", "BountyData", services.ReplicatedStorage, {Value = "initial"})
    local vehicle = new("Folder", "Vehicle", services.ReplicatedStorage)
    local module = new("ModuleScript", "VehicleUtils", vehicle)
    local nitroGui = new("ScreenGui", "NitroShopGui", pg, {Enabled = false})
    local nitroContainer = new("Frame", "Container", nitroGui)
    local closeButton = new("TextButton", "Close", nitroContainer)
    local unrelatedGui = new("ScreenGui", "UnrelatedPurchaseWindow", pg, {Enabled = true})
    local kaliGui = new("ScreenGui", "Kali", pg)
    local kaliWindow = new("Frame", "Main", kaliGui, {Size = {550, 500}})
    fixture.packet, fixture.nativeRequests, fixture.hooks = {Nitro = false}, 0, 0
    local replacement
    local function native(show) fixture.nativeRequests = fixture.nativeRequests + 1 nitroGui.Enabled = show end
    closeButton.MouseButton1Down:Connect(function() native(false) end)
    local function target(...) if replacement then return replacement(...) else return native(...) end end
    local utils = {NitroShopVisible = target, GetLocalVehiclePacket = function() return fixture.packet end}
    env.require = function(value) check(value == module, "Unexpected module execution") return utils end
    env.hookfunction = function(fn, filtered)
        check(fn == target, "Unrelated hook")
        fixture.hooks = fixture.hooks + 1
        local previous = replacement or native
        replacement = filtered
        return previous
    end
    env.firesignal = function(event, ...) event:Fire(...) end
    if options.noSignal then env.firesignal = false end
    env.debug = table.clone(debug)
    env.debug.getupvalues = function(fn)
        if fn == target and fixture.legacyRecord then return {fixture.legacyRecord, native} end
        return {}
    end
    if options.legacy then
        local record = {owner = {running = true}, original = native}
        replacement = function(show) if record.owner and show then return end return native(show) end
        fixture.legacyRecord = record
        env.VEXED_JAILBREAK_NITRO_HOOKS = {[target] = record}
    end
    fixture.lp, fixture.pg, fixture.others, fixture.source = lp, pg, others, source
    fixture.criminalTeam, fixture.police, fixture.nitroGui = criminalTeam, police, nitroGui
    fixture.unrelatedGui, fixture.utils, fixture.character = unrelatedGui, utils, character
    fixture.kaliWindow = kaliWindow
    function fixture:drain()
        local n = 0
        while #pending > 0 do
            n = n + 1 check(n < 100, "Unbounded deferred callbacks")
            table.remove(pending, 1)()
        end
    end
    function fixture:execute()
        local program = assert(loadstring(SOURCE)) setfenv(program, env)
        local controller = program() self:drain() return controller
    end
    function fixture:tag(id)
        local tag
        for _, player in ipairs(self.players) do
            if player.UserId == id and player.Character then
                for _, part in ipairs(player.Character:GetChildren()) do
                    tag = part:FindFirstChild("VexedJailbreakName_" .. tostring(id))
                    if tag then break end
                end
            end
        end
        return tag, tag and tag:FindFirstChild("Name")
    end
    return fixture
end

local f = setup()
local c = f:execute()
local tag, label = f:tag(2)
check(not tag:IsDescendantOf(f.pg) and not label.Active and not label.Interactable, "World labels introduced PlayerGui input surfaces")
check(label.Text == "Raven  \194\183  $12,500", "Criminal bounty missing or incorrectly formatted")
check(select(2, f:tag(3)).Text == "Officer", "Police should not show a bounty")
check(not f:tag(1), "Local player was included")
check(f.hooks == 0 and not f.env.VEXED_JAILBREAK_NITRO_HOOKS, "Fresh start installed a game-function hook")
f.rows = {{UserId = 2, Bounty = 1234567}} f.source.Value = "second"
check(label.Text == "Raven  \194\183  $1,234,567", "Live bounty update failed")
f.source.Value = "invalid"
check(label.Text:find("1,234,567", 1, true), "Malformed snapshot erased the last valid bounty")
f.others[1].Team = f.police f:drain()
check(label.Text == "Raven", "Bounty remained after team switch")
check(label.TextColor3 == f.police.TeamColor.Color, "Label colour did not follow team")
f.others[1].Team = f.criminalTeam f:drain()
local old = f.others[1].Character
f.others[1].CharacterRemoving:Fire(old) old.Parent = nil
local replacement = f.character(f.others[1], true)
f.others[1].CharacterAdded:Fire(replacement) f:drain()
check(select(1, f:tag(2)).Adornee.Name == "HumanoidRootPart", "Partially streamed character failed")
local head = new("Part", "Head", replacement, {Size = {Y = 1}}) f:drain()
check(select(1, f:tag(2)).Adornee == head, "Late head did not replace the temporary anchor")
replacement.Parent = nil f:drain() check(not f:tag(2), "Streamed-out character kept a stale label")
replacement.Parent = f.services.Workspace f:drain() check(f:tag(2), "Streamed-in character did not recover")
local hp = replacement:FindFirstChildOfClass("Humanoid")
hp.Health = 0 f:drain() check(not f:tag(2), "Dead character kept its label")
hp.Health = 100 f:drain() check(f:tag(2), "Revived character did not recover")
f.lp.CameraMaxZoomDistance = 40 f:drain()
check(f.lp.CameraMaxZoomDistance > 10000, "Zoom reset was not repaired")
local requests = f.nativeRequests
f.packet.Nitro = true f.utils.NitroShopVisible(true, true)
f:drain()
check(not f.nitroGui.Enabled, "Automatic nitro popup was not suppressed")
check(f.hooks == 0 and f.kaliWindow.Size[2] == 500, "Nitro handling changed another hub or hooked a function")
requests = f.nativeRequests
f.packet.Nitro = false f.utils.NitroShopVisible(true, true)
check(f.nativeRequests == requests + 1 and f.nitroGui.Enabled, "Manual nitro shop stopped working")
f.utils.NitroShopVisible(false)
check(f.unrelatedGui.Enabled, "Unrelated purchase window was affected")
local again = f:execute()
check(not c.running and again.running and f.hooks == 0, "Reload installed hooks or left the old instance running")
local names = 0
for _, player in ipairs(f.players) do if f:tag(player.UserId) then names = names + 1 end end
check(names == 3, "Reload duplicated overhead labels")
for _, child in ipairs(f.pg:GetChildren()) do check(not child.Name:find("VexedJailbreakName_", 1, true), "Reload added PlayerGui labels") end
again.Destroy() f:drain()
check(f.lp.CameraMaxZoomDistance == 60 and not f:tag(2), "Unload did not restore zoom and remove visuals")
check(hp.DisplayDistanceType == "Viewer", "Unload did not restore native humanoid display")
f.packet.Nitro = true requests = f.nativeRequests f.utils.NitroShopVisible(true)
check(f.nativeRequests == requests + 1 and f.nitroGui.Enabled, "Unloaded filter still blocked a request")
local fallback = setup({noSignal = true}) fallback:execute()
fallback.packet.Nitro = true fallback.utils.NitroShopVisible(true) fallback:drain()
check(fallback.hooks == 0 and not fallback.nitroGui.Enabled and fallback.unrelatedGui.Enabled, "GUI fallback did not close only the nitro window")
local legacy = setup({legacy = true})
legacy:execute()
check(legacy.hooks == 1 and legacy.legacyRecord.owner == nil and not legacy.env.VEXED_JAILBREAK_NITRO_HOOKS, "Legacy hook was not restored")
legacy.packet.Nitro = false legacy.utils.NitroShopVisible(true)
check(legacy.nitroGui.Enabled, "Legacy restoration broke normal shop behaviour")
for _, height in ipairs({100, 500, 120, 520}) do
    f.kaliWindow.Size = {550, height}
    f:drain()
    check(f.kaliWindow.Size[2] == height, "Add-on interfered with another hub resizing")
end
check(setup({wrongGame = true}):execute() == nil, "Wrong game guard failed")
local clamped = setup({nativeZoomCap = 50000})
local bounded = clamped:execute()
check(clamped.lp.CameraMaxZoomDistance == 50000, "Native zoom clamp was not honoured")
local writes = clamped.lp.zoomWriteCount
for _ = 1, 3 do
    check(coroutine.resume(clamped.workers[1]), "Clamped zoom maintenance failed")
    clamped:drain()
end
check(clamped.lp.zoomWriteCount == writes, "Clamped zoom generated endless retries")
bounded.Destroy() clamped:drain()
check(clamped.lp.CameraMaxZoomDistance == 60, "Native zoom clamp prevented cleanup")
print("PASS: bounty updates and team changes; respawn, partial streaming and revival;")
print("      bounded zoom retries, hook-free nitro handling, legacy restoration, Kali resizing, reload and unload.")

local function check(value, message) if not value then error(message, 2) end end
local function near(a, b) return math.abs(a - b) < .00001 end
local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {} for k, v in pairs(value) do result[k] = copy(v) end return result
end
local function json(value)
    if type(value) == "nil" then return "null" end
    if type(value) == "boolean" then return tostring(value) end
    if type(value) == "number" then check(value == value and math.abs(value) < math.huge, "Nonfinite JSON") return tostring(value) end
    if type(value) == "string" then
        return '"' .. value:gsub('[%z\1-\31\\"]', function(c) return c == '"' and '\\"' or c == '\\' and '\\\\' or string.format('\\u%04x', string.byte(c)) end) .. '"'
    end
    local entries = {}
    for k, v in pairs(value) do entries[#entries + 1] = json(tostring(k)) .. ":" .. json(v) end
    table.sort(entries) return "{" .. table.concat(entries, ",") .. "}"
end
local Config = assert(loadstring(CONFIG))()
local Scope = assert(loadstring(SCOPE))()
local Rules = assert(loadstring(RULES))()
local Pallet = assert(loadstring(PALLET))()
local migrated = Config.sanitize({schema = 1, assist = {generator = false, healing = true, special = false},
    colours = {pallets = "78DDB8", windows = "123456"},style = {strength = .6,distance = 3000},modes = {hooks = 0}})
check(migrated.assist.skillCheck and migrated.assist.generator == nil and migrated.modes.hooks == 0,"Unified migration lost choices")
check(migrated.colours.pallets == "E9C95E" and migrated.colours.windows == "123456" and migrated.style.strength == .24,"Stock/custom migration failed")
check(migrated.style.distance == 800 and migrated.style.playerDistance == 3000,"Independent visual ranges did not migrate")
check(not Config.sanitize({schema=1,assist={generator=false,healing=false,special=false}}).assist.skillCheck,"All-OFF checks enabled on migration")
check(not Config.sanitize({schema=2,assist={skillCheck=false,generator=true}}).assist.skillCheck,"Unified OFF overridden")
check(Config.sanitize({schema=2,style={distance="bad"}}).style.playerDistance == 3000,"Malformed range infected fallback")
check(Config.sanitize({schema=2,style={distance=math.huge}}).style.playerDistance == 3000,"Nonfinite range infected fallback")
local planning = {available=true,height=0,maxHeight=3.5,x=0,z=0,hx=2,hz=2,vx=0,vz=0,delay=.18,confidence=1,reversed=false,
    insideFor=.1,history=.2,speed=0,attacking=false,facing=true,distance=4}
check(Pallet.decide(planning),"Stationary deep contact window rejected")
planning.x=2.6 planning.vx=-5 planning.speed=5 planning.reversed=true
check(not Pallet.decide(planning),"Reversal bait caused a speculative drop")
planning.reversed=false planning.confidence=.9
check(Pallet.decide(planning),"Steady incoming shared timing window rejected")
local edge = {available=true,height=0,maxHeight=3.5,x=1.9,z=0,hx=2,hz=2,vx=-2,vz=0,delay=.15,confidence=.92,reversed=false,
    insideFor=0,history=.2,speed=2,attacking=false,facing=true,distance=5}
check(Pallet.decide(edge),"Stable current overlap waited through an unnecessary edge dwell")
edge.reversed=true check(not Pallet.decide(edge),"Shallow reversal bypassed edge protection")
edge.reversed=false edge.confidence=.4 check(not Pallet.decide(edge),"Uncertain shallow edge bypassed protection")
-- Captured at t=543.958s, 70 ms before the recorded 40-HP hit.
local fatal={available=true,height=.775,maxHeight=3.5,x=-1.5706787,z=-2.0170898,hx=2.3200359,hz=3.2644856,
    vx=25.561096,vz=.951324,delay=.155104,confidence=.936695,history=.5,reversed=false,
    insideFor=.0372117,speed=25.5788,attacking=false,facing=true,distance=5.13876}
local preempt,why=Pallet.decide(fatal)
check(preempt and why=="close-fast-contact-preemptive","Captured fast close approach still waited until damage")
fatal.reversed=true check(not Pallet.decide(fatal),"Close preemption accepted a reversal")
fatal.reversed=false fatal.distance=9 check(not Pallet.decide(fatal),"Close preemption fired too far away")
fatal.distance=5.13876 fatal.confidence=.3 check(not Pallet.decide(fatal),"Close preemption ignored uncertainty")
fatal.confidence=.936695 fatal.relativeClosing=-8
check(not Pallet.decide(fatal),"Fast overlap preemption ignored a fleeing target")
fatal.relativeClosing=15
check(select(2,Pallet.decide(fatal))=="close-fast-contact-preemptive","Closing target lost fast-contact preemption")
planning.height=8 check(not Pallet.decide(planning),"Different floor triggered drop")
planning.height=0 planning.x=4 planning.vx=1 planning.attacking=true planning.hitTime=.06
local drop,reason = Pallet.decide(planning)
check(drop and reason == "defensive-imminent-attack","Imminent observed attack fallback missing")
planning.attacking=false check(not Pallet.decide(planning),"Unthreatening outside killer triggered drop")
-- Higher-latency approach replay: entry about 266 ms away, 287 ms drop delay.
local early={available=true,height=1,maxHeight=3.5,x=7,z=-2.1,hx=2.3200359,hz=3.2644856,vx=-17.62695,vz=2.76831,
    delay=.287,confidence=.868,history=.5,reversed=false,speed=17.843,insideFor=0,attacking=false,facing=true,distance=12}
check(Pallet.decide(early),"Latency-matched early contact window was still excluded by the old fixed horizon")
early.reversed=true check(not Pallet.decide(early),"Longer prediction horizon dropped on reversal bait")
early.reversed=false early.confidence=.5 check(not Pallet.decide(early),"Longer prediction accepted an uncertain trajectory")
local incoming={available=true,height=1,maxHeight=3.5,x=3.813,z=-1.162,hx=2.32,hz=3.264,vx=-27.546,vz=7.713,
    delay=.287,confidence=.934,history=.5,reversed=false,speed=28.605,insideFor=0,attacking=true,facing=true,distance=9.483,hitTime=.1394}
local defensive,why=Pallet.decide(incoming)
check(defensive and why=="defensive-imminent-attack","Observed fast swing waited until the killer crossed the old seven-stud threshold")
local settings = Config.sanitize({schema = 1, modes = {killer = 0, generators = 2}, assist = {gun = true, flashlight = false},
    camera = {fov = false, preserveAim = false, fovValue = math.huge}, style = {strength = 0 / 0}, colours = {killer = "#12abef"}})
check(settings.modes.killer == 0 and settings.assist.gun and not settings.assist.flashlight, "False/off settings lost")
check(not settings.camera.preserveAim and settings.camera.fovValue == 80 and settings.style.strength == .24, "Invalid values or false flags")
check(settings.colours.killer == "12ABEF", "Custom colour lost")
local snapshots, configFiles = {}, {}
local io = {encode = function(value) local text = json(value) snapshots[text] = copy(value) return text end,
    decode = function(text) return assert(snapshots[text], "Invalid JSON") end,
    read = function(path) return assert(configFiles[path], "missing") end,
    write = function(path, text) configFiles[path] = text end}
check(Config.save(io, settings), "Save failed")
configFiles[Config.file] = "corrupt"
local restored, source = Config.load(io)
check(source:find("backup", 1, true) and restored.modes.killer == 0 and restored.assist.gun, "Backup recovery failed")
check(Rules.percent(43.35) == "43%" and Rules.percent(100) == "100%", "Generator percentage multiplied incorrectly")
check(Rules.mode(2, 2) == 0 and Rules.mode(1, 2) == 2, "Two-button mode behaviour")
check(Rules.skill(109, nil, .016, 300) and not Rules.skill(-20, nil, .016, 300), "Skill window")
local outer, disposed = Scope.new(), 0
for _ = 1, 200 do local child = outer:child() child:add(function() disposed += 1 end) child:destroy() end
check(next(outer.children) == nil and disposed == 200, "Retired child scopes retained")
local target = {fn = function() return 1 end}
local original, mine, later = target.fn, function() return 2 end, function() return 3 end
outer:patch(target, "fn", mine) target.fn = later outer:destroy()
check(target.fn == later, "Cleanup overwrote a later owner")

local vectorMT = {}
local function vec(x, y, z, kind) return setmetatable({X = x or 0, Y = y or 0, Z = z or 0, _type = kind or "Vector3"}, vectorMT) end
vectorMT.__index = function(v, key)
    if key == "Magnitude" then return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z) end
    if key == "Unit" then local m = v.Magnitude return vec(v.X / m, v.Y / m, v.Z / m, v._type) end
    if key == "Lerp" then return function(a, b, t) return a + (b - a) * t end end
    if key == "Dot" then return function(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end end
end
vectorMT.__add = function(a, b) return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z, a._type) end
vectorMT.__sub = function(a, b) return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z, a._type) end
vectorMT.__mul = function(a, b) if type(a) == "number" then a, b = b, a end return vec(a.X * b, a.Y * b, a.Z * b, a._type) end
vectorMT.__div = function(a, b) return a * (1 / b) end
vectorMT.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
local cfMT = {}
local function cf(x, y, z) return setmetatable({Position = type(x) == "table" and x or vec(x, y, z), LookVector = vec(0, 0, -1), _type = "CFrame"}, cfMT) end
cfMT.__mul = function(a, b) return cf(a.Position + b.Position) end
cfMT.__sub = function(a, b) return cf(a.Position - b) end
cfMT.__index = {Inverse = function(a) return cf(a.Position * -1) end, ToEulerAnglesYXZ = function() return 0, 0, 0 end, PointToObjectSpace = function(a,b) return b-a.Position end, VectorToObjectSpace = function(_,b) return b end}
local function signal()
    local self = {handlers = {}}
    function self:Connect(fn)
        local c = {Connected = true, fn = fn}
        function c:Disconnect() self.Connected = false end
        self.handlers[#self.handlers + 1] = c return c
    end
    function self:Fire(...)
        for _, c in ipairs(table.clone(self.handlers)) do if c.Connected then c.fn(...) end end
    end
    return self
end
local function enumNamespace(name)
    return setmetatable({}, {__index = function(self, key)
        local value = {_type = "EnumItem", Name = key, Value = name == "RenderPriority" and 2000 or 0}
        rawset(self, key, value) return value
    end})
end
local enum = setmetatable({}, {__index = function(self, key) local value = enumNamespace(key) rawset(self, key, value) return value end})
local function udim2(xs, xo, ys, yo) return {X = {Scale = xs, Offset = xo}, Y = {Scale = ys, Offset = yo}} end
local guiClasses = {Frame = true, TextLabel = true, TextButton = true, TextBox = true, ScrollingFrame = true}
local methods = {}
local signalNames = {"AttributeChanged", "AncestryChanged", "Destroying", "DescendantAdded", "DescendantRemoving", "ChildAdded",
    "CharacterAdded", "CharacterRemoving", "OnTeleport", "OnClientEvent", "Activated", "InputBegan", "InputEnded", "InputChanged", "FocusLost",
    "WindowFocused", "WindowFocusReleased", "AnimationPlayed"}
local function fixture(options)
    options = options or {}
    local F = {time = 0, timers = {}, files = {}, jsonValues = {}, calls = {}, created = {}, keyEvents = {}, downKeys = {}, services = {}, objects = {}, focused = true}
    local env
    F.fireServerFunction=function(remote,...) F.calls[#F.calls+1]={remote=remote,args=table.pack(...)} return "forwarded" end
    F.fireServerDispatch=F.fireServerFunction
    local function create(class, name, parent, properties)
        local values = {ClassName = class, Name = name or class, Parent = nil, Visible = true, Enabled = true, Text = "", Size = udim2(0, 100, 0, 30), Position = udim2(0, 0, 0, 0),
            AnchorPoint = vec(0, 0, 0, "Vector2"), Scale = 1, Rotation = 0, Health = 100, WalkSpeed = 16, MoveDirection = vec(), AssemblyLinearVelocity = vec(), Transparency = 0, LocalTransparencyModifier = 0, CFrame = cf(), Transform = cf(), C0 = cf(), C1 = cf()}
        for k, v in pairs(properties or {}) do values[k] = v end
        if class == "RemoteEvent" then values.FireServer=F.fireServerFunction end
        local object = {values = values, children = {}, attributes = {}, tags = {}, signals = {}}
        for _, name in ipairs(signalNames) do values[name] = signal() end
        setmetatable(object, {__index = function(self, key)
            if key == "Source" then error("Source/decompilation is prohibited") end
            if F.denyHubUI and key=="Visible" and self.values.Name=="Window" then error("Protected hub UI cannot be read here") end
            if key == "AbsolutePosition" then
                local p = self.values.Parent
                local base = p and p.AbsolutePosition or vec(0, 0, 0, "Vector2")
                local size = p and p.AbsoluteSize or vec(1000, 800, 0, "Vector2")
                return base + vec(self.values.Position.X.Scale * size.X + self.values.Position.X.Offset, self.values.Position.Y.Scale * size.Y + self.values.Position.Y.Offset, 0, "Vector2")
            end
            if key == "AbsoluteSize" then
                if self.values.ClassName == "PlayerGui" or self.values.ClassName == "ScreenGui" then return F.camera and F.camera.ViewportSize or vec(1000, 800, 0, "Vector2") end
                local p = self.values.Parent
                local size = p and p.AbsoluteSize or vec(1000, 800, 0, "Vector2")
                return vec(self.values.Size.X.Scale * size.X + self.values.Size.X.Offset, self.values.Size.Y.Scale * size.Y + self.values.Size.Y.Offset, 0, "Vector2")
            end
            if key == "Position" and (self.values.ClassName == "Part" or self.values.ClassName == "MeshPart") then return self.values.CFrame.Position end
            if self.values[key] ~= nil then return self.values[key] end
            return methods[key]
        end, __newindex = function(self, key, value)
            local old = self.values[key]
            if key == "Parent" and old ~= value then
                if old then local i = table.find(old.children, self) if i then table.remove(old.children, i) end end
                self.values.Parent = value
                if value then value.children[#value.children + 1] = self end
                self.AncestryChanged:Fire(self, value)
                local n = value
                while n do n.DescendantAdded:Fire(self) n = n.Parent end
            else self.values[key] = value end
            if old ~= value and self.signals[key] then self.signals[key]:Fire() end
        end})
        F.created[#F.created + 1] = object
        if parent then object.Parent = parent end
        return object
    end
    F.create = create
    F.game = create("DataModel", "game", nil, {GameId = options.wrongGame and 1 or 6739698191})
    function F.game:IsLoaded() return true end
    function F.game:GetService(name) return assert(F.services[name], name) end
    for _, name in ipairs({"Players", "ReplicatedStorage", "Workspace", "RunService", "CollectionService", "UserInputService", "HttpService", "ContextActionService", "VirtualInputManager", "GuiService", "CoreGui"}) do
        F.services[name] = create(name, name, F.game)
    end
    local S = F.services
    local guidIndex = 0
    function S.HttpService:GenerateGUID() guidIndex += 1 return string.format("%012x",guidIndex) end
    function S.Players:GetNetworkPing() return .03 end
    F.originalMouseEnabled = options.freeCursor == true
    F.originalMouseBehavior = options.freeCursor and enum.MouseBehavior.Default or enum.MouseBehavior.LockCenter
    S.UserInputService.MouseIconEnabled, S.UserInputService.MouseBehavior = F.originalMouseEnabled, F.originalMouseBehavior
    S.RunService.Heartbeat = signal() S.RunService.render = {} S.RunService.renderOrder = {}
    function S.RunService:BindToRenderStep(name, priority, fn) self.render[name] = fn self.renderOrder[name]=priority end
    function S.RunService:UnbindFromRenderStep(name) self.render[name] = nil self.renderOrder[name]=nil end
    S.Players.PlayerAdded, S.Players.PlayerRemoving = signal(), signal()
    function S.Players:GetPlayers() return F.players end
    function S.Players:GetPlayerFromCharacter(character) for _, p in ipairs(F.players or {}) do if p.Character == character then return p end end end
    F.player = create("Player", "ActualLocal", S.Players, {CameraMaxZoomDistance = 6, CameraMinZoomDistance = 6, Team = {Name = "Survivors"}, DisplayName = "OtherDisplayName"})
    F.killer = create("Player", "ActualKiller", S.Players, {Team = {Name = "Killer"}, DisplayName = "NotTheUsername"})
    F.friend = create("Player", "ActualFriend", S.Players, {Team = {Name = "Survivors"}})
    F.players = {F.player, F.killer, F.friend} S.Players.LocalPlayer = F.player
    F.player.attributes.RankedRole, F.killer.attributes.RankedRole = "Survivor", "Killer"
    F.pg = create("PlayerGui", "PlayerGui", F.player)
    local function character(player, z)
        local model = create("Model", player.Name, S.Workspace)
        create("Humanoid", "Humanoid", model, {Health = 100, MaxHealth = 100})
        local root = create("Part", "HumanoidRootPart", model, {CFrame = cf(0, 0, z), Size = vec(2, 2, 1)})
        local torso = create("Part", "Torso", model, {CFrame = cf(0, 1, z), Size = vec(2, 2, 1)})
        create("Part", "Head", model, {CFrame = cf(0, 3, z), Size = vec(2, 1, 1)})
        create("Motor6D", "RootJoint", root)
        local arm = create("Motor6D", "Right Shoulder", torso)
        arm.attributes.PortraitNeutralC0 = cf()
        model.PrimaryPart = root
        player.Character = model
        return model
    end
    F.character = character(F.player, 0) F.enemy = character(F.killer, -30) F.ally = character(F.friend, -15)
    F.context = create("LocalScript", "CheckInterractable", F.character)
    if not options.lobby then F.character:SetAttribute("RoundScriptsActive",true) end
    F.character.attributes.speedboost = 1.2
    F.camera = create("Camera", "Camera", S.Workspace, {CFrame = cf(0, 5, 8), FieldOfView = 70,
        CameraSubject = F.character:FindFirstChildOfClass("Humanoid"), Focus = cf(), CameraType = enum.CameraType.Custom, ViewportSize = vec(1000, 800, 0, "Vector2")})
    function F.camera:WorldToViewportPoint(position) return vec(500 + position.X * 10, 400 - position.Y, 40), true end
    S.Workspace.CurrentCamera = F.camera
    function S.Workspace:Raycast(origin, direction, params)
        F.lastRayFilter = params and params.FilterDescendantsInstances
        if F.blockNativeDirection and F.nativeAimJustUsed then return {Instance = F.finalWall} end
        if F.wall then
            if F.headOnlyClear and direction.Y > 1 then return nil end
            return {Instance = F.wall}
        end
        return nil
    end
    local tags = S.CollectionService
    tags.added, tags.removed, tags.lists = {}, {}, {}
    function tags:GetTagged(name) return self.lists[name] or {} end
    function tags:GetInstanceAddedSignal(name) self.added[name] = self.added[name] or signal() return self.added[name] end
    function tags:GetInstanceRemovedSignal(name) self.removed[name] = self.removed[name] or signal() return self.removed[name] end
    function F:tag(object, tag)
        object.tags[tag] = true
        tags.lists[tag] = tags.lists[tag] or {} table.insert(tags.lists[tag], object)
        tags:GetInstanceAddedSignal(tag):Fire(object)
    end
    F.generator = create("Model", "Generator", S.Workspace)
    create("Part", "Main", F.generator, {CFrame = cf(10, 0, -20), Size = vec(4, 5, 4)})
    F.generator.attributes.RepairProgress = 43.35 F:tag(F.generator, "Generator")
    local genPoint = create("Part", "GeneratorPoint1", F.generator, {Size = vec(1, 1, 1)}) F:tag(genPoint, "GeneratorPoint")
    F.gui = create("ScreenGui", "SkillCheckPromptGui", F.pg)
    F.check = create("Frame", "Check", F.gui, {Visible = false})
    F.line = create("Frame", "Line", F.check, {Rotation = 241}) F.goal = create("Frame", "Goal", F.check, {Rotation = 132})
    local remotes = create("Folder", "Remotes", S.ReplicatedStorage)
    local function remote(names)
        local parent = remotes
        local segments = string.split(names, ".")
        for i, name in ipairs(segments) do
            local child = parent:FindFirstChild(name) or create(i == #segments and "RemoteEvent" or "Folder", name, parent)
            parent = child
        end
        return parent
    end
    F.gunRemote = remote("Items.Twist of Fate.Fire")
    F.bulletRemote = remote("Items.Twist of Fate.VisualizeBullet")
    F.flashRemote = remote("Items.Flashlight.Activate") F.lookRemote = remote("Game.UpdateCharacterLook")
    F.fallRemote = remote("Mechanics.Fall") F.genRemote = remote("Generator.SkillCheckEvent") F.healRemote = remote("Healing.SkillCheckEvent")
    F.scourgeRemote = remote("KillerPerks.kingscourge.KingScourgeStart") F.scourgeEnd = remote("KillerPerks.kingscourge.KingScourgeEnd")
    F.dropRemote = remote("Pallet.PalletDropEvent") F.dropAck = remote("Pallet.PalletDropAnim")
    F.gun = create("Model", "Gun", F.character) F.gun.attributes.shots = 0
    F.flash = create("Part", "Flashlight", F.character, {CFrame = cf(.5, 1, -2), Size = vec(1, 1, 1)}) F.flash.attributes.remaining = 100
    F.native = {
        animations = {_getSpeedBoost = function(controller) return controller.character:GetAttribute("speedboost") or 1 end,
            _onVaultAnimation = function(_, _, sprinting, request) return sprinting, request end},
        vault = {evaluate = function(_, snapshot) return false, snapshot.blocked and "locked" or "distance", 0 end},
        fov = {IsOverrideActive = function() return F.nativeOverride == true end, IsTweening = function() return F.nativeTween == true end},
        facing = {request = function(_, direction) F.facingDirection = direction end},
        effects = {aimDirection = function(_, cameraFrame) F.nativeAimUsed = true F.nativeAimJustUsed = true F.nativeAimCalls = (F.nativeAimCalls or 0) + 1 F.lastNativeAimFrame=cameraFrame return vec(.02, .04, -1).Unit end},
    }
    F.native.proximity = {new = function(ctx)
        local proximity = {state = {},ctx = ctx}
        function proximity:findBestPalletDropPoint(radius, preferred)
            local best,dist = nil,radius or 5
            for _,point in ipairs(F.palletPoints or {}) do
                if point.Parent and point.Parent.Parent:GetAttribute("PalletState") == "Upright" then
                    local d = (point.Position-ctx.humanoidRootPart.Position).Magnitude
                    if d <= dist then best,dist = point,d end
                end
            end
            return best
        end
        return proximity
    end}
    F.native.palletActions = {startPalletDrop = function(ctx,point)
        if ctx.script:GetAttribute("isDroppingPallet") then return end
        point = ctx.proximity:findBestPalletDropPoint(nil,point)
        if not point then return end
        local id = S.HttpService:GenerateGUID(false)
        ctx.script:SetAttribute("isDroppingPallet",true) ctx.script:SetAttribute("PalletDropRequestId",id)
        F:fire(F.dropRemote,point,ctx.humanoidRootPart.Position,ctx.humanoid.MoveDirection,id,ctx.character)
        F.dropRequests = (F.dropRequests or 0)+1 F.dropPoint = point
    end}
    local modules = create("Folder", "Modules", S.ReplicatedStorage)
    local function module(names, exports)
        local parent = modules local segments = string.split(names, ".")
        for i, name in ipairs(segments) do
            parent = parent:FindFirstChild(name) or create(i == #segments and "ModuleScript" or "Folder", name, parent)
        end
        parent.exports = exports
    end
    F.native.cameraInput = {
        getZoomDelta = function() return F.player.Team and F.player.Team.Name == "Survivors" and 0 or (F.nativeWheel or 0) end,
        getRotationActivated = function() return F.nativeRotation == true end,
        getPanning = function() return F.nativePanning == true end,
        resetInputForFrameEnd = function() F.nativeWheel = 0 end,
    }
    local playerScripts=create("PlayerScripts","PlayerScripts",F.player)
    local pm=create("ModuleScript","PlayerModule",playerScripts)
    local cm=create("ModuleScript","CameraModule",pm)
    local ci=create("ModuleScript","CameraInput",cm) ci.exports=F.native.cameraInput
    if not options.lateModules then
        module("Survivors.SurvivorAnimationsController", F.native.animations)
        module("Survivors.SurvivorVault", F.native.vault)
        module("FOVController", F.native.fov)
        module("Survivors.SurvivorFacing", F.native.facing)
        module("Items.TwistOfFate.TwistoffateEffects", F.native.effects)
        module("Survivors.SurvivorProximity", F.native.proximity)
        module("Survivors.SurvivorActions", F.native.palletActions)
        module("Survivors.SurvivorConfig", {TRAVERSAL_DETECTION_RADIUS=5,PALLET_DROP_START_RADIUS=2,PALLET_DROP_LEAD=.15,PALLET_STUN_ARM=.1})
    end
    F.module = module
    function S.HttpService:JSONEncode(value) local text = json(value) F.jsonValues[text] = copy(value) return text end
    function S.HttpService:JSONDecode(text) return assert(F.jsonValues[text], "Invalid JSON") end
    function S.UserInputService:GetFocusedTextBox() return F.focus end
    function S.UserInputService:IsKeyDown(key) return F.downKeys[key.Name] == true end
    function S.UserInputService:IsMouseButtonPressed(key) return F.downKeys[key.Name] == true end
    function S.VirtualInputManager:SendKeyEvent(pressed, key)
        F.keyEvents[#F.keyEvents + 1] = {pressed = pressed, key = key.Name}
        F.downKeys[key.Name] = pressed
        if pressed and F.check.Visible and key.Name == (F.player:GetAttribute("kb_skillcheck") or "Space") then
            local offset = F.line.Rotation - F.goal.Rotation
            check(offset >= 102 and offset <= 116, "Native input missed the best-result interval")
            F.perfect = (F.perfect or 0) + 1
            if F.specialRemaining and F.specialRemaining > 1 then
                F.specialRemaining -= 1 F.goal.Rotation += 150 F.line.Rotation = F.goal.Rotation - 10
            else F.check.Visible = false end
        end
    end
    S.ContextActionService.actions = {}
    function S.ContextActionService:UnbindAction(name) self.actions[name] = nil end
    function S.ContextActionService:BindActionAtPriority(name, fn, _, priority, key) self.actions[name] = {fn = fn, priority = priority, key = key} end
    env = setmetatable({}, {__index = getfenv()})
    env.game, env.getgenv, env.getfenv = F.game, function() return env end, function() return env end
    env.loadstring = function(source)
        local chunk,err = loadstring(source) if chunk then setfenv(chunk,env) end return chunk,err
    end
    function F.game:HttpGet() F.httpCount = (F.httpCount or 0)+1 return SOURCE end
    env.queue_on_teleport = function(source) F.queued = source F.queueCount = (F.queueCount or 0)+1 end
    env.Enum = enum
    env.Vector3 = {new = function(x, y, z) return vec(x, y, z) end}
    env.Vector2 = {new = function(x, y) return vec(x, y, 0, "Vector2") end}
    env.CFrame = {new = cf, Angles = function() return cf() end, lookAt = function(p, target) local value = cf(p) value.LookVector = (target - p).Unit return value end}
    env.UDim = {new = function(scale, offset) return {Scale = scale, Offset = offset} end}
    env.UDim2 = {new = udim2, fromOffset = function(x, y) return udim2(0, x, 0, y) end, fromScale = function(x, y) return udim2(x, 0, y, 0) end}
    env.Color3 = {fromRGB = function(r, g, b) return {R = r / 255, G = g / 255, B = b / 255} end,
        fromHex = function(v) return {R = tonumber(v:sub(1, 2), 16) / 255, G = tonumber(v:sub(3, 4), 16) / 255, B = tonumber(v:sub(5, 6), 16) / 255} end}
    env.RaycastParams = {new = function() return {} end}
    env.Instance = {new = function(class) return create(class) end}
    env.typeof = function(value) return type(value) == "table" and (value.ClassName and "Instance" or value._type) or typeof(value) end
    env.require = function(m) return assert(m.exports, "Missing module export") end
    env.readfile = function(p) return assert(F.files[p], "missing") end
    env.writefile = function(p,text)
        check(not F.failWrite,"Simulated write failure")
        local hook=F.onWrite F.onWrite=nil if hook then hook(p,text) end
        F.files[p]=text
    end
    if not options.noFocusProbe then env.isrbxactive = function() return F.focused end end
    env.os = {clock = function() return F.time end,date = function() return "20261202_120000" end}
    env.task = {spawn = function(fn) local co = coroutine.create(fn) local ok, err = coroutine.resume(co) check(ok, err) end,
        delay = function(dt, fn) F.timers[#F.timers + 1] = {at = F.time + dt, fn = fn} end, wait = function() end}
    env.print, env.warn = function() end, function() end
    env.decompile, env.getgc = function() error("In-game introspection is forbidden") end, function() error("Heap scans are forbidden") end
    F.meta = {__namecall = function(remote,...)
        if F.method and F.method~="FireServer" then return F.method,remote,... end
        return (options.colonBypassesTyped and F.fireServerFunction or F.fireServerDispatch)(remote,...)
    end}
    env.hookmetamethod = function(_, _, fn) local old = F.meta.__namecall F.meta.__namecall = fn return old end
    env.hookfunction=function(target,wrapper)
        check(target == F.fireServerFunction,"Hooked an unrelated function")
        local original=F.fireServerDispatch F.fireServerDispatch=wrapper return original
    end
    if options.noHook then env.hookmetamethod=false env.hookfunction=false end
    env.getnamecallmethod, env.newcclosure, env.getrawmetatable = function() return F.method or "FireServer" end, function(fn) return fn end, function() return F.meta end
    F.env = env
    function F:load()
        local chunk = assert(loadstring(SOURCE)) setfenv(chunk, env)
        return chunk()
    end
    function F:step(dt)
        self.time += dt or .25
        local remaining = {}
        for _, timer in ipairs(self.timers) do if timer.at <= self.time then timer.fn() else remaining[#remaining + 1] = timer end end
        self.timers = remaining
        S.RunService.Heartbeat:Fire(dt or .25)
        local ordered={} for name in pairs(S.RunService.render) do ordered[#ordered+1]=name end
        table.sort(ordered,function(a,b) return S.RunService.renderOrder[a]<S.RunService.renderOrder[b] end)
        for _,name in ipairs(ordered) do S.RunService.render[name](dt or .25) end
    end
    function F:fire(remote, ...) return self.meta.__namecall(remote, ...) end
    function F:button(text)
        for _, object in ipairs(self.created) do if object.Parent and object:IsA("TextButton") and object.Text == text then return object end end
        error("Missing button " .. text)
    end
    function F:object(name)
        for _, object in ipairs(self.created) do if object.Parent and object.Name == name then return object end end
        error("Missing object " .. name)
    end
    function F:assertClean()
        check(next(S.RunService.render) == nil and next(S.ContextActionService.actions) == nil, "Render/key listeners survived unload")
        check(not S.Workspace:FindFirstChild("VexedVD_Visuals") and not self.pg:FindFirstChild("VexedVD_Hub") and not S.CoreGui:FindFirstChild("VexedVD_Hub"), "UI survived unload")
        check(S.UserInputService.MouseIconEnabled == self.originalMouseEnabled and S.UserInputService.MouseBehavior == self.originalMouseBehavior,
            "Menu cursor state survived unload")
    end
    return F
end
function methods:GetFullName() return self.Parent and self.Parent:GetFullName().."."..self.Name or self.Name end
function methods:GetNetworkPing() return .03 end
function methods:IsA(class)
    return self.ClassName == class or class == "Instance" or class == "BasePart" and (self.ClassName == "Part" or self.ClassName == "MeshPart")
        or class == "GuiButton" and (self.ClassName == "TextButton" or self.ClassName == "ImageButton") or class == "GuiObject" and guiClasses[self.ClassName] or class == "LayerCollector" and self.ClassName == "ScreenGui"
end
function methods:GetChildren() return table.clone(self.children) end
function methods:GetDescendants()
    local result = {} local function visit(o) for _, child in ipairs(o.children) do result[#result + 1] = child visit(child) end end visit(self) return result
end
function methods:FindFirstChild(name, recursive)
    for _, child in ipairs(self.children) do if child.Name == name then return child end end
    if recursive then for _, child in ipairs(self.children) do local result = child:FindFirstChild(name, true) if result then return result end end end
end
function methods:FindFirstChildOfClass(class) for _, child in ipairs(self.children) do if child:IsA(class) then return child end end end
function methods:FindFirstChildWhichIsA(class, recursive)
    local found = self:FindFirstChildOfClass(class) if found then return found end
    if recursive then for _, child in ipairs(self.children) do local result = child:FindFirstChildWhichIsA(class, true) if result then return result end end end
end
function methods:WaitForChild(name) return assert(self:FindFirstChild(name), "WaitForChild missing " .. name) end
function methods:IsDescendantOf(root) local p = self.Parent while p do if p == root then return true end p = p.Parent end return false end
function methods:GetAttribute(name) return self.attributes[name] end
function methods:SetAttribute(name, value) self.attributes[name] = value self.AttributeChanged:Fire(name) end
function methods:HasTag(name) return self.tags[name] == true end
function methods:GetPropertyChangedSignal(name) self.signals[name] = self.signals[name] or signal() return self.signals[name] end
function methods:IsFocused() return false end
function methods:GetBoundingBox()
    local p = self.PrimaryPart or self:FindFirstChildWhichIsA("BasePart", true)
    return p and p.CFrame or cf(), vec(4, 6, 4)
end
function methods:Destroy()
    self.Destroying:Fire()
    for _, child in ipairs(table.clone(self.children)) do child:Destroy() end
    self.Parent = nil
    for _, value in pairs(self.values) do if type(value) == "table" and value.handlers then for _, c in ipairs(value.handlers) do c.Connected = false end end end
end

local F = fixture()
local hub = F:load()
check(hub and hub.active, "Hub startup failed")
F:step(.25)
check(F:object("VersionLabel").Text == "VERSION  " .. hub.version .. "  |  BUILD  " .. hub.build,
    "Visible header version/build does not match the running hub")
check(next(hub.errors) == nil, "Runtime reported an error during startup")
local input = F.services.UserInputService
check(input.MouseIconEnabled and input.MouseBehavior == enum.MouseBehavior.Default and not F:object("HideMenu").Modal, "Open menu did not show and release the cursor")
input.MouseIconEnabled, input.MouseBehavior = false, enum.MouseBehavior.LockCenter F:step(.016)
check(input.MouseIconEnabled and input.MouseBehavior == enum.MouseBehavior.Default, "Game cursor lock overrode the open menu")
local function menuKey()
    F.services.ContextActionService.actions.VexedVD_MenuKey.fn("VexedVD_MenuKey", enum.UserInputState.Begin)
end
menuKey()
check(not hub.ui.window.Visible and not input.MouseIconEnabled and input.MouseBehavior == enum.MouseBehavior.LockCenter and not F:object("HideMenu").Modal,
    "Right Shift did not hide the cursor and restore game mouse lock")
menuKey()
check(hub.ui.window.Visible and input.MouseIconEnabled and input.MouseBehavior == enum.MouseBehavior.Default, "Right Shift did not restore a usable menu cursor")
F:object("HideMenu").Activated:Fire()
check(not input.MouseIconEnabled and input.MouseBehavior == enum.MouseBehavior.LockCenter, "HIDE button did not restore the game cursor")
menuKey()
check(hub.assist.capabilities.network and hub.assist.capabilities.fastVault and hub.assist.capabilities.haste, "Native support not attached")
local entries = hub.visuals.entries
check(entries[F.character] == nil and entries[F.enemy] and entries[F.ally], "Player filtering")
check(entries[F.enemy].highlight.FillTransparency == 1 and entries[F.enemy].highlight.OutlineTransparency < 1, "Players are not outline-only")
check(entries[F.enemy].highlight.DepthMode == enum.HighlightDepthMode.AlwaysOnTop, "Outline is not through-wall")
check(entries[F.enemy].label.Text == "ActualKiller", "Used a display name")
F.killer.Team = {Name = "Spectators"} F:step(.25)
check(entries[F.enemy] == nil and Rules.role(F.killer) == nil, "Stale RankedRole kept a spectator highlighted")
F.killer.Team = {Name = "Survivors"} F:step(.25)
check(entries[F.enemy].category == "survivors", "Stale RankedRole overrode the current team")
F.killer.Team = {Name = "Killer"} F:step(.25)
check(entries[F.generator].label.Text == "43%" and entries[F.generator].billboard.StudsOffsetWorldSpace.Y > 0, "Generator tag placement or percent")
local n = 0 for object in pairs(entries) do if object == F.generator then n += 1 end end check(n == 1, "Duplicate generator target")
F.generator:SetAttribute("Completed", true) F:step(.016)
check(not entries[F.generator].highlight and not entries[F.generator].billboard and not entries[F.generator].label, "Completed flag retained generator aura or tag")
F.generator:SetAttribute("Completed", false) F:step(.016)
check(entries[F.generator].highlight and entries[F.generator].label.Text == "43%", "Reset generator did not return")
F.generator:SetAttribute("RepairProgress", 100) F:step(.016)
check(not entries[F.generator].highlight and not entries[F.generator].billboard, "100 percent generator retained aura or tag")
for _, mode in ipairs({1,2}) do
    F:object("Mode_generators_"..mode).Activated:Fire() F:step(.25)
    check(not entries[F.generator].highlight and not entries[F.generator].billboard, "Mode change restored completed generator ESP")
end
F.generator:SetAttribute("RepairProgress", 43.35) F:step(.016)
-- Exercise the actual menu callbacks, including explicit OFF and numeric editing.
F:object("Mode_generators_0").Activated:Fire() F:step(.25)
check(hub.cfg.modes.generators == 0 and entries[F.generator].highlight == nil and hub.cfg.modes.killer == 2, "Mode click did not disable exactly its category")
F:object("Mode_generators_1").Activated:Fire() F:step(.25)
check(hub.cfg.modes.generators == 1 and entries[F.generator].highlight and not entries[F.generator].label, "Aura-only mode retained the percentage tag")
F:object("Mode_generators_2").Activated:Fire() F:step(.25)
check(hub.cfg.modes.generators == 2 and entries[F.generator].label, "Aura/tag mode did not restore")
for _ = 1, 8 do F:button("Camera").Activated:Fire() F:button("Visuals").Activated:Fire() end
local pageCount = 0 for _ in pairs(hub.ui.scope.children) do pageCount += 1 end check(pageCount == 1, "Page switching leaked child scopes")
for _, page in ipairs({"Visuals", "Assistance", "Camera"}) do
    F:object("Tab_"..page).Activated:Fire()
    check(hub.ui.body.Size.Y.Offset >= 180 and hub.ui.window.Size.X.Offset == 560, page .. " layout bounds")
end
F:object("Appearance").Activated:Fire()
check(hub.ui.body.CanvasSize.Y.Offset > 0,"Style canvas missing")
F:object("Colour_killer").Activated:Fire()
check(F:object("ColourPresets"), "Colour preset popup missing")
F:object("Preset_70BDFF").Activated:Fire()
check(hub.cfg.colours.killer == "70BDFF" and hub.ui.paletteScope == nil and not hub.dirty, "Preset did not apply/save/close")
local hit = F:object("SliderHitArea")
check(hit.Size.Y.Offset >= 28, "Slider click area is too small")
local track = hit:GetChildren()[1]
hit.InputBegan:Fire({UserInputType = enum.UserInputType.MouseButton1, Position = track.AbsolutePosition + vec(250, 0)})
check(hub.dirty and hub.ui.slider, "Slider did not defer a save")
F:step(.31)
check(not hub.dirty and F:button("Settings remembered"), "Interrupted slider edit was not auto-saved")
hit.InputBegan:Fire({UserInputType = enum.UserInputType.MouseButton1, Position = track.AbsolutePosition + vec(350, 0)})
F.focused = false F.services.UserInputService.WindowFocusReleased:Fire()
check(not hub.dirty and not hub.ui.slider, "Focus loss did not finish and save slider edit")
F.focused = true F.services.UserInputService.WindowFocused:Fire()
F:button("Camera").Activated:Fire()
local valueBox
for _, object in ipairs(F.created) do if object.Parent and object.ClassName == "TextBox" and object.Text == "80 degrees" then valueBox = object end end
check(valueBox, "FOV value field missing")
valueBox.Text = "92 degrees" valueBox.FocusLost:Fire()
check(hub.cfg.camera.fovValue == 92, "Numeric field parsing failed")
hub:set({"camera", "fovValue"}, 80) F:button("Visuals").Activated:Fire()
local zombie = F.create("Model", "Zombie_1", F.services.Workspace)
F.create("Humanoid", "Humanoid", zombie) F.create("Part", "Head", zombie, {Size = vec(2, 1, 1), CFrame = cf(8, 0, -18)})
F:step(.25)
check(entries[zombie] and entries[zombie].label.Text == "zombie", "Zombie tag adapter failed")
check(entries[zombie].highlight and entries[zombie].highlight.FillTransparency==1
    and entries[zombie].highlight.OutlineTransparency<1, "Zombie aura was not hollow")
local generic = F.create("Model", "Enemy_42", F.services.Workspace)
F.create("Humanoid", "Humanoid", generic)
F.create("Part", "HumanoidRootPart", generic, {Size=vec(2,2,1),CFrame=cf(7,0,-15)})
F:step(.25)
check(entries[generic] and entries[generic].label.Text=="zombie" and entries[generic].highlight,
    "Spawned generic NPC zombie was not rendered")
local teammateRig = F.ally
check(entries[teammateRig] and entries[teammateRig].category == "survivors",
    "Existing teammate was not recognised as a survivor")
hub.visuals.add(teammateRig, "zombies")
F:step(.25)
check(entries[teammateRig] and entries[teammateRig].category == "survivors"
    and entries[teammateRig].label.Text == F.ally.Name,
    "Zombie reclassification overwrote an identified teammate")
F:tag(teammateRig, "Zombie")
F:step(.25)
check(entries[teammateRig] and entries[teammateRig].category == "survivors",
    "Tagged zombie search repainted a real player as a zombie")
local lobbyRigContainer = F.create("Folder", "Lobby", F.services.Workspace)
local stagedKiller = F.create("Model", "template", lobbyRigContainer)
F.create("Humanoid", "Humanoid", stagedKiller)
F.create("Part", "HumanoidRootPart", stagedKiller, {Size=vec(2,2,1),CFrame=cf(5,0,-12)})
F:step(.25)
check(not entries[stagedKiller], "Lobby killer template was misclassified as a zombie")
local playerLookalike = F.create("Model", F.ally.Name, F.services.Workspace)
F.create("Humanoid", "Humanoid", playerLookalike)
F.create("Part", "HumanoidRootPart", playerLookalike, {Size=vec(2,2,1),CFrame=cf(7,0,-12)})
F:step(.25)
check(not entries[playerLookalike], "Player-name model was incorrectly highlighted")
local viewport = F.create("ViewportFrame", "Shop", F.services.Workspace)
local preview = F.create("Model", "Zombie", viewport) F.create("Humanoid", "Humanoid", preview)
check(entries[preview] == nil, "Highlighted a shop-preview zombie")
local heldTrap = F.create("Model", "BearTrap", F.enemy) F:tag(heldTrap, "BearTrap")
check(entries[heldTrap] == nil, "Held trap treated as deployed")
local deployed = F.create("Model", "BearTrap", F.services.Workspace)
F.create("Part", "hitbox", deployed, {Size = vec(2, 1, 2), CFrame = cf(3, 0, -12)}) F:tag(deployed, "BearTrap") F:step(.25)
check(entries[deployed] and entries[deployed].highlight, "Deployed trap not discovered")
deployed.Parent = F.enemy F:step(.25)
check(not entries[deployed].highlight, "A carried trap retained a deployed aura")
deployed.Parent = F.services.Workspace F:step(.25)
check(entries[deployed].highlight, "Re-deployed trap did not regain its aura")
hub.ui:setVisible(false) F:step(.25)
check(entries[F.enemy].highlight.Parent and not hub.ui.window.Visible, "Hiding the menu hid gameplay features")
hub.cfg.assist.gun = true
local originalDirection = vec(0, 0, -1)
local beforeNativeCalls = F.nativeAimCalls or 0
F:fire(F.gunRemote, F.gun, originalDirection, 3, nil)
check(F.nativeAimUsed and F.calls[#F.calls].args[3] == 3 and F.calls[#F.calls].args.n == 4, "Aim changed charge/item or lost nil arguments")
check(F.nativeAimCalls == beforeNativeCalls + 1, "Gun reselected an aim target through patched native direction")
check(F.lastRayFilter and #F.lastRayFilter == 1 and F.lastRayFilter[1] == F.character,
    "Gun raycast incorrectly ignores allied survivors")
check(hub.assist.lastGunShot and hub.assist.lastGunShot.details.part == "UpperTorso"
        or hub.assist.lastGunShot and hub.assist.lastGunShot.details.part == "Torso",
    "Gun shot diagnostics missing selected native hit part")
F.gunRemote.OnClientEvent:Fire("Shoot")
F.bulletRemote.OnClientEvent:Fire(vec(0,2,0),vec(0,2,-30),800,"default",F.gun)
check(hub.assist.lastGunShot.fireAcknowledged and hub.assist.lastGunShot.bulletVisualized,
    "Native Shoot feedback and server bullet visualization were not correlated")
check(not hub.assist.lastGunShot.hitReceipt,
    "Bullet drawing was incorrectly treated as a server hit")
F.gun:SetAttribute("tofHitAt",12.345)
check(hub.assist.lastGunShot.hitReceipt,"Game-native tofHitAt marker did not confirm the shot")
F:step(5.05)
check(hub.assist.lastGunShot.outcomeLogged,"Gun outcome not recorded after five seconds")
check(hub.assist.stats.gun == 1, "Gun aim not applied")
check(hub.assist.lastGunShot.details.route == "visible-bodypart-and-native-direction-verified",
    "Gun submission skipped final native trajectory check")
check(hub.assist.targetAudit.reason == "selected", "Target selection lacked a successful audit")
F.wall = F.create("Part", "Wall", F.services.Workspace, {Size = vec(2, 2, 2)})
F:fire(F.gunRemote, F.gun, originalDirection, 2)
check(F.calls[#F.calls].args[2] == originalDirection and hub.assist.stats.gun == 1, "Aim selected through a wall")
F.wall = F.ally:FindFirstChild("Head")
F:fire(F.gunRemote, F.gun, originalDirection, 2)
check(F.calls[#F.calls].args[2] == originalDirection and hub.assist.stats.gun == 1,
    "A survivor body blocking the path still allowed redirected gun aim")
F.wall = F.create("Part", "Cover", F.services.Workspace)
F.headOnlyClear = true
F.nativeAimJustUsed = false
F:fire(F.gunRemote, F.gun, originalDirection, 3)
check(hub.assist.stats.gun == 2 and hub.assist.lastGunShot
    and hub.assist.lastGunShot.details.part == "Head"
    and hub.assist.lastGunShot.details.usedFallback == true,
    "Exposed head not selected when central torso was obstructed")
F.headOnlyClear = false F.wall = nil
F.blockNativeDirection = true F.finalWall = F.create("Part","NativeShotCover",F.services.Workspace)
F.nativeAimJustUsed = false
F:fire(F.gunRemote, F.gun, originalDirection, 3)
check(hub.assist.stats.gun == 2 and F.calls[#F.calls].args[2] == originalDirection,
    "Native direction fired through a second obstruction")
F.blockNativeDirection = false F.nativeAimJustUsed = false
F.killer.Team = {Name="Spectators"}
F:fire(F.gunRemote, F.gun, originalDirection, 3)
check(hub.assist.targetAudit.reason == "no-eligible-killer",
    "Unassisted shot did not explain missing eligible killer")
check(hub.assist.lastGunShot and hub.assist.lastGunShot.details.route == "native-unassisted",
    "Unassisted gun request lost weapon-specific hit tracking")
F.gun:SetAttribute("tofHitAt",23.456)
check(hub.assist.lastGunShot.hitReceipt,"Native unassisted shot lost game's actual hit marker")
F:step(5.1)
check(hub.assist.lastGunShot.outcomeLogged,"Unassisted shot final outcome not recorded")
F.killer.Team = {Name="Killer"}
hub.cfg.assist.gun = false F:fire(F.gunRemote, F.gun, originalDirection, 1)
check(F.calls[#F.calls].args[2] == originalDirection, "Disabled aim still active")
hub.cfg.assist.flashlight = true
F:fire(F.flashRemote, F.flash, true)
F:fire(F.lookRemote, cf(), cf(), cf(), cf(), cf(), originalDirection, nil, false)
check(hub.assist.stats.flashlight == 1 and F.calls[#F.calls].args.n == 8, "Flashlight look path or nil slot")
F.wall = F.create("Part", "NewWall", F.services.Workspace)
F:fire(F.lookRemote, cf(), cf(), cf(), cf(), cf(), originalDirection, nil, false)
check(hub.assist.stats.flashlight == 1 and F.calls[#F.calls].args[6] == originalDirection, "Flashlight network request reused a stale visibility result")
F.wall = nil
local cameraCF = F.camera.CFrame F:step(.1)
check(F.camera.CFrame == cameraCF and hub.assist.ownedArm ~= nil, "Flashlight changed the camera or did not aim the arm")
F:fire(F.flashRemote, F.flash, false) F:step(.1)
check(hub.assist.ownedArm == nil, "Flashlight pose was not restored")
hub.cfg.assist.noFall = true
local before = #F.calls F:fire(F.fallRemote, 12)
check(#F.calls == before and hub.assist.stats.falls == 1, "Fall request was not filtered")
hub.cfg.assist.noFall = false F:fire(F.fallRemote, 12)
check(#F.calls == before + 1, "Disabled no-fall still active")
hub.cfg.assist.haste = true
local controller = {character = F.character}
check(near(F.native.animations._getSpeedBoost(controller), 1.224), "Haste erased an existing modifier")
hub.assist.modulesReady = false hub.assist:mountModules()
check(near(F.native.animations._getSpeedBoost(controller), 1.224), "Native retry stacked the haste multiplier")
hub.cfg.assist.fastVault = true
check(F.native.vault.evaluate({}, {blocked = false,sprinting=true}) == true and F.native.vault.evaluate({}, {blocked = true,sprinting=true}) == false, "Sprint vault lock handling")
check(F.native.vault.evaluate({}, {blocked=false,sprinting=false}) == false,"Walking vault was forced fast without sprint")
local sprint = F.native.animations._onVaultAnimation(controller, nil, false, "request") check(sprint == false, "Native walking vault was changed into a sprint vault")
check(F.native.animations._onVaultAnimation(controller,nil,true,"request")==true,"Native sprint vault was slowed")
hub.cfg.assist.skillCheck = true F.context.attributes.isRepairing = true
F.genRemote.OnClientEvent:Fire(F.generator, nil, "gen-token", F.character)
F.check.Visible = true F.line.Rotation, F.goal.Rotation = 240, 132
F.focused = false F:step(.016)
check(not F.perfect and #F.keyEvents == 0 and hub.cfg.assist.skillCheck, "Unfocused Roblox sent input or changed the saved option")
F.focused = true
F:step(.016)
check(F.perfect == 1 and hub.assist.stats.skill == 1, "Generator check did not use native perfect input")
F:step(.1) check(F.perfect == 1, "Repeated an already finished check")
hub.cfg.assist.skillCheck = true F.context.attributes.isRepairing, F.context.attributes.isHealing = false, true
F.healRemote.OnClientEvent:Fire(F.ally, "heal-token", F.character)
F.check.Visible = true F.line.Rotation, F.goal.Rotation = 240, 132 F:step(.1)
check(F.perfect == 2, "Healing check did not run")
hub.cfg.assist.skillCheck = true F.context.attributes.isRepairing, F.context.attributes.isHealing = true, false
F.scourgeRemote.OnClientEvent:Fire(F.generator, nil, 3, "special-token", F.character)
F.specialRemaining = 3 F.check.Visible = true
for _ = 1, 3 do F.line.Rotation = F.goal.Rotation + 109 F:step(.12) end
check(F.perfect == 5 and not F.check.Visible, "Repeated special checks failed")
F.scourgeEnd.OnClientEvent:Fire(nil, "special-token", F.character)
F:step(.1)
check(hub.assist.challenge == nil, "Completed challenge retained its type")
hub.cfg.camera.zoom, hub.cfg.camera.fov = true, true F:step(.1)
check(F.player.CameraMaxZoomDistance == 100000 and F.camera.FieldOfView == 80, "Camera settings did not apply")
F.nativeOverride = true F.camera.FieldOfView = 62 F:step(.1)
check(F.camera.FieldOfView == 62, "Base FOV fought aiming zoom")
F.nativeOverride = false F:step(.1) check(F.camera.FieldOfView == 80, "FOV was not restored after aiming")
hub:set({"modes", "pallets"}, 0) hub:set({"assist", "gun"}, true)
hub:save()
local old = hub
hub = F:load() F:step(.25)
check(not old.active and hub.cfg.modes.pallets == 0 and hub.cfg.assist.gun, "Re-execution lost saved choices")
check(not hub.ui.window.Visible, "Re-execution lost menu visibility")
check(next(old.scope.children) == nil and #old.scope.tasks == 0, "Old hub retained scopes")
local genView = hub.visuals.entries[F.generator]
F.generator.Parent = nil F:step(.25)
check(hub.visuals.entries[F.generator] == nil and genView.highlight == nil, "Streamed-out target survived")
F.generator.Parent = F.services.Workspace F.services.CollectionService:GetInstanceAddedSignal("Generator"):Fire(F.generator) F:step(.25)
check(hub.visuals.entries[F.generator] and hub.visuals.entries[F.generator].label.Text == "43%", "Streamed-in target not recovered")
F.generator.Parent = nil F:step(.25) F.generator:SetAttribute("Completed", true)
F.generator.Parent = F.services.Workspace F.services.CollectionService:GetInstanceAddedSignal("Generator"):Fire(F.generator) F:step(.25)
check(hub.visuals.entries[F.generator] and not hub.visuals.entries[F.generator].highlight and not hub.visuals.entries[F.generator].billboard,
    "Already completed streamed-in generator received ESP")
hub.cfg.camera.fov = true F:step(.1) F.camera.FieldOfView = 65
hub:Destroy() F:assertClean()
check(F.camera.FieldOfView == 65, "Unload overwrote a newer camera value")
check(F.native.animations._getSpeedBoost(controller) == 1.2, "Native movement patch survived unload")

local G = fixture({wrongGame = true})
local count = #G.created
check(G:load() == nil and #G.created == count and next(G.files) == nil, "Executed in a different game")
local L = fixture({lateModules = true}) local late = L:load() L:step(.25)
check(late.active and not late.assist.capabilities.haste, "Missing modules crashed startup")
L.module("Survivors.SurvivorAnimationsController", L.native.animations) L.module("Survivors.SurvivorVault", L.native.vault)
L.module("FOVController", L.native.fov) L.module("Survivors.SurvivorFacing", L.native.facing)
L:step(1.1) check(late.assist.capabilities.haste and late.assist.capabilities.fastVault, "Late modules never attached")
local ours = L.meta.__namecall local laterHook = function(...) return ours(...) end L.meta.__namecall = laterHook
late:Destroy() check(L.meta.__namecall == laterHook, "Unload removed a later third-party hook") L:assertClean()
local R = fixture({noFocusProbe = true}) local recovery = R:load()
check(not recovery.assist:pulse("Space") and #R.keyEvents == 0, "Missing focus API was assumed active")
R.services.UserInputService.WindowFocused:Fire()
R.env.keypress = function() error("Unavailable executor input") end
local failedRelease = 0 R.env.keyrelease = function() failedRelease += 1 end
check(recovery.assist:pulse("Space") and R.downKeys.Space and failedRelease == 1, "Failed executor input did not fall back to native input")
R.services.UserInputService.WindowFocusReleased:Fire()
check(not R.downKeys.Space and next(recovery.assist.pressed) == nil, "Focus loss left a synthetic key pressed")
R.services.UserInputService.WindowFocused:Fire()
R.downKeys.Space = true local keyCount = #R.keyEvents
check(not recovery.assist:pulse("Space") and #R.keyEvents == keyCount and R.downKeys.Space, "Physically held key was changed")
R.downKeys.Space = false
R.failWrite = true recovery:set({"assist", "skillCheck"}, true)
check(recovery.dirty and R:button("Not saved · retry"), "Write failure was not visible")
R:step(5) check(recovery.dirty, "Write failure silently became saved")
R.failWrite = false R:button("Not saved · retry").Activated:Fire()
check(not recovery.dirty and recovery.cfg.assist.skillCheck and R:button("Settings remembered"), "Save retry lost the selected option")
local oldRemote, remoteParent = R.genRemote, R.genRemote.Parent
oldRemote.Parent = nil
local replacement = R.create("RemoteEvent", "SkillCheckEvent", remoteParent)
recovery.assist:refreshRemotes()
oldRemote.OnClientEvent:Fire(R.generator, nil, "old", R.character)
check(not recovery.assist.challenge, "Replaced remote retained its observer")
replacement.OnClientEvent:Fire(R.generator, nil, "replacement", R.character)
check(recovery.assist.challenge.token == "replacement", "New remote did not attach")
recovery.cfg.assist.skillCheck = true R.context.attributes.isRepairing = true
recovery.ui:setVisible(false)
R:step(.1) check(recovery.assist.challenge.token == "replacement", "Incoming challenge was cleared during its UI delay")
R.check.Visible = true R.line.Rotation = R.goal.Rotation + 109 R:step(.1)
R:step(.1) check(recovery.assist.challenge == nil, "Finished challenge was not retired")
R.context.attributes.isRepairing, R.context.attributes.isHealing = false, true
R.check.Visible = true R.line.Rotation = R.goal.Rotation + 109 R:step(.1)
check(R.perfect == 2, "A finished generator challenge masked the next healing check")
R:step(.1) recovery:Destroy() R:assertClean()
local N = fixture({noHook = true}) local unsupported = N:load()
check(unsupported.active and not unsupported.assist.capabilities.network and unsupported:canEnable({"assist", "gun"}, true), "Direct native aim incorrectly depended on the executor remote hook")
unsupported:Destroy() N:assertClean()
local C = fixture({freeCursor = true,lobby = true}) C.services.GuiService.MenuIsOpen = true local cursor = C:load()
cursor.ui:setVisible(false)
check(C.services.UserInputService.MouseIconEnabled and C.services.UserInputService.MouseBehavior == enum.MouseBehavior.Default,
    "Closing the hub disabled a cursor belonging to the game's own menu")
cursor.ui:setVisible(true)
local prior = cursor
cursor = C:load()
check(not prior.active and cursor.active and C.services.UserInputService.MouseIconEnabled, "Re-execution lost the open cursor state")
cursor:Destroy() C:assertClean()
-- Cursor regression: a free pointer captured inside an active round must relock.
local M = fixture({freeCursor = true}) local mh = M:load()
mh.ui:setVisible(false)
check(not M.services.UserInputService.MouseIconEnabled and M.services.UserInputService.MouseBehavior == enum.MouseBehavior.LockCenter,"Stale in-round pointer retained")
M.services.UserInputService.MouseBehavior = enum.MouseBehavior.Default M:step(.016)
check(M.services.UserInputService.MouseBehavior == enum.MouseBehavior.LockCenter,"Native cached free state was not recovered")
M.services.GuiService.MenuIsOpen = true M.services.UserInputService.MouseIconEnabled = true M.services.UserInputService.MouseBehavior = enum.MouseBehavior.Default M:step(.016)
check(M.services.UserInputService.MouseIconEnabled and M.services.UserInputService.MouseBehavior == enum.MouseBehavior.Default,"Roblox pause pointer stolen")
M.services.GuiService.MenuIsOpen = false M:step(.016)
check(not M.services.UserInputService.MouseIconEnabled,"Pause close failed to recover mouse look")
mh.ui:setVisible(true)
M:step(1.1) M:step(1.1)
M.downKeys.MouseButton2=true
M.services.UserInputService.InputBegan:Fire({UserInputType=enum.UserInputType.MouseButton2},true)
M:step(.016)
check(mh.ui.window.Visible and mh.ui.cameraLooking and not M.services.UserInputService.MouseIconEnabled,"Right mouse did not temporarily own the open menu cursor")
check(M.native.cameraInput.getRotationActivated() and M.native.cameraInput.getPanning(),"Processed right mouse over menu failed native camera activation")
check(M:object("CameraHoldShield").Visible,"Camera hold did not isolate editing")
M.downKeys.MouseButton2=false M.services.UserInputService.InputEnded:Fire({UserInputType=enum.UserInputType.MouseButton2})
M:step(.016)
check(not mh.ui.cameraLooking and M.services.UserInputService.MouseIconEnabled and M.services.UserInputService.MouseBehavior == enum.MouseBehavior.Default,"Right mouse release failed to restore menu pointer")
check(not M.native.cameraInput.getRotationActivated(),"Released camera hold remained active")
M.services.GuiService.MenuIsOpen=true M.downKeys.MouseButton2=true M:step(.016)
check(not mh.ui.cameraLooking,"Native pause menu allowed camera hold")
M.services.GuiService.MenuIsOpen=false M.downKeys.MouseButton2=false M:step(.016)
local grip = M:object("Resize_1_1")
grip.InputBegan:Fire({UserInputType=enum.UserInputType.MouseButton1,Position=vec(600,600)})
M.services.UserInputService.InputChanged:Fire({UserInputType=enum.UserInputType.MouseMovement,Position=vec(760,700)})
M.services.UserInputService.InputEnded:Fire({UserInputType=enum.UserInputType.MouseButton1})
check(mh.cfg.size.w == 720 and mh.cfg.size.h == 600 and not mh.dirty,"Drag resize did not save both dimensions")
mh.ui:setVisible(false) mh=M:load()
check(mh.cfg.size.w == 720 and not mh.ui.window.Visible and not M.services.UserInputService.MouseIconEnabled,"Saved closed resized menu stole pointer")
M.camera.ViewportSize=vec(480,350,0,"Vector2") mh.ui:fit()
check(mh.ui.window.Size.X.Offset <= 456 and mh.ui.window.Size.Y.Offset <= 326,"Small viewport bounds exceeded")
mh:Destroy()
-- Scrolling is enabled only for overflow, including after resize or tab switches.

-- Transparent window opening, explicit OFF, state-based broken pallet removal.
local W=fixture() local wh=W:load()
W:object("Tab_Visuals").Activated:Fire()
check(not wh.ui.body.ScrollingEnabled and wh.ui.body.ScrollBarThickness == 0,"Fitting page still scrolls")
wh:set({"size"},{w=560,h=320}) wh.ui:fit()
check(wh.ui.body.ScrollingEnabled and wh.ui.body.ScrollBarThickness > 0,"Overflow page cannot scroll")
wh:set({"size"},{w=560,h=800}) wh.ui:fit()
check(not wh.ui.body.ScrollingEnabled and wh.ui.body.CanvasPosition.Y == 0,"Enlarged page retained scroll range")
wh:set({"size"},{w=440,h=589}) W:object("Tab_Assistance").Activated:Fire() wh.ui:fit()
check(not wh.ui.body.ScrollingEnabled and wh.ui.body.CanvasSize.Y.Offset<=wh.ui.body.Size.Y.Offset,"Saved Assist size retained the unnecessary nine-pixel scroll")
W:object("Tab_Visuals").Activated:Fire()
local window=W.create("Model","Window",W.services.Workspace)
local bottom=W.create("Part","Bottom",window,{Size=vec(4,.2,.5),CFrame=cf(8,0,-20),Transparency=1})
W:tag(bottom,"window") W:step(.25)
local view=wh.visuals.entries[window]
check(view and view.aura and view.aura.Adornee == bottom and view.aura.AlwaysOnTop,"Transparent window has no render fallback")
check(bottom.Transparency == 1 and bottom.CanCollide == nil,"Window adapter changed map physics/transparency")
check(view.aura.CFrame.Position==vec() and near(view.aura.Size.Y,.225) and near(view.aura.Size.X,4.025),"Vault marker still paints a fabricated opening instead of its surface")
wh:set({"modes","windows"},0) W:step(.25) check(not view.aura and not view.billboard,"Window OFF left a visual")
local broken=W.create("Model","Newpallet",W.services.Workspace)
W.create("Part","hitbox",broken,{Size=vec(5,5,5),CFrame=cf(4,0,-8)}) W:tag(broken,"pallet")
W:step(.25) check(wh.visuals.entries[broken].highlight,"Upright pallet hidden")
broken:SetAttribute("PalletState","Broken") W:step(.25) check(not wh.visuals.entries[broken].highlight,"Broken pallet aura remained")
wh:Destroy() W:assertClean()
-- Exercise the real pallet controller and request lifecycle with native-contract fixtures.
local function palletFixture(distance)
    local X=fixture() local h=X:load() h.ui:setVisible(false) h:set({"assist","pallet"},true)
    local model=X.create("Model","Newpallet",X.services.Workspace) model:SetAttribute("PalletState","Upright")
    local intact=X.create("Model","Intact",model)
    X.create("Part","hitbox",model,{Size=vec(6,6,6),CFrame=cf(0,0,-3)})
    local point=X.create("Part","PalletPoint",intact,{Size=vec(1,1,1),CFrame=cf(distance or 1,0,0)})
    X.palletPoints={point}
    X.enemy.HumanoidRootPart = nil -- Instances use FindFirstChild, never test-only direct fields.
    X.enemy:FindFirstChild("HumanoidRootPart").CFrame=cf(0,0,-3)
    function X:hold(processed)
        self.downKeys.MouseButton1=true
        self.services.UserInputService.InputBegan:Fire({UserInputType=enum.UserInputType.MouseButton1},processed)
    end
    function X:unhold()
        self.downKeys.MouseButton1=false
        self.services.UserInputService.InputEnded:Fire({UserInputType=enum.UserInputType.MouseButton1})
    end
    return X,h,model,point
end
local P,ph,pm,point=palletFixture(1)
check(ph.pallet.capable,"Pallet native adapter missing")
P:step(.11) P:step(.11)
check(not P.dropRequests and ph.pallet.history[P.enemy] and ph.pallet.history[P.enemy].history>=.09,"Unarmed history was cold or sent an action")
P:hold(true) P:step(.04) check(not P.dropRequests,"Processed/UI hold armed auto pallet") P:unhold()
P:hold(false) P.context:SetAttribute("isRepairing",true) P:step(.04) check(not P.dropRequests,"Auto pallet interrupted repair")
P.context:SetAttribute("isRepairing",false) P.character:SetAttribute("Aiming",true) P:step(.04) check(not P.dropRequests,"Auto pallet interrupted item aim")
P.character:SetAttribute("Aiming",false) P:step(.04)
check(P.dropRequests == 1 and P.dropPoint == point and ph.pallet.pending,"Credible pallet opportunity did not request native drop")
local call=P.calls[#P.calls]
check(call.args[2] == P.character:FindFirstChild("HumanoidRootPart").Position and call.args[5] == P.character,"Pallet request fabricated position or character")
P:step(.5) check(P.dropRequests == 1,"Outstanding request repeated")
local request=ph.pallet.pending.id
P.dropAck.OnClientEvent:Fire(cf(),false,request,P.character)
pm:SetAttribute("PalletState","Dropped") P.enemy:SetAttribute("IsStunned",true) P:step(.04)
check(ph.pallet.stats.accepted == 1 and ph.pallet.pending.stun,"Drop/stun observations not independent")
P:step(2) check(not ph.pallet.pending and ph.pallet.stats.stuns == 1 and ph.pallet.stats.trades == 0,"Pallet observation did not retire")
P:unhold() ph:Destroy() P:assertClean()
local I,ih,im,ip=palletFixture(1)
local injured=I.character:FindFirstChildOfClass("Humanoid")
injured.Health=20
check(ih.assist.validCharacter()==I.character, "20-HP active survivor lost all assistance")
I.character:SetAttribute("Dying",true)
check(ih.assist.validCharacter()==nil, "Downed survivor incorrectly eligible for assistance")
I.character:SetAttribute("Dying",false)
I:hold(false) I:step(.11) I:step(.11)
check(I.dropRequests == 1 and ih.pallet.pending, "Injured active survivor could not request a pallet drop")
I:unhold() ih:Destroy() I:assertClean()
local E,eh,em,ep=palletFixture(5.5)
E:hold(false) E:step(.04)
check(E.dropRequests == 1 and eh.pallet.pending.extraReach,"One-stud native edge allowance not used")
E.dropRemote.OnClientEvent:Fire(eh.pallet.pending.id,E.character)
E.context:SetAttribute("isDroppingPallet",false) E:step(3)
check(E.dropRequests == 1 and eh.pallet.extensionRejected[em],"Rejected extension kept retrying")
E:unhold() E:hold(false) E:step(.1) check(E.dropRequests == 1,"Rejected edge allowance was reused")
eh:Destroy() E:assertClean()
local D,dh,dm,dp=palletFixture(6.2)
D:hold(false) D:step(.1) check(not D.dropRequests,"Reach exceeded the bounded allowance")
dh:Destroy() D:assertClean()
-- Actual estimate path: own motion changes the incoming contact deadline, and
-- the native windup base remains correct while current WalkSpeed is smoothed.
local M,mh,mm,mp=palletFixture(4.8)
local own=M.character:FindFirstChild("HumanoidRootPart") local er=M.enemy:FindFirstChild("HumanoidRootPart")
er.CFrame=cf(0,0,-10) er.CFrame.LookVector=vec(0,0,1)
local ctx=mh.pallet:context(M.character)
local enemy={root=er,character=M.enemy,velocity=vec(0,0,17),confidence=.95,reversed=false,history=.3,distance=10,attacking=true}
own.AssemblyLinearVelocity=vec(0,0,-10)
local toward=mh.pallet:estimate(ctx,mp,enemy,M.time)
check(near(toward.state.relativeClosing,27) and near(toward.state.hitTime,4.5/27),"Survivor approach was omitted from contact timing")
own.AssemblyLinearVelocity=vec(0,0,17)
local away=mh.pallet:estimate(ctx,mp,enemy,M.time)
check(near(away.state.relativeClosing,0) and away.state.hitTime>toward.state.hitTime,"Running away retained the old killer-only closing speed")
M.character:SetAttribute("Sprinting",true) ctx.humanoid.WalkSpeed=1
mh.assist.controller={character=M.character,runSpeed=17,normalWalkSpeed=10,_getSpeedBoost=function() return 1.02 end}
local windup=mh.pallet:estimate(ctx,mp,enemy,M.time)
check(near(windup.state.windupSpeed,17.34),"Pallet estimate used smoothed WalkSpeed instead of native windup speed")
-- A straight lunge acceleration is not a reversal; a real reversal remains blocked.
local motion={history={}}
er.CFrame=cf(0,0,-10) er.AssemblyLinearVelocity=vec(0,0,17)
mh.pallet.nearest(motion,{humanoidRootPart=own},1)
er.CFrame=cf(0,0,-7.3) er.AssemblyLinearVelocity=vec(0,0,27)
local acceleration=mh.pallet.nearest(motion,{humanoidRootPart=own},1.1)
check(not acceleration.reversed and acceleration.confidence>=.85,"Collinear lunge acceleration was classified as an unstable turn")
er.CFrame=cf(0,0,-10) er.AssemblyLinearVelocity=vec(0,0,-27)
local reverse=mh.pallet.nearest(motion,{humanoidRootPart=own},1.2)
check(reverse.reversed,"Lunge acceleration handling erased reversal detection")
mh:Destroy() M:assertClean()
local Z=fixture() local nativeFovProbe=Z.native.fov.IsOverrideActive local zh=Z:load() zh.ui:setVisible(false)
Z:step(.1) Z:step(1.1)
zh:set({"camera","zoom"},true)
Z.services.UserInputService.InputChanged:Fire({UserInputType=enum.UserInputType.MouseWheel,Position=vec(0,0,-1)},false)
check(Z.native.cameraInput.getZoomDelta() == 1,"Survivor scroll lock still returned zero")
Z.native.cameraInput.resetInputForFrameEnd()
check(Z.native.cameraInput.getZoomDelta() == 0,"One wheel event repeated on following frames")
zh.ui:setVisible(true)
Z.services.UserInputService.InputChanged:Fire({UserInputType=enum.UserInputType.MouseWheel,Position=vec(0,0,-1)},false)
check(Z.native.cameraInput.getZoomDelta() == 0,"Menu scrolling altered camera zoom")
zh.ui:setVisible(false) Z.player:SetAttribute("TofAimZoom",true)
Z.services.UserInputService.InputChanged:Fire({UserInputType=enum.UserInputType.MouseWheel,Position=vec(0,0,-1)},false)
check(Z.native.cameraInput.getZoomDelta() == 0,"Zoom input fought normal item aiming")
Z.player:SetAttribute("TofAimZoom",nil) zh:set({"camera","zoom"},false)
Z.services.UserInputService.InputChanged:Fire({UserInputType=enum.UserInputType.MouseWheel,Position=vec(0,0,-1)},false)
check(Z.native.cameraInput.getZoomDelta() == 0,"Disabled zoom unlocked native input")
zh:set({"camera","zoom"},true)
Z.services.UserInputService.InputChanged:Fire({UserInputType=enum.UserInputType.MouseWheel,Position=vec(0,0,-1)},false)
check(Z.native.cameraInput.getZoomDelta()==1,"Pending wheel input was not retained")
Z.camera.CameraType=enum.CameraType.Scriptable zh.camera:update()
Z.camera.CameraType=enum.CameraType.Custom zh.camera:update()
check(Z.native.cameraInput.getZoomDelta()==0,"Camera transition replayed stale wheel input")
local focusProbe=zh.isFocused
zh.isFocused=function() error("Simulated protected-context failure") end
local updateOk=pcall(function()
    Z.native.cameraInput.getRotationActivated()
    Z.native.cameraInput.getZoomDelta()
    Z.native.cameraInput.getPanning()
    Z.camera.CFrame=cf(Z.character:FindFirstChild("HumanoidRootPart").Position)
end)
check(updateOk,"Hub inspection escaped into the native camera update")
zh.camera:update()
check(not zh.camera.state.zoom and not zh.camera.state.hold,"Failed state inspection left native overrides active")
local savedCameraError=false
for _,event in ipairs(zh.recorder.queue) do
    if event.kind=="hub.error" and event.data.key=="camera-state" then savedCameraError=true end
end
check(savedCameraError,"Camera state failure was absent from the bounded recorder")
zh.isFocused=focusProbe
zh:set({"camera","fov"},true)
check(Z.native.fov.IsOverrideActive==nativeFovProbe and not Z.native.fov.IsOverrideActive(),"Custom FOV replaced the game's override status")
Z.camera.CameraType=enum.CameraType.Scriptable zh.camera:update()
check(not zh.camera:canApply(),"Scriptable transition retained camera readiness")
Z.camera.CameraType=enum.CameraType.Custom zh.camera:update()
check(not zh.camera:canApply(),"New native camera transition skipped the stability interval")
zh:Destroy() Z:assertClean()
local H,hh,hm,hp=palletFixture(4.8)
H.character:FindFirstChildOfClass("Humanoid").Health=60
H:hold(false) H:step(.04)
check(hh.pallet.pending and hh.pallet.pending.recentDamage,"Damage just before a drop was excluded from its context")
hm:SetAttribute("PalletState","Dropped") H.enemy:SetAttribute("IsStunned",true) H:step(.04) H:step(2)
local recent=false for _,e in ipairs(hh.recorder.queue) do
    if e.kind=="pallet.outcome" and e.data.outcome=="stun-after-recent-damage" then recent=true end
end
check(recent,"Recent damage was incorrectly reported as a clean protective stun")
H:unhold() hh:Destroy() H:assertClean()

-- Recorder handles cycles, nonfinite values, invalid bytes, bounded queues and final drains.
local Q=fixture() local qh=Q:load() local rec=qh.recorder
local cyclic={number=0/0,invalid=string.char(255),wide=string.rep("é",300)} cyclic.self=cyclic
qh:record("fixture.sanitize",cyclic,true) rec:flush()
check(rec.storage and rec.bytes > 0 and rec.failures == 0,"Recorder serialization failed")
for i=1,1200 do qh:record("fixture.queue",{i=i,payload=string.rep("x",500)},false) end
check(#rec.queue <= 384 and rec.dropped > 0,"Recorder queue unbounded")
rec:finish("fixture-end")
for _=1,12 do Q:step(.02) end
check(#rec.queue == 0 and not rec.busy,"Final recorder flush failed to drain multiple parts")
local manifest=Q.jsonValues[Q.files[rec.manifest]]
check(manifest and manifest.state == "fixture-end" and manifest.bytes == rec.bytes,"Final manifest missing/replaced by checkpoint")
local total=0 for _,part in ipairs(manifest.parts) do
    check(#Q.files[part.name] == part.bytes,"Part length mismatch") total+=part.bytes
end check(total == manifest.bytes,"Manifest total incorrect")
qh:Destroy() Q:assertClean()
local Y=fixture() local yh=Y:load()
for i=1,200 do yh:record("fixture.old",{i=i},false) end
Y.onWrite=function()
    for i=1,400 do yh:record("fixture.concurrent-important",{i=i},true) end
end
yh.recorder:flush()
check(#yh.recorder.queue > 0 and #yh.recorder.queue <= 384,"Concurrent writes lost or unbounded the new queue")
yh.recorder:finish("yielded-write") for _=1,15 do Y:step(.02) end
local savedConcurrent=0
for path,body in pairs(Y.files) do
    if path:match("VD_HUB_DIAG.*%.jsonl$") then
        for row in body:gmatch("[^\n]+") do
            local value=Y.jsonValues[row]
            if value and value.kind == "fixture.concurrent-important" then savedConcurrent+=1 end
        end
    end
end
check(savedConcurrent == 384,"Writing an old detached batch consumed new priority events")
yh:Destroy() Y:assertClean()
local B=fixture() local bh=B:load() B.failWrite=true
for _=1,5 do bh.recorder:flush() end
check(not bh.recorder.storage and bh.active,"Storage failure did not isolate recorder from gameplay")
for i=1,1000 do bh:record("fixture.failure",{i=i},true) end
check(#bh.recorder.queue <= 384,"Storage failure grew queue indefinitely")
B.failWrite=false bh:Destroy() B:assertClean()
-- The same bootstrap runs from autoexec and teleport; both must single-flight.
local T=fixture()
local bm=assert(T.env.loadstring(BOOTSTRAP))()
local launch=assert(T.env.loadstring(bm.source))
launch() local th=T.env.VEXED_VD_HUB
check(th and th.active and T.httpCount == 1 and T.queueCount == 1,"Bootstrap failed cold start/teleport queue")
launch() check(T.httpCount == 1,"Double autoexec fetched/executed twice")
th:Destroy() launch() check(T.httpCount == 1,"Clean unload was resurrected by bootstrap")
T:assertClean()
local U=fixture({wrongGame=true}) local ub=assert(U.env.loadstring(BOOTSTRAP))()
assert(U.env.loadstring(ub.source))()
check(not U.httpCount and not U.queueCount and next(U.files) == nil,"Autoexec touched another game")
-- A cold Ranked lobby must receive no gameplay module requires or camera writes.
local K=fixture({lobby=true,freeCursor=true})
local required={}
local originalRequire=K.env.require
K.env.require=function(object) required[#required+1]=object return originalRequire(object) end
local originalMeta=K.meta.__namecall
local kh=K:load()
for _,name in ipairs({"gun","flashlight","pallet","fastVault","haste","skillCheck","noFall"}) do
    check(kh:canEnable({"assist",name},true),"Lobby cannot save a pending option: "..name)
    kh:set({"assist",name},true)
end
kh:set({"camera","zoom"},true) kh:set({"camera","fov"},true) K:step(2)
check(#required==0 and K.meta.__namecall==originalMeta and K.fireServerDispatch==K.fireServerFunction,"Cold lobby attached gameplay/global hooks")
check(K.player.CameraMaxZoomDistance==6 and K.camera.FieldOfView==70,"Cold lobby camera was overridden")
check(not K.pg:FindFirstChild("VexedVD_Hub") and kh.ui.host==K.services.CoreGui,"Overlay entered native PlayerGui namespace")
local native=K.create("ScreenGui","menu",K.pg)
check(K.pg:FindFirstChildOfClass("ScreenGui")~=kh.ui.gui,"Native first-GUI lookup selected the hub")
K.character:SetAttribute("RoundScriptsActive",true) K:step(1.1) K:step(1.1)
check(kh.assist.capabilities.haste and kh.pallet.capable and kh.camera.ready and kh.assist.networkInstalled,"Round start failed to attach deferred support")
check(kh.assist.capabilities.colonDispatch,"Native colon dispatch bridge did not attach in a real round")
K.character:SetAttribute("RoundScriptsActive",false) K:step(1.1)
local oldCalls=#K.calls
K:fire(K.gunRemote,K.gun,vec(0,0,-1),2)
check(#K.calls==oldCalls+1 and K.calls[#K.calls].args[2]==vec(0,0,-1),"Returning to lobby kept gameplay interception active")
kh:Destroy() K:assertClean()
-- Real executor distinction: colon calls may bypass a typed FireServer hook.
local V=fixture({colonBypassesTyped=true}) local vh=V:load() vh.ui:setVisible(false) V:step(1.2)
vh.cfg.assist.noFall=true
local count=#V.calls V:fire(V.fallRemote,12)
check(#V.calls==count and vh.assist.stats.falls==1,"Native colon call bypassed fall filtering")
V.method="WaitForChild"
local method,object,arg=V.meta.__namecall(V.pg,"Darkness")
check(method=="WaitForChild" and object==V.pg and arg=="Darkness","Bridge changed an unrelated native method")
V.method=nil vh.cfg.assist.gun=true
local raycast=V.services.Workspace.Raycast
V.services.Workspace.Raycast=function(...) V.method="Raycast" return raycast(...) end
V:fire(V.gunRemote,V.gun,vec(0,0,-1),3,nil,"tail")
check(V.calls[#V.calls].remote==V.gunRemote and V.calls[#V.calls].args[3]==3 and V.calls[#V.calls].args[5]=="tail","Nested native calls corrupted FireServer dispatch")
V.method=nil vh:Destroy() V:assertClean()
-- Direct adapters keep working without any executor remote hook.
local J=fixture({noHook=true}) local jh=J:load() jh.ui:setVisible(false) J:step(1.2)
jh.cfg.assist.gun=true local manualFrame=cf(0,5,8)
J.native.effects.aimDirection(J.character,manualFrame)
check(J.lastNativeAimFrame~=manualFrame,"Gun direction still depended on outgoing interception")
local originalFall=J.fallRemote
local jc={character=J.character,fall=originalFall}
J.native.animations._getSpeedBoost(jc) jh.cfg.assist.noFall=true
count=#J.calls jc.fall:FireServer(11)
check(#J.calls==count,"Controller fall report escaped its scoped proxy")
jh.cfg.assist.noFall=false jc.fall:FireServer(11)
check(#J.calls==count+1,"Disabled native fall proxy swallowed the original report")
local light=J.create("SpotLight","SpotLight",J.flash,{Enabled=true})
jh.cfg.assist.flashlight=true J:step(.2)
check(jh.assist.flashPart==J.flash and jh.assist.ownedArm~=nil,"Flashlight needed an intercepted activation despite an active native light")
light.Enabled=false J:step(.2)
check(jh.assist.flashPart==nil and jh.assist.ownedArm==nil,"Native flashlight shutdown left stale aiming ownership")
jh:Destroy() check(jc.fall==originalFall,"Unload retained a controller fall proxy") J:assertClean()
-- Protected menu reads are forbidden on the native pallet action path.
local U,uh,um,up=palletFixture(4.8)
U:hold(false) U.denyHubUI=true
local actionOk,actionErr=pcall(uh.pallet.step,uh.pallet,U.time+.1)
check(actionOk and U.dropRequests==1,"Protected UI access still aborts a planned pallet action: "..tostring(actionErr))
check(pcall(uh.recorder.sample,uh.recorder,U.time+.11),"Recorder sampled protected menu instances")
U.denyHubUI=false U:unhold() uh:Destroy() U:assertClean()
-- Auto parry is dormant without the item, respects actions/cooldowns, and uses
-- a single native controller, including repeated plays of the same attack track.
local A=fixture() local ah=A:load() ah.ui:setVisible(false) A:step(1.2)
ah.cfg.assist.parry=true A:step(.3)
check(ah.parry.stats.attempts==0,"Auto parry activated without the dagger")
local dagger=A.create("Model","Parrying Dagger",A.character)
local nativeParry={CanUse=function(c) return not c.cooldown and not c.resolving end,
    Parry=function(c) c.resolving=true A.parryCalls=(A.parryCalls or 0)+1 end}
A.module("Items.ParryingDagger.ParryClient",nativeParry) ah.parry:mountModule()
local pc={tool=dagger,character=A.character,player=A.player}
nativeParry.CanUse(pc)
local er=A.enemy:FindFirstChild("HumanoidRootPart") er.CFrame=cf(0,0,-5) er.CFrame.LookVector=vec(0,0,1)
local animator=A.create("Animator","Animator",A.enemy:FindFirstChildOfClass("Humanoid"))
local attack={Animation={AnimationId="rbxassetid://101636125032002",Name="attack"},TimePosition=.02,Speed=1,Length=.8,WeightCurrent=1}
function animator:GetPlayingAnimationTracks() return {attack} end
ah.actionOwner={kind="pallet",untilAt=A.time+1}
A:step(.25) check(not A.parryCalls,"Parry competed with a committed pallet action")
ah.actionOwner=nil A:step(.25)
check(A.parryCalls==1 and ah.parry.stats.attempts==1,"Eligible native parry did not execute once")
A:step(.1) check(A.parryCalls==1,"Parry repeated while native resolution was pending")
local folder=A.services.ReplicatedStorage:FindFirstChild("Remotes"):FindFirstChild("Items")
local pf=A.create("Folder","Parrying Dagger",folder)
local result=A.create("RemoteEvent","parryResult",pf) ah.parry:remotes()
pc.resolving=false pc.cooldown=true
result.OnClientEvent:Fire(true,6,false,false,A.character)
A.character:SetAttribute("ParryLands",1) A:step(1.5)
check(ah.parry.stats.success==1 and not ah.parry.pending,"Server parry result did not resolve the attempt")
animator.AnimationPlayed:Fire(attack) A:step(.2)
check(A.parryCalls==1,"Server cooldown was overwritten or bypassed")
pc.cooldown=false result.OnClientEvent:Fire(false,0,false,true,A.character)
A:step(.2) check(A.parryCalls==2,"A reused native attack track never rearmed after cooldown reset")
dagger.Parent=nil A:step(.3)
check(not ah.parry.pending and ah.cfg.assist.parry and ah.actionOwner==nil,"Item removal failed to disarm while preserving the saved switch")
ah:Destroy() A:assertClean()
-- Movement anomalies collect context; ordinary interactions remain distinct.
local O=fixture() local oh=O:load() oh.ui:setVisible(false) O:step(1.2)
local ohum=O.character:FindFirstChildOfClass("Humanoid")
ohum.MoveDirection=vec(1,0,0) ohum.WalkSpeed=0
O:step(.2) O:step(.2)
local found=false for _,e in ipairs(oh.recorder.queue) do if e.kind=="movement.stall" then found=true end end
check(found,"Unexpected stopped movement had no contextual trace")
check(oh.evidence.snapshot.move==ohum.MoveDirection,"Movement snapshot was not kept in the isolated evidence sampler")
local recovered=0
local oc={character=O.character,_movementLocked=function() return false end,_getDesiredBaseSpeed=function() return 17.51 end,
    _setWalkSpeedSmooth=function(_,value) recovered+=1 check(near(value,17.51),"Recovery bypassed native speed composition") end}
oh.assist.controller=oc
O.character:SetAttribute("Rooted",true) O:step(.3) O:step(.3)
check(recovered==0,"Recovery forced movement through a rooted state")
O.character:SetAttribute("Rooted",nil) O:step(.3) O:step(.3) O:step(.3)
check(recovered==1,"Stranded native zero target did not request native speed recovery")
oh:Destroy() O:assertClean()
print("PASS: native colon dispatch/foreign-method preservation; direct gun/fall/light adapters; protected UI isolation;")
print("      item-aware parry, shared-action ownership, native readiness, cooldown results and reused attack tracks; contextual stalls.")

print("PASS: native camera update survives hub inspection failure; native FOV status preserved; transition readiness reset;")
print("PASS: cold lobby isolation, protected overlay parenting, deferred round support and typed remote forwarding;")
print("PASS: overhaul config migration, explicit OFF modes, transparent window adornments, resize/save/clamp and cursor recovery;")
print("      native pallet action, held-input conflicts, single request, acknowledgements, stun outcomes, bounded reach/rejection;")
print("      recorder serialization, queue bounds, yielded-write isolation, multiple-part final drain and storage failure isolation;")
print("      right-mouse camera hold/release, native pause yielding, survivor zoom input and overflow-only scrolling.")
print("PASS: config validation/backup/false flags; complete bundle startup and UI creation; through-wall player outlines; real usernames;")
print("      generator dedup/progress/top tags; menu isolation; gun/flashlight request routing; obstruction checks; manual empty shots;")
print("      native perfect gen/heal/repeated checks; no-fall isolation; composed haste; idempotent module retries; camera ownership;")
print("      saved-state re-execution; streamed target recovery; other-game guard; late modules; third-party hook preservation and clean unload.")
print("      compact pages; colour presets; slider save fallback; focus-safe native input fallback; save retry; current roles; replaced remotes.")
print("      menu cursor show/unlock; Right Shift/HIDE restoration; lock recovery; existing menu cursor preservation; cursor cleanup on re-execute/unload.")

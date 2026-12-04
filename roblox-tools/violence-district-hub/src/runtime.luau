if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 6739698191 then return end
local env = type(getgenv) == "function" and getgenv() or _G
local globals = getfenv(0)
local previous = env.VEXED_VD_HUB
if type(previous) == "table" and type(previous.Destroy) == "function" then pcall(previous.Destroy, previous, "reexecute") end
local S = {Players = game:GetService("Players"), Replicated = game:GetService("ReplicatedStorage"),
    Workspace = game:GetService("Workspace"), Run = game:GetService("RunService"), Tags = game:GetService("CollectionService"),
    Input = game:GetService("UserInputService"), Http = game:GetService("HttpService"), Actions = game:GetService("ContextActionService")}
pcall(function() S.Gui = game:GetService("GuiService") end)
pcall(function() S.VirtualInput = game:GetService("VirtualInputManager") end)
local player = S.Players.LocalPlayer
if not player then return end
local hub = {version = "2.0.0-rc.47", build="20261204-rc47.1", active = true, S = S, player = player, env = env, scope = Scope.new(),coverage={},inputBlocked=false,
    errors = {}, errorMessages = {}, modules = {}, owned = {}, nextMaintenance = 0, lastViewport = nil, focused = false, dirty = false}
hub.metrics=Metrics.new()
env.VEXED_VD_HUB = hub
local boot = env.VEXED_VD_BOOT
if type(boot) ~= "table" or boot.job ~= game.JobId then boot = {job = game.JobId} env.VEXED_VD_BOOT = boot end
boot.unloaded, boot.hub = false, hub
function hub:record(kind,data,important)
    if self.recorder then
        local ok = pcall(self.recorder.record,self.recorder,kind,data,important)
        if not ok then self.errors.recorder = (self.errors.recorder or 0)+1 end
    end
end
function hub:api(name)
    local value = self.env[name] or globals[name]
    return type(value) == "function" and value or nil
end
function hub:cover(feature,stage,data)
    local state=self.coverage[feature]
    if not state then state={counts={}} self.coverage[feature]=state end
    state.counts[stage]=(state.counts[stage] or 0)+1
    local now=os.clock() local reason=type(data)=="table" and data.reason or nil
    if stage~=state.last or reason~=state.reason or now>=(state.next or 0) then
        state.last,state.reason,state.next=stage,reason,now+10
        self:record("feature."..feature,{stage=stage,detail=data},false)
    end
end
function hub:guard(key,fn,...)
    local began=os.clock()
    local ok,err=pcall(fn,...)
    self.metrics:observe(key,os.clock()-began)
    if not ok then self:report(key,err) end
    return ok
end
local io = {read = hub:api("readfile"), write = hub:api("writefile"),
    encode = function(value) return S.Http:JSONEncode(value) end,
    decode = function(value) return S.Http:JSONDecode(value) end}
hub.cfg, hub.configSource = Config.load(io)
function hub:report(key, message)
    self.errors[key] = (self.errors[key] or 0) + 1
    self.errorMessages[key] = tostring(message):sub(1,1500)
    if self.errors[key] <= 3 then
        warn("[VD HUB] " .. tostring(key) .. ": " .. tostring(message))
        self:record("hub.error",{key=tostring(key),message=self.errorMessages[key]:sub(1,512),stack={self.errorMessages[key]:sub(1,500),self.errorMessages[key]:sub(501,1000),self.errorMessages[key]:sub(1001,1500)},count=self.errors[key]},true)
    end
end
function hub:save()
    self.saveDue = nil
    local ok, reason = Config.save(io, self.cfg)
    self.dirty = not ok
    local changed = self.saveState ~= ok
    self.saveState = ok
    if self.ui then self.ui:setSaveState(ok and "Saved" or "Not saved · retry", not ok) end
    if not ok then
        self:report("settings", reason)
        if changed and self.ui then self.ui.toast("Settings could not be saved. Click the save indicator to retry.") end
    end
    return ok
end
function hub:get(keys)
    local value = self.cfg
    for _, key in ipairs(keys) do value = value[key] end
    return value
end
function hub:set(keys, value, deferred)
    local cursor = self.cfg
    for i = 1, #keys - 1 do cursor = cursor[keys[i]] end
    cursor[keys[#keys]] = value
    self.cfg = Config.sanitize(self.cfg)
    if self.inputs and (keys[1]=="menuVisible" or keys[1]=="assist") then
        if keys[1]=="menuVisible" then
            if self.shieldHoming and value==true then self.shieldHoming:release("MENU OPEN") end
            self.inputs:releaseAll("menu-transition")
        elseif value==false then self.inputs:releaseOwner(keys[2]) end
    end
    if keys[1]=="assist" and keys[2]=="shieldHoming" and value==false and self.shieldHoming then
        self.shieldHoming:release("DISABLED")
    end
    if not deferred then self:record("setting",{path = table.concat(keys,"."),value = value},false) end
    self.dirty = true
    if deferred then
        self.saveDue = os.clock() + .3
        if self.ui then self.ui:setSaveState("Saving…", false) end
    else self:save() end
    if self.ui then self.ui:refresh() end
    if self.visuals then self.visuals.next = 0 end
end
function hub:isFocused()
    local probe = self:api("isrbxactive") or self:api("isgameactive")
    if probe then
        local ok, value = pcall(probe)
        if ok and type(value) == "boolean" then return value end
    end
    return self.focused
end
function hub:roundActive()
    local character=self.player.Character
    if not character or not character.Parent or self.player:GetAttribute("spectate") or self.player:GetAttribute("IsDead")
        or self.player:GetAttribute("HasEscaped") or self.player:GetAttribute("RankedFinishOrder") then return false end
    local humanoid=character:FindFirstChildOfClass("Humanoid")
    if not humanoid or humanoid.Health<=0 then return false end
    if not Rules.role(self.player) then return false end
    if S.Replicated:GetAttribute("RoundInProgress") == false then return false end
    return character:GetAttribute("RoundScriptsActive") == true or character:HasTag("PlayingRound")
end
function hub:module(names,root)
    local object = root or S.Replicated:FindFirstChild("Modules")
    for name in names:gmatch("[^.]+") do object = object and object:FindFirstChild(name) end
    if not self.active or not object or not object:IsA("ModuleScript") then return nil end
    local record = self.modules[names]
    if record and record.object == object then return record.value end
    local ok, value = pcall(require, object)
    if not self.active then return nil end
    if ok and type(value) == "table" then self.modules[names] = {object = object, value = value} return value end
    self:report("module:" .. names, ok and "Unexpected module value" or value)
end
function hub:canEnable(keys, wanted)
    if not wanted or keys[1] ~= "assist" then return true end
    if not self.assist then return false, "Assistance is preparing. Try again in a moment." end
    local name, cap = keys[2], self.assist.capabilities
    if name == "gun" or name == "noFall" then
        if not self:roundActive() then return true end
        return name=="gun" and cap.gun==true or name=="noFall" and cap.haste==true, "Native item / movement support is still preparing."
    end
    if name == "flashlight" then
        -- Users can preconfigure flashlight assistance before the match has
        -- loaded native item modules. Live availability is still checked
        -- below when a round is active; this only saves their preference.
        if not self:roundActive() then return true end
        return cap.flashFacing == true, "Flashlight support is unavailable or still preparing."
    end
    if name == "haste" or name == "fastVault" then
        if not self:roundActive() then return true end
        return cap[name] == true, "Movement support is unavailable or still preparing."
    end
    if name == "pallet" and not self:roundActive() then return true end
    if name == "pallet" then return self.pallet and self.pallet.capable == true, "Pallet support is unavailable or still preparing." end
    if name=="parry" then return true end -- Item-aware support waits quietly for the dagger.
    if name == "skillCheck" then
        local supported = S.VirtualInput ~= nil or (self:api("keypress") and self:api("keyrelease"))
        return not not supported, "This executor needs a working keyboard input API."
    end
    return true
end
function hub:writeOwned(object, key, value)
    local fields = self.owned[object]
    if not fields then fields = {} self.owned[object] = fields end
    local record = fields[key]
    if not record then record = {original = object[key]} fields[key] = record end
    if object[key] ~= value then object[key] = value end
    record.last = value
end
function hub:restoreOwned(object, key)
    local fields = self.owned[object]
    local record = fields and fields[key]
    if not record then return end
    pcall(function() if object[key] == record.last then object[key] = record.original end end)
    fields[key] = nil
    if not next(fields) then self.owned[object] = nil end
end
function hub:cameraStep()
    local camera = S.Workspace.CurrentCamera
    if not camera then return end
    if self.lastOwnedCamera and self.lastOwnedCamera ~= camera then self:restoreOwned(self.lastOwnedCamera, "FieldOfView") end
    self.lastOwnedCamera = camera
    if not self:roundActive() or camera.CameraType == Enum.CameraType.Scriptable or not self.camera or not self.camera:canApply() then
        self:restoreOwned(player,"CameraMaxZoomDistance")
        self:restoreOwned(camera,"FieldOfView")
        return
    end
    if self.cfg.camera.zoom then self:writeOwned(player, "CameraMaxZoomDistance", math.max(player.CameraMinZoomDistance, self.cfg.camera.zoomDistance)) self:cover("camera.zoom","applied",{maximum=player.CameraMaxZoomDistance})
    else self:restoreOwned(player, "CameraMaxZoomDistance") end
    local native, modules = self.assist and self.assist.native, self.assist and self.assist.modules
    local fovModule = modules and modules.fov
    local override = native and native.override and native.override(fovModule)
    local tweening = native and native.tween and native.tween(fovModule)
    local aiming = player:GetAttribute("TofAimZoom") == true or (self.assist and self.assist.flashPart ~= nil) or override
    if self.cfg.camera.fov then
        if not self.cfg.camera.preserveAim or (not aiming and not tweening) then
            self:writeOwned(camera, "FieldOfView", self.cfg.camera.fovValue)
            self:cover("camera.fov","applied",{fov=camera.FieldOfView})
        else self:restoreOwned(camera,"FieldOfView") end
    else self:restoreOwned(camera, "FieldOfView") end
end
function hub:queueTeleport()
    if self.teleportQueued or boot.unloaded then return end
    local queue = self:api("queue_on_teleport") or self:api("queueonteleport")
    if not queue and type(env.syn) == "table" then queue = env.syn.queue_on_teleport end
    if not queue then return end
    local source=Bootstrap.make(env.VEXED_VD_RELEASE)
    if not source then self:record("bootstrap.teleport-unavailable",{reason="immutable-release-metadata-missing"},true) return end
    local ok = pcall(queue, source)
    if ok then self.teleportQueued = true end
end
local menuAction, captureAction = "VexedVD_MenuKey", "VexedVD_CaptureKey"
function hub:bindMenuKey()
    S.Actions:UnbindAction(menuAction)
    local ok, key = pcall(function() return Enum.KeyCode[self.cfg.menuKey] end)
    if not ok or not key or key == Enum.KeyCode.Unknown or key==Enum.KeyCode.LeftControl or key==Enum.KeyCode.LeftAlt then
        key = Enum.KeyCode.RightShift
        self:set({"menuKey"}, "RightShift")
    end
    S.Actions:BindActionAtPriority(menuAction, function(_, state)
        if not self.active or not self.ui or self.ui.capturing or S.Input:GetFocusedTextBox() then return Enum.ContextActionResult.Pass end
        if state == Enum.UserInputState.Begin then self.ui:setVisible(not self.ui.window.Visible) end
        return Enum.ContextActionResult.Sink
    end, false, 4000, key)
end
function hub:GetReport()
    return {version = self.version, build=self.build, running = self.active, settings_source = self.configSource,
        capabilities = self.assist and self.assist.capabilities, actions = self.assist and self.assist.stats,
        highlights = self.visuals and self.visuals.highlightCount, errors = self.errors, errorMessages = self.errorMessages,
        parry=self.parry and self.parry.stats,shieldSteer=self.shieldSteer and self.shieldSteer.stats,
        shieldHoming=self.shieldHoming and self.shieldHoming:status(),
        shieldCharge=self.shieldCharge and self.shieldCharge:status(),
        shieldGuide=self.shieldGuide and self.shieldGuide:status(),
        shieldPickup=self.shieldPickup and self.shieldPickup:status(),
        abyssCrouch=self.abyssCrouch and self.abyssCrouch:status(),
        coverage=self.coverage,
        performance=self.metrics:snapshot(),input=self.inputs and self.inputs.stats,
        pallet = self.pallet and self.pallet.stats, palletSupported = self.pallet and self.pallet.capable == true, cameraInputSupported = self.camera and self.camera.ready == true, roundActive = self:roundActive(), uiHost = self.ui and self.ui.host.ClassName, diagnostic = self.recorder and {manifest = self.recorder.manifest,bytes = self.recorder.bytes,storage = self.recorder.storage,dropped = self.recorder.dropped,failures = self.recorder.failures,
            backoff = self.recorder.backoff,events = self.recorder.events,queue = #self.recorder.queue,
            stepSeconds = self.recorder.cpu,recordSeconds = self.recorder.recordCpu,flushSeconds = self.recorder.flushSeconds,
            maxStepSeconds = self.recorder.maxCpu,maxFlushSeconds = self.recorder.maxFlushSeconds}}
end
function hub:Destroy(reason)
    if not self.active then return end
    self.active=false
    reason=reason or "unload"
    if reason~="reexecute" then boot.unloaded=true end
    if self.inputs then self.inputs:releaseAll(reason) end
    if self.ui then pcall(self.ui.finishInteractions,self.ui) end
    pcall(self.save,self)
    if self.pallet then pcall(self.pallet.finishAttempt,self.pallet,reason) end
    self.scope:destroy()
    local objects={}
    for object in pairs(self.owned) do objects[#objects+1]=object end
    for _,object in ipairs(objects) do
        local keys={}
        for key in pairs(self.owned[object]) do keys[#keys+1]=key end
        for _,key in ipairs(keys) do self:restoreOwned(object,key) end
    end
    if self.recorder then
        self:record("performance.final",self.metrics:snapshot(),true)
        pcall(self.recorder.finish,self.recorder,reason)
    end
    table.clear(self.modules)
    self.ui,self.visuals,self.assist=nil,nil,nil
end
hub.scope:add(function() S.Actions:UnbindAction(menuAction) S.Actions:UnbindAction(captureAction) end)
local ok, failure = xpcall(function()
    hub.recorder = Recorder.mount(hub)
    hub.inputs=Inputs.mount(hub)
    hub.ui = Ui.mount(hub,Config)
    hub.cursor = Cursor.mount(hub)
    hub.cursor:step()
    hub.camera = Camera.mount(hub)
    hub.visuals = Visuals.mount(hub)
    hub.assist = Assist.mount(hub)
    hub.pallet = Pallet.mount(hub)
    hub.evidence=Evidence.mount(hub)
    hub.parry=Parry.mount(hub)
    hub.shieldSteer=ShieldSteer.mount(hub)
    hub.shieldHoming=ShieldHoming.mount(hub)
    -- Helpers share this compiled release and lifecycle; no runtime source downloads.
    hub.shieldCharge=ShieldMotion.mount(hub)
    hub.shieldGuide=ShieldGuide.mount(hub)
    hub.shieldPickup=ShieldPickup.mount(hub)
    hub.abyssCrouch=AutoCrouch.mount(hub)
    for name,on in pairs(hub.cfg.assist) do if type(on)=="boolean" then hub:cover(name,on and "not-yet-observed" or "disabled") end end
    for name,on in pairs(hub.cfg.camera) do if type(on)=="boolean" then hub:cover("camera."..name,on and "configured" or "disabled") end end
    hub.scope:connect(S.Input.WindowFocused, function() hub.focused = true end)
    hub.scope:connect(S.Input.WindowFocusReleased, function()
        hub.focused = false
        hub.assist:release()
        hub.ui:finishInteractions()
        if hub.dirty then hub:save() end
    end)
    hub.scope:connect(S.Input.InputBegan, function() hub.focused = true end)
    hub:bindMenuKey()
    S.Actions:BindActionAtPriority(captureAction, function(_, state, input)
        if not hub.active or not hub.ui.capturing then return Enum.ContextActionResult.Pass end
        if state == Enum.UserInputState.Begin then
            hub.ui.capturing = false
            if input.KeyCode==Enum.KeyCode.LeftControl then
                hub.ui.toast("Left Ctrl is reserved for crouch. The menu key is unchanged.")
            elseif input.KeyCode==Enum.KeyCode.LeftAlt then
                hub.ui.toast("Left Alt is reserved for shield pursuit. The menu key is unchanged.")
            elseif input.KeyCode ~= Enum.KeyCode.Unknown and input.KeyCode ~= Enum.KeyCode.Escape then
                hub:set({"menuKey"}, input.KeyCode.Name) hub:bindMenuKey()
            end
            hub.ui:refresh()
        end
        return Enum.ContextActionResult.Sink
    end, false, 4500, Enum.UserInputType.Keyboard)
    local renderName = "VexedVD_Render"
    local function prepareModules()
        if not hub:roundActive() then return end
        if hub.assist.moduleTask or (hub.assist.modulesReady and hub.pallet.capable and hub.camera.ready and hub.shieldGuide.config) then return end
        hub.assist.moduleTask = true
        local owner,camera,pallet,parry,guide=hub.assist,hub.camera,hub.pallet,hub.parry,hub.shieldGuide
        task.spawn(function()
            if not hub.active or not hub.scope.alive then owner.moduleTask=false return end
            hub:guard("assistance-modules",owner.mountModules,owner)
            if not hub.active then owner.moduleTask=false return end
            hub:guard("camera-input",camera.mountModule,camera)
            if not hub.active then owner.moduleTask=false return end
            hub:guard("pallet-modules",pallet.mountModules,pallet)
            if hub.active then hub:guard("parry-modules",parry.mountModule,parry) end
            if hub.active then hub:guard("shield-guide-module",guide.mountModule,guide) end
            owner.moduleTask=false
        end)
    end
    S.Run:BindToRenderStep(renderName, Enum.RenderPriority.Last.Value + 5, function(delta)
        if not hub.active then return end
        local now=os.clock()
        hub:guard("menu-cursor",hub.ui.updateMouse,hub.ui)
        hub:guard("camera",hub.cameraStep,hub)
        if hub.ui and now>=(hub.nextQHudDraw or 0) then
            hub.nextQHudDraw=now+.08
            hub:guard("shield-q-hud",hub.ui.updateHomingHud,hub.ui)
            hub:guard("shield-timing-hud",hub.ui.updateTimingHud,hub.ui)
        end
        -- Tight controls stay frame-synchronous. Text/status redraw is throttled.
        if hub.shieldCharge and now>=(hub.nextShieldDraw or 0) then
            hub.nextShieldDraw=now+.05
            hub:guard("shield-gui",hub.shieldCharge.draw,hub.shieldCharge,now)
        end
        hub:guard("skill",hub.assist.skill,hub.assist,delta,now)
        hub:guard("flashlight",hub.assist.flashlightStep,hub.assist)
    end)
    hub.scope:add(function() S.Run:UnbindFromRenderStep(renderName) end)
    hub.scope:connect(S.Run.Heartbeat, function(delta)
        local now = os.clock()
        hub.metrics:frame(delta)
        if hub.inputs then
            hub.inputs:retryPending(now)
            if (hub.inputBlocked or hub.cfg.menuVisible or not hub:isFocused() or not hub:roundActive()) and next(hub.inputs.slots) then
                hub.inputs:releaseAll("input-unavailable",false)
            end
        end
        if hub.dirty and hub.saveDue and now >= hub.saveDue then hub:save() end
        hub:guard("visuals",hub.visuals.step,hub.visuals,now)
        hub:guard("aim-outcome",hub.assist.observeOutcome,hub.assist,now)
        hub:guard("evidence",hub.evidence.step,hub.evidence,now)
        hub:guard("pallet",hub.pallet.step,hub.pallet,now)
        hub:guard("parry",hub.parry.step,hub.parry,now)
        hub:guard("shieldSteer",hub.shieldSteer.step,hub.shieldSteer,now)
        if hub.shieldCharge then hub:guard("shieldCharge",hub.shieldCharge.step,hub.shieldCharge,now) end
        if hub.shieldGuide then hub:guard("shieldGuide",hub.shieldGuide.step,hub.shieldGuide,now) end
        if hub.shieldPickup then hub:guard("shieldPickup",hub.shieldPickup.step,hub.shieldPickup,now) end
        if hub.abyssCrouch then hub:guard("abyssCrouch",hub.abyssCrouch.step,hub.abyssCrouch,now) end
        hub:guard("recorder",hub.recorder.step,hub.recorder,now,delta)
        if hub.ui and hub.ui.window.Visible and now>=(hub.ui.lastLive or 0) then
            hub.ui.lastLive=now+.25
            hub:guard("ui-live",hub.ui.updateLive,hub.ui)
        end
        if now >= hub.nextMaintenance then
            hub.nextMaintenance = now + 1
            hub:guard("aim-remotes",hub.assist.refreshRemotes,hub.assist)
            hub:guard("aim-network",hub.assist.mountNetwork,hub.assist)
            hub:guard("pallet-remotes",hub.pallet.refreshRemotes,hub.pallet)
            hub:guard("slow-events",hub.evidence.observeSlows,hub.evidence)
            hub:guard("parry-remotes",hub.parry.remotes,hub.parry)
            if now>=(hub.nextPerformance or 0) then
                hub.nextPerformance=now+15
                hub:record("performance.summary",hub.metrics:snapshot(),false)
            end
            if not hub.parry.capable then hub:guard("parry-modules",hub.parry.mountModule,hub.parry) end
            prepareModules()
            local camera = S.Workspace.CurrentCamera
            if camera and camera.ViewportSize ~= hub.lastViewport then hub.lastViewport = camera.ViewportSize hub.ui:fit() end
        end
    end)
    hub.scope:connect(player.OnTeleport, function(state)
        if hub.inputs then hub.inputs:releaseAll("teleport") end
        hub:save()
        hub:record("teleport",{state = tostring(state)},true)
        hub.recorder:flush("teleport-checkpoint")
        if state == Enum.TeleportState.Started or state == Enum.TeleportState.InProgress then hub:queueTeleport() end
    end)
    hub:queueTeleport()
    prepareModules()
end, function(err) return tostring(err) .. "\n" .. debug.traceback() end)
if not ok then
    hub:report("startup", failure)
    hub:Destroy("startup-failed")
    return hub
end
print("[VD HUB] " .. hub.version .. " ready. " .. hub.cfg.menuKey .. " opens the menu. Settings save automatically.")
return hub

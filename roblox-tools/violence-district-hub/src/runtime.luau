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
local hub = {version = "2.0.0-rc.26", build="20261203d", active = true, S = S, player = player, env = env, scope = Scope.new(),coverage={},inputBlocked=false,
    errors = {}, errorMessages = {}, modules = {}, owned = {}, nextMaintenance = 0, lastViewport = nil, focused = false, dirty = false}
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
    local args=table.pack(...)
    local ok,err=xpcall(function() return fn(table.unpack(args,1,args.n)) end,function(e) return tostring(e).."\n"..debug.traceback() end)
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
    if not Rules.role(self.player) then return false end
    if S.Replicated:GetAttribute("RoundInProgress") == false then return false end
    return character:GetAttribute("RoundScriptsActive") == true or character:HasTag("PlayingRound")
end
function hub:module(names,root)
    local object = root or S.Replicated:FindFirstChild("Modules")
    for name in names:gmatch("[^.]+") do object = object and object:FindFirstChild(name) end
    if not object or not object:IsA("ModuleScript") then return nil end
    local record = self.modules[names]
    if record and record.object == object then return record.value end
    local ok, value = pcall(require, object)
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
        if not self:roundActive() then return cap.network == true,"The executor aim hook is unavailable." end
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
        if not self.cfg.camera.preserveAim or (not aiming and not tweening) then self:writeOwned(camera, "FieldOfView", self.cfg.camera.fovValue) self:cover("camera.fov","applied",{fov=camera.FieldOfView}) end
    else self:restoreOwned(camera, "FieldOfView") end
end
function hub:queueTeleport()
    if self.teleportQueued or boot.unloaded then return end
    local queue = self:api("queue_on_teleport") or self:api("queueonteleport")
    if not queue and type(env.syn) == "table" then queue = env.syn.queue_on_teleport end
    if not queue then return end
    local ok = pcall(queue, Bootstrap.source)
    if ok then self.teleportQueued = true end
end
local menuAction, captureAction = "VexedVD_MenuKey", "VexedVD_CaptureKey"
function hub:bindMenuKey()
    S.Actions:UnbindAction(menuAction)
    local ok, key = pcall(function() return Enum.KeyCode[self.cfg.menuKey] end)
    if not ok or not key or key == Enum.KeyCode.Unknown then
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
        shieldCharge=self.shieldCharge and self.shieldCharge:status(),
        abyssCrouch=self.abyssCrouch and self.abyssCrouch:status(),coverage=self.coverage,
        pallet = self.pallet and self.pallet.stats, palletSupported = self.pallet and self.pallet.capable == true, cameraInputSupported = self.camera and self.camera.ready == true, roundActive = self:roundActive(), uiHost = self.ui and self.ui.host.ClassName, diagnostic = self.recorder and {manifest = self.recorder.manifest,bytes = self.recorder.bytes,storage = self.recorder.storage,dropped = self.recorder.dropped,failures = self.recorder.failures,
            backoff = self.recorder.backoff,events = self.recorder.events,queue = #self.recorder.queue,
            stepSeconds = self.recorder.cpu,recordSeconds = self.recorder.recordCpu,flushSeconds = self.recorder.flushSeconds,
            maxStepSeconds = self.recorder.maxCpu,maxFlushSeconds = self.recorder.maxFlushSeconds}}
end
function hub:Destroy(reason)
    if not self.active then return end
    if self.ui then self.ui:finishInteractions() end
    self:save()
    if self.pallet then self.pallet:finishAttempt(reason or "unload") end
    if self.recorder then self.recorder:finish(reason or "unload") end
    self.active = false
    if reason ~= "reexecute" then boot.unloaded = true end
    self.scope:destroy()
    local objects = {}
    for object in pairs(self.owned) do objects[#objects + 1] = object end
    for _, object in ipairs(objects) do
        local keys = {}
        for key in pairs(self.owned[object]) do keys[#keys + 1] = key end
        for _, key in ipairs(keys) do self:restoreOwned(object, key) end
    end
    self.ui, self.visuals, self.assist = nil, nil, nil
end
hub.scope:add(function() S.Actions:UnbindAction(menuAction) S.Actions:UnbindAction(captureAction) end)
local ok, failure = xpcall(function()
    hub.recorder = Recorder.mount(hub)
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
    -- Isolated experimental module. If unavailable, retain every rc18 feature.
    do
        local okModule,moduleText=pcall(function()
            return game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/69cd1a736ba46d5b7e1b0be18aa665b403cbcc3f/roblox-tools/violence-district-shield-motion-rc25-module.lua")
        end)
        if okModule and type(moduleText)=="string" then
            local chunk,compileErr=loadstring(moduleText,"VD-shield-motion-rc25")
            if chunk then
                local loaded,ShieldCharge=pcall(chunk)
                if loaded and type(ShieldCharge)=="table" and type(ShieldCharge.mount)=="function" then
                    local ready,inst=pcall(ShieldCharge.mount,hub)
                    if ready then hub.shieldCharge=inst
                    else hub:report("shield-charge-module",inst) end
                else hub:report("shield-charge-module",ShieldCharge) end
            else hub:report("shield-charge-compile",compileErr) end
        else hub:report("shield-charge-fetch",okModule and "Unexpected module body" or moduleText) end
    end
    -- Exact-asset, killer-only crouch assist. No generic dash guessing,
    -- no hitbox/attribute writes and no server remotes.
    do
        local okModule,moduleText=pcall(function()
            return game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/4e219abf744b09078e6724676e22b4e7ee59affa/roblox-tools/violence-district-abysswalker-crouch-rc24-leftctrl-module.lua")
        end)
        if okModule and type(moduleText)=="string" then
            local chunk,compileError=loadstring(moduleText,"VD-Abysswalker-crouch-rc23")
            if chunk then
                local okPackage,AutoCrouch=pcall(chunk)
                if okPackage and type(AutoCrouch)=="table" and type(AutoCrouch.mount)=="function" then
                    local ready,inst=pcall(AutoCrouch.mount,hub)
                    if ready then hub.abyssCrouch=inst
                    else hub:report("abyss-crouch-mount",inst) end
                else hub:report("abyss-crouch-module",AutoCrouch) end
            else hub:report("abyss-crouch-compile",compileError) end
        else hub:report("abyss-crouch-fetch",okModule and "Unexpected module body" or moduleText) end
    end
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
            if input.KeyCode ~= Enum.KeyCode.Unknown and input.KeyCode ~= Enum.KeyCode.Escape then
                hub:set({"menuKey"}, input.KeyCode.Name) hub:bindMenuKey()
            end
            hub.ui:refresh()
        end
        return Enum.ContextActionResult.Sink
    end, false, 4500, Enum.UserInputType.Keyboard)
    local renderName = "VexedVD_Render"
    local function prepareModules()
        if not hub:roundActive() then return end
        if hub.assist.moduleTask or (hub.assist.modulesReady and hub.pallet.capable and hub.camera.ready) then return end
        hub.assist.moduleTask = true
        task.spawn(function()
            local owner = hub.assist
            if not owner then return end
            local ready, err = pcall(owner.mountModules, owner)
            local inputOk,inputErr = pcall(hub.camera.mountModule,hub.camera)
            if not inputOk then hub:report("camera-input",inputErr) end
            local palletOk,palletErr = pcall(hub.pallet.mountModules,hub.pallet)
            if not palletOk then hub:report("pallet-modules",palletErr) end
            hub:guard("parry-modules",hub.parry.mountModule,hub.parry)
            owner.moduleTask = false
            if not ready then hub:report("assistance-modules", err) end
        end)
    end
    S.Run:BindToRenderStep(renderName, Enum.RenderPriority.Last.Value + 5, function(delta)
        if not hub.active then return end
        local mouseOk, mouseErr = pcall(hub.ui.updateMouse, hub.ui)
        if not mouseOk then hub:report("menu-cursor", mouseErr) end
        local cameraOk, err = pcall(hub.cameraStep, hub)
        if not cameraOk then hub:report("camera", err) end
        if hub.shieldCharge then
            hub:guard("shield-charge-gui",hub.shieldCharge.draw,hub.shieldCharge,os.clock())
            if hub.ui and hub.ui.shieldStatusLabel then
                local report=hub.shieldCharge:status()
                hub.ui.shieldStatusLabel.Text="Shield: "..tostring(report.lastOutcome or report.stage):sub(1,85)
                hub.ui.shieldEvidenceLabel.Text=report.earlyServerFeedback
                    and "SERVER: sub-3s killerstun signal; confirm survivor release"
                    or ("SERVER: early stun unverified  |  client gate: "..(report.activeNativeGatePatched and "PATCHED" or "NOT CONFIRMED"))
                if hub.ui.shieldMotionLabel then
                    local observed=report.lastBurstFeedbackAge
                    local feedback=observed and string.format("%.2fs",observed) or "not observed"
                    hub.ui.shieldMotionLabel.Text=report.motionConfigured
                        and ("Motion: 3s ramp / 4s burst target  |  native: "..
                            tostring(report.nativeBurstConstantPatches or 0)..
                            "  | observed stop: "..feedback..
                            (report.burstVerifiedByServer and "  [4s OBSERVED]" or "  [UNVERIFIED]"))
                        or "Motion boost disabled: standard 4s ramp / 3s burst"
                end
                if hub.ui.shieldCooldownLabel then
                    local raw=report.serverCooldownValue
                    hub.ui.shieldCooldownLabel.Text=type(raw)=="number"
                        and ("Server Riot Shield cooldown: "..string.format("%.0f",raw).."s (native response)")
                        or "Cooldown: 50s in-game description  |  server feedback pending"
                end
            end
        end
        if hub.ui.abyssStatusLabel then
            local crouch=hub.abyssCrouch and hub.abyssCrouch:status()
            if crouch then
                hub.ui.abyssStatusLabel.Text=crouch.correctMorph
            and ("Abysswalker: "..tostring(crouch.state):sub(1,64)..
                " | crouches: "..tostring(crouch.stats.crouched))
            or "Auto-crouch dormant: no Abysswalker killer"
            else
                hub.ui.abyssStatusLabel.Text="Auto-crouch module unavailable (check hub errors)"
            end
        end
        local skillOk, skillErr = pcall(hub.assist.skill, hub.assist, delta, os.clock())
        if not skillOk then hub:report("skill", skillErr) end
        local flashOk, flashErr = pcall(hub.assist.flashlightStep, hub.assist)
        if not flashOk then hub:report("flashlight", flashErr) end
    end)
    hub.scope:add(function() S.Run:UnbindFromRenderStep(renderName) end)
    hub.scope:connect(S.Run.Heartbeat, function(delta)
        local now = os.clock()
        if hub.dirty and hub.saveDue and now >= hub.saveDue then hub:save() end
        local good, err = pcall(hub.visuals.step, hub.visuals, now)
        if not good then hub:report("visuals", err) end
        pcall(hub.assist.observeOutcome,hub.assist,now)
        hub:guard("evidence",hub.evidence.step,hub.evidence,now)
        hub:guard("pallet",hub.pallet.step,hub.pallet,now)
        hub:guard("parry",hub.parry.step,hub.parry,now)
        hub:guard("shieldSteer",hub.shieldSteer.step,hub.shieldSteer,now)
        if hub.shieldCharge then hub:guard("shieldCharge",hub.shieldCharge.step,hub.shieldCharge,now) end
        if hub.abyssCrouch then hub:guard("abyssCrouch",hub.abyssCrouch.step,hub.abyssCrouch,now) end
        hub:guard("recorder",hub.recorder.step,hub.recorder,now,delta)
        if hub.ui and hub.ui.window.Visible and now>=(hub.ui.lastLive or 0) then
            hub.ui.lastLive=now+.75
            hub:guard("ui-live",hub.ui.updateLive,hub.ui)
        end
        if now >= hub.nextMaintenance then
            hub.nextMaintenance = now + 1
            hub.assist:refreshRemotes()
            hub.assist:mountNetwork()
            hub.pallet:refreshRemotes()
            hub.evidence:observeSlows() hub.parry:remotes()
            if not hub.parry.capable then hub:guard("parry-modules",hub.parry.mountModule,hub.parry) end
            prepareModules()
            local camera = S.Workspace.CurrentCamera
            if camera and camera.ViewportSize ~= hub.lastViewport then hub.lastViewport = camera.ViewportSize hub.ui:fit() end
        end
    end)
    hub.scope:connect(player.OnTeleport, function(state)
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

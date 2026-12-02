-- Mouse ownership is independent of GuiButton.Modal (which changes native mouse behaviour).
local Cursor = {}
function Cursor.mount(hub)
    local S, scope = hub.S, hub.scope:child()
    local self = {open = false, held = false, nativeEmote = false, nextScan = 0, nativeModal = false}
    local input = S.Input
    local function gameplay()
        local character = hub.player.Character
        if not character or not character.Parent or hub.player:GetAttribute("IsDead") or hub.player:GetAttribute("HasEscaped")
            or hub.player:GetAttribute("spectate") then return false end
        local camera = S.Workspace.CurrentCamera
        if camera and camera.CameraType == Enum.CameraType.Scriptable then return false end
        local smooth = character:FindFirstChild("SmoothCamera")
        local interact = character:FindFirstChild("CheckInterractable")
        return character:GetAttribute("RoundScriptsActive") == true or character:HasTag("PlayingRound")
            or (smooth ~= nil and smooth.Enabled ~= false)
            or (Rules.role(hub.player) ~= nil and interact ~= nil and interact.Enabled ~= false)
    end
    self.gameplay = gameplay
    local function nativeMenu(ignoreHubText)
        if S.Gui and S.Gui.MenuIsOpen then return true end
        local focused = input:GetFocusedTextBox()
        if focused and not (ignoreHubText and hub.ui and focused:IsDescendantOf(hub.ui.gui)) then return true end
        if self.nativeEmote then return true end
        -- Only the small set of actual native modal controls is retained.
        for button in pairs(self.modals) do
            if not button.Parent then self.modals[button] = nil
            elseif button.Modal then
                local node, visible = button, true
                while node and node ~= hub.player do
                    if node:IsA("GuiObject") and not node.Visible then visible = false break end
                    if node:IsA("LayerCollector") and not node.Enabled then visible = false break end
                    node = node.Parent
                end
                if visible then return true end
            end
        end
        return false
    end
    self.nativeMenu = nativeMenu
    self.modals = setmetatable({}, {__mode = "k"})
    local pg = hub.player:FindFirstChildOfClass("PlayerGui")
    local function inspect(object)
        if object:IsA("GuiButton") and object.Modal and not (hub.ui and object:IsDescendantOf(hub.ui.gui)) then self.modals[object] = true end
    end
    if pg then
        for _, object in ipairs(pg:GetDescendants()) do inspect(object) end
        scope:connect(pg.DescendantAdded, inspect)
    end
    -- Refresh GUI modal membership infrequently; no world scan or per-frame descendants walk.
    local function refreshModals(now)
        if now < self.nextScan then return end
        self.nextScan = now + 2
        if pg then for _, object in ipairs(pg:GetDescendants()) do inspect(object) end end
    end
    local function write(behavior, icon)
        if input.MouseBehavior ~= behavior then input.MouseBehavior = behavior end
        if input.MouseIconEnabled ~= icon then input.MouseIconEnabled = icon end
        self.lastBehavior, self.lastIcon = behavior, icon
    end
    function self:release()
        if not self.held then return end
        self.held = false
        if nativeMenu() then
            -- Native UI owns the pointer now. Never restore a game lock over it.
            if input.MouseBehavior == self.lastBehavior then input.MouseBehavior = Enum.MouseBehavior.Default end
            if input.MouseIconEnabled == self.lastIcon then input.MouseIconEnabled = true end
        elseif gameplay() then
            write(Enum.MouseBehavior.LockCenter, false)
        else
            if input.MouseBehavior == self.lastBehavior then input.MouseBehavior = self.originalBehavior end
            if input.MouseIconEnabled == self.lastIcon then input.MouseIconEnabled = self.originalIcon end
        end
    end
    function self:cameraHold()
        local camera = S.Workspace.CurrentCamera
        return hub.active and hub.ui and hub.ui.window.Visible and hub:isFocused()
            and camera and camera.CameraType ~= Enum.CameraType.Scriptable and not nativeMenu(true)
            and input:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
    end
    function self:step()
        refreshModals(os.clock())
        local open = hub.active and hub.ui and hub.ui.window.Visible
        if open then
            if not self.held then
                self.originalBehavior, self.originalIcon = input.MouseBehavior, input.MouseIconEnabled
                self.held = true
            end
            local looking = self:cameraHold() == true
            if hub.ui.setCameraLooking then hub.ui:setCameraLooking(looking) end
            if looking then write(gameplay() and Enum.MouseBehavior.LockCenter or Enum.MouseBehavior.LockCurrentPosition,false)
            else write(Enum.MouseBehavior.Default,true) end
        else
            if hub.ui and hub.ui.setCameraLooking then hub.ui:setCameraLooking(false) end
            self:release()
            -- The game's camera utility can cache a temporary unlocked state. Reassert
            -- its documented round lock while playing, but yield to native UI/focus.
            if hub.active and hub:isFocused() and not nativeMenu() and gameplay() then
                write(Enum.MouseBehavior.LockCenter, false)
            end
        end
        if open ~= self.open then
            self.open = open
            hub:record("cursor.transition", {open = open, gameplay = gameplay(), nativeMenu = nativeMenu(),
                behavior = tostring(input.MouseBehavior), icon = input.MouseIconEnabled}, true)
        end
    end
    local function emote(inputObject, down)
        local keys = hub.assist and hub.assist.modules.keybinds
        if keys and type(keys.matches) == "function" then
            local ok, matched = pcall(keys.matches, "emote", inputObject)
            if ok and matched then self.nativeEmote = down end
        end
    end
    scope:connect(input.InputBegan, function(object, processed)
        if not processed then emote(object,true) end
        if object.UserInputType == Enum.UserInputType.MouseButton2 then self:step() end
    end)
    scope:connect(input.InputEnded, function(object)
        emote(object,false)
        if object.UserInputType == Enum.UserInputType.MouseButton2 then self:step() end
    end)
    scope:connect(input.WindowFocusReleased, function() self.nativeEmote = false end)
    scope:add(function() self:release() end)
    return self
end
return Cursor

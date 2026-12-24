-- Read-only handoff to native names. No distance guess and no native GUI writes.
local Nameplates = {}

local function belongs(node, ancestor)
    for _ = 1, 24 do
        if node == ancestor then return true end
        node = node and node.Parent
        if not node then return false end
    end
    return false
end

local function visibleText(label, board)
    if label.Text == "" or label.TextTransparency >= 0.99 then return false end
    local node = label
    for _ = 1, 24 do
        if node == board then return true end
        if not node then return false end
        if node:IsA("GuiObject") and not node.Visible then return false end
        if node:IsA("CanvasGroup") and node.GroupTransparency >= 0.99 then return false end
        node = node.Parent
    end
    return false
end

function Nameplates.new(ctx)
    local boards, characters = {}, setmetatable({}, {__mode = "k"})
    local function consider(node)
        if node:IsA("BillboardGui") and node:GetAttribute("Owner") ~= Core.OWNER then boards[node] = true end
    end
    for _, node in ctx.guiParent:GetDescendants() do consider(node) end
    ctx.scope:connect(ctx.guiParent.DescendantAdded, consider)
    ctx.scope:connect(ctx.guiParent.DescendantRemoving, function(node) boards[node] = nil end)
    ctx.scope:add(function() table.clear(boards); table.clear(characters) end)
    local ray = RaycastParams.new()
    ray.FilterType = Enum.RaycastFilterType.Exclude

    local function clearView(camera, position, character)
        ray.FilterDescendantsInstances = {ctx.player.Character,
            ctx.vehicle.current and ctx.vehicle.current.car}
        local delta = position - camera.CFrame.Position
        if delta.Magnitude < 0.01 then return true end
        local hit = ctx.services.Workspace:Raycast(camera.CFrame.Position, delta, ray)
        return not hit or belongs(hit.Instance, character)
    end

    local function inView(camera, position)
        local point, onScreen = camera:WorldToViewportPoint(position)
        return onScreen and point.Z > 0
    end

    local function boardVisible(board, group, camera)
        if board:GetAttribute("Owner") == Core.OWNER or not board.Parent or not board.Enabled then return false end
        local anchor = board.Adornee or board.Parent
        if not belongs(anchor, group.character) then return false end
        local position = if anchor:IsA("Attachment") then anchor.WorldPosition
            elseif anchor:IsA("BasePart") then anchor.Position else nil
        if not position or not inView(camera, position) then return false end
        local distance = (position - camera.CFrame.Position).Magnitude
        if board.MaxDistance > 0 and distance > board.MaxDistance then return false end
        local node = board.Parent
        while node and node ~= ctx.guiParent and node ~= group.character do
            if node:IsA("ScreenGui") and not node.Enabled then return false end
            if node:IsA("GuiObject") and not node.Visible then return false end
            node = node.Parent
        end
        -- A stars-only WantedBillboard is not a native name label.
        local found = false
        for i, child in board:GetDescendants() do
            if i > 64 then break end
            if (child:IsA("TextLabel") or child:IsA("TextButton")) and visibleText(child, board) then
                local text = string.gsub(child.Text, "<[^>]->", "")
                local username, display = group.player.Name, group.player.DisplayName
                if string.find(text, username, 1, true)
                    or (type(display) == "string" and display ~= "" and string.find(text, display, 1, true)) then
                    found = true; break
                end
            end
        end
        return found and (board.AlwaysOnTop or clearView(camera, position, group.character))
    end

    local api = {}
    function api:visible(group, now)
        if not ctx.config.hideNativeTags then return false end
        local camera = ctx.services.Workspace.CurrentCamera
        local character, humanoid = group.character, group.humanoid
        if not camera or not character or not character.Parent or not humanoid or humanoid.Health <= 0 then return false end
        local cached = characters[character]
        if not cached or now >= cached.nextScan then
            cached = {nextScan = now + 1, boards = {}}
            -- Character-only refresh, capped traversal; never scan Workspace.
            local pending = {character}
            local visited = 0
            while #pending > 0 and visited < 256 do
                local parent = table.remove(pending)
                for _, child in parent:GetChildren() do
                    visited += 1
                    if visited > 256 then break end
                    if child:IsA("BillboardGui") then table.insert(cached.boards, child)
                    else table.insert(pending, child) end
                end
            end
            characters[character] = cached
        end
        for _, board in cached.boards do if boardVisible(board, group, camera) then return true end end
        local checked = 0
        for board in pairs(boards) do
            checked += 1
            if checked > 256 then break end
            if not board.Parent then boards[board] = nil
            elseif boardVisible(board, group, camera) then return true end
        end
        -- Standard Roblox humanoid names, including Viewer/Subject distance semantics.
        if humanoid.DisplayDistanceType == Enum.HumanoidDisplayDistanceType.None then return false end
        local head = character:FindFirstChild("Head")
        if not head or not head:IsA("BasePart") or head.Transparency >= 0.99 or head.LocalTransparencyModifier >= 0.99 then return false end
        local viewer = ctx.player.Character and ctx.player.Character:FindFirstChildOfClass("Humanoid")
        local subject = humanoid.DisplayDistanceType == Enum.HumanoidDisplayDistanceType.Subject
        local source = if subject or not viewer then humanoid else viewer
        local distance = (head.Position - camera.CFrame.Position).Magnitude
        if source.NameDisplayDistance <= 0 or distance > source.NameDisplayDistance or not inView(camera, head.Position) then return false end
        return humanoid.NameOcclusion == Enum.NameOcclusion.NoOcclusion or clearView(camera, head.Position, character)
    end
    return api
end

return Nameplates

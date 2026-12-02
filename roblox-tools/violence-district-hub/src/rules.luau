local Rules = {}
function Rules.mode(current, selected) return current == selected and 0 or selected end
function Rules.role(player)
    local ranked = player:GetAttribute("RankedRole")
    local team = player.Team and player.Team.Name
    if team == "Killer" then return "killer" end
    if team == "Survivors" then return "survivors" end
    if team then return nil end
    if ranked == "Killer" then return "killer" end
    if ranked == "Survivor" then return "survivors" end
end
function Rules.percent(value)
    if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then return nil end
    return tostring(math.floor(math.clamp(value, 0, 100) + .5)) .. "%"
end
function Rules.zombie(model, isPlayer)
    if isPlayer or not model:IsA("Model") or not model:FindFirstChildOfClass("Humanoid") then return false end
    local ancestor = model.Parent
    while ancestor do
        if ancestor:IsA("WorldModel") or ancestor:IsA("ViewportFrame") then return false end
        ancestor = ancestor.Parent
    end
    local name = string.lower(model.Name)
    local kind = string.lower(tostring(model:GetAttribute("NPCType") or model:GetAttribute("CreatureType") or ""))
    return name:match("^zombie[%s%d_%-]*$") ~= nil or model:GetAttribute("IsZombie") == true
        or model:GetAttribute("Zombie") == true or kind == "zombie" or model:HasTag("Zombie")
end
function Rules.skill(offset, previous, delta, speed)
    if type(offset) ~= "number" or offset ~= offset then return false end
    if offset >= 102 and offset <= 116 then return true end
    if offset >= 96 and offset < 102 then
        local advance = math.clamp(delta or 1 / 60, 0, .05) * (speed or 360 / 1.3)
        return offset + advance >= 102
    end
    return previous ~= nil and previous < 102 and offset > 116 and offset < 145
end
function Rules.text(category, object, player)
    if player then return player.Name end
    if category == "generators" then return Rules.percent(object:GetAttribute("RepairProgress")) or "GEN" end
    return ({pallets = "PALLET", windows = "WINDOW", hooks = "HOOK", exits = "EXIT", traps = "TRAP", zombies = "zombie"})[category] or ""
end
return Rules

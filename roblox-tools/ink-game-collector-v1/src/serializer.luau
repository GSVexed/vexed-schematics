-- Normalize arbitrary observations to the value shapes accepted by Roblox JSON.
-- Bytecode is already Base64 text and passes through without truncation.
local Serializer = {}
function Serializer.new(encode)
    local stats = {nonfinite_numbers = 0, invalid_utf8 = 0, mixed_tables = 0,
        cyclic_values = 0, unsupported_values = 0, depth_limits = 0}
    local function text(value)
        local ok, length = pcall(utf8.len, value)
        if ok and length then return value end
        stats.invalid_utf8 = stats.invalid_utf8 + 1
        return (string.gsub(value, "[\128-\255]", function(c)
            return string.format("\\x%02X", string.byte(c))
        end))
    end
    local function normalize(value, seen, depth)
        local kind = type(value)
        if kind == "nil" or kind == "boolean" then return value end
        if kind == "string" then return text(value) end
        if kind == "number" then
            if value == value and value ~= math.huge and value ~= -math.huge then return value end
            stats.nonfinite_numbers = stats.nonfinite_numbers + 1
            return value ~= value and "nan" or value > 0 and "infinity" or "-infinity"
        end
        if kind ~= "table" then
            stats.unsupported_values = stats.unsupported_values + 1
            return {capture_type = typeof(value), text = text(tostring(value))}
        end
        if seen[value] then
            stats.cyclic_values = stats.cyclic_values + 1
            return {capture_cycle = true}
        end
        if depth >= 32 then
            stats.depth_limits = stats.depth_limits + 1
            return {capture_depth_limit = true}
        end
        seen[value] = true
        local numeric, other, count, highest = false, false, 0, 0
        for key in pairs(value) do
            count = count + 1
            if type(key) == "number" and key >= 1 and key % 1 == 0 and key < math.huge then
                numeric = true
                highest = math.max(highest, key)
            else other = true end
        end
        local array = numeric and not other and count == highest
        local result = {}
        if array then
            for i = 1, count do result[i] = normalize(value[i], seen, depth + 1) end
        else
            if numeric then stats.mixed_tables = stats.mixed_tables + 1 end
            for key, item in pairs(value) do
                local name = type(key) == "string" and text(key) or text(tostring(key))
                result[name] = normalize(item, seen, depth + 1)
            end
        end
        seen[value] = nil
        return result
    end
    return function(value) return encode(normalize(value, {}, 0)) end, stats
end
return Serializer

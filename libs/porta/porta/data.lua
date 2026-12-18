-- Enforce the same plain-data boundary for direct calls, recordings and transports.
-- Copy only public records. Reject live objects and cycles before publication.
local Data = {}

local function scalar(value)
    local kind = type(value)
    if kind == "number" then return math.abs(value) < math.huge end
    return kind == "boolean" or kind == "string"
end

local function detach(value, seen, depth)
    if scalar(value) or value == nil then return value end
    assert(type(value) == "table" and not getmetatable(value), "expected a plain record")
    assert(depth < 64 and not seen[value], "cyclic or excessively deep record")
    seen[value] = true
    local out = {}
    for k, v in pairs(value) do
        assert(scalar(k), "expected a scalar key")
        out[k] = detach(v, seen, depth + 1)
    end
    seen[value] = nil
    return out
end

function Data.copy(value)
    return detach(value, {}, 0)
end

function Data.same(a, b)
    if a == b then return true end
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for k, v in pairs(a) do
        if not Data.same(v, b[k]) then return false end
    end
    for k in pairs(b) do
        if a[k] == nil then return false end
    end
    return true
end

return Data

-- Freeze the duration and public sampler contract. Property owners alone
-- can designate transitions, including after specialization or replacement.
local Handles = require("forma.foundation.handles")
local methods = {}
local wrap, read = Handles.family("Forma timing", methods)
local Timing = { read = read }

function Timing.new(spec)
    assert(type(spec) == "table" and not getmetatable(spec), "expected timing fields")
    for key in pairs(spec) do
        assert(key == "duration" or key == "sample", "unknown timing field " .. tostring(key))
    end
    local d = spec.duration
    assert(type(d) == "number" and d >= 0 and d < math.huge, "expected finite nonnegative duration")
    assert(type(spec.sample) == "function", "timing requires sample")
    return wrap { duration = d, sample = spec.sample }
end

function methods:describe()
    local spec = read(self)
    return { duration = spec.duration, sample = spec.sample }
end

function methods:extend(fields)
    local spec = self:describe()
    for key, value in pairs(fields) do spec[key] = value end
    return Timing.new(spec)
end

function Timing.merge(base, changes, path)
    if changes == nil then return base end
    assert(type(changes) == "table" and not getmetatable(changes), path .. ".transitions expects a table")
    local result = {}
    for key, spec in pairs(base or {}) do result[key] = spec end
    for key, spec in pairs(changes) do
        assert(spec == false or read(spec), path .. ".transitions." .. tostring(key) .. " expects timing")
        result[key] = spec or nil
    end
    return result
end

function Timing.check(node, path)
    for key in pairs(node.transitions or {}) do
        local field = path .. ".transitions." .. tostring(key)
        local rule = node.rules[key]
        assert(rule and rule.type == "number" and not rule.check, field .. " requires a numeric property")
        local input = node.inputs[key]
        assert(not input or not input.binding, field .. " belongs on the binding source")
    end
end

return Timing

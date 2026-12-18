-- Own property contracts and direct parent references. A binding must be valid
-- for every value its source permits, including values written after mounting.
local Handles = require("forma.foundation.handles")
local describe, descriptor = Handles.family("Forma property")
local reference, referenced = Handles.family("Forma reference")
local props = Handles.family("Forma properties", function(_, name)
    assert(type(name) == "string" and name ~= "", "expected a property name")
    return reference(name)
end)

local Properties = { props = props({}) }

local function finite(n)
    return type(n) == "number" and n == n and math.abs(n) < math.huge
end

function Properties.validate(rule, value, path)
    if rule.check then
        assert(rule.check(value), path .. " expects " .. rule.type)
        if rule.normalize then return rule.normalize(value) end
        return value
    end
    assert(type(value) == rule.type, path .. " expects " .. rule.type .. ", got " .. type(value))
    if rule.type == "number" then
        assert(finite(value), path .. " expects a finite number")
        if rule.min and value < rule.min then
            error(path .. " must be at least " .. rule.min .. ", got " .. value, 2)
        end
        if rule.max and value > rule.max then
            error(path .. " must be at most " .. rule.max .. ", got " .. value, 2)
        end
    end
    return value
end

function Properties.property(spec)
    assert(type(spec.type) == "string" and type(spec.check) == "function", "expected a named property check")
    assert(spec.normalize == nil or type(spec.normalize) == "function", "expected a normalizer")
    local rule = { type = spec.type, check = spec.check, default = spec.default, accepts = spec.accepts }
    rule.normalize = spec.normalize
    rule.default = Properties.validate(rule, rule.default, spec.type)
    return describe(rule)
end

function Properties.number(spec)
    assert(type(spec) == "table", "F.number expects a table")
    for key in pairs(spec) do
        assert(key == "min" or key == "max" or key == "default", "unknown number field " .. tostring(key))
    end
    local min, max = spec.min, spec.max
    assert(min == nil or finite(min), "number.min must be finite")
    assert(max == nil or finite(max), "number.max must be finite")
    assert(not min or not max or min <= max, "number.min exceeds max")
    local rule = { type = "number", min = min, max = max, default = spec.default }
    Properties.validate(rule, spec.default, "number.default")
    return describe(rule)
end

local function scalar(value, path)
    local kind = type(value)
    if descriptor(value) then return descriptor(value) end
    assert(kind == "number" or kind == "string" or kind == "boolean", path .. " expects a scalar default")
    local rule = { type = kind, default = value }
    Properties.validate(rule, value, path)
    return rule
end

Properties.rule = scalar
Properties.token, Properties.reference = Handles.family("Forma package reference")

local function hit_policy(value)
    return value == "presented" or value == "layout" or value == "none"
end

function Properties.schema(fields, path, projected)
    local dimension = { type = "number", min = 0, default = 0 }
    local rules = { width = dimension, height = dimension }
    if path == "layout" then rules.padding = dimension end
    if projected then
        rules.offset_x = { type = "number", default = 0 }
        rules.offset_y = { type = "number", default = 0 }
        rules.scale = { type = "number", min = 0, default = 1 }
        rules.hit = { type = "hit policy", default = "presented", check = hit_policy }
    end
    if fields == nil then return rules end
    assert(type(fields) == "table" and not getmetatable(fields), path .. ".properties expects a table")
    for name, value in pairs(fields) do
        assert(type(name) == "string" and name ~= "", "expected a property name")
        local reserved = rules[name] or name == "parts" or name == "children" or name == "transitions"
            or path == "layout" and name == "keyed"
        assert(not reserved, path .. "." .. name .. " is reserved")
        rules[name] = scalar(value, path .. "." .. name)
    end
    return rules
end

-- A binding is an explicit input even when its source uses a default.
function Properties.automatic(node, name, source)
    return (name == "width" or name == "height") and (node.kind ~= "visual" or node.measure ~= nil)
        and not node.inputs[name] and source == "default"
end

function Properties.input(rule, value, path, source)
    assert(rule, path .. " is an unknown property")
    local ref = Properties.reference(value)
    if ref then
        Properties.check_binding(ref.rule, rule, path, ref.path)
        return { reference = ref, source = source, token = value }
    end
    local binding = referenced(value)
    if binding then return { binding = binding, source = source } end
    value = Properties.validate(rule, value, path)
    return { value = value, source = source }
end

function Properties.check_binding(parent, target, path, name)
    assert(parent, path .. " refers to unknown parent property " .. name)
    if target.check and target.accepts and target.accepts == parent.type and not parent.check then return end
    local compatible = parent.type == target.type and parent.check == target.check and parent.normalize == target.normalize
    assert(compatible, path .. " cannot bind " .. parent.type .. " to " .. target.type)
    if target.min and (not parent.min or parent.min < target.min)
        or target.max and (not parent.max or parent.max > target.max) then
        error(path .. " cannot accept the full range of parent." .. name, 2)
    end
end

return Properties

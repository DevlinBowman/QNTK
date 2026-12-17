-- Keep package identity and typed references independent of mount lifetime.
-- Exports are ordinary definitions and can be specialized by any consumer.
local Handles = require("forma.foundation.handles")
local Properties = require("forma.authoring.properties")
local methods, read = {}
local wrap
wrap, read = Handles.family("Forma package", function(self, key)
    local p = read(self)
    if key == "name" or key == "values" then return p[key] end
    return methods[key] or p.exports[key]
end)
local Packages = { read = read }

function Packages.new(spec)
    assert(type(spec.name) == "string" and spec.name ~= "", "expected a package name")
    local fields = {}
    local values = Handles.family("Forma defaults", function(_, field)
        return assert(fields[field], spec.name .. " has no default " .. tostring(field))
    end)
    local package = wrap { name = spec.name, values = values({}), exports = {} }
    for name, descriptor in pairs(spec.defaults) do
        assert(type(name) == "string" and name ~= "", "expected a default name")
        local path = spec.name .. "." .. name
        local rule = Properties.rule(descriptor, path)
        local default = rule.default
        if spec.initial and spec.initial[name] ~= nil then
            default = Properties.validate(rule, spec.initial[name], path)
        end
        fields[name] = Properties.token { package = package, path = path, rule = rule, default = default }
    end
    for name in pairs(spec.initial or {}) do assert(fields[name], "unknown initial value " .. name) end
    return package
end

function methods:export(exports)
    local p = read(self)
    for name in pairs(exports) do
        assert(type(name) == "string" and self[name] == nil, "duplicate package export " .. tostring(name))
    end
    for name, value in pairs(exports) do p.exports[name] = value end
    return self
end

return Packages

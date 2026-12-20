-- Preserve the parent, requirements and exclusions of a declared concept
-- as separate references. Compile the checks from those same references.
local S = require("lua.symbol")
local a = require("lua.author")
local predicate = require("lua.standard.rulebook.predicate")
local allowed = {extends = true, inputs = true, requires = true, excludes = true, where = true}

return function(name, spec)
    if S.is(name, "Concept") then
        for key in pairs(spec) do
            assert(key == "where", "existing concept already owns " .. tostring(key))
        end
        return name, assert(spec.where, "expected concept predicate")
    end

    local fields = {}
    for key, value in pairs(spec) do
        assert(allowed[key], "unknown concept field " .. tostring(key))
        if key == "requires" or key == "excludes" then
            fields[key] = predicate.check(value)
        elseif key ~= "where" then
            fields[key] = value
        end
    end

    local concept = S.define("Concept", name, fields)
    if not fields.requires and not fields.excludes then
        return concept, assert(spec.where, "expected concept predicate")
    end

    local function check(item)
        local matches = predicate.restrict(concept, item, a.actor())
        if spec.where == nil then return matches end
        return predicate.combine(matches, spec.where(item))
    end

    return concept, check
end

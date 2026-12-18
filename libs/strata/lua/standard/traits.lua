-- Read the live predicates supplied by a rulebook. A suppressed trait
-- confers none of its properties, and overlapping restrictions accumulate.
local a=require("lua.author")
local T={}

function T.active(trait,subject)
    local active=a.invoke(trait,subject)
    if trait.suppressedBy then
        return a.both(active,a.negate(a.invoke(trait.suppressedBy,subject)))
    end
    return active
end

local function any(traits,property,value,subject)
    local found
    for _,trait in ipairs(traits or {}) do
        if trait[property]==value then
            local active=T.active(trait,subject)
            found=found and a.either(found,active) or active
        end
    end
    return found or false
end

function T.has(traits,property,subject)
    return any(traits,property,true,subject)
end

function T.prevents(traits,permission,subject)
    return any(traits,"prevents",assert(permission),subject)
end

return require("lua.authoring.arguments").exports("S.Traits.",T)

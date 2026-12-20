-- Apply a named classification or relationship to a subject. Only a
-- relationship consumes the perspective as a second participant.
local S = require("lua.symbol")
local a = require("lua.author")
local P = {}

function P.check(value)
    if S.is(value, "Concept") then return value end
    assert(S.is(value, "Relation"), "expected a declared Concept or Relation")
    assert(S.is(value.from, "Concept") and S.is(value.to, "Concept"),
        value.id .. " requires declared endpoints")
    return value
end

function P.arguments(predicate, origin, item)
    if S.is(predicate, "Relation") then return origin, item end
    return item
end

function P.test(predicate, origin, item)
    return predicate(P.arguments(predicate, origin, item))
end

function P.combine(previous, test)
    assert(test ~= nil, "missing filter predicate")
    if previous == nil then return test end
    return a.and_then(previous, test)
end

function P.restrict(spec, item, origin, previous, apply)
    apply = apply or P.test
    if spec.requires then
        previous = P.combine(previous, apply(spec.requires, origin, item))
    end
    if spec.excludes then
        previous = P.combine(previous, a.negate(apply(spec.excludes, origin, item)))
    end
    return previous
end

return P

-- Preserve a historical condition or an exclusion as declaration data.
-- Lower it only when a rule or a trusted world lookup supplies a subject.
local a = require("lua.author")
local S = require("lua.symbol")
local predicate = require("lua.standard.rulebook.predicate")
local history = require("lua.standard.history")
local subjects = require("lua.standard.history.subjects")
local record, verified = require("lua.standard.symbols.expansions")("filter condition", nil, true)
local C = {}

function C.check(test)
    if verified(test) then return test end
    return predicate.check(test)
end

function C.did(event, period)
    assert(S.is(event, "Fact"), "expected a declared Fact")
    assert(type(event.subject) == "string" and event.subject ~= "", event.name .. " missing event subject")
    assert(period == nil or (type(period) == "table" and (period.first or period.since)),
        "expected a history period")
    return record({event = event, during = S.snapshot(period)})
end

function C.without(test)
    return record({without = S.snapshot(C.check(test))})
end

function C.relative(test)
    if verified(test) and test.without then return C.relative(test.without) end
    return S.is(test, "Relation")
end

function C.test(test, actor, item)
    if not verified(test) then return predicate.test(test, actor, item) end
    if test.without then return a.negate(C.test(test.without, actor, item)) end
    return history.occurred(test, item, actor)
end

-- Validate every declaration before enumeration, including restrictions
-- that an empty population or a short-circuit could otherwise conceal.
function C.reader(session, actor, test)
    if verified(test) then
        if not test.without then return subjects(session, test) end

        local matches = C.reader(session, actor, test.without)
        return function(item) return not matches(item) end
    end

    local name = session.signatures:program(test)
    assert(session.signatures.outputs[name] == "bool", "expected a predicate for " .. test.id)

    return function(item)
        local args = {predicate.arguments(test, actor, item)}
        return session:query(actor, test, args) ~= 0
    end
end

return C

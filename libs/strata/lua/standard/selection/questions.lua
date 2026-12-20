-- Ask for existence, a total or a condition on the same live population.
-- A declared fact names the participant whose history qualifies a candidate.
local S = require("lua.symbol")
local a = require("lua.author")
local pack = require("lua.authoring.arguments").pack
local world = require("lua.standard.selection.world")
local criterion = require("lua.standard.selection.criterion")
local Q = {without = criterion.without}

local function list(source, ...)
    return type(source) == "table" and not S.is(source) and source.op and select("#", ...) == 0
end

function Q.any(source, ...)
    if list(source, ...) then return a.lt(0, a.count(source)) end
    return world.any(source, ...)
end

function Q.none(source, ...)
    return a.negate(Q.any(source, ...))
end

function Q.all(source, condition)
    return a.negate(world.any(source, criterion.without(condition)))
end

function Q.count(source, ...)
    if list(source, ...) then return a.count(source) end
    return a.count(world.filter(source, ...))
end

-- Omission means the whole match. Reject an explicit nil so a misspelled
-- period cannot silently turn a turn-scoped question into a match-wide one.
function Q.did(source, ...)
    local args = pack("Did arguments", ...)
    if S.is(source, "Fact") then
        assert(#args <= 1, "expected Did(event, period)")
        return criterion.did(source, args[1])
    end

    assert(#args <= 2, "expected Did(source, event, period)")
    return world.any(source, criterion.did(args[1], args[2]))
end

return Q

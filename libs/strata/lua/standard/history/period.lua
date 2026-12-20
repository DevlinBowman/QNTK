-- A game names the events that bracket a flat period. Both current
-- membership and the most recently completed interval use those events.
local a = require("lua.author")
local S = require("lua.symbol")
local Period = {}

local function boundary(event)
    assert(S.is(event, "Fact") or (type(event) == "string" and event ~= ""),
        "expected a period boundary event")
    return S.name(event)
end

function Period.define(opening, closing)
    assert(boundary(opening) ~= boundary(closing), "expected distinct period boundaries")
    return {
        this = {first = opening, closing = closing},
        previous = {first = opening, last = closing},
    }
end

function Period.bounds(period)
    if not period then return a.opening(), a.cursor(), true end
    if period.since then
        return period.since, period.through, a.earlier(period.since, period.through)
    end

    local first = assert(period.first, "expected opening event")
    if not period.last then
        local start = a.history(first)
        local active = a.is_event(first, start)
        if period.closing then
            active = a.and_then(active, a.earlier(a.history(period.closing), start))
        end
        return start, a.cursor(), active
    end

    local stop = a.history(period.last)
    if period.openingKey then
        local start = a.event_arg(period.last, stop, period.openingKey)
        local pair = a.and_then(a.is_event(first, start), a.earlier(start, stop))
        return start, stop, a.and_then(a.is_event(period.last, stop), pair)
    end

    local start = a.history_through(first, stop)
    return start, stop, a.is_event(first, start)
end

return require("lua.authoring.arguments").exports("S.Time.", Period)

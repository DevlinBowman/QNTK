-- Resolve a trusted lookup against retained occurrences once per filter.
-- Event handles are stable identities, so compare their journal positions.
local function latest(session, name, through)
    local events = session:recent({name}, 1, through)
    return events[1]
end

local function bounds(session, period)
    if not period then return 0, session:event() end
    assert(not period.since, "expression intervals require a rule query")

    local stop = session:event()
    if period.last then
        stop = latest(session, period.last)
        if not stop then return end
    end

    local start
    if period.openingKey then
        start = session:inputsAt(stop, period.last)[period.openingKey]
        if not start or start == 0 then return end
        if session:entry(session:position(start)).name ~= session.signatures:program(period.first) then return end
    else
        start = latest(session, period.first, stop)
    end
    if not start or session:position(start) >= session:position(stop) then return end

    if period.closing then
        local close = latest(session, period.closing)
        if close and session:position(close) >= session:position(start) then return end
    end
    return start, stop
end

return function(session, condition)
    local event, period = condition.event, condition.during
    local report = session:retention()
    local function retained(ref)
        local name = session.signatures:program(ref)
        local policy = report[name]
        assert(policy and policy.lifetime == "match",
            "history unavailable for " .. name .. " in a live lookup")
    end

    retained(event)
    if period and period.first then
        retained(period.first)
        if period.last then retained(period.last) end
        if period.closing then retained(period.closing) end
    end

    local kind = session.signatures:inputType(event, event.subject)
    assert((kind == "id" or kind == "ref") and kind == (event.identity or "ref"),
        event.name .. " expected a matching event subject")

    local start, stop = bounds(session, period)
    local found = {}
    if start then
        for _, handle in ipairs(session:events(event, start, stop)) do
            local inputs = session:inputsAt(handle, event)
            found[inputs[event.subject]] = true
        end
    end

    return function(item) return found[item] == true end
end

-- Normalize host designations once. Keep local play free of remote timers
-- unless the application explicitly selects a policy.
local Policy = {}

local function fields(record, allowed)
    assert(type(record) == "table", "expected a policy record")
    for name in pairs(record) do assert(allowed[name], "unknown session policy " .. tostring(name)) end
end

local function positive(value, name)
    assert(type(value) == "number" and value > 0 and value < math.huge, "expected positive " .. name)
    return value
end

local function count(value, name)
    assert(positive(value, name) % 1 == 0, "expected whole " .. name)
    return value
end

local function ending(value)
    assert(value == "close" or value == "release", "expected close or release")
    return value
end

local function reconnect(spec)
    fields(spec, { grace = true, during = true, expiry = true })
    local during = spec.during or "continue"
    assert(during == "continue" or during == "pause", "expected continue or pause")
    return { grace = positive(spec.grace, "reconnect grace"), during = during,
        expiry = ending(spec.expiry or "close") }
end

local function heartbeat(spec)
    fields(spec, { interval = true, timeout = true })
    local interval = positive(spec.interval, "heartbeat interval")
    local timeout = positive(spec.timeout, "heartbeat timeout")
    assert(timeout > interval, "timeout must exceed heartbeat interval")
    return { interval = interval, timeout = timeout }
end

local function budget(spec)
    fields(spec, { limit = true, window = true })
    return { limit = count(spec.limit, "request limit"), window = positive(spec.window, "request window") }
end

function Policy.prepare(spec)
    spec = spec or {}
    fields(spec, { reconnect = true, heartbeat = true, requests = true, leave = true, checkpoint = true })
    return {
        reconnect = spec.reconnect and reconnect(spec.reconnect),
        heartbeat = spec.heartbeat and heartbeat(spec.heartbeat),
        requests = spec.requests and budget(spec.requests),
        leave = ending(spec.leave or "release"),
        checkpoint = spec.checkpoint and count(spec.checkpoint, "checkpoint interval"),
    }
end

return Policy

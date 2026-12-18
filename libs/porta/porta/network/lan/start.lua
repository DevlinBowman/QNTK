-- Promote a staged roster as a unit. A failed join or provider construction
-- releases only this attempt's bindings and keeps the proposed assignments.
local Start = {}

local function rollback(attempt, reason)
    for _, entry in ipairs(attempt) do
        entry.attachment:leave()
        entry.peer:push("status", { status = "waiting" })
    end
    return nil, reason
end

function Start.stage(host, room)
    local list, reason = host.lobby:assigned(room)
    if not list then return nil, reason end
    local attempt = {}
    for _, member in ipairs(list) do
        local peer = host.network.peers[member.id]
        if not peer or peer.attachment then return rollback(attempt, "player unavailable") end
        local exchange, problem, attachment = host.rooms:join(room, member.id, member.loadout,
            { seat = member.seat, notify = host:changes(member.id, peer) })
        if not exchange then return rollback(attempt, problem) end
        attempt[#attempt + 1] = { id = member.id, peer = peer, seat = member.seat,
            exchange = exchange, attachment = attachment }
    end
    for _, entry in ipairs(attempt) do
        entry.peer:push("status", { status = "starting", room = room, seat = entry.seat })
    end
    host.pending[room] = attempt
    return true
end

function Start.prepare(host, room, attempt)
    host.pending[room] = nil
    for _, entry in ipairs(attempt) do
        if host.network.peers[entry.id] ~= entry.peer or entry.peer.failed then
            return rollback(attempt, "player unavailable")
        end
    end
    local ok, reason = host.rooms:prepare(room)
    if not ok then return rollback(attempt, reason) end
    host.lobby:started(room)
    for _, entry in ipairs(attempt) do
        entry.peer:bind(entry.exchange, entry.attachment)
        entry.peer:push("status", { status = "playing", room = room, seat = entry.seat })
    end
    return true
end

return Start

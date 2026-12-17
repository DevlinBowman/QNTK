-- Coordinate lost transports, finite seat reservations and terminal departures.
-- Only the trusted host can reattach a previously admitted participant.
local Lifetime = {}

local function report(host, slot, status, extra)
    if not host.status then return end
    local event = extra or {}
    event.seat, event.status = slot.seat, status
    local ok, reason = pcall(host.status, event)
    if not ok and host.diagnostic then pcall(host.diagnostic, "status", reason) end
end

local function finish(host, slot, status, action)
    local fallback = slot.fallback
    slot:release()
    if fallback then
        slot:replace(fallback)
    elseif action == "close" and slot.kind ~= "spectator" then
        host:close()
    end
    report(host, slot, status, { closed = not host.provider, replaced = fallback ~= nil })
    return true
end

function Lifetime.leave(host, slot)
    return finish(host, slot, "left", host.policy.leave)
end

function Lifetime.disconnect(host, slot, now)
    local policy = host.policy.reconnect
    if not policy then return Lifetime.leave(host, slot) end
    local channel = slot.channel
    slot.reservation = { expires = now + policy.grace, binding = channel.binding,
        epoch = channel.epoch, last = channel.last, receipt = channel.receipt }
    channel:release()
    slot.channel = nil
    report(host, slot, "reconnecting", { expires = slot.reservation.expires })
    return true
end

function Lifetime.expire(host, slot, now)
    if not slot.reservation or now < slot.reservation.expires then return false end
    return finish(host, slot, "expired", host.policy.reconnect.expiry)
end

function Lifetime.restored(host, slot)
    report(host, slot, "reconnected")
end

function Lifetime.paused(host)
    if host.paused then return true end
    local policy = host.policy.reconnect
    if policy and policy.during == "pause" then
        for _, slot in pairs(host.slots) do
            if slot.reservation and slot.kind ~= "spectator" then return true end
        end
    end
    return false
end

function Lifetime.update(host, slot, now)
    if slot.reservation then return Lifetime.expire(host, slot, now) end
    local channel = slot.channel
    local traffic = channel and channel.traffic
    if not traffic then return end
    if traffic:expired(now) then return Lifetime.disconnect(host, slot, now) end
    local ping = traffic:probe(now)
    if ping then report(host, slot, "ping", { sequence = ping, binding = channel.binding, epoch = channel.epoch }) end
end

return Lifetime

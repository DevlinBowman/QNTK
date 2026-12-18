-- Issue one server-side transport handle per attachment. Delayed socket
-- callbacks may affect only the attachment that originally created them.
local Lifetime = require("porta.authority.remote.lifetime")
local Traffic = require("porta.authority.remote.traffic")
local Transport = {}

local function controls(host, slot, channel)
    local handle, traffic = {}, channel.traffic
    function handle:activity() return traffic:inspect() end
    local function reserved()
        local held = slot.reservation
        if held and held.binding == channel.binding and held.epoch == channel.epoch then return held end
    end
    function handle:disconnect()
        if slot.channel ~= channel then return nil, "disconnected" end
        return Lifetime.disconnect(host, slot, host:now())
    end
    function handle:leave()
        if slot.channel ~= channel and not reserved() then return nil, "disconnected" end
        return Lifetime.leave(host, slot)
    end
    function handle:seen()
        if slot.channel ~= channel then return nil, "disconnected" end
        local now = host:now()
        if channel.traffic:expired(now) then
            Lifetime.disconnect(host, slot, now)
            return nil, "disconnected"
        end
        channel.traffic.seen = now
        return true
    end
    function handle:reconnect(notify)
        local held = reserved()
        if not held then return nil, "no reservation" end
        if Lifetime.expire(host, slot, host:now()) then return nil, "reservation expired" end
        return Transport.attach(host, slot, notify, held)
    end
    return handle
end

function Transport.attach(host, slot, notify, held)
    if slot.kind == "bot" then return nil, "bot controlled" end
    if slot.reservation and not held then return nil, "seat reserved" end
    if host.policy.reconnect and slot.channel then return nil, "seat occupied" end
    local now = host:now()
    local exchange, reason = slot:bind(host, notify, held)
    if not exchange then return nil, reason end
    local channel = slot.channel
    channel.traffic = Traffic.new(now, host.policy)
    local handle = controls(host, slot, channel)
    if held then Lifetime.restored(host, slot) end
    return exchange, nil, handle
end

return Transport

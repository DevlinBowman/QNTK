-- Keep the screen's client stable while the trusted application replaces a
-- failed transport. Only a full checkpoint can end a disconnection.
local Connection = require("porta.client.delivery.connection")
local facade = require("porta.client.facade")
local validate = require("porta.client.delivery.response")
local Projection = require("porta.client.delivery.projection")
local Data = require("porta.data")
local Remote = {}
Remote.__index = Remote

local function dispose(options)
    if options and options.close then pcall(options.close) end
end

function Remote:disconnect()
    local link = self.link
    if not link.exchange then return nil, "closed" end
    if link.offline then return false end
    if not link.binding then return nil, "no established seat" end
    link.offline, link.current, link.baseline, link.checkpoint = true, nil, nil, nil
    self.elapsed, self.nextAttempt = 0, 0
    link:cancel()
    local close = link.options.close
    link.options.close, link.options.send = nil, nil
    if close then pcall(close) end
    link.changes:publish("disconnected")
    return true
end

local function checkpoint(link, exchange)
    link.serial = link.serial + 1
    local request = { version = 1, kind = "read", id = link.serial, binding = link.binding,
        epoch = link.epoch, recover = true, pending = link.pending }
    Projection.request(link, request)
    local ok, reply, reason = pcall(exchange, Data.copy(request))
    if not ok then return nil, "delivery uncertain" end
    if not reply then return nil, reason or "disconnected" end
    local valid, problem = validate(link, request, reply)
    if not valid then return nil, problem end
    if reply.reason then return nil, reply.reason end
    local result = reply.recovery
    if type(result) ~= "table" then return nil, "invalid recovery" end
    if link.pending then
        if result.status ~= "unconfirmed" and not (result.status == "accepted" and result.receipt) then
            return nil, "invalid recovery"
        end
    elseif result.status ~= "current" then return nil, "invalid recovery" end
    return reply
end

function Remote:recover(exchange, options)
    local link = self.link
    if not link.exchange then return nil, "closed" end
    if not link.offline then return nil, "already connected" end
    local reply, reason = checkpoint(link, exchange)
    if not reply then
        dispose(options)
        return nil, reason
    end
    options = options or {}
    link.exchange, link.options.send, link.options.close = exchange, options.send, options.close
    link.offline, link.pending, link.changed = nil, nil, nil
    Projection.install(link, reply, reply.value)
    link.checkpoint = reply.value
    link.changes:publish(nil, reply.recovery)
    return reply.recovery
end

function Remote:update(dt)
    if not self.link.exchange then return nil, "closed" end
    if not self.link.offline or not self.attempt then return false end
    assert(type(dt) == "number" and dt >= 0 and dt < math.huge, "expected elapsed seconds")
    self.elapsed = self.elapsed + dt
    if self.elapsed >= self.grace then
        self:close()
        return nil, "reservation expired", true
    end
    if self.elapsed < self.nextAttempt then return false end
    self.nextAttempt = self.elapsed + self.interval
    local ok, exchange, detail, terminal = pcall(self.attempt)
    if not ok then return nil, "reconnect attempt failed" end
    if exchange then return self:recover(exchange, detail) end
    if terminal then self:close() end
    return nil, detail, terminal
end

function Remote:status()
    local link = self.link
    local offline = link.exchange ~= nil and link.offline == true
    return { connected = link.exchange ~= nil and not offline, reconnecting = offline,
        pending = link.pending ~= nil, closed = not link.exchange,
        remaining = offline and self.grace and math.max(0, self.grace - self.elapsed) or nil }
end

function Remote:close()
    self.attempt = nil
    self.client:close()
end

return function(exchange, options)
    options = options or {}
    local retry = options.retry or {}
    if options.retry then
        assert(type(retry.attempt) == "function", "supply a reconnect attempt")
        assert(retry.interval > 0 and retry.interval < retry.grace and retry.grace < math.huge,
            "expected bounded reconnect interval and grace")
    end
    local link = Connection.new(exchange, { send = options.send, close = options.close,
        patch = options.patch, diagnostic = options.diagnostic })
    return setmetatable({ link = link, client = facade(link), attempt = retry.attempt,
        interval = retry.interval, grace = retry.grace }, Remote)
end

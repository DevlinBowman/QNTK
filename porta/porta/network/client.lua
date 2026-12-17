-- Service unsolicited events on the same admitted stream as requests.
-- Defer delivery until the current exchange has returned to its owner.
local Link = {}
Link.__index = Link

function Link:receive(message, request)
    if type(message) ~= "table" or message.version ~= 1 then return nil, "unsupported message" end
    local kind, value = message.kind, message.value
    if kind == "ping" then
        local sent, reason = self.io:send { version = 1, kind = "pong", value = value }
        if not sent then return nil, reason end
        return self.io:flush()
    end
    if kind == "response" then
        if not request or self.reply or type(value) ~= "table" or value.id ~= request.id then
            return nil, "unexpected response"
        end
        self.reply = value
    elseif kind == "change" or kind == "status" then
        if type(value) ~= "table" then return nil, "invalid event" end
        if #self.events >= self.limit then return nil, "event queue full" end
        self.events[#self.events + 1] = message
    else
        return nil, "invalid server message"
    end
    return true
end

function Link:step(request)
    local ok, reason = self.io:flush()
    if not ok then return nil, reason end
    local batch, problem = self.io:poll()
    if not batch then return nil, problem end
    for _, message in ipairs(batch) do
        local read, why = self:receive(message, request)
        if not read then return nil, why end
    end
    if problem then return nil, problem end
    return true
end

function Link:close()
    local io = self.io
    self.io, self.events, self.reply = nil, {}, nil
    if io then pcall(io.close, io) end
end

local function roundTrip(link, request)
    local deadline = link.clock() + link.timeout
    local sent, reason = link.io:send { version = 1, kind = "request", value = request }
    if not sent then return nil, reason end
    repeat
        local ok, why = link:step(request)
        if not ok then return nil, why end
        if link.reply then return link.reply end
        local remaining = deadline - link.clock()
        if remaining <= 0 then return nil, "response timeout" end
        link.wait(remaining)
    until false
end

function Link:exchange(request)
    if not self.io then return nil, "disconnected" end
    if self.busy then return nil, "exchange in progress" end
    self.busy = true
    local ok, result, reason = pcall(roundTrip, self, request)
    self.busy, self.reply = nil, nil
    if not ok or not result then
        self:close()
        return nil, ok and reason or "transport failure"
    end
    return result
end

function Link:update(client, status)
    if not self.io then return nil, "disconnected" end
    if self.busy then return nil, "exchange in progress" end
    local ok, ready, reason = pcall(self.step, self)
    if not ok or not ready then
        self:close()
        return nil, ok and reason or "transport failure"
    end
    local events = self.events
    self.events = {}
    for _, event in ipairs(events) do
        if event.kind == "change" then client:notify(event.value)
        elseif status then status(event.value) end
    end
    return true
end

function Link:leave()
    if not self.io then return nil, "disconnected" end
    local sent, reason = self.io:send { version = 1, kind = "leave" }
    if not sent then return nil, reason end
    local deadline = self.clock() + self.timeout
    repeat
        local ok, problem = self.io:flush()
        if not ok then return nil, problem end
        if not self.io.pending or not self.io:pending() then return true end
        local remaining = deadline - self.clock()
        if remaining <= 0 then return nil, "leave timeout" end
        self.wait(remaining)
    until false
end

return function(io, options)
    local link = setmetatable({ io = io, clock = assert(options.clock), wait = assert(options.wait),
        timeout = options.timeout or 10, limit = options.events or 64, events = {} }, Link)
    assert(link.timeout > 0 and link.timeout < math.huge and link.limit > 0 and link.limit % 1 == 0)
    link.request = function(request) return link:exchange(request) end
    link.dispose = function() link:close() end
    return link
end

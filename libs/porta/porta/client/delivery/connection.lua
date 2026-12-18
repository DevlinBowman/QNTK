-- Correlate replies with one bound connection. Keep an uncertain submission
-- intact until its original receipt is recovered or the connection is closed.
local Data = require("porta.data")
local Changes = require("porta.client.delivery.changes")
local Projection = require("porta.client.delivery.projection")
local validate = require("porta.client.delivery.response")
local Connection = {}
Connection.__index = Connection

function Connection.new(exchange, options)
    assert(type(exchange) == "function", "supply a bound exchange")
    options = options or {}
    return setmetatable({ exchange = exchange, options = options, serial = 0,
        changes = Changes.new(options.diagnostic) }, Connection)
end

function Connection:message(kind, row, ticket)
    if not self.exchange then return nil, "closed" end
    if self.offline then return nil, "disconnected" end
    if self.changes.publishing and kind == "submit" then return nil, "publishing" end
    if self.pending then return nil, "retry pending" end
    if kind ~= "read" and (not ticket or ticket ~= self.current) then return nil, "stale view" end
    self.serial = self.serial + 1
    local request = { version = 1, id = self.serial, kind = kind, binding = self.binding }
    if self.epoch and self.epoch > 1 then request.epoch = self.epoch end
    if kind == "read" then Projection.request(self, request) end
    if ticket then
        if type(row) ~= "table" then return nil, "expected a choice" end
        request.revision, request.generation = ticket.revision, ticket.generation
        request.input = { route = row.route, answer = row.answer, value = row.value, decline = row.decline }
    end
    return request
end

function Connection:invalidate(generation)
    self.generation = math.max(self.generation or 0, generation)
    self.current, self.checkpoint, self.changed = nil, nil, true
    self:cancel()
    if not self.pending then
        self.changed = nil
        self.changes:publish()
    end
end

function Connection:notify(change)
    if not self.exchange then return nil, "closed" end
    if self.offline then return nil, "disconnected" end
    if type(change) ~= "table" or change.version ~= 1 or change.kind ~= "invalidate"
        or not Changes.validGeneration(change.generation) then return nil, "invalid change" end
    if not self.binding or change.binding ~= self.binding then return nil, "wrong binding" end
    if (change.epoch or 1) ~= self.epoch then return nil, "stale attachment" end
    if change.generation <= self.generation then return false end
    self:invalidate(change.generation)
    return true
end

function Connection:accept(request, response, reason)
    if not self.exchange then return nil, "closed" end
    if not response then return nil, reason or "delivery uncertain" end
    local ok, invalid, data = validate(self, request, response)
    if not ok then return nil, invalid end
    if request.kind == "submit" then self.pending = nil end
    if request.kind == "read" then
        if response.reason then return nil, response.reason end
        Projection.install(self, response, data)
        return data
    elseif self.changed or response.reason == "stale view" or (request.kind == "submit" and response.value) then
        self:invalidate(response.generation)
    end
    if response.reason then return nil, response.reason end
    return response.value
end

function Connection:deliver(request)
    if self.offline then return nil, "disconnected" end
    if request.kind == "submit" then self.pending = request end
    local ok, response, reason = pcall(self.exchange, Data.copy(request))
    if not ok then
        if self.options.diagnostic then pcall(self.options.diagnostic, request.kind, response) end
        return nil, "delivery uncertain"
    end
    return self:accept(request, response, reason)
end

function Connection:cancel()
    self.preview = nil
    local cancel = self.cancelRequest
    self.cancelRequest = nil
    if cancel then
        local ok, problem = pcall(cancel)
        if not ok and self.options.diagnostic then pcall(self.options.diagnostic, "cancel", problem) end
    end
end

function Connection:send(kind, row, ticket)
    self:cancel()
    if kind == "read" and self.checkpoint then
        local value = self.checkpoint
        self.checkpoint = nil
        return value
    end
    local message, reason = self:message(kind, row, ticket)
    if not message then return nil, reason end
    local value, problem = self:deliver(message)
    if kind == "read" and message.base and problem == "checkpoint required" then
        local full, why = self:message("read")
        if not full then return nil, why end
        return self:deliver(full)
    end
    return value, problem
end

function Connection:requestPreview(row, ticket, receive)
    self:cancel()
    local request, reason = self:message("preview", row, ticket)
    if not request then return nil, reason end
    self.preview = request
    local function finish(response, problem)
        if self.preview ~= request or self.current ~= ticket then return end
        self.preview, self.cancelRequest = nil, nil
        receive(self:accept(request, response, problem))
    end
    if self.options.send then
        local cancel = self.options.send(Data.copy(request), finish)
        if self.preview == request then self.cancelRequest = cancel end
    else
        self.preview = nil
        receive(self:deliver(request))
    end
    return true
end

function Connection:close()
    if not self.exchange then return end
    self:cancel()
    self.exchange, self.current, self.pending = nil, nil, nil
    self.baseline, self.checkpoint = nil, nil
    self.changes:close()
    local close = self.options.close
    self.options = {}
    if close then close() end
end

return Connection

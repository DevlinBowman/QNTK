-- Bind a single participant to a stream of public requests. No packet can
-- select an actor. A binding retains at most one page and one submit receipt.
local Data = require("porta.data")
local projection = require("porta.authority.remote.projection")
local Lifetime = require("porta.authority.remote.lifetime")
local Channel = {}
Channel.__index = Channel
local serial = 0

function Channel.new(seat, spectator, notify, held)
    serial = serial + 1
    return setmetatable({
        seat = seat, spectator = spectator, notify = notify,
        binding = held and held.binding or serial, epoch = held and held.epoch + 1 or 1,
        last = held and held.last, receipt = held and held.receipt,
    }, Channel)
end

function Channel:release()
    self.notify, self.baseline, self.traffic = nil, nil, nil
    self.page, self.receipt, self.last = nil, nil, nil
end

function Channel:inspect()
    local last = self.last
    return Data.copy {
        binding = self.binding, epoch = self.epoch,
        revision = self.page and self.page.state.revision,
        traffic = self.traffic and self.traffic:inspect(),
        lastSubmission = last and { id = last.id, generation = last.generation, revision = last.revision },
    }
end

function Channel:read(provider)
    if not self.page then
        if self.spectator then
            local state, reason = provider.observe(self.seat)
            if not state then return nil, reason end
            self.page = { state = { version = state.version, revision = state.revision,
                view = state.view, routes = {} } }
        else
            local page, reason = provider.read(self.seat)
            if not page then return nil, reason end
            self.page = page
        end
    end
    self.started = true
    local page = self.page
    local state = page.state
    return { state = state, groups = page.groups, range = page.range,
        answers = state.request and page.rows or nil }
end

local function input(row)
    if type(row) ~= "table" then return end
    if row.route ~= nil then
        if row.answer ~= nil or row.value ~= nil or row.decline ~= nil then return end
        if type(row.route) == "string" then return { route = row.route } end
    elseif type(row.answer) == "string" then
        if row.decline == true and row.value == nil then return { answer = row.answer, decline = true } end
        if not row.decline and (type(row.value) == "number" or type(row.value) == "string") then
            return { answer = row.answer, value = row.value }
        end
    end
end

function Channel:dispatch(host, request)
    if request.kind == "read" then
        if request.binding and request.binding ~= self.binding then return nil, "wrong binding" end
        if request.recover and (request.binding ~= self.binding or type(request.epoch) ~= "number"
            or request.epoch >= self.epoch) then return nil, "wrong attachment" end
        return self:read(host.provider)
    end
    if request.binding ~= self.binding then return nil, "wrong binding" end
    if (request.epoch or 1) ~= self.epoch then return nil, "stale attachment" end
    if self.spectator then return nil, "read only" end
    local kind = request.kind
    if kind ~= "submit" and kind ~= "preview" and kind ~= "choices" then return nil, "unknown operation" end
    if kind == "submit" and self.last and (self.last.epoch or 1) == self.epoch and request.id == self.last.id then
        if Data.same(request, self.last) then return self.receipt end
        return nil, "conflicting retry"
    end
    if kind == "submit" and host.publishing then return nil, "publishing" end
    if host:isPaused() then return nil, "paused" end
    if not self.page or request.generation ~= host.generation or request.revision ~= self.page.state.revision then
        return nil, "stale view"
    end
    local row = input(request.input)
    if not row then return nil, "invalid input" end
    local value, reason = self.page[kind](self.page, row)
    if kind == "submit" and value then
        if self.traffic then self.traffic.commits = self.traffic.commits + 1 end
        self.last, self.receipt = request, value
        host:invalidate(self)
    elseif reason == "stale view" then
        host:invalidate(self)
    end
    return value, reason
end

function Channel:exchange(host, message)
    if type(message) ~= "table" or message.version ~= 1 then return nil, "unsupported version" end
    if type(message.id) ~= "number" or message.id < 1 or message.id % 1 ~= 0 then return nil, "invalid request id" end
    local request = Data.copy(message)
    local reply = { version = 1, id = request.id, binding = self.binding, epoch = self.epoch }
    if self.traffic then
        local now = host:now()
        if self.traffic:expired(now) then
            Lifetime.disconnect(host, host.slots[self.seat], now)
            return nil, "disconnected"
        end
        if not self.traffic:admit(now) then
            reply.reason = "request limit"
            if request.kind == "submit" and self.last and self.last.id == request.id then
                reply.retry = true
            end
        end
    end
    if not reply.reason then reply.value, reply.reason = self:dispatch(host, request) end
    reply.generation = host.generation
    if request.kind == "read" and reply.value then projection(host, self, request, reply) end
    return Data.copy(reply)
end

return Channel

-- Own participant bindings and session lifetime. Replacing a controller
-- revokes its old connection without changing the game's actor or rules.
local Participant = require("porta.authority.participant")
local publish = require("porta.authority.publication")
local connect = require("porta.client")
local recording = require("porta.transport.recording")
local Policy = require("porta.authority.policy")
local Lifetime = require("porta.authority.remote.lifetime")
local Transport = require("porta.authority.remote.transport")
local Data = require("porta.data")
local Session = {}
Session.__index = Session

function Session:now()
    local now = self.clock()
    assert(type(now) == "number" and math.abs(now) < math.huge, "expected finite clock time")
    self.time = math.max(self.time or now, now)
    return self.time
end

function Session:update()
    if not self.provider then return nil, "closed" end
    local now = self:now()
    for _, seat in ipairs(self.order) do
        if not self.provider then break end
        Lifetime.update(self, self.slots[seat], now)
    end
    return true
end

function Session:isPaused()
    return Lifetime.paused(self)
end

function Session:invalidate(origin)
    if not self.provider then return nil, "closed" end
    if self.publishing then return nil, "publishing" end
    publish(self, origin)
    return true
end

-- A new match on an existing lobby invalidates both the projection baseline
-- and the old match's receipt. Ordinary game updates preserve both.
function Session:handoff()
    if not self.provider then return nil, "closed" end
    if self.publishing then return nil, "publishing" end
    for _, slot in pairs(self.slots) do
        local owner = slot.channel or slot.reservation
        if owner then owner.baseline, owner.last, owner.receipt = nil, nil, nil end
    end
    return self:invalidate()
end

function Session:inspect()
    local participants = {}
    for seat, slot in pairs(self.slots) do participants[seat] = slot:inspect() end
    return { version = 1, generation = self.generation, participants = participants,
        closed = not self.provider, paused = self:isPaused(), policy = Data.copy(self.policy) }
end

function Session:replace(seat, controller)
    if not self.provider then return nil, "closed" end
    local slot = self.slots[seat]
    if not slot then return nil, "unknown seat" end
    return slot:replace(controller)
end

function Session:bind(seat, notify)
    if not self.provider then return nil, "closed" end
    local slot = self.slots[seat]
    if not slot then return nil, "unknown seat" end
    return Transport.attach(self, slot, notify)
end

local function attach(self, seat, record)
    local slot = self.slots[seat]
    local events, capture
    local function notify(change)
        if capture then capture(change) end
        if slot.client then slot.client:notify(change) end
    end
    if not self.provider then return nil, "closed" end
    if not slot then return nil, "unknown seat" end
    if self.policy.reconnect and slot.channel and slot.channel.traffic then return nil, "seat occupied" end
    local exchange, reason = slot:bind(self, notify)
    if not exchange then return nil, reason end
    if record then exchange, events, capture = recording.record(exchange) end
    local channel = slot.channel
    local function close()
        if slot.channel == channel then slot:release() end
    end
    slot.client = connect(exchange, { close = close, diagnostic = self.diagnostic })
    return slot.client, events
end

function Session:client(seat)
    local slot = self.slots[seat]
    if slot and slot.client then return slot.client end
    return attach(self, seat, false)
end

function Session:record(seat)
    return attach(self, seat, true)
end

local function step(session, seat)
    local slot = session.slots[seat]
    if not slot or not slot.choose then return false end
    local client, failure = session:client(seat)
    if not client then return nil, failure end
    local page, reason = client:page()
    if not page then return nil, reason end
    if #page.rows == 0 and not page.range and #page.state.routes == 0 then return false end
    local row, problem = slot.choose {
        seat = seat, state = page.state, rows = page.rows, range = page.range, groups = page.groups,
        actions = page.actions, choices = page.choices, preview = page.preview,
    }
    if not row then return nil, problem or "controller did not choose" end
    return page:submit(row)
end

-- One call can commit at most one input. The application owns pacing.
function Session:advance()
    if not self.provider then return nil, "closed" end
    if self:isPaused() or self.publishing then return false end
    if self.provider.nextSeat then return step(self, self.provider.nextSeat()) end
    for offset = 1, #self.order do
        local i = (self.cursor + offset - 1) % #self.order + 1
        local result, reason = step(self, self.order[i])
        if result ~= false then
            self.cursor = i
            return result, reason
        end
    end
    return false
end

function Session:pause()
    if not self.provider then return nil, "closed" end
    self.paused = true
    return true
end

function Session:resume()
    if not self.provider then return nil, "closed" end
    self.paused = false
    return true
end

function Session:close()
    if not self.provider then return end
    local provider = self.provider
    self.provider = nil
    for _, slot in pairs(self.slots) do slot:release() end
    self.slots, self.order = {}, {}
    if provider.close then provider.close() end
end

return function(provider, players, options)
    assert(type(provider.read) == "function", "provider must read a bound page")
    local policy = Policy.prepare(options.policy)
    if policy.checkpoint then
        assert(options.patch and type(options.patch.diff) == "function", "supply a projection diff codec")
    end
    local session = setmetatable({ provider = provider, slots = {}, order = {},
        cursor = 0, generation = 1, diagnostic = options.diagnostic,
        policy = policy, patch = options.patch, status = options.status, clock = options.clock or os.time }, Session)
    for seat, controller in pairs(players) do
        if controller.kind == "spectator" then
            assert(type(provider.observe) == "function", "supply a public spectator projection")
        end
        session.slots[seat] = Participant.new(seat, controller)
        session.order[#session.order + 1] = seat
    end
    assert(#session.order > 0, "supply at least one participant")
    table.sort(session.order, function(a, b)
        if type(a) ~= type(b) then return type(a) < type(b) end
        return a < b
    end)
    return session
end

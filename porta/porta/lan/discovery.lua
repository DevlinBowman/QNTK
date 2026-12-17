-- Announce public capacity on a fixed cadence and expire stale observations.
-- Addresses come from the datagram source. Presence never assigns a seat.
local Discovery = {}
local Browser = {}
Browser.__index = Browser

local function bounded(value, low, high)
    return type(value) == "number" and value % 1 == 0 and value >= low and value <= high
end

local function text(value)
    return type(value) == "string" and #value > 0 and #value <= 96 and not value:find("%c")
end

local function public(value)
    if type(value) ~= "table" or value.protocol ~= "porta.lan.1" then return end
    if not text(value.id) or not text(value.name) or not bounded(value.port, 1, 65535) then return end
    if not bounded(value.capacity, 1, 65535) or not bounded(value.players, 0, value.capacity) then return end
    return { protocol = value.protocol, id = value.id, name = value.name,
        port = value.port, capacity = value.capacity, players = value.players }
end

local function positive(value)
    assert(type(value) == "number" and value > 0 and value < math.huge, "expected positive duration")
    return value
end

function Discovery.announce(options)
    local interval = positive(options.interval or 2)
    local nextTime
    local record = assert(public { protocol = "porta.lan.1", id = options.id, name = options.name,
        port = options.port, capacity = options.capacity, players = 0 }, "invalid LAN endpoint")
    local service = {}
    function service:update(players)
        if self.closed then return nil, "closed" end
        local now = options.clock()
        if nextTime and now < nextTime then return false end
        if not bounded(players, 0, record.capacity) then return nil, "invalid occupancy" end
        nextTime, record.players = now + interval, players
        local payload, reason = options.codec.encode(record)
        if not payload then return nil, reason end
        if #payload > 1024 then return nil, "announcement too large" end
        return options.send(payload)
    end
    function service:close()
        if not self.closed and options.close then options.close() end
        self.closed = true
    end
    return service
end

function Browser:observe(bytes, source, now)
    if type(bytes) ~= "string" or #bytes > 1024 or type(source) ~= "table" or not text(source.host) then return end
    local ok, value = pcall(self.codec.decode, bytes)
    local row = ok and public(value)
    if not row then return end
    local key = source.host .. "\0" .. row.port .. "\0" .. row.id
    if not self.entries[key] then
        if self.count >= self.limit then return end
        self.count = self.count + 1
    end
    row.host = source.host
    self.entries[key] = { row = row, expires = now + self.ttl }
end

function Browser:update()
    if self.closed then return nil, "closed" end
    local now = self.clock()
    for key, entry in pairs(self.entries) do
        if now >= entry.expires then self.entries[key], self.count = nil, self.count - 1 end
    end
    for _ = 1, self.batch do
        local bytes, source = self.receive()
        if bytes == false then break end
        if not bytes then return nil, source end
        self:observe(bytes, source, now)
    end
    return true
end

function Browser:servers()
    local result, keys = {}, {}
    for key in pairs(self.entries) do keys[#keys + 1] = key end
    table.sort(keys)
    for _, key in ipairs(keys) do
        local value = self.entries[key].row
        local row = public(value)
        row.host = value.host
        result[#result + 1] = row
    end
    return result
end

function Browser:close()
    if self.closed then return end
    self.closed, self.entries, self.count = true, {}, 0
    if self.dispose then self.dispose() end
end

function Discovery.browse(options)
    local limit, batch = options.limit or 64, options.batch or 16
    assert(bounded(limit, 1, 1024) and bounded(batch, 1, 128), "invalid discovery bounds")
    return setmetatable({ codec = options.codec, receive = options.receive, dispose = options.close,
        clock = options.clock, ttl = positive(options.ttl or 7), limit = limit, batch = batch,
        entries = {}, count = 0 }, Browser)
end

return Discovery

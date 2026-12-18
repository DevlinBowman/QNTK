-- Allocate declared rooms after admission. Only the application supplies
-- member identities, authorized private joins and staged seat assignments.
local Data = require("porta.data")
local newRoom = require("porta.rooms.room")
local Rooms = {}
Rooms.__index = Rooms

local function identity(id)
    return type(id) == "string" and id ~= "" or type(id) == "number" and math.abs(id) < math.huge
end

local function names(list, labels)
    assert(type(list) == "table" and #list > 0, "supply room and seat IDs")
    local used, result = {}, {}
    for i, name in ipairs(list) do
        if labels and type(name) == "table" then
            assert(type(name.label) == "string" and identity(name.id), "expected a named room")
            labels[name.id] = name.label
            name = name.id
        end
        assert(identity(name) and not used[name], "expected distinct room and seat IDs")
        result[i], used[name] = name, true
    end
    return result
end

function Rooms:catalog()
    local records = {}
    for i, id in ipairs(self.order) do records[i] = self.rooms[id]:catalog() end
    return records
end

function Rooms:membership(member)
    for _, id in ipairs(self.order) do
        local room = self.rooms[id]
        for seat, participant in pairs(room.members) do
            if participant.id == member then
                local record = room:summary()
                local slot = room.host:inspect().participants[seat]
                record.seat, record.lobbyHost = seat, room.leader
                record.connected = slot.connection ~= nil
                record.reserved = slot.reservation ~= nil
                return record
            end
        end
    end
end

function Rooms:join(id, member, loadout, options)
    local room = self.rooms[id]
    if not room then return nil, "unknown room" end
    if not identity(member) then return nil, "invalid participant" end
    if self:membership(member) then return nil, "participant already seated" end
    return room:join(member, loadout, options or {})
end

function Rooms:match(member, loadout, notify)
    local free
    for _, info in ipairs(self:catalog()) do
        if info.joinable then
            if info.players > 0 then return self:join(info.id, member, loadout, { notify = notify }) end
            if info.seats == 0 then free = free or info.id end
        end
    end
    if not free then return nil, "rooms full" end
    return self:join(free, member, loadout, { notify = notify })
end

function Rooms:prepare(id)
    local room = self.rooms[id]
    if not room then return nil, "unknown room" end
    return room:prepare()
end

function Rooms:update()
    for _, id in ipairs(self.order) do self.rooms[id].host:update() end
end

function Rooms:close()
    for _, id in ipairs(self.order) do self.rooms[id].host:close() end
    self.rooms, self.order = {}, {}
end

local function lobbyPolicy(policy)
    local copy = Data.copy(policy or {})
    assert(not copy.leave or copy.leave == "release", "room departures must release the seat")
    if copy.reconnect then
        assert(not copy.reconnect.expiry or copy.reconnect.expiry == "release",
            "room expiry must release the seat")
        copy.reconnect.expiry = "release"
    end
    return copy
end

return function(Porta, options)
    assert(type(options.start) == "function", "supply a room provider factory")
    local labels = {}
    local pool = setmetatable({ rooms = {}, order = names(options.rooms, labels) }, Rooms)
    local spec = { labels = labels, seats = names(options.seats), start = options.start, clock = options.clock,
        status = options.status, diagnostic = options.diagnostic,
        patch = options.patch, policy = lobbyPolicy(options.policy) }
    for _, id in ipairs(pool.order) do pool.rooms[id] = newRoom(Porta, id, spec) end
    return pool
end

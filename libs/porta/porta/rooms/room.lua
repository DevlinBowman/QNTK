-- Keep one set of seat bindings from lobby through play. Construct the
-- provider only when every seat is present and the application starts it.
local Data = require("porta.data")
local Room = {}
Room.__index = Room

local function retire(room, returning)
    local provider = room.provider
    room.provider = nil
    if returning then room.host:handoff() end
    if provider and provider.close then provider.close() end
end

function Room:occupancy()
    local count, occupied = 0, 0
    local slots = self.host:inspect().participants
    for seat in pairs(self.members) do
        occupied = occupied + 1
        if slots[seat].connection then count = count + 1 end
    end
    return count, occupied, slots
end

function Room:summary()
    local players, seats = self:occupancy()
    local capacity = #self.order
    local status = "waiting"
    if self.provider then status = "playing"
    elseif players == capacity then status = "starting"
    elseif seats == 0 then status = "empty"
    elseif players < seats then status = "waiting_reconnect" end
    return { id = self.id, label = self.label, players = players, seats = seats, capacity = capacity,
        status = status, joinable = not self.provider and seats < capacity }
end

function Room:catalog()
    if not self.private then return self:summary() end
    return { id = self.id, label = self.label, capacity = #self.order, players = 0, seats = 0,
        status = "invite_only", joinable = false }
end

local function transfer(room, slots)
    if room.leader and slots[room.leader].connection then return end
    room.leader = nil
    for _, seat in ipairs(room.order) do
        if slots[seat].connection then room.leader = seat; return end
    end
end

function Room:changed(event)
    if event.status ~= "ping" then self.revision = self.revision + 1 end
    if event.status == "left" or event.status == "expired" then
        self.members[event.seat] = nil
        if self.provider then retire(self, true) end
    end
    if self.private and event.status ~= "ping" then
        local connected, _, slots = self:occupancy()
        if connected == 0 or not self.provider and event.status == "reconnecting" then
            for seat in pairs(self.members) do
                if not slots[seat].connection then
                    self.host:replace(seat, self.human())
                    self.members[seat] = nil
                end
            end
        end
        if event.status == "reconnecting" and not self.members[event.seat] then
            event.status, event.expires = "left", nil
        end
        transfer(self, slots)
        if connected == 0 then
            self.private = false
            if self.provider then retire(self, true) end
        end
    end
    if self.status then
        event.room, event.lobbyHost = self.id, self.leader
        self.status(event)
    end
end

function Room:join(member, loadout, options)
    local info = self:summary()
    if not info.joinable then return nil, "room unavailable" end
    if info.seats > 0 and self.private ~= (options.private == true) then return nil, "room unavailable" end
    local copy = Data.copy(loadout)
    for _, seat in ipairs(self.order) do
        if not self.members[seat] and (options.seat == nil or options.seat == seat) then
            local exchange, reason, handle = self.host:bind(seat, options.notify)
            if not exchange then return nil, reason end
            self.revision = self.revision + 1
            self.members[seat] = { id = member, loadout = copy }
            self.private = options.private == true
            if self.private and not self.leader then self.leader = seat end
            return exchange, nil, handle
        end
    end
    return nil, "seat unavailable"
end

function Room:prepare()
    if self.preparing or self:summary().status ~= "starting" then return nil, "room not ready" end
    local loadouts = {}
    for seat, member in pairs(self.members) do loadouts[seat] = Data.copy(member.loadout) end
    local revision = self.revision
    self.preparing = true
    local ok, provider, reason = pcall(self.start, self.id, loadouts)
    self.preparing = nil
    if not ok then return nil, "room start failed" end
    if not provider then return nil, reason or "room start failed" end
    if type(provider) ~= "table" or type(provider.read) ~= "function" then return nil, "invalid provider" end
    if revision ~= self.revision or self.host:inspect().closed or self:summary().status ~= "starting" then
        if provider.close then provider.close() end
        return nil, "room changed"
    end
    self.provider = provider
    local ready, problem = self.host:handoff()
    if not ready then retire(self) end
    return ready, problem
end

return function(Porta, id, options)
    local room = setmetatable({ id = id, label = options.labels[id], members = {}, private = false, start = options.start,
        revision = 0, order = options.seats, status = options.status, human = Porta.human }, Room)
    local players = {}
    for _, seat in ipairs(room.order) do players[seat] = Porta.human() end
    local function read(seat)
        if not room.provider then return nil, "waiting for match" end
        return room.provider.read(seat)
    end
    room.host = Porta.create { players = players, policy = options.policy,
        clock = options.clock, patch = options.patch, diagnostic = options.diagnostic,
        provider = { read = read, close = function() retire(room) end },
        status = function(event) room:changed(event) end }
    return room
end

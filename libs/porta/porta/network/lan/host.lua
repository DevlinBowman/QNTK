-- Coordinate a trusted LAN roster, isolated rooms and admitted network peers.
-- Staging commands enter exclusively through the local host interface.
local Server = require("porta.network.server")
local Start = require("porta.network.lan.start")
local Data = require("porta.data")
local Host = {}
Host.__index = Host

-- A waiting lobby has no decision to refresh. In particular, a match
-- ending must not cause a watcher to send a request through a retired seat.
function Host:changes(id, peer)
    return function(change)
        local row = self.rooms:membership(id)
        if peer.attachment and row and row.status == "playing" then return peer.notify(change) end
    end
end

function Host:admit(id, io, member)
    if self.lost[id] then io:close(); return nil, "seat reserved" end
    local peer, reason = self.network:attach(id, io)
    if not peer then io:close(); return nil, reason end
    local safe, ok, problem = pcall(self.lobby.admit, self.lobby, id, member)
    if not safe then ok, problem = nil, "invalid member" end
    if not ok then
        self.network:drop(id, problem, true)
        return nil, problem
    end
    self.lastRoster = nil
    return true
end

function Host:rejoin(id, io)
    local prior = self.lost[id]
    if not prior then io:close(); return nil, "no reservation" end
    local peer, reason = self.network:attach(id, io)
    if not peer then io:close(); return nil, reason end
    local exchange, problem, attachment = prior:reconnect(self:changes(id, peer))
    if not exchange then
        self.network:drop(id, problem)
        return nil, problem
    end
    self.lost[id] = nil
    peer:bind(exchange, attachment)
    self.lastRoster = nil
    return true
end

function Host:departed(id, _, attachment)
    self.dirty = true
    local info = self.rooms:membership(id)
    if info and info.reserved and attachment then
        self.lost[id] = attachment
    else
        self.lost[id] = nil
        self.lobby:remove(id)
    end
end

function Host:command(request)
    if not self.network or self.network.closed then return nil, "closed" end
    if type(request) ~= "table" then return nil, "invalid command" end
    self.dirty = true
    local id, room = request.player_id, request.room_id
    if request.kind == "assign" then return self.lobby:assign(id, room, request.seat) end
    if request.kind == "unseat" then return self.lobby:unseat(id) end
    if request.kind == "start" then return Start.stage(self, room) end
    return nil, "unknown command"
end

function Host:status(event)
    if event.status ~= "ping" then self.dirty = true end
    for id, peer in pairs(self.network.peers) do
        local row = self.rooms:membership(id)
        if row and row.id == event.room then
            if row.seat == event.seat then
                if event.status == "ping" then peer:heartbeat(event.sequence) end
            elseif event.status ~= "ping" then
                peer:push("status", event)
            end
        end
    end
end

function Host:reconcile()
    for id, attachment in pairs(self.lost) do
        local row = self.rooms:membership(id)
        if not row or row.status ~= "playing" then
            if row then attachment:leave() end
            self:departed(id)
        end
    end
    for id, peer in pairs(self.network.peers) do
        if peer.attachment then
            local row = self.rooms:membership(id)
            if row and row.reserved then
                self.network:drop(id, "silent transport")
            elseif not row or row.status ~= "playing" then
                peer:release()
                peer:push("status", { status = "waiting" })
            end
        end
    end
end

function Host:roster()
    return self.lobby:roster()
end

function Host:publish()
    if self.lastRoster and not self.dirty then return end
    self.dirty = false
    local roster = self:roster()
    if Data.same(self.lastRoster, roster) then return end
    self.lastRoster = Data.copy(roster)
    self.occupancy = #roster.players
    for id, peer in pairs(self.network.peers) do
        if not peer.attachment then peer:push("status", { status = "lobby", member = id, roster = roster }) end
    end
    if self.publishRoster then self.publishRoster(roster) end
end

function Host:update()
    if self.network.closed then return nil, "closed" end
    self.network:update()
    self.rooms:update()
    for room, attempt in pairs(self.pending) do
        local ok, reason = Start.prepare(self, room, attempt)
        if not ok and self.report then self.report(reason) end
    end
    self:reconcile()
    self:publish()
    return true
end

function Host:close()
    if self.network.closed then return end
    self.network:close()
    for id in pairs(self.lost) do self.lobby:remove(id) end
    self.rooms:close()
    self.pending, self.lost, self.lastRoster = {}, {}, nil
end

return function(options)
    local host = setmetatable({ pending = {}, lost = {}, publishRoster = options.publish,
        report = options.report }, Host)
    host.rooms = options.rooms(function(event) host:status(event) end)
    host.lobby = options.lobby(host.rooms, options.capacity)
    host.network = Server { capacity = options.capacity,
        departed = function(...) host:departed(...) end }
    return host
end

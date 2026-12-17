-- Multiplex already admitted channels. Each peer owns a bounded queue and
-- one optional seat binding. Only the host can install or replace that binding.
local Peer = {}
Peer.__index = Peer
local Server = {}
Server.__index = Server

function Peer:push(kind, value)
    if self.failed or not self.io then return nil, "disconnected" end
    local ok, sent, reason = pcall(self.io.send, self.io, { version = 1, kind = kind, value = value })
    if ok and sent then return true end
    self.failed = ok and reason or "send failed"
    return nil, self.failed
end

function Peer:bind(exchange, attachment)
    assert(not self.attachment and self.io, "peer already bound or disconnected")
    self.exchange, self.attachment = assert(exchange), assert(attachment)
end

function Peer:release()
    local attachment = self.attachment
    self.exchange, self.attachment, self.ping = nil, nil, nil
    if attachment then return attachment:leave() end
    return true
end

function Peer:heartbeat(sequence)
    self.ping = sequence
    return self:push("ping", sequence)
end

function Peer:dispatch(message)
    if type(message) ~= "table" or message.version ~= 1 then return nil, "unsupported message" end
    if message.kind == "leave" then return nil, "left", true end
    if message.kind == "pong" then
        -- A previous probe can cross a newer one or a return to the lobby.
        if not self.ping or message.value ~= self.ping then return true end
        self.ping = nil
        return self.attachment:seen()
    end
    if not self.attachment then return nil, "unseated" end
    if message.kind ~= "request" then return nil, "invalid client message" end
    local response, reason = self.exchange(message.value)
    if not response then return nil, reason end
    return self:push("response", response)
end

function Peer:step()
    if self.failed then return nil, self.failed end
    local batch, reason = self.io:poll()
    if not batch then return nil, reason end
    for _, message in ipairs(batch) do
        local ok, problem, leave = self:dispatch(message)
        if not ok then return nil, problem, leave end
    end
    if reason then return nil, reason end
    return self.io:flush()
end

function Server:attach(id, io)
    if self.closed then return nil, "closed" end
    if id == nil or id ~= id then return nil, "missing peer ID" end
    if self.peers[id] then return nil, "already connected" end
    if self.count >= self.capacity then return nil, "connection limit" end
    local peer = setmetatable({ io = io }, Peer)
    peer.notify = function(change) return peer:push("change", change) end
    self.peers[id], self.count = peer, self.count + 1
    return peer
end

function Server:drop(id, reason, leave)
    local peer = self.peers[id]
    if not peer then return false end
    self.peers[id], self.count = nil, self.count - 1
    local io, attachment = peer.io, peer.attachment
    peer.io, peer.exchange, peer.attachment = nil, nil, nil
    pcall(io.close, io)
    if attachment then
        if leave then attachment:leave() else attachment:disconnect() end
    end
    if self.departed then self.departed(id, reason, not leave and attachment or nil) end
    return true
end

function Server:update()
    for id, peer in pairs(self.peers) do
        local ok, live, reason, leave = pcall(peer.step, peer)
        if not ok then self:drop(id, "peer failed")
        elseif not live then self:drop(id, reason, leave) end
    end
end

function Server:close()
    self.closed = true
    for id in pairs(self.peers) do self:drop(id, "closed", true) end
end

return function(options)
    local limit = assert(options.capacity)
    assert(limit > 0 and limit % 1 == 0, "expected bounded connection count")
    return setmetatable({ capacity = limit, peers = {}, count = 0, departed = options.departed }, Server)
end

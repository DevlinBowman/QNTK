-- Keep a lobby connection across matches. Retire the decision client when
-- its seat ends and preserve it only when recovering the same match.
local Remote = require("porta.client.remote")
local Participant = {}
Participant.__index = Participant

local function retire(self)
    if self.remote then self.remote:close() end
    self.remote, self.client = nil, nil
end

local function status(self, event)
    if event.status == "playing" then
        retire(self)
        self.remote = Remote(self.link.request, { patch = self.patch, diagnostic = self.diagnostic })
        self.client = self.remote.client
    elseif event.status == "waiting" or event.status == "lobby" then
        retire(self)
    end
    if self.publish then self.publish(event, self.client) end
end

function Participant:notify(change)
    if self.client then return self.client:notify(change) end
end

function Participant:update()
    if not self.link then return nil, "disconnected" end
    local ok, reason = self.link:update(self, function(event) status(self, event) end)
    if not ok then self:disconnect() end
    return ok, reason
end

function Participant:disconnect()
    if not self.link then return false end
    self.link:close()
    self.link = nil
    if self.remote then return self.remote:disconnect() end
    return true
end

function Participant:recover(link)
    if self.link or not self.remote then
        link:close()
        return nil, "no disconnected match"
    end
    local result, reason = self.remote:recover(link.request)
    if not result then link:close(); return nil, reason end
    self.link = link
    return result
end

function Participant:close()
    retire(self)
    if self.link then self.link:close() end
    self.link = nil
end

function Participant:leave()
    if not self.link then return nil, "disconnected" end
    local sent, reason = self.link:leave()
    self:close()
    return sent, reason
end

return function(link, options)
    options = options or {}
    return setmetatable({ link = assert(link), publish = options.status, patch = options.patch,
        diagnostic = options.diagnostic }, Participant)
end

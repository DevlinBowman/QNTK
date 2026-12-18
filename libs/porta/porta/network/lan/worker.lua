-- Run bounded admission, game delivery, discovery and local commands on the
-- worker's loop. The owner supplies already admitted channels and the stop signal.
local Host = require("porta.network.lan.host")
local Worker = {}
Worker.__index = Worker

function Worker:admit()
    for _ = 1, self.batch do
        local entry, reason = self.nextPeer()
        if entry == false then return true end
        if not entry then return nil, reason or "admission failed" end
        local accepted, problem
        if entry.returning then accepted, problem = self.host:rejoin(entry.id, entry.channel)
        else accepted, problem = self.host:admit(entry.id, entry.channel, entry.member) end
        if not accepted then self.report(problem) end
    end
    return true
end

function Worker:tick()
    if self.closed then return nil, "closed" end
    local ready, reason = self:admit()
    if not ready then return nil, reason end
    for _ = 1, self.batch do
        local command = self.command()
        if not command then break end
        local done, problem = self.host:command(command)
        if not done then self.report(problem) end
    end
    local ok, problem = self.host:update()
    if not ok then return nil, problem end
    if self.announcement then
        local sent, issue = self.announcement:update(self.host.occupancy)
        if sent == nil then self.report(issue) end
    end
    return true
end

function Worker:close()
    if self.closed then return end
    self.closed = true
    if self.stopAdmission then pcall(self.stopAdmission) end
    if self.announcement then pcall(self.announcement.close, self.announcement) end
    self.host:close()
end

function Worker:run(stopping, wait)
    local function loop()
        while not stopping() do
            local ok, reason = self:tick()
            if not ok then return nil, reason end
            wait()
        end
        return true
    end
    local ok, done, reason = pcall(loop)
    self:close()
    if not ok then return nil, "LAN worker failed" end
    return done, reason
end

return function(options)
    return setmetatable({ host = Host(options), command = assert(options.command),
        nextPeer = assert(options.nextPeer), stopAdmission = options.stopAdmission,
        announcement = options.announcement, report = assert(options.report), batch = 8 }, Worker)
end

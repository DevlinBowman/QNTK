-- Count requests in bounded windows and probe idle transports. Silence
-- expires a transport independently of game revisions and pause state.
local Traffic = {}
Traffic.__index = Traffic

function Traffic.new(now, policy)
    return setmetatable({ started = now, requests = 0, commits = 0, limited = 0,
        seen = now, ping = now, sequence = 0, since = now, used = 0,
        heartbeat = policy.heartbeat, budget = policy.requests }, Traffic)
end

function Traffic:expired(now)
    return self.heartbeat and now - self.seen >= self.heartbeat.timeout
end

function Traffic:probe(now)
    if not self.heartbeat then return end
    if now - math.max(self.seen, self.ping) < self.heartbeat.interval then return end
    self.ping, self.sequence = now, self.sequence + 1
    return self.sequence
end

function Traffic:admit(now)
    self.seen = now
    self.requests = self.requests + 1
    if not self.budget then return true end
    if now - self.since >= self.budget.window then self.since, self.used = now, 0 end
    if self.used >= self.budget.limit then
        self.limited = self.limited + 1
        return false
    end
    self.used = self.used + 1
    return true
end

function Traffic:inspect()
    return { started = self.started, lastSeen = self.seen, requests = self.requests,
        commits = self.commits, limited = self.limited }
end

return Traffic

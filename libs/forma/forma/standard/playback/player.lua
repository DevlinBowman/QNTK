-- A player owns one host timeline. Only due nodes and explicitly released
-- waits enter the work queue. Draw and inspection never advance elapsed time.
local Author = require("forma.standard.playback.author")
local Due = require("forma.standard.playback.execution.due")
local Timeline = require("forma.standard.playback.execution.timeline")
local Lifetime = require("forma.standard.playback.execution.lifetime")
local Submission = require("forma.standard.playback.execution.submission")
local methods = {}

local function process(p)
    local failed
    p.busy = true
    for _, node in ipairs(p.queue) do
        if node.run.player then
            local work = node.settle and Timeline.settle or Timeline.visit
            local ok, reason = pcall(work, p, node.settle and node.run or node)
            if not ok then
                Lifetime.finish(node.run, "cancelled", p.now)
                failed = failed or reason
            end
        end
    end
    p.queue, p.busy = {}, false
    if failed then error(failed, 0) end
end

local function idle(p)
    assert(not p.busy, "cannot change playback during evaluation")
    return p
end

function methods:play(plan, options)
    idle(self)
    local handle = Lifetime.admit(self, plan, options or {})
    process(self)
    return handle
end

function methods:advance(dt)
    idle(self)
    Author.time(dt)
    self.busy = true
    local ok, transitions = pcall(self.ui.advance, self.ui, dt)
    self.busy = false
    if not ok then error(transitions, 0) end
    local before = self.stats.samples
    if dt > 0 then
        local step = dt - self.correction
        local now = Author.time(self.now + step)
        self.correction = (now - self.now) - step
        self.now = now
        while self.heap[1] and Due.reached(now, self.heap[1].due) do
            local node = self.heap[1]
            Due.remove(self.heap, node)
            Timeline.enqueue(self, node, now)
        end
    end
    if self.queue[1] then process(self) end
    return self.stats.samples - before + transitions
end

function methods:set_rate(clock, rate)
    idle(self)
    assert(type(clock) == "string" and clock ~= "", "expected clock name")
    if (self.rates[clock] or 1) == Author.time(rate) then return end
    for node in pairs(self.timed) do
        if node.item.spec.clock == clock then
            node.base, node.anchor = Timeline.elapsed(self, node), self.now
            Due.remove(self.heap, node)
            Timeline.enqueue(self, node, self.now)
        end
    end
    self.rates[clock] = rate
    process(self)
end

function methods:reset()
    Lifetime.reset(idle(self))
end

local function earlier(a, b)
    if a.time ~= b.time then return a.time < b.time end
    if a.id ~= b.id then return a.id < b.id end
    if a.order ~= b.order then return a.order < b.order end
    return a.name < b.name
end

function methods:drain()
    idle(self)
    local cues = self.cues
    self.cues = {}
    table.sort(cues, earlier)
    return cues
end

function methods:draw()
    idle(self)
    self.busy = true
    local ok, receipt = pcall(Submission.draw, self)
    self.busy = false
    if not ok then error(receipt, 0) end
    return receipt
end

function methods:acknowledge(receipt)
    if not Submission.acknowledge(idle(self), receipt) then return false end
    process(self)
    return true
end

local function installRuns(F)
    local run = {}
    local wrap, read = F.record("Forma playback run", run)
    function run:status() return read(self).status end
    function run:explain() return require("forma.standard.playback.report")(read(self)) end
    function run:cancel()
        local r = read(self)
        if not r.player then return false end
        local p = idle(r.player)
        Lifetime.finish(r, "cancelled", p.now)
        process(p)
        return true
    end
    function run:settle()
        local r = read(self)
        if not r.player then return false end
        local p = idle(r.player)
        r.settling = true
        if r.status == "playing" then
            Timeline.enqueue(p, { settle = true, run = r }, p.now)
            process(p)
        end
        return true
    end
    function run:signal(name)
        local r = read(self)
        if not r.player or r.signals[name] ~= false then return false end
        local p = idle(r.player)
        r.signals[name] = true
        for _, node in ipairs(r.nodes) do
            if node.waiting and node.item.name == name then Timeline.enqueue(p, node, p.now) end
        end
        process(p)
        return true
    end
    return wrap
end

return function(F)
    local read = Author.install(F)
    local wrap = installRuns(F)
    local api = {}
    local make, state = F.record("Forma player", api)
    for key, fn in pairs(methods) do
        api[key] = function(self, ...) return fn(state(self), ...) end
    end
    function api:stats()
        local result = {}
        for k, value in pairs(state(self).stats) do result[k] = value end
        return result
    end
    function F.player(ui)
        return make {
            ui = ui, read = read, wrap = wrap, finish = Lifetime.finish, serial = 0,
            now = 0, correction = 0, heap = {}, queue = {}, rates = {}, lanes = {},
            live = {}, cues = {}, views = {}, timed = {},
            stats = { active = 0, wakeups = 0, samples = 0, writes = 0 },
        }
    end
end

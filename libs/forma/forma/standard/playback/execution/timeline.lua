-- Translate host intervals into local clip time. Dependency edges carry the
-- actual crossing instant so children consume only the remaining host time.
local Author = require("forma.standard.playback.author")
local Due = require("forma.standard.playback.execution.due")
local Timeline = {}

function Timeline.enqueue(p, node, at)
    node.at = at
    p.queue[#p.queue + 1] = node
end

local function emit(p, node, event, at)
    for _, nextNode in ipairs(node.edges[event] or {}) do
        nextNode.pending = nextNode.pending - 1
        nextNode.start = math.max(nextNode.start or 0, at)
        if nextNode.pending == 0 then Timeline.enqueue(p, nextNode, nextNode.start) end
    end
end

local function complete(p, node, at)
    local run = node.run
    node.done = true
    if node.item.spec then p.timed[node] = nil end
    p.views[node] = nil
    emit(p, node, false, at)
    run.remaining = run.remaining - 1
    run.endTime = math.max(run.endTime, at)
    if run.remaining == 0 then p.finish(run, run.reduced and "settled" or "finished", run.endTime) end
end

local function rate(p, node)
    return p.rates[node.item.spec.clock] or 1
end

function Timeline.elapsed(p, node)
    return node.base + (p.now - node.anchor) * rate(p, node)
end

local function instant(p, node, time)
    if time <= node.base then return node.anchor end
    local speed = rate(p, node)
    if speed == 0 then return math.huge end
    return node.anchor + (time - node.base) / speed
end

local function markers(p, node)
    local run = node.run
    local nextTime = math.huge
    for name, time in pairs(node.item.spec.marks) do
        if not node.fired[name] then
            local at = instant(p, node, time)
            if Due.reached(p.now, at) then
                at = math.min(at, p.now)
                node.fired[name] = true
                p.cues[#p.cues + 1] = {
                    run = run.handle, occurrence = run.occurrence, target = node.item.target,
                    name = name, time = at, id = run.id, order = node.order,
                }
                emit(p, node, name, at)
            else
                nextTime = math.min(nextTime, at)
            end
        end
    end
    return nextTime
end

local function pose(p, node, progress)
    if node.progress == progress then return end
    local item, run = node.item, node.run
    local count = run.lease:publish(item.target, Author.sample, item.spec, progress)
    p.stats.writes = p.stats.writes + count
    p.stats.samples = p.stats.samples + 1
    node.progress = progress
end

-- Count whole steps across cycles. Adding a cycle duration to a fractional
-- step independently can lose a frame at decimal and film-rate intervals.
local function discrete(p, node, elapsed)
    local spec = node.item.spec
    local tick = math.floor(elapsed / spec.step)
    if Due.reached(p.now, instant(p, node, (tick + 1) * spec.step)) then tick = tick + 1 end
    pose(p, node, (tick % spec.count) / spec.count)
    if spec.count == 1 then return math.huge end
    return instant(p, node, (tick + 1) * spec.step)
end

local function sample(p, node, elapsed, ended)
    local spec = node.item.spec
    if node.item.kind == "delay" then return math.huge end
    if ended then
        pose(p, node, 1)
        return math.huge
    end
    if spec.step then return discrete(p, node, elapsed) end
    local localTime = spec.loop and elapsed % spec.duration or elapsed
    pose(p, node, localTime / spec.duration)
    return rate(p, node) > 0 and p.now or math.huge
end

function Timeline.schedule(p, node)
    local spec = node.item.spec
    local finish = spec.loop and math.huge or instant(p, node, spec.duration)
    local ended = Due.reached(p.now, finish)
    local nextPose = sample(p, node, Timeline.elapsed(p, node), ended)
    local nextMark = markers(p, node)
    if ended then return complete(p, node, math.min(finish, p.now)) end
    Due.add(p.heap, node, math.min(nextPose, nextMark, finish))
end

-- Reduced motion removes timed intervals and incidental cues. An external
-- prerequisite still belongs to the host, even when the reveal is instant.
local function reduced(p, node)
    if node.item.kind == "clip" then pose(p, node, 1) end
    for name in pairs(node.item.spec.marks) do emit(p, node, name, node.at) end
    complete(p, node, node.at)
end

function Timeline.visit(p, node)
    local item = node.item
    p.stats.wakeups = p.stats.wakeups + 1
    if item.kind == "view" then
        if node.submitted then return complete(p, node, node.at) end
        p.views[node] = true
    elseif item.kind == "wait" then
        if node.run.signals[item.name] then return complete(p, node, node.at) end
        node.waiting = true
    elseif node.run.reduced then
        reduced(p, node)
    else
        if not node.anchor then
            node.anchor, node.base, node.fired = node.at, 0, {}
            p.timed[node] = true
        end
        Timeline.schedule(p, node)
    end
end

function Timeline.settle(p, run)
    local batch = {}
    for _, node in ipairs(run.nodes) do
        local item = node.item
        if item.kind == "clip" then
            local fields = batch[item.target] or {}
            for key, value in pairs(item.spec.final) do fields[key] = value end
            batch[item.target] = fields
        end
    end
    p.stats.writes = p.stats.writes + run.lease:publish(batch)
    p.finish(run, "settled", p.now)
end

return Timeline

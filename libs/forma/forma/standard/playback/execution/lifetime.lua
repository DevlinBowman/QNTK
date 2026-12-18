-- Own run identities, admission, cancellation and subject queues independently
-- of sampling. A retired visit cannot pass its rights to a replacement key.
local Graph = require("forma.standard.playback.graph")
local Due = require("forma.standard.playback.execution.due")
local Timeline = require("forma.standard.playback.execution.timeline")
local Lifetime = {}

local function activate(p, run, at)
    run.status = "playing"
    run.lease:activate()
    if run.settling then
        Timeline.enqueue(p, { run = run, settle = true }, at)
        return
    end
    for _, node in ipairs(run.nodes) do
        if node.pending == 0 then Timeline.enqueue(p, node, at) end
    end
end

local function leave(p, run, at)
    local lane = run.lane
    if not lane then return end
    local first = lane[1] == run
    for index, member in ipairs(lane) do
        if member == run then table.remove(lane, index) break end
    end
    if #lane == 0 then
        p.lanes[run.key] = nil
    elseif first and not p.resetting then
        activate(p, lane[1], at)
    end
end

local function revoke(p, run)
    for i = #p.cues, 1, -1 do
        if p.cues[i].run == run.handle then table.remove(p.cues, i) end
    end
end

function Lifetime.finish(run, reason, at)
    local p = run.player
    if not p then return false end
    if reason ~= "finished" then revoke(p, run) end
    for _, node in ipairs(run.nodes) do
        Due.remove(p.heap, node)
        p.timed[node], p.views[node] = nil, nil
        if p.frame then p.frame[node] = nil end
    end
    run.lease:release()
    p.live[run] = nil
    p.stats.active = p.stats.active - 1
    run.status = reason
    leave(p, run, at)
    run.player, run.handle, run.nodes, run.lease, run.lane, run.signals = nil
    return true
end

local function reserve(p, run, graph, options)
    run.lease = p.ui:lease {
        owner = run.owner, targets = graph.targets, hide = options.hide,
        outputs = graph.outputs, group = run.lane,
        retire = function() Lifetime.finish(run, "cancelled", p.now) end,
    }
end

function Lifetime.admit(p, plan, options)
    local graph = Graph.compile(p.read, plan)
    local key = options.lane
    local run = {
        player = p, id = p.serial + 1, owner = assert(options.owner, "expected playback owner"),
        occurrence = options.occurrence, key = key, lane = key and (p.lanes[key] or {}),
        nodes = graph.ordered, remaining = #graph.nodes, signals = graph.signals,
        status = "queued", endTime = p.now, reduced = options.reduced,
    }
    for _, node in ipairs(run.nodes) do
        node.run = run
        if node.item.spec and node.item.spec.loop then
            assert(not key and #run.nodes == 1, "cannot join unbounded playback")
        end
    end
    reserve(p, run, graph, options)
    run.handle = p.wrap(run)
    p.serial, p.live[run] = run.id, true
    p.stats.active = p.stats.active + 1
    if run.lane then
        p.lanes[key] = run.lane
        run.lane[#run.lane + 1] = run
        if #run.lane > 1 then return run.handle end
    end
    activate(p, run, p.now)
    return run.handle
end

function Lifetime.reset(p)
    p.resetting = true
    while next(p.live) do Lifetime.finish(next(p.live), "cancelled", p.now) end
    p.cues, p.queue, p.frame, p.resetting = {}, {}, nil, nil
end

return Lifetime

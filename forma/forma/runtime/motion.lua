-- Schedule only moving property owners. Stage all sampler outputs before
-- publishing a frame so rejected samples cannot advance unrelated runs.
local Timing = require("forma.authoring.timing")
local Properties = require("forma.authoring.properties")
local Publication = require("forma.geometry.publication")
local Motion = {}

local function finish(tree, run, reason)
    local active, stats = tree.active, tree.stats
    local last = active[#active]
    active[run.index] = last
    last.index = run.index
    active[#active] = nil
    run.cell.run, run.cell.terminal = nil, reason
    stats.active = #active
    if reason == "finished" then stats.finishes = stats.finishes + 1
    else stats.cancels = stats.cancels + 1 end
end

function Motion.stop(tree, cell, reason)
    if cell.run then finish(tree, cell.run, reason) end
end

function Motion.start(v, name, cell, value, timing)
    local tree = v.tree
    local spec = Timing.read(timing)
    local from = cell.value
    if Properties.automatic(v.node, name, cell.source) then
        Publication.prepare(tree)
        from = v.geometry[name]
    end
    Motion.stop(tree, cell, "retargeted")
    if spec.duration == 0 or from == value then return false end
    local index = #tree.active + 1
    local run = {
        visit = v, field = name, cell = cell, spec = spec,
        from = from, to = value, elapsed = 0, correction = 0, index = index,
    }
    tree.active[index], cell.run = run, run
    tree.stats.starts = tree.stats.starts + 1
    tree.stats.active = index
    return true
end

local function sample(run, dt)
    local spec, v = run.spec, run.visit
    -- Preserve fractional frame time over repeated additions. Never end a
    -- run early by applying an arbitrary epsilon to its duration.
    local step = dt - run.correction
    local elapsed = run.elapsed + step
    run.next_correction = (elapsed - run.elapsed) - step
    elapsed = math.min(spec.duration, elapsed)
    local value = run.to
    if elapsed < spec.duration then
        value = spec.sample(run.from, run.to, elapsed / spec.duration)
    end
    run.pending = Properties.validate(v.node.rules[run.field], value, v.path .. "." .. run.field)
    run.next_time = elapsed
    run.previous, run.source = run.cell.value, run.cell.source
end

local function stage(tree, dt)
    for _, run in ipairs(tree.active) do sample(run, dt) end
end

local function apply(tree, publish)
    for _, run in ipairs(tree.active) do
        if run.pending ~= run.previous or Properties.automatic(run.visit.node, run.field, run.source) then
            publish(run.visit, run.field, run.cell, run.pending)
        end
    end
    if tree.root.dirty then Publication.prepare(tree) end
end

local function commit(tree)
    local count = #tree.active
    for i = count, 1, -1 do
        local run = tree.active[i]
        run.elapsed, run.correction = run.next_time, run.next_correction
        if run.elapsed == run.spec.duration then finish(tree, run, "finished") end
    end
    tree.stats.samples = tree.stats.samples + count
    return count
end

function Motion.advance(tree, dt, publish)
    assert(not tree.busy, "cannot advance during evaluation")
    assert(type(dt) == "number" and dt >= 0 and dt < math.huge, "expected finite nonnegative delta")
    if dt == 0 or #tree.active == 0 then return 0 end
    if tree.root.dirty then Publication.prepare(tree) end
    tree.busy = "sampling"
    local ok, reason = pcall(stage, tree, dt)
    tree.busy = nil
    if not ok then error(reason, 0) end
    ok, reason = pcall(apply, tree, publish)
    if not ok then
        for _, run in ipairs(tree.active) do
            run.cell.value, run.cell.source = run.previous, run.source
        end
        error(reason, 0)
    end
    return commit(tree)
end

return Motion

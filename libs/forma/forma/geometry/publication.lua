-- Publish an entire geometry revision together. On failure restore pending
-- geometry edits and keep the last complete arrangement available to readers.
local Solve = require("forma.geometry.solve")
local Invalidation = require("forma.geometry.invalidation")
local Resources = require("forma.runtime.mounting.resource_subscriptions")
local Publication = {}

local function publish(stats, pending, changed)
    for v, g in pairs(pending) do
        v.geometry = g
        if changed then changed(v) end
        if g.resized then stats.sizes = stats.sizes + 1 end
        if v.node.measure and g.resized then
            v.measures = v.measures + 1
            stats.measures = stats.measures + 1
        end
        if v.node.arrange then
            v.arrangements = v.arrangements + 1
            stats.arrangements = stats.arrangements + 1
        end
    end
    stats.solves = stats.solves + 1
end

local function rollback(tree)
    for cell, original in pairs(tree.undo) do
        cell.value, cell.source = original.value, original.source
    end
    tree.stats.failures = tree.stats.failures + 1
end

function Publication.stage(tree, pending)
    assert(tree.busy ~= "layout", "geometry dependency cycle during evaluation")
    tree.busy = "layout"
    local ok, reason = pcall(Solve.stage, tree, pending)
    tree.busy = nil
    if not ok then error(reason, 0) end
end

function Publication.finish(tree, pending, ok)
    if ok then publish(tree.stats, pending, tree.on_geometry) else rollback(tree) end
    Resources.complete(tree, ok)
    Invalidation.clear(tree)
end

function Publication.prepare(tree)
    assert(tree.busy ~= "layout", "geometry dependency cycle during evaluation")
    if tree.root.geometry and not tree.root.dirty then return end
    local pending = {}
    local ok, reason = pcall(Publication.stage, tree, pending)
    Publication.finish(tree, pending, ok)
    if not ok then error(reason, 0) end
end

return Publication

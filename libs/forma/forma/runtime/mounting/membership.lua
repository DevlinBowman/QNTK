-- Reconcile one keyed layout in a transaction. Surviving visits keep
-- their local cells, resources and input ownership until a valid commit.
local Structure = require("forma.authoring.structure")
local Invalidation = require("forma.geometry.invalidation")
local Publication = require("forma.geometry.publication")
local Tree = require("forma.runtime.mounting.tree")
local Values = require("forma.runtime.properties.values")
local Layers = require("forma.runtime.rendering.layers")
local Resources = require("forma.runtime.mounting.resource_subscriptions")
local Membership = {}

local function changed(v, entries)
    local different = #entries ~= #v.children
    for i, entry in ipairs(entries) do
        local old = v.by_key[entry.key]
        assert(not old or old.node == entry.node, v.path .. " changed declaration for live key " .. entry.key)
        if not old or old.index ~= i then different = true end
    end
    return different
end

local function prepare(v, entries, staged)
    local order, lookup = {}, {}
    for index, entry in ipairs(entries) do
        local child = v.by_key[entry.key] or Tree.insert(v, entry, index, staged)
        order[index], lookup[entry.key] = child, child
    end
    return order, lookup
end

local function commit(v, previous, lookup)
    local old, tree = v.by_key, v.tree
    v.by_key = lookup
    for i, child in ipairs(v.children) do
        child.index = i
        if not old[child.key] then Layers.attach(child, v.inherit_bake, v.child_layer) end
    end
    for _, child in ipairs(previous) do
        if not lookup[child.key] then Tree.retire(child) end
    end
    tree.stats.reconciles = tree.stats.reconciles + 1
    tree.presented, tree.picks = false, nil
end

function Membership.reconcile(v, items)
    local tree = v.tree
    assert(not tree.busy, "cannot reconcile during evaluation")
    assert(v.by_key, v.path .. " requires a keyed layout")
    local entries = Structure.ordered(items, v.path, v.by_key)
    Structure.keyed(entries, v.path)
    if not changed(v, entries) then return false end
    if tree.root.dirty then Publication.prepare(tree) end
    local previous, staged = v.children, {}
    tree.busy = "membership"
    local ok, order, lookup = pcall(prepare, v, entries, staged)
    tree.busy = nil
    if ok then
        v.published_children, v.children = previous, order
        Invalidation.membership(v)
        ok, order = pcall(Publication.prepare, tree)
        v.published_children = nil
    end
    if not ok then
        v.children = previous
        for _, child in ipairs(staged) do
            Resources.detach(child)
            Values.detach(child)
        end
        tree.stats.visits = tree.stats.visits - #staged
        error(order, 0)
    end
    commit(v, previous, lookup)
    return true
end

return Membership

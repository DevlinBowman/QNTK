-- Build the ordered visit tree and public name indices once. The structural
-- parent owns placement while the closest enclosing component owns bindings.
local Values = require("forma.runtime.properties.values")
local Layers = require("forma.runtime.rendering.layers")
local Structure = require("forma.authoring.structure")
local Composition = require("forma.authoring.composition")
local Ownership = require("forma.runtime.interaction.ownership")
local Lease = require("forma.runtime.presentation.lease")
local Resources = require("forma.runtime.mounting.resource_subscriptions")
local Tree = {}

local function add_names(v, entry, child)
    if entry.name then v.parts[entry.name] = child end
    if child.node.kind == "layout" then
        for name, part in pairs(child.parts) do v.parts[name] = part end
    end
end

local function population(v, scope)
    if not v.node.populate then return v.node.children end
    local props = {}
    for name, cell in pairs(v.cells) do props[name] = cell.value end
    local items = v.node.populate(props)
    local _, entries = Structure.split({ children = items }, v.path)
    for i, entry in ipairs(entries) do
        assert(not entry.name and not entry.key, v.path .. " generated children are ordinal")
        Composition.check_parent(entry.node, scope and scope.node.rules or {}, v.path .. ".children[" .. i .. "]")
    end
    return entries, items
end

local function mount(tree, node, parent, owner, path, index, staged)
    local v = {
        tree = tree, node = node, parent = parent, owner = owner, path = path,
        resources = node.resources or parent and parent.resources or tree.resources,
        index = index, parts = {}, children = {}, measures = 0, arrangements = 0,
    }
    if staged then staged[#staged + 1] = v end
    if node.keyed then v.by_key = {} end
    tree.stats.visits = tree.stats.visits + 1
    v.has_live = node.baked == false or node.projected or node.keyed
    Values.install(v)
    local scope = node.kind == "component" and v or owner
    local entries, declarations = population(v, scope)
    for i, entry in ipairs(entries) do
        local suffix = entry.name and ".parts." .. entry.name or ".children[" .. i .. "]"
        if entry.key then suffix = ".items[" .. string.format("%q", entry.key) .. "]" end
        local child = mount(tree, entry.node, v, scope, path .. suffix, i, staged)
        if entry.key then
            child.key = entry.key
            v.by_key[entry.key] = child
        end
        child.declaration = declarations and declarations[i]
        v.children[i] = child
        if child.has_live then v.has_live = true end
        if not declarations and not entry.key then add_names(v, entry, child) end
    end
    return v
end

function Tree.insert(parent, entry, index, staged)
    local path = parent.path .. ".items[" .. string.format("%q", entry.key) .. "]"
    local scope = parent.owner
    Composition.check_parent(entry.node, scope and scope.node.rules or {}, path)
    local child = mount(parent.tree, entry.node, parent, scope, path, index, staged)
    child.key = entry.key
    return child
end

function Tree.retire(v)
    Lease.retire(v)
    for _, child in ipairs(v.children) do Tree.retire(child) end
    Ownership.retire(v)
    Values.detach(v)
    Resources.detach(v)
    Layers.detach(v)
    v.tree.stats.retired = v.tree.stats.retired + 1
    local path = v.path
    for k in pairs(v) do v[k] = nil end
    v.retired, v.path = true, path
end

function Tree.mount(node, resources, scope)
    local tree = {
        resources = resources, scope = scope,
        active = {}, captures = {}, undo = {}, dirty = {}, layers = {},
        stats = { composites = 0, passes = 0, peak_pixels = 0, snapshots = 0,
            starts = 0, active = 0, samples = 0, finishes = 0, cancels = 0,
            retired = 0, reconciles = 0, probes = 0, picks = 0, bakes = 0, reuses = 0, canvases = 0, pixels = 0,
            visits = 0, solves = 0, measures = 0, arrangements = 0,
            sizes = 0, paints = 0, contexts = 0, failures = 0 },
    }
    local staged = {}
    local ok, root = pcall(mount, tree, node, nil, nil, "root", nil, staged)
    if not ok then
        for _, visit in ipairs(staged) do Values.detach(visit) end
        error(root, 0)
    end
    tree.root = root
    Layers.attach(tree.root)
    return tree
end

return Tree

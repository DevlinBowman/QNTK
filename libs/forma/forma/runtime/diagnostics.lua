-- Build detached diagnostics on demand. Only enabled trees retain a bounded
-- history of invalidations, and the records never hold retired visits.
local Geometry = require("forma.geometry.inspection")
local Publication = require("forma.geometry.publication")
local Values = require("forma.runtime.properties.values")
local Diagnostics = {}

-- Keep the diagnostic snapshot detached. Include numeric and flag values
-- plus public control identities, leaving arbitrary text and handles out.
local function presented(v,names)
    local values = {}
    for _,name in ipairs(names) do
        local value = Values.presented(v,name)
        local kind = type(value)
        if kind=="number" or kind=="boolean" or (kind=="string" and (name=="id" or name=="label")) then
            values[name] = value
        end
    end
    return values
end

local function record(history, visit, phase, cause)
    history.cursor = history.cursor % history.limit + 1
    history[history.cursor] = {
        path = visit.path, cause = cause, phase = phase, solve = visit.tree.stats.solves,
    }
end

function Diagnostics.trace(tree, limit)
    assert(type(limit) == "number" and limit >= 0 and limit % 1 == 0 and limit <= 4096)
    tree.history = limit > 0 and { limit = limit, cursor = 0, record = record } or nil
end

local function copy(t)
    local result = {}
    for k,v in pairs(t) do result[k] = v end
    return result
end

local function add(v, output, x, y, surface)
    local b = Geometry.visible(v)
    local inside = not x or b and x >= b.x and y >= b.y and x < b.x+b.width and y < b.y+b.height
    if not inside and v.geometry.clip then return end
    if v.baked or v.split_surface then surface = v.path end
    if inside then
        local names = {}
        for name in pairs(v.cells) do names[#names+1] = name end
        table.sort(names)
        local data = { path = v.path, kind = v.node.kind, key = v.key, bounds = b, properties = names,
            values = presented(v,names),
            parent = v.parent and v.parent.path, focused = v.tree.focus == v, layer = surface,
            measures = v.measures, arrangements = v.arrangements, cause = v.geometry.cause }
        if v.layer then
            data.pixels, data.captures = v.layer.canvas and v.layer.pixels or 0, v.layer.captures
            data.paint_cause, data.dirty = v.layer.cause, v.layer.dirty
        end
        output.nodes[#output.nodes + 1] = data
    end
    for _, child in ipairs(v.children) do add(child, output, x, y, surface) end
end

function Diagnostics.inspect(tree, x, y)
    if not tree then return end
    assert(not tree.busy, "inspect between frames")
    Publication.prepare(tree)
    local out = { name = tree.name, nodes = {}, history = {}, captures = {}, stats = copy(tree.stats), transitions = {} }
    local h = tree.history
    if h then
        for i = 1, #h do out.history[i] = copy(h[(h.cursor-i) % h.limit+1]) end
    end
    for stream, claim in pairs(tree.captures) do out.captures[stream] = claim.owner.path end
    for i, run in ipairs(tree.active) do
        out.transitions[i] = { path = run.visit.path, field = run.field, elapsed = run.elapsed, duration = run.spec.duration }
    end
    add(tree.root, out, x, y)
    return out
end

return Diagnostics

-- Resolve a dirty branch in local coordinates. A transaction stages only
-- changed results and can inspect dirty descendants before reflowing ancestors.
local Context = require("forma.geometry.context")
local Properties = require("forma.authoring.properties")
local Solve = {}

local function explicit(v, key)
    local cell = v.cells[key]
    if not Properties.automatic(v.node, key, cell.source) then return cell.value end
end

local function constraints(v, w, h, variant, fit)
    local width, height = explicit(v, "width"), explicit(v, "height")
    if fit == "x" or fit == "both" then width = w end
    if fit == "y" or fit == "both" then height = h end
    local pad = v.node.kind == "layout" and v.cells.padding.value or 0
    return {
        fit = fit, variant = variant, width = width, height = height, padding = pad,
        inner_w = math.max(0, (width or w) - 2 * pad),
        inner_h = math.max(0, (height or h) - 2 * pad),
        overflow = false,
    }
end

local function size(v, g, visit, probe)
    if v.node.measure then return Context.measure(v, g, visit, probe) end
    if v.node.kind == "visual" then
        assert(not g.variant, v.path .. " cannot measure a variant")
        return g.width, g.height
    end
    g.offers = { { g.inner_w, g.inner_h, g.variant, g.fit } }
    local child = visit(v.children[1], g.inner_w, g.inner_h, g.variant, g.fit)
    if g.variant then g.overflow = child.overflow end
    return child.width, child.height
end

local function measured(v, g, visit, probe)
    local w, h = size(v, g, visit, probe)
    local padding = g.padding * 2
    g.wanted_w, g.wanted_h = w + padding, h + padding
    g.width = g.width or math.min(w, g.inner_w) + padding
    g.height = g.height or math.min(h, g.inner_h) + padding
    assert(g.width < math.huge and g.height < math.huge, v.path .. " measure: size overflow")
    g.overflow = g.overflow or g.wanted_w > g.width or g.wanted_h > g.height
    g.resized = true
end

local function changed_child(v, old, visit)
    local changed = false
    for index in pairs(v.dirty.children) do
        local child = v.children[index]
        local offer = old.offers[index]
        local result = visit(child, offer[1], offer[2], offer[3], offer[4])
        local previous = child.geometry
        if previous.width ~= result.width or previous.height ~= result.height then changed = true end
    end
    return changed
end

local function reuse_size(old, g)
    g.width, g.height = old.width, old.height
    g.wanted_w, g.wanted_h = old.wanted_w, old.wanted_h
    g.overflow = g.wanted_w > g.width or g.wanted_h > g.height
    g.probed = old.probed
    g.measure_reads, g.offers, g.plan = old.measure_reads, old.offers, old.plan
end

local function evaluate(v, g, visit, current, probe)
    local old, dirty = v.geometry, v.dirty
    local needs_size = not old or old.fit ~= g.fit
        or g.width and old.width ~= g.width or g.height and old.height ~= g.height
        or g.inner_w ~= old.inner_w or g.inner_h ~= old.inner_h
        or g.variant ~= old.variant or dirty and (dirty.measure or old.probed and next(dirty.children) or g.variant ~= nil)
    if not needs_size and not dirty then return old end
    if not needs_size then needs_size = changed_child(v, old, visit) end
    if needs_size then
        measured(v, g, visit, probe)
    elseif dirty.arrange then
        reuse_size(old, g)
    else
        return old
    end
    g.cause = dirty and dirty.cause or (old and "child size or constraints" or "mount")
    if v.node.kind == "layout" then Context.arrange(v, g, current) end
    return g
end

function Solve.stage(tree, pending, root, width, height, choice, fitting)
    local function current(v)
        return pending[v] or v.geometry
    end
    local function probe(v, w, h, variant, fit)
        tree.stats.probes = tree.stats.probes + 1
        return Solve.stage(tree, {}, v, w, h, variant, fit)
    end
    local function visit(v, w, h, variant, fit)
        local old = current(v)
        if old and not fit and not old.fit and old.variant == variant and (pending[v] or not v.dirty) then
            local width, height = explicit(v, "width"), explicit(v, "height")
            local pad = old.padding * 2
            if (width or math.max(0, w - pad) == old.inner_w)
                and (height or math.max(0, h - pad) == old.inner_h) then return old end
        end
        local next_geometry = evaluate(v, constraints(v, w, h, variant, fit), visit, current, probe)
        if next_geometry ~= v.geometry then pending[v] = next_geometry end
        return next_geometry
    end
    return visit(root or tree.root, width or math.huge, height or math.huge, choice, fitting)
end

return Solve

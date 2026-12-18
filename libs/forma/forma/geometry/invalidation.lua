-- Mark exactly the phases that consumed a changed property. Ancestors
-- initially need only a child-size check, not an unconditional measurement.
local Invalidation = {}

local function mark(v)
    if v.dirty then return v.dirty end
    v.dirty = { children = {} }
    local affected = v.tree.dirty
    affected[#affected + 1] = v
    if v.parent then mark(v.parent).children[v.index] = true end
    return v.dirty
end

function Invalidation.change(v, name, cause)
    local g = v.geometry
    if not g then return false end
    local measure = name == "width" or name == "height" or name == "padding" and v.node.kind == "layout"
        or g.measure_reads and g.measure_reads[name] ~= nil
    if not measure and not (g.arrange_reads and g.arrange_reads[name] ~= nil) then return false end
    local d = mark(v)
    d.measure = d.measure or measure
    d.arrange, d.cause = true, cause
    return true
end

function Invalidation.resize(v, cause)
    local d = mark(v)
    d.measure, d.arrange, d.cause = true, true, cause
end

function Invalidation.membership(v)
    Invalidation.resize(v, v.path .. " membership")
end

function Invalidation.clear(tree)
    for _, v in ipairs(tree.dirty) do v.dirty = nil end
    tree.dirty, tree.undo = {}, {}
end

return Invalidation

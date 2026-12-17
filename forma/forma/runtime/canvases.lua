-- Share settled pixels of the same pure declaration across independent
-- occurrences. Active leases pin their canvas even above the idle budget.
local Handles = require("forma.foundation.handles")
local methods, Cache = {}, {}
local wrap, read = Handles.family("Forma canvas pool", methods)

function Cache.new(bytes)
    bytes = bytes or 0
    assert(type(bytes) == "number" and bytes >= 0 and bytes < math.huge, "invalid canvas byte budget")
    return wrap { limit = bytes, entries = {}, bytes = 0, peak = 0, clock = 0, hits = 0, misses = 0 }
end

function Cache.read(pool) return assert(read(pool), "expected a canvas pool") end

local function trim(pool, limit)
    while pool.bytes > limit do
        local oldest
        for entry in pairs(pool.entries) do
            if entry.refs == 0 and (not oldest or entry.used < oldest.used) then oldest = entry end
        end
        if not oldest then return end
        pool.entries[oldest] = nil
        pool.bytes = pool.bytes - oldest.bytes
        oldest.canvas:release()
    end
end

function methods:trim() trim(read(self), 0) end

function methods:stats()
    local p, count, held = read(self), 0, 0
    for e in pairs(p.entries) do count, held = count + 1, held + e.refs end
    return { bytes = p.bytes, peak_bytes = p.peak, budget = p.limit, entries = count,
        borrows = held, hits = p.hits, misses = p.misses }
end

local function retain(layer, entry)
    local p = entry.pool
    p.clock = p.clock + 1
    entry.used, entry.refs = p.clock, entry.refs + 1
    layer.loan = entry
end

function Cache.drop(layer)
    local e = layer.loan
    e.refs, layer.loan = e.refs - 1, nil
    trim(e.pool, e.pool.limit)
end

-- Sharing is opt-in for immutable paint. Keep action regions, nested
-- captures and resource subscriptions on separately mounted visits.
local function capture(v)
    if v.reads_input or v.assets or v.has_regions or v.node.material or v.node.projected or v.by_key
        or v.has_live or v.node.populate then return end
    local g = v.geometry
    local result = { width = g.width, height = g.height, values = {} }
    for name, cell in pairs(v.cells) do result.values[name] = cell.value end
    for i, child in ipairs(v.children) do
        if child.baked or child.split_surface then return end
        result[i] = capture(child)
        if not result[i] then return end
    end
    return result
end

local function same(v, state)
    if v.geometry.width ~= state.width or v.geometry.height ~= state.height or v.assets then return false end
    for k, cell in pairs(v.cells) do if state.values[k] ~= cell.value then return false end end
    for i, child in ipairs(v.children) do if not same(child, state[i]) then return false end end
    return true
end

function Cache.borrow(v, scale)
    local p, l = v.node.pool, v.layer
    if not p or l.private or v.has_regions then return false end
    for e in pairs(p.entries) do
        if e.node == v.node and e.scale == scale and same(v,e.state) then
            l.width, l.height, l.scale, l.padding = e.width, e.height, scale, 0
            l.canvas, l.pixels, l.dirty = e.canvas, e.bytes / 4, false
            retain(l, e)
            p.hits = p.hits + 1
            local stats = v.tree.stats
            stats.canvases, stats.pixels = stats.canvases + 1, stats.pixels + l.pixels
            stats.peak_pixels = math.max(stats.peak_pixels, stats.pixels)
            stats.reuses = stats.reuses + 1
            return true
        end
    end
    p.misses = p.misses + 1
end

function Cache.publish(v)
    local p, l = v.node.pool, v.layer
    if not p or l.private then return end
    local state = capture(v)
    if not state then return end
    local e = { pool = p, width = l.width, height = l.height, node = v.node, scale = l.scale,
        bytes = l.pixels * 4, refs = 0, state = state, canvas = l.canvas }
    p.entries[e], p.bytes = true, p.bytes + e.bytes
    p.peak = math.max(p.peak, p.bytes)
    retain(l,e)
    trim(p,p.limit)
end

return Cache

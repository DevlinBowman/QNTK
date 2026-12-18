-- Retain visual-local anchors separately from pixels. A query projects only
-- the requested channel, leaving hover hints independent of action bindings.
local Geometry = require("forma.geometry.inspection")
local Polygon = require("forma.geometry.polygon")
local Regions = {}

local function finite(n)
    return type(n) == "number" and n == n and math.abs(n) < math.huge
end

function Regions.invalidate(tree)
    tree.picks, tree.region_stamp = nil, nil
end

local function enable(v)
    v.regions = {}
    while v and not v.has_regions do
        v.has_regions = true
        v = v.parent
    end
end

local function record(v, key, x, y, w, h, channel, occurrence, polygon)
    assert(v.tree.collecting == v, "regions belong to the current visual draw")
    assert(type(key) == "string" and key ~= "", "expected a local region key")
    assert(type(channel) == "string" and channel ~= "", "expected a region channel")
    assert(finite(x) and finite(y) and finite(w) and finite(h) and w >= 0 and h >= 0,
        "invalid region bounds")
    assert(occurrence == nil or finite(occurrence) or type(occurrence) == "string", "invalid occurrence")
    local right = math.min(x + w, v.geometry.width)
    local bottom = math.min(y + h, v.geometry.height)
    x, y = math.max(0, x), math.max(0, y)
    if x >= right or y >= bottom then return end
    if not v.regions then enable(v) end
    local i = v.region_count + 1
    local item = v.regions[i] or {}
    if Polygon.update(item,polygon) or item.occurrence ~= occurrence or item.key ~= key or item.channel ~= channel or item.x ~= x or item.y ~= y
        or item.right ~= right or item.bottom ~= bottom then Regions.invalidate(v.tree) end
    item.occurrence = occurrence
    item.key, item.channel = key, channel
    item.x, item.y, item.right, item.bottom = x, y, right, bottom
    v.regions[i], v.region_count = item, i
end

function Regions.recorder(v)
    return function(key, x, y, w, h, channel, occurrence, polygon)
        record(v, key, x, y, w, h, channel or "hover", occurrence, polygon)
    end
end

-- One traversal serves point picks and explicit snapshots. A point stops
-- at the first match. A snapshot keeps overlapping candidates in hit order.
local function collect(v, q, left, top, sx, sy, x0, y0, x1, y1)
    for i = v.region_count or 0, 1, -1 do
        local r = v.regions[i]
        if q.channel == r.channel then
            local x = math.max(x0, left + r.x * sx)
            local y = math.max(y0, top + r.y * sy)
            local right = math.min(x1, left + r.right * sx)
            local bottom = math.min(y1, top + r.bottom * sy)
            local polygon
            if q.items and r.polygon then
                polygon,x,y,right,bottom=Polygon.project(r.polygon,left,top,sx,sy,x,y,right,bottom)
            end
            if q.items and right > x and bottom > y then
                q.items[#q.items + 1] = {
                    polygon = polygon, key = r.key, path = v.path, owner = q.handle(v), occurrence = r.occurrence,
                    x = x, y = y, width = right - x, height = bottom - y,
                }
            elseif not q.items and q.x >= x and q.x < right and q.y >= y and q.y < bottom
                and (not r.polygon or Polygon.contains(r.polygon,(q.x-left)/sx,(q.y-top)/sy)) then
                q.key, q.owner = r.key, v
                q.bounds = { x = x, y = y, width = right - x, height = bottom - y, occurrence = r.occurrence }
                return true
            end
        end
    end
end

local function visit(v, q, left, top, sx, sy, x0, y0, x1, y1)
    if not v.has_regions then return end
    local dx, dy, ax, ay = Geometry.offset(v, "hit")
    if ax == 0 or ay == 0 then return end
    left, top, sx, sy = left + dx * sx, top + dy * sy, sx * ax, sy * ay
    local g = v.geometry
    if g.clip then
        x0, y0 = math.max(x0, left + g.padding * sx), math.max(y0, top + g.padding * sy)
        x1 = math.min(x1, left + (g.width - g.padding) * sx)
        y1 = math.min(y1, top + (g.height - g.padding) * sy)
        if x0 >= x1 or y0 >= y1 then return end
        if q.x and (q.x < x0 or q.y < y0 or q.x >= x1 or q.y >= y1) then return end
    end
    for i = #v.children, 1, -1 do
        local child = v.children[i]
        if child.has_regions and visit(child, q, left, top, sx, sy, x0, y0, x1, y1) then return true end
    end
    if v.regions then return collect(v, q, left, top, sx, sy, x0, y0, x1, y1) end
end

local function query(tree, request)
    visit(tree.root, request, 0, 0, 1, 1, -math.huge, -math.huge, math.huge, math.huge)
end

function Regions.snapshot(tree, channel, handle)
    assert(type(channel) == "string" and channel ~= "", "expected a region channel")
    if not tree or not tree.presented or tree.busy then return end
    local items = {}
    query(tree, { items = items, channel = channel, handle = handle })
    return items
end

local function search(tree, x, y, channel)
    -- Two slots cover alternating hover and action probes, including misses.
    local pair = tree.picks
    if not pair or pair.solve ~= tree.stats.solves then
        pair = { solve = tree.stats.solves }
        tree.picks = pair
    end
    for _, hit in ipairs(pair) do
        if hit.channel == channel and hit.x == x and hit.y == y then return hit end
    end
    tree.stats.picks = tree.stats.picks + 1
    local hit = pair[2] or {}
    pair[2], pair[1] = pair[1], hit
    hit.x, hit.y, hit.channel = x, y, channel
    hit.key, hit.owner, hit.bounds = nil, nil, nil
    query(tree, hit)
    return hit
end

function Regions.hit(tree, x, y, channel)
    assert(finite(x) and finite(y), "expected a root-local point")
    if not tree.presented or tree.busy then return end
    local hit = search(tree, x, y, channel or "hover")
    local b = hit.bounds
    if b then
        return hit.key, hit.owner, { x = b.x, y = b.y, width = b.width, height = b.height, occurrence = b.occurrence }
    end
end

return Regions

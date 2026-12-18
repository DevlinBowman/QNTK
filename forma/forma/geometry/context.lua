-- Limit a layout callback to direct-child measurements or placements.
-- Track property reads per phase and reject invalid geometry before publication.
local Records = require("forma.foundation.records")
local Resources = require("forma.runtime.mounting.resource_subscriptions")
local Context = {}

local function finite(x)
    return type(x) == "number" and x == x and math.abs(x) < math.huge
end

local function readonly(data, read)
    return setmetatable({}, {
        __index = read or data, __metatable = false,
        __newindex = function() error("layout context is read-only", 2) end,
    })
end

local function snapshot(plan, path, active)
    if plan == nil or type(plan) == "string" or type(plan) == "boolean" or finite(plan) or Records.is(plan) then
        return plan
    end
    if type(plan) ~= "table" or getmetatable(plan) ~= nil then error(path .. " measure: invalid plan") end
    active = active or {}
    if active[plan] then error(path .. " measure: cyclic plan") end
    active[plan] = true
    local result = {}
    for key, value in pairs(plan) do
        if type(key) ~= "string" and not finite(key) then error(path .. " measure: invalid plan key") end
        result[key] = snapshot(value, path, active)
    end
    active[plan] = nil
    return result
end

local function properties(v, reads, data)
    return readonly(nil, function(_, key)
        assert(not data.expired, "expired layout context")
        local cell = v.cells[key]
        if not cell then error("unknown property " .. tostring(key)) end
        reads[key] = cell.value
        return cell.value
    end)
end

local function invoke(v, phase, data, plan)
    local function read(_, key)
        if key == "variant" then data.used_variant = true end
        return data[key]
    end
    local ok, w, h, result = pcall(v.node[phase], readonly(data, data.variant and read), plan)
    data.expired = true
    if not ok then error(v.path .. " " .. phase .. ": " .. tostring(w), 0) end
    return w, h, result
end

local function check(data, i)
    assert(not data.expired, "expired layout context")
    assert(type(i) == "number" and i % 1 == 0 and i >= 1 and i <= data.count,
        "foreign child " .. tostring(i))
end

local function complete(v, phase, results)
    for i = 1, #v.children do
        assert(results[i], v.path .. " " .. phase .. ": missing child " .. i)
    end
end

local function limit(given, available)
    if given == nil then return available end
    if given == "intrinsic" then return math.huge end
    assert(type(given) == "number" and given >= 0, "invalid child constraint")
    return math.min(given, available)
end

function Context.measure(v, g, visit, probe)
    g.measure_reads, g.offers = {}, {}
    local data = {
        count = #v.children,
        variant = g.variant, width = g.width and g.inner_w, height = g.height and g.inner_h,
        max_width = g.inner_w, max_height = g.inner_h,
    }
    data.props = properties(v, g.measure_reads, data)
    function data.resource(_, asset)
        assert(not data.expired, "expired layout context")
        return Resources.use(v, asset, "measure")
    end
    function data.declaration(_, i)
        check(data, i)
        return v.children[i].declaration
    end
    function data.probe(_, i, variant)
        check(data, i)
        assert(Records.is(variant), "probe requires an immutable variant")
        g.probed = true
        local child = probe(v.children[i], data.max_width, data.max_height, variant)
        return child.width, child.height, child.overflow
    end
    function data.trial(_, i, width, height, fit)
        check(data, i)
        g.probed = true
        local child = probe(v.children[i], limit(width, data.max_width), limit(height, data.max_height), nil, fit)
        return child.width, child.height
    end
    function data.measure(_, i, width, height, variant, fit)
        check(data, i)
        assert(not g.offers[i], "double measurement of child " .. i)
        local w, h = limit(width, data.max_width), limit(height, data.max_height)
        assert(variant == nil or Records.is(variant), "invalid variant")
        assert(not fit or fit == "x" or fit == "y" or fit == "both", "invalid fitted axes")
        g.offers[i] = { w, h, variant, fit }
        local child = visit(v.children[i], w, h, variant, fit)
        return child.width, child.height
    end
    Resources.begin(v, "measure")
    local w, h, plan = invoke(v, "measure", data)
    assert(finite(w) and w >= 0 and finite(h) and h >= 0,
        v.path .. " measure: invalid size " .. tostring(w) .. " x " .. tostring(h))
    assert(not g.variant or data.used_variant, v.path .. " measure: unsupported variant")
    complete(v, "measure", g.offers)
    g.plan = snapshot(plan, v.path)
    return w, h
end

-- Summing children and then gaps can differ by a few ULPs from
-- alternating them during placement. Keep the actual coordinates intact.
local function exceeds(origin, extent, limit)
    local tolerance = math.max(1, limit) * 2^-48
    return origin < -tolerance or origin + extent > limit + tolerance
end

function Context.arrange(v, g, current)
    g.arrange_reads, g.positions = {}, {}
    local width = math.max(0, g.width - 2 * g.padding)
    local height = math.max(0, g.height - 2 * g.padding)
    local data = { count = #v.children,
        width = width, height = height }
    data.props = properties(v, g.arrange_reads, data)
    function data.clip()
        assert(not data.expired, "expired layout context")
        g.clip = true
    end
    function data.size(_, i)
        check(data, i)
        local child = current(v.children[i])
        return child.width, child.height
    end
    function data.place(_, i, x, y, sx, sy)
        check(data, i)
        assert(not g.positions[i], "double placement of child " .. i)
        assert(finite(x) and finite(y), "invalid position for child " .. i)
        local child = current(v.children[i])
        sx, sy = sx or 1, sy or 1
        assert(finite(sx) and finite(sy) and sx > 0 and sy > 0, "invalid child scale")
        local outside = exceeds(x, child.width * sx, width) or exceeds(y, child.height * sy, height)
        g.overflow = g.overflow or outside
        x, y = x + g.padding, y + g.padding
        assert(finite(x) and finite(y), "padded position overflow")
        g.positions[i] = { x = x, y = y, sx = sx, sy = sy, overflow = outside }
    end
    invoke(v, "arrange", data, snapshot(g.plan, v.path))
    complete(v, "arrange", g.positions)
end

Context.snapshot = snapshot
return Context

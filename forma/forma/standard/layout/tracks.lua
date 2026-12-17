-- Resolve a single axis shared by wrapping lines and grid tracks. Freeze
-- bounded tracks and redistribute only their remaining share.
local Tracks = {}
local function amount(n)
    assert(type(n) == "number" and n >= 0 and n < math.huge, "invalid track size")
    return n
end

function Tracks.install(F)
    F.auto = "auto"
    for _, unit in ipairs { "fr", "percent", "vw", "vh" } do
        F[unit] = function(value) return { unit = unit, value = amount(value) } end
    end
end

function Tracks.spec(input)
    local t = type(input) == "table" and input or { basis = input }
    local base = t.basis or t.unit and t or "auto"
    if type(base) == "number" then base = { unit = "px", value = base } end
    if base == "auto" then base = { unit = "auto", value = 0 } end
    local min, max = amount(t.min or 0), t.max and amount(t.max) or math.huge
    assert(min <= max, "invalid track limits")
    return { unit = base.unit, value = amount(base.value), min = min, max = max,
        grow = amount(t.grow or (base.unit == "fr" and base.value or 0)),
        shrink = amount(t.shrink or 0), margin = amount(t.margin or 0) }
end

local function basis(t, space, natural, props)
    if t.unit == "auto" then return natural end
    if t.unit == "px" then return t.value end
    if t.unit == "fr" then return space == math.huge and natural or 0 end
    local span = ({ percent = space, vw = props.viewport_width, vh = props.viewport_height })[t.unit]
    assert(span and span < math.huge, "relative unit needs a finite extent")
    return span * t.value / 100
end

function Tracks.intrinsic(t, space)
    return t.unit=="auto" or t.unit=="fr" and space==math.huge
end

function Tracks.item(t, space, natural, props)
    local size = math.max(t.min, math.min(t.max, basis(t, space, natural, props)))
    return { size = size, t = t, grow = t.grow, shrink = t.shrink * size }
end

local function weight(item, growing)
    if growing then return item.size < item.t.max and item.grow or 0 end
    return item.size > item.t.min and item.shrink or 0
end

function Tracks.distribute(items, space, gap)
    local total = math.max(0, #items - 1) * gap
    for _, item in ipairs(items) do total = total + item.size + 2 * item.t.margin end
    if space == math.huge then return total end
    for _ = 1, #items do
        local remaining, sum = space - total, 0
        if math.abs(remaining) < 1e-8 then break end
        for _, item in ipairs(items) do sum = sum + weight(item, remaining > 0) end
        if sum == 0 then break end
        for _, item in ipairs(items) do
            local delta = remaining * weight(item, remaining > 0) / sum
            local nextSize = math.max(item.t.min, math.min(item.t.max, item.size + delta))
            total = total + nextSize - item.size
            item.size = nextSize
        end
    end
    return total
end

function Tracks.starts(items, gap, extra, justify)
    local x = justify == "center" and extra / 2 or justify == "end" and extra or 0
    if justify == "between" and #items > 1 then gap = gap + extra / (#items - 1) end
    if justify == "around" and #items > 0 then x, gap = extra / #items / 2, gap + extra / #items end
    for _, item in ipairs(items) do
        item.start = x + item.t.margin
        x = item.start + item.size + item.t.margin + gap
    end
end

return Tracks

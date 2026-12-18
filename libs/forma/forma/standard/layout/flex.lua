-- Wrap children at their preferred extent and remeasure each line at
-- its final allocation. Use the same algorithm for either main axis.
local Tracks = require("forma.standard.layout.tracks")
local auto = Tracks.spec("auto")
local function lines(m, specs, span, axes)
    local result, line, used = {}, {}, 0
    for i = 1, m.count do
        local t = specs[i] or auto
        local natural = 0
        if Tracks.intrinsic(t,span) then
            local w,h=axes("intrinsic",nil)
            natural=axes(m:trial(i,w,h))
        end
        local item = Tracks.item(t, span, natural, m.props)
        item.index = i
        local size = item.size + 2*t.margin
        if #line > 0 and m.props.wrap and used + m.props.gap + size > span then
            line, used = {}, 0
        end
        if #line == 0 then result[#result+1] = line else used = used + m.props.gap end
        line[#line+1], used = item, used + size
    end
    return result
end

local function measureLine(m, line, span, axes, fit, offset, plan)
    local p, height = m.props, 0
    local total = Tracks.distribute(line, span, p.gap)
    Tracks.starts(line, p.gap, span == math.huge and 0 or math.max(0, span-total), p.justify)
    for _, item in ipairs(line) do
        local width, h = axes(item.size, nil)
        local _, extent = axes(m:measure(item.index, width, h, nil, fit))
        item.cross = extent
        height = math.max(height, extent + 2*item.t.margin)
    end
    if not p.wrap then
        local _,cross = axes(m.width,m.height)
        height = math.max(height,cross or 0)
    end
    for _, item in ipairs(line) do
        local shift = p.align == "end" and height-item.cross-item.t.margin
            or p.align == "center" and (height-item.cross)/2 or item.t.margin
        plan[item.index] = { axes(item.start, offset + shift) }
    end
    return total, height
end

return function(specs, vertical)
    local function axes(x,y)
        if vertical then return y,x end
        return x,y
    end
    return function(m)
        local span = axes(m.max_width, m.max_height)
        local plan, width, height = {}, 0, 0
        for i, line in ipairs(lines(m, specs, span, axes)) do
            if i > 1 then height = height + m.props.line_gap end
            local w,h = measureLine(m,line,span,axes,vertical and "y" or "x",height,plan)
            width, height = math.max(width,w), height+h
        end
        if span < math.huge then width = math.max(width,span) end
        local w,h = axes(width,height)
        return w,h,plan
    end
end

-- Size grid columns first, then resolve row heights from content measured
-- at that column width. Empty trailing cells still reserve their tracks.
local Tracks = require("forma.standard.layout.tracks")
local auto = Tracks.spec("auto")

local function axis(m, specs, natural, count, space, gap)
    local items = {}
    for i=1,count do
        items[i] = Tracks.item(specs[i] or auto, space, natural[i] or 0, m.props)
    end
    local total = Tracks.distribute(items, space, gap)
    Tracks.starts(items,gap,0)
    return items,total
end

return function(columns, rows)
    local n = #columns
    assert(n > 0, "grid requires columns")
    return function(m)
        local widths, heights, plan = {}, {}, {}
        local count = math.ceil(m.count/n)
        assert(#rows == 0 or count <= #rows, "grid has too few rows")
        for i=1,m.count do
            local j = (i-1)%n+1
            if Tracks.intrinsic(columns[j],m.max_width) then
                local w = m:trial(i, "intrinsic", "intrinsic")
                widths[j] = math.max(widths[j] or 0,w)
            end
        end
        local xs,w = axis(m,columns,widths,n,m.max_width,m.props.gap)
        for i=1,m.count do
            local j = math.ceil(i/n)
            if Tracks.intrinsic(rows[j] or auto,m.max_height) then
                local _,h = m:trial(i,xs[(i-1)%n+1].size,"intrinsic","x")
                heights[j] = math.max(heights[j] or 0,h)
            end
        end
        local ys,h = axis(m,rows,heights,math.max(count,#rows),m.max_height,m.props.line_gap)
        for i=1,m.count do
            local x,y = xs[(i-1)%n+1],ys[math.ceil(i/n)]
            m:measure(i,x.size,y.size,nil,"both")
            plan[i] = { x.start, y.start }
        end
        return w,h,plan
    end
end

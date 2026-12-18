-- Compute responsive columns from available space or accept a product's
-- fixed cell geometry. Placement and scrolling use the same row pitch.
return function(F)
    local Grid = {}
    function Grid.fit(width, spec)
        local gap, min = spec.gap or 0, spec.minimum
        local max, limit = spec.maximum or width, spec.limit or math.huge
        assert(width >= 0 and min > 0 and gap >= 0 and limit >= 1 and (not spec.maximum or max >= min))
        local cols = math.max(1, math.floor(math.min(limit, (width + gap) / (min + gap))))
        local cell = math.min(max, (width - (cols - 1) * gap) / cols)
        return cols, cell, (width - cols * cell - (cols - 1) * gap) / 2
    end

    function Grid.range(total, columns, pitch, height, scroll)
        assert(columns > 0 and columns % 1 == 0 and pitch > 0 and height >= 0)
        local row = math.floor(math.max(0, scroll) / pitch)
        local finish = math.ceil((math.max(0, scroll) + height) / pitch)
        return row * columns + 1, math.min(total, finish * columns), row * pitch - math.max(0, scroll)
    end

    -- The adaptive variant measures actual children at the resolved column
    -- width. Rows may have different heights without overlapping.
    local function measure(m)
        local width, p = m.width or m.max_width, m.props
        assert(width < math.huge, "adaptive grid requires a finite width")
        local cols, cell, origin = Grid.fit(width, {
            gap = p.gap, minimum = p.minimum, maximum = p.maximum > 0 and p.maximum or nil,
            limit = p.limit > 0 and p.limit or math.huge,
        })
        local positions, top, height = {}, 0, 0
        for i = 1, m.count do
            local col = (i-1) % cols
            if i > 1 and col == 0 then top, height = top + height + p.row_gap, 0 end
            local w,h = m:measure(i, cell, "intrinsic")
            local center = p.center and (cell-w)/2 or 0
            positions[i] = { x = origin + col*(cell+p.gap) + center, y = top }
            height = math.max(height,h)
        end
        return width, top+height, { columns = cols, cell = cell, positions = positions }
    end

    local distance = F.number { min=0, default=0 }
    Grid.adaptive = F.layout {
        properties = { minimum = F.number { min=1, default=1 }, maximum = distance, limit = distance,
            gap = distance, row_gap = distance, center = false },
        measure = measure,
        arrange = function(a, plan)
            for i,pos in ipairs(plan.positions) do a:place(i,pos.x,pos.y) end
        end,
    }

    Grid.layout = F.layout {
        properties = { columns = F.number { default = 1, min = 1 }, origin = 0, stride = 0, pitch = 0 },
        measure = function(m)
            assert(m.props.columns % 1 == 0 and m.props.pitch > 0 and m.props.stride > 0, "invalid grid spacing")
            for i = 1, m.count do m:measure(i) end
            return m.width or m.props.columns * m.props.stride, math.ceil(m.count / m.props.columns) * m.props.pitch
        end,
        arrange = function(a)
            for i = 1, a.count do
                local col = (i - 1) % a.props.columns
                a:place(i, a.props.origin + col * a.props.stride, math.floor((i - 1) / a.props.columns) * a.props.pitch)
            end
        end,
    }
    return Grid
end

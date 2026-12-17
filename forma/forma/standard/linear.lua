-- Both axes use the public layout API. Place children in declaration order,
-- preserving each measured size and leaving no gap for an empty sequence.
return function(F, vertical)
    local function axes(w, h)
        if vertical then return h, w end
        return w, h
    end

    local function measure(m)
        local length, cross = 0, 0
        for i = 1, m.count do
            local main, other = axes(m:measure(i))
            if i == m.count then main = math.max(main, m.props.span) end
            length = length + main
            cross = math.max(cross, other)
        end
        return axes(length + m.props.reserve + math.max(0, m.count - 1) * m.props.gap, cross)
    end

    local function arrange(a)
        local offset = 0
        for i = 1, a.count do
            local extent, other = axes(a:size(i))
            local _, cross = axes(a.width, a.height)
            if i == a.count then offset = offset + math.max(0, a.props.span - extent) / 2 end
            a:place(i, axes(offset, a.props.center and (cross - other) / 2 or 0))
            offset = offset + extent + a.props.gap
        end
    end

    local distance = F.number { default = 0, min = 0 }
    return F.layout {
        properties = { gap = distance, center = false, span = distance, reserve = distance },
        measure = measure,
        arrange = arrange,
    }
end

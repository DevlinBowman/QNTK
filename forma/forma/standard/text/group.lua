-- Select one font for a stack of paragraphs. Trials use the public
-- constraint API and publish only the selected measurement for each child.
local function factory(F, model, spec)
    assert(spec.policy == nil or spec.policy == "largest_common", "unknown fit policy")
    local fonts = model.fonts(F.fit { fonts = spec.fonts })
    local variants = {}
    for i, font in ipairs(fonts) do variants[i] = model.variant(font) end

    local function choose(m, gap)
        for i, choice in ipairs(variants) do
            local height, fits = gap * math.max(0, m.count - 1), true
            for j = 1, m.count do
                local w, h, outside = m:probe(j, choice)
                height = height + h
                if outside or w > m.max_width or height > m.max_height then
                    fits = false
                    break
                end
            end
            if fits or i == #variants then return i, fits end
        end
    end

    local function measure(m)
        local gap = m.props.gap
        local index, fits = choose(m, gap)
        local width, height = 0, 0
        for i = 1, m.count do
            local w, h = m:measure(i, nil, nil, variants[index])
            width, height = math.max(width, w), height + h
        end
        return width, height + math.max(0, m.count - 1) * gap, { candidate = index, overflow = not fits }
    end

    local function arrange(a)
        local y = 0
        for i = 1, a.count do
            a:place(i, 0, y)
            local _, height = a:size(i)
            y = y + height + a.props.gap
        end
    end
    return F.layout { measure = measure, arrange = arrange,
        properties = { gap = F.number { min = 0, default = spec.gap or 0 } } }
end

return factory

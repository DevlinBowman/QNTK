-- Fit text in design units before projecting a chosen face to device pixels.
-- Authors supply the ordered faces, reading policy and optional spacing trials.
local Type = {}

function Type.sizes(limits, face)
    assert(limits.preferred >= limits.minimum and limits.minimum > 0, "empty type range")
    local fonts = {}
    for n = limits.preferred, limits.minimum, -1 do fonts[#fonts + 1] = face(n) end
    return fonts
end

function Type.choose(fonts, probe, trials)
    local last
    for _, font in ipairs(fonts) do
        local cache = {}
        for i = 1, trials and trials(font) or 1 do
            local fits
            last, fits = probe(font, i, cache)
            if fits then return last, true end
        end
    end
    assert(last, "expected a fit candidate")
    return last, false
end

function Type.shorten(font, text, width, mark)
    mark = mark or "…"
    if font:getWidth(mark) > width then return "" end
    local prefix = ""
    for char in text:gmatch("[^\128-\191][\128-\191]*") do
        local next_text = prefix .. char
        if font:getWidth(next_text .. mark) > width then break end
        prefix = next_text
    end
    return prefix .. mark
end

function Type.line(fonts, text, width, height, mark, project)
    local font = Type.choose(fonts, function(source)
        local face = project and project(source) or source
        return face, face:getWidth(text) <= width and face:getHeight() <= height
    end)
    if mark and font:getWidth(text) > width then text = Type.shorten(font, text, width, mark) end
    return font, text, font:getWidth(text)
end

function Type.projector(spec)
    local faces = setmetatable({}, { __mode = "v" })
    return function(font, scale)
        local source, logical, dpi = spec.metrics(font, scale)
        local pixels = math.max(1, math.floor(logical * dpi + 0.5))
        local key = source .. "/" .. pixels .. "/" .. dpi
        if not faces[key] then
            local face = love.graphics.newFont(source, pixels / dpi, spec.hinting or "normal", dpi)
            if spec.filter then face:setFilter(spec.filter, spec.filter) end
            faces[key] = face
        end
        return faces[key]
    end
end

return Type

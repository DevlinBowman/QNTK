-- Ask the host Font for complete runs. A style boundary inside a word
-- keeps the native advance, including kerning across that boundary.
local Metrics = {}

local function font_box(font)
    local h = font:getHeight()
    local baseline = font.getBaseline and font:getBaseline() or h
    return { font = font, height = h, above = baseline,
        below = h * (font.getLineHeight and font:getLineHeight() or 1) - baseline }
end

local function append(output, box, style, text, space)
    local w
    local last = output[#output]
    local prefix = ""
    if not space and last and last.prefix and last.font == box.font then
        prefix = last.prefix
        w = box.font:getWidth(prefix .. text) - last.advance
    else
        w = box.font:getWidth(text)
    end
    local piece = { text = text, style = style, space = space, font = box.font,
        w = w, above = box.above, below = box.below }
    if not space then
        piece.prefix = prefix .. text
        piece.advance = (prefix ~= "" and last.advance or 0) + w
    end
    output[#output + 1] = piece
end

local function tokenize(out, box, item)
    local text, start = item.text:gsub("\r\n?", "\n"), 1
    while start <= #text do
        local a, b = text:find("^[ \t]+", start)
        if a then
            append(out, box, item.style, text:sub(a, b), not item.style.atomic)
        elseif text:sub(start, start) == "\n" then
            out[#out + 1] = { newline = true }
            b = start
        else
            a, b = text:find("^[^ \t\n]+", start)
            append(out, box, item.style, text:sub(a, b), false)
        end
        start = b + 1
    end
end

function Metrics.shape(doc, font)
    local base = font_box(font)
    local out, boxes = { base = base }, { [font] = base }
    for _, item in ipairs(doc) do
        local face = item.style.font or font
        boxes[face] = boxes[face] or font_box(face)
        if item.index then
            out[#out + 1] = { source = item, box = boxes[face] }
        else
            tokenize(out, boxes[face], item)
        end
    end
    for _, piece in ipairs(out) do piece.prefix, piece.advance = nil, nil end
    return out
end

function Metrics.inline(model, piece, size)
    local item, box = piece.source, piece.box
    local spec = item.inline
    local w = model.extent(spec.width, box.height, size[1])
    local h = model.extent(spec.height, box.height, size[2])
    local above = h
    if spec.align == "middle" then above = box.above + (h - box.height) / 2 end
    above = above - (spec.offset_y or 0)
    return { index = item.index, w = w, above = above, below = h - above, style = item.style,
        sx = w / size[1], sy = h / size[2] }
end

return Metrics

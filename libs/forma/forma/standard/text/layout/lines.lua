-- Break only between groups, preserving explicit paragraph breaks and the
-- full advance of indivisible content. Lines and source tokens stay separate.
local Metrics = require("forma.standard.text.layout.metrics")
local Lines = {}

local function line(base)
    return { w = 0, above = base.above, below = base.below }
end

local function append(row, piece)
    row[#row + 1] = piece
    row.w = row.w + piece.w
    row.above = math.max(row.above, piece.above)
    row.below = math.max(row.below, piece.below)
end

local function word(pieces, i)
    local width = 0
    while pieces[i] and not pieces[i].newline and not pieces[i].space do
        width = width + pieces[i].w
        i = i + 1
    end
    return i, width
end

local function wrap(pieces, base, limit)
    local rows, row, i = {}, line(base), 1
    while i <= #pieces do
        local first, gap = i, 0
        while pieces[i] and pieces[i].space do
            gap = gap + pieces[i].w
            i = i + 1
        end
        local stop, width = word(pieces, i)
        if #row > 0 and width > 0 and row.w + gap + width > limit then
            rows[#rows + 1], row, first = row, line(base), i
        end
        for k = first, stop - 1 do append(row, pieces[k]) end
        i = stop
        if pieces[i] and pieces[i].newline then
            rows[#rows + 1], row, i = row, line(base), i + 1
        end
    end
    if #pieces > 0 then rows[#rows + 1] = row end
    return rows
end

local Type = require("forma.standard.text.typography")
local function truncate(row, font, limit)
    local result = ""
    for _, piece in ipairs(row) do
        assert(piece.font == font and not next(piece.style), "ellipsis requires plain text")
        result = result .. piece.text
    end
    local text = Type.shorten(font, result, limit)
    for i = #row, 1, -1 do row[i] = nil end
    append(row, { font = font, text = text, style = {}, above = row.above, below = row.below,
        w = font:getWidth(text) })
    row.w = row[1].w
end

function Lines.measure(model, shaped, sizes, options)
    local pieces = {}
    for i, piece in ipairs(shaped) do
        if piece.source then piece = Metrics.inline(model, piece, sizes[piece.source.index]) end
        pieces[i] = piece
    end
    local limit = options.wrap == "word" and options.width or math.huge
    local rows = wrap(pieces, shaped.base, limit)
    local width, height = 0, 0
    for i, row in ipairs(rows) do
        if options.ellipsis and row.w > options.width then
            truncate(row, shaped.base.font, options.width)
            rows.shortened = true
        end
        if i > 1 then height = height + options.gap end
        row.y = height
        width = math.max(row.w, width)
        height = height + row.above + row.below
    end
    rows.w, rows.h = width, height
    return rows
end

return Lines

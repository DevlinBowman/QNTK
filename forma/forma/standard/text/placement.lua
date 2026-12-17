-- Compile the chosen lines into paint batches, inline origins and precise
-- interaction fragments. All three use the same advances and baselines.
local Placement = {}

local function fragment(plan, piece, x, y, channel)
    local key = piece.style[channel]
    if not key then return end
    local list = plan.targets[channel]
    local id, prev = piece.style[channel .. "_id"], list[#list]
    local h = piece.above + piece.below
    if prev and prev.id == id and prev.y == y and prev.h == h and prev.x + prev.w == x then
        prev.w = prev.w + piece.w
    else
        list[#list + 1] = { key = key, x = x, y = y, w = piece.w, h = h, id = id }
    end
end

local function batch(plan, run, piece, x, y)
    if not run or run.font ~= piece.font then
        run = { x = x, y = y, font = piece.font, parts = {}, plain = true }
        plan.runs[#plan.runs + 1] = run
    end
    local color = piece.style.color
    if color then run.plain = false end
    local n = #run.parts
    run.parts[n + 1], run.parts[n + 2] = color or false, piece.text
    if piece.style.underline then
        local marks = plan.underlines
        marks[#marks + 1] = { x = x, y = y + piece.above, w = piece.w, color = color }
    end
    return run
end

local function position(plan, row, x)
    local run
    local text = {}
    for _, piece in ipairs(row) do
        local y = row.y + row.above - piece.above
        if piece.index then
            plan.icons[piece.index] = { x = x, y = y, sx = piece.sx, sy = piece.sy }
            run = nil
        else
            run = batch(plan, run, piece, x, y)
            text[#text + 1] = piece.text
        end
        fragment(plan, piece, x, y, "hover")
        fragment(plan, piece, x, y, "action")
        x = x + piece.w
    end
    return table.concat(text)
end

function Placement.build(rows, width, align)
    local plan = { runs = {}, icons = {}, targets = { hover = {}, action = {} }, underlines = {} }
    local lines = {}
    local factor = align == "center" and 0.5 or align == "right" and 1 or 0
    for i, row in ipairs(rows) do
        local x = (width - row.w) * factor
        lines[i] = { text = position(plan, row, x), x = x, y = row.y,
            width = row.w, height = row.above + row.below, baseline = row.y + row.above }
    end
    for _, run in ipairs(plan.runs) do
        if run.plain then
            local words = {}
            for i = 2, #run.parts, 2 do words[#words + 1] = run.parts[i] end
            run.text = table.concat(words)
            run.parts = nil
        end
    end
    return plan, lines
end

return Placement

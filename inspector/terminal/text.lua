-- Clip by terminal columns and strip control characters before drawing game data.
local ffi = require("ffi")
ffi.cdef[[int wcwidth(int);]]
local Text = {}

local function clean(value)
    return tostring(value):gsub("%c", " ")
end

local function cells(text, limit)
    local width, last = 0, 0
    for at, glyph in text:gmatch("()([%z\1-\127\194-\244][\128-\191]*)") do
        local code = glyph:byte()
        if #glyph > 1 then
            code = code % 2 ^ (7 - #glyph)
            for i = 2, #glyph do
                code = code * 64 + glyph:byte(i) % 64
            end
        end
        local size = code < 128 and 1 or math.max(0, ffi.C.wcwidth(code))
        if width + size > limit then break end
        width, last = width + size, at + #glyph - 1
    end
    return width, last
end

-- Split after fitting so a styled run cannot affect column clipping or
-- recolor the ellipsis. Marks refer to bytes in the original UTF-8 text.
function Text.paint(write, x, y, value, size, role, mark, padding)
    local text, visible = Text.fit(value, size)
    if not mark then return write(x, y, text, role) end

    local start = math.max(1, mark[1] + (padding or 0))
    local finish = math.min(visible, mark[2] + (padding or 0))
    if start > finish then return write(x, y, text, role) end

    local prefix, part = text:sub(1, start - 1), text:sub(start, finish)
    local color = mark.tone or "symbol"
    if prefix ~= "" then write(x, y, prefix, role) end
    x = x + cells(prefix, size)
    -- Keep separators in the surrounding style, including on selected rows.
    if color == "symbol" then
        for name, dot in part:gmatch("([^.]*)(%.?)") do
            if name ~= "" then
                write(x, y, name, color)
                x = x + cells(name, size)
            end
            if dot ~= "" then
                write(x, y, dot, role)
                x = x + 1
            end
        end
    else
        write(x, y, part, color)
        x = x + cells(part, size)
    end
    if finish < #text then write(x, y, text:sub(finish + 1), role) end
end

function Text.fit(value, width)
    local text = clean(value)
    local used, last = cells(text, width)
    if last < #text then
        used, last = cells(text, width - 1)
        return text:sub(1, last) .. "…" .. (" "):rep(width - used - 1), last
    end
    return text .. (" "):rep(width - used), last
end

function Text.wrap(value, width)
    local rest, lines = clean(value), {}
    while rest ~= "" do
        local _, last = cells(rest, width)
        if last == 0 then break end
        if last < #rest then
            last = rest:sub(1, last):match("^.*()%s") or last
        end
        lines[#lines + 1] = rest:sub(1, last)
        rest = rest:sub(last + 1):gsub("^%s+", "")
    end
    return lines
end

return Text

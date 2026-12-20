-- Paint section guidance and the focused Inspector row. Source labels use
-- verified setup evidence and remain separate from live field values.
local Symbols = require("inspector.terminal.symbols")
local Guide = require("inspector.terminal.guide")
local Text = require("inspector.terminal.text")
local Context = {}

function Context.sidebar(m, width, h, put, highlight)
    local lines, active, previous = {}, 1
    for i, item in ipairs(m.menu) do
        if previous ~= item.group then
            if previous and h >= 23 then lines[#lines + 1] = {} end
            previous = item.group
            lines[#lines + 1] = {heading = previous}
        end
        lines[#lines + 1] = item
        if i == m.sectionIndex then active = #lines end
    end

    local first = math.max(1, active - h + 6)
    for y = 3, h - 2 do
        local index = first + y - 3
        local item = lines[index]
        if not item then break end
        if item.heading then
            put(1, y, width, "  " .. item.heading, m.sidebar and "accent" or "dim")
        elseif index == active then
            local draw = m.sidebar and highlight or put
            draw(1, y, width, "› " .. item.label, "accent")
        elseif item.label then
            put(1, y, width, "  " .. item.label)
        end
    end
    for y = 2, h - 2 do put(width + 1, y, 1, "│", "edge") end
end

function Context.intro(page, x, width, h, put)
    local description = Guide.describe(page)
    if not description or h < 12 then return 4 end
    local y = 4
    for _, line in ipairs(Text.wrap(description, width - 4)) do
        if y > 6 then break end
        put(x + 2, y, width - 4, line, "base")
        y = y + 1
    end
    return y + 1
end

local function paragraph(x, y, width, h, put, text, style, mark)
    local offset = 0
    for _, line in ipairs(Text.wrap(text, width)) do
        if y >= h - 2 then break end
        if mark then offset = (text:find(line, offset + 1, true) or offset + 1) - 1 end
        put(x, y, width, line, style, mark, -offset)
        offset = offset + #line
        if mark and mark[2] <= offset then mark = nil end
        y = y + 1
    end
    return y
end

function Context.preview(m, x, width, h, put)
    local row = m.page:at(m.page.index)
    if not row then return end
    for y = 2, h - 2 do put(x, y, 1, "│", "edge") end
    x, width = x + 2, width - 3
    put(x, 3, width, row.label, "accent", row.labelMark)
    local y = paragraph(x, 4, width, h, put, row.value, row.tone or "base", row.valueMark)
    local child = m:child()
    if not child or y >= h - 3 then return end

    local purpose = child:at(1)
    local skip = purpose and purpose.label == "Purpose" and 1 or 0
    if skip == 1 then
        y = paragraph(x, y + 1, width, h, put, purpose.value, "base")
    end
    if y >= h - 3 then return end
    y = y + 1
    put(x, y, width, child.title, "dim", Symbols.title(child, child.title))
    local limit = h - y - 3
    for i = 1, math.min(child.count - skip, limit) do
        local item = child:at(i + skip)
        local left = math.floor(width * 0.42)
        put(x, y + i, left, item.label, item.labelMark and "accent" or item.link and "link" or "base", item.labelMark)
        put(x + left, y + i, width - left, " " .. item.value, item.tone or "dim", item.valueMark, 1)
    end
    if child.count - skip > limit then
        put(x, h - 2, width, "+ " .. (child.count - skip - limit) .. " more   › Open", "accent")
    elseif child.count == 0 then
        put(x, y + 1, width, "No entries", "dim")
    end
end

return Context

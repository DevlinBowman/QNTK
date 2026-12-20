-- Lay out the same Inspector pages in a wide split view or a compact list.
-- The output callback also supports plain snapshots without an attached TTY.
local Text = require("inspector.terminal.text")
local Symbols = require("inspector.terminal.symbols")
local Context = require("inspector.terminal.context")
local View = {}

local function paint(width, height, write)
    return function(x, y, size, value, role, mark, padding)
        size = math.min(size, width - x + 1)
        if size < 1 or y < 1 or y > height then return end
        Text.paint(write, x, y, value, size, role or "base", mark, padding)
    end
end

local function header(m, w, put)
    local s = m.source
    local info, role
    if s.errors and #s.errors == 0 then
        info, role = " ● RULEBOOK ", "accent"
    elseif s.errors then
        info, role = " ● DRAFT   " .. #s.errors .. " ISSUES ", "error"
    else
        local seat = s.match and "   SEAT " .. s.match:controls().seat or ""
        local rev = "   REV " .. s.session:revision()
        local events = "   " .. s.session:size() .. " EVENTS "
        info, role = " ● LIVE" .. seat .. rev .. (w >= 64 and events or " "), "accent"
    end

    local space = #info - 2
    put(1, 1, 8, "  QNTK", "logo")
    put(9, 1, w - space - 8, "  " .. m.name .. (w >= 68 and "   /   Inspector" or ""), "bar")
    put(w - space + 1, 1, space, info, role)
end

local function entry(row, active, x, y, width, label, put)
    local tone = row.labelMark and "accent" or row.link and "link" or "base"
    local value = tonumber(row.value) and "number" or "dim"
    local indent = row.indent or 0
    local marker = row.fold or (active and "▌" or "")
    if row.guide then
        put(x, y, indent, row.guide, "dim")
        put(x + indent, y, 2, marker, "accent")
    else
        put(x, y, 2 + indent, marker, "accent")
    end
    put(x + 2 + indent, y, label - indent, row.label, tone, row.labelMark)
    put(x + label + 2, y, width - label - 4, " " .. row.value, row.tone or value, row.valueMark, 1)
    put(x + width - 2, y, 2, row.link and "›" or "", tone)
end

local function list(m, x, width, h, put, highlight)
    local p = m.page
    local current = p.count > 0 and p.index or 0
    local count = current .. " / " .. p.count .. " "
    local trail = table.concat(p.tree, " › ")
    if #trail > width - #count then trail = p.title end
    put(x, 3, width - #count, "  " .. trail, "accent", Symbols.title(p, trail), 2)
    put(x + width - #count, 3, #count, count, "number")

    local start = Context.intro(p, x, width, h, put)
    m.visible = h - start - 2
    p.top = math.max(1, math.min(p.top, p.index, math.max(1, p.count - m.visible + 1)))
    p.top = math.max(p.top, p.index - m.visible + 1)
    local last = math.min(p.count, p.top + m.visible - 1)
    local label = 10
    for i = p.top, last do
        local row = p:at(i)
        local indent = row.indent or 0
        label = math.max(label, #row.label + indent)
    end
    label = math.min(label + 1, math.floor(width * 0.54))
    for i = p.top, last do
        local active = not m.sidebar and i == p.index
        entry(p:at(i), active, x, start + i - p.top, width, label, active and highlight or put)
    end
    if p.count == 0 then
        put(x, start, width, p.query ~= "" and "  No matches" or "  No entries", "dim")
    end
end

local function footer(m, w, h, put)
    local p = m.page
    local row = p:at(p.index)
    local status = row and row.label .. "   " .. row.value or p.title
    local keys = " Tab Menu   ↑↓ Select   ↵ Open   ← Back   / Filter   ? Help   q Quit"
    if w < 92 then keys = " Tab Menu   ↵ Open   / Find   ? Help   q Quit" end
    if w < 48 then keys = " Tab Menu  ↵ Open  / Find  ? Help  q Quit" end
    if m.source.match and w >= 68 then
        local action = row and row.choice and "p Play" or "a Choices"
        if m.source.match:controls().range then action = "n Answer" end
        keys = keys .. "   " .. action .. "   u Undo"
    elseif w >= 64 then
        keys = keys .. "   r Reload"
    end
    if w >= 110 then keys = keys .. "   Space Detail" end
    if m.number then
        status = "Answer   " .. m.number.text .. "▏"
        keys = " ↵ Submit number   Esc Cancel"
    elseif m.searching then
        status = "/ " .. p.query .. "▏  " .. p.count .. " of " .. p.total
        keys = " Type to filter   ↵ Accept   Esc Cancel"
    elseif p.query ~= "" then
        status = "/ " .. p.query .. "    Esc Clear    " .. status
    end
    local mark = row and not m.notice and not m.searching and not m.number and p.query == "" and row.labelMark
    put(1, h - 1, w, " " .. (m.notice or status), m.notice and "number" or "accent", mark, 1)
    put(1, h, w, keys, "hint")
end

local help = {
    "Browse", "Tab        Switch menu / list", "↑↓  j k    Select", "↵ → l      Follow link",
    "← h Esc    Clear filter / go back", "g G        First / last", "PgUp PgDn  Scroll a page",
    "/          Filter labels and values", "Space      Read selected value",
    "r          Reload from disk", "q          Quit",
    "Inspect", "o          Objects", "d          Declarations", "f          Definitions", "s          Standard",
    "t          Trace", "e          Diagnostics", "v          Eligibility",
    "Play in memory", "a          Issued choices", "p          Play selected choice",
    "x          Toggle branch / expand choices", "n          Numeric answer", "u          Undo if available",
}

local function overlay(m, w, h, put)
    local lines = help
    local row = m.detail and m.page:at(m.page.index)
    if m.detail then
        lines = Text.wrap(row and row.value or "No selection", w - 4)
        table.insert(lines, 1, row and row.label or m.page.title)
    end

    local split = m.help and w >= 76
    local height = split and (#lines - 11) or #lines
    m.scroll = math.min(m.scroll, math.max(0, height - h + 3))
    for i, line in ipairs(lines) do
        local column = split and i > 11
        local x = column and math.floor(w / 2) or 3
        local y = (column and i - 11 or i) + 2 - m.scroll
        local title = i == 1 or m.help and not line:find("  ")
        if y >= 3 and y < h then
            put(x, y, w - x, line, title and "accent" or "base", row and i == 1 and row.labelMark)
        end
    end
    put(1, h, w, " ↑↓ Scroll   Esc Return", "hint")
end

function View.draw(m, w, h, write)
    local put = paint(w, h, write)
    if w < 40 or h < 10 then return put(1, 1, w, "Resize to 40 × 10 or larger · q quit") end
    header(m, w, put)
    if m.help or m.detail then return overlay(m, w, h, put) end
    local highlight = paint(w, h, function(x, y, text, role)
        write(x, y, text, role, true)
    end)
    local left = (w >= 74 or m.sidebar) and 18 or 0
    local right = w >= 105 and math.floor(w * 0.34) or 0
    if left > 0 then Context.sidebar(m, left - 1, h, put, highlight) end
    list(m, left + 1, w - left - right, h, put, highlight)
    if right > 0 then Context.preview(m, w - right + 1, right, h, put) end
    footer(m, w, h, put)
end

return View

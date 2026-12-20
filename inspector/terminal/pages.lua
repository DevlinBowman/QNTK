-- Read the Inspector's bounded row windows on demand. A filter keeps the
-- original row indexes so a match always opens the same issued link.
local Rows = require("inspector.inspection.rows")
local Cursor = require("inspector.inspection.cursor")
local Tree = require("inspector.inspection.tree")
local label = require("inspector.terminal.labels")
local decisions = require("inspector.strata.decisions")
local Page = {}
Page.__index = Page

local function read(source, tab, cursor, expanded)
    if expanded then
        return decisions(source.match:controls(), cursor.path, cursor.offset, 2, expanded)
    end
    local rows
    repeat
        rows = source:read(tab, cursor)
    until rows.report.title ~= "Trace / Reading journal"
    return rows
end

local function choice(ui, path, link, expanded)
    if not ui or path[1] ~= "Eligibility" or #path ~= 2 then return end
    if path[2] ~= "routes" and path[2] ~= "answers" then return end
    return (expanded or ui[path[2]])[link.key]
end

local function describe(item)
    local fields = {}
    for _, key in ipairs(Rows.keys(item.data or {})) do
        local text = Rows.scalar(item.data[key])
        if text then fields[#fields + 1] = key .. "=" .. text end
    end
    return table.concat(fields, "  ")
end

local function summary(source, id)
    local names = source.catalog.names
    local data = source.session:at(nil, id, names)
    local parts = {}
    if source.labels[id] then parts[1] = source.labels[id] end
    for _, key in ipairs(names) do
        local value = data[key]
        local default = source.catalog.Fields[key].default
        if type(default) == "boolean" then default = default and 1 or 0 end
        if type(value) == "table" then
            if #value > 0 then parts[#parts + 1] = key .. "[" .. #value .. "]" end
        elseif value ~= default then
            parts[#parts + 1] = key .. "=" .. Rows.scalar(value)
        end
    end
    return #parts > 0 and table.concat(parts, "  ") or "Default values"
end

function Page:fetch(offset)
    local cursor = self.browser.cursors[self.tab]
    cursor.offset = offset
    local rows = read(self.source, self.tab, cursor, self.expanded)
    local report, links = rows:publish()
    self.title, self.total, self.capacity = report.title, report.total, report.capacity
    Tree.build(self.tab, cursor, rows, {nodes = {}})
    self.tree = report.tree
    if rows.branches and next(rows.branches) then self.branches = rows.branches end

    local ui = self.source.match and self.source.match:controls()
    for i, row in ipairs(report.rows) do
        row.link = links[i]
        label(self, row)
        if self.path[1] == "Objects" and #self.path == 1 then
            row.value = summary(self.source, row.link.entity)
        end
        local issued = row.link and choice(ui, self.path, row.link, self.expanded)
        if issued then
            row.choice = issued
            row.label = row.label .. "  " .. (issued.name or "Answer")
            row.value = describe(issued)
            if row.value == "" then row.value = tostring(issued.value or "") end
            if issued.decline then row.value = "Decline" end
            if issued.more then row.value = "x Expand   " .. row.value end
        end
        self.rows[offset + i] = row
    end
end

function Page.open(source, tab, path, expanded)
    local browser = {tab = tab, cursors = {strata = Cursor.new(), trace = Cursor.new()}}
    browser.cursors[tab].path = path
    local page = setmetatable({
        browser = browser, tab = tab, path = path, source = source, rows = {},
        index = 1, top = 1, query = "", expanded = expanded,
    }, Page)
    page:fetch(0)
    page.openBranches = {}
    page:filter("")
    return page
end

function Page:at(index)
    if index < 1 or index > self.count then return end
    local i = self.matches and self.matches[index] or index
    if not self.rows[i] then self:fetch(i - 1 - (i - 1) % self.capacity) end
    local row = self.rows[i]
    if row.link and row.link.guide then
        row.guide = self.query == "" and row.link.guide or nil
        row.indent = row.guide and 2 * (#row.link.route - #self.path - 1) or 0
    end
    if self.branches and self.branches[i] then
        row.fold = nil
        if self.query == "" then row.fold = self.openBranches[i] and "▾" or "▸" end
    end
    return row
end

-- Fold the original row indices, leaving links and lazy reads intact.
local function visibleRows(page)
    local indices, i = {}, 1
    while i <= page.total do
        indices[#indices + 1] = i
        local hidden = not page.openBranches[i] and page.branches[i] or 0
        i = i + 1 + hidden
    end
    page.matches, page.count = indices, #indices
end

function Page:fold(open)
    if not self.branches or self.query ~= "" then return false end
    local index = self.matches[self.index]
    if not index then return false end
    local isOpen = self.openBranches[index] == true

    -- The nearest enclosing span identifies the parent even when a call
    -- and its group have the same name.
    if open == false and not isOpen then
        for at = self.index - 1, 1, -1 do
            local parent = self.matches[at]
            if parent + (self.branches[parent] or 0) >= index then
                self.index = at
                return true
            end
        end
        return false
    end

    if not self.branches[index] or open == isOpen then return false end
    if open == nil then open = not isOpen end

    self.openBranches[index] = open
    visibleRows(self)
    return true
end

function Page:filter(query)
    self.matches, self.count = nil, self.total
    self.query, self.index, self.top = query, 1, 1
    if query == "" then
        if self.branches then visibleRows(self) end
        return
    end

    local found, needle = {}, query:lower()
    for i = 1, self.total do
        local row = self:at(i)
        local line = row.label .. " " .. row.value
        if line:lower():find(needle, 1, true) then found[#found + 1] = i end
    end
    self.matches, self.count = found, #found
end

function Page:child(row)
    local link = row and row.link
    if not link or link.edit then return end
    local cursor = self.browser.cursors[self.tab]
    local shadow = {tab = self.tab, cursors = {strata = Cursor.new(), trace = Cursor.new()}}
    local copy = shadow.cursors[self.tab]
    for i, value in ipairs(cursor.path) do copy.path[i] = value end
    Cursor.move(shadow, "browse", link)
    return Page.open(self.source, shadow.tab, shadow.cursors[shadow.tab].path, self.expanded)
end

return Page

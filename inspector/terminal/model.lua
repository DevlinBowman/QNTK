-- Navigate read-only Inspector pages. Only explicit input can play a
-- participant's issued choice in the transient match or undo a decision.
local Page = require("inspector.terminal.pages")
local Guide = require("inspector.terminal.guide")
local Model = {}
Model.__index = Model

local function add(menu, title, tab, path)
    menu[#menu + 1] = {label = title, tab = tab, path = path}
end

local function sections(source)
    local menu = {}
    local root = Page.open(source, "strata", {})
    for i = 1, root.total do
        local row = root:at(i)
        add(menu, row.label, "strata", {row.link.key})
    end
    if source.session then add(menu, "Trace", "trace", {}) end
    return Guide.order(menu)
end

function Model:section(index)
    self.sectionIndex = math.max(1, math.min(#self.menu, index))
    local item = self.menu[self.sectionIndex]
    self.page = Page.open(self.source, item.tab, item.path)
    self.stack, self.preview, self.searching = {}, nil, false
end

function Model.new(source, name)
    local self = setmetatable({source = source, name = name, menu = sections(source)}, Model)
    if source.session then self:jump("Objects") else self:section(1) end
    return self
end

function Model:move(amount)
    if self.sidebar then
        self:section(self.sectionIndex + amount)
    else
        local page = self.page
        page.index = math.max(1, math.min(page.count, page.index + amount))
        self.preview = nil
    end
end

function Model:child()
    if self.preview == nil then
        local ok, page = pcall(self.page.child, self.page, self.page:at(self.page.index))
        if not ok then self.notice = tostring(page) end
        self.preview = ok and page or false
    end
    return self.preview
end

function Model:enter()
    if self.sidebar then
        self.sidebar = false
        return
    end

    local row = self.page:at(self.page.index)
    if row and row.link and row.link.edit then
        self.source.configuration:apply(row.link)
        return self:section(self.sectionIndex)
    end
    self:push(self:child())
end

local function activate(self, page)
    self.page, self.preview = page, nil
    local root = page.tab == "trace" and "Trace" or page.path[1]
    for index, item in ipairs(self.menu) do
        if item.label == root then self.sectionIndex = index end
    end
end

function Model:push(child)
    if not child then return end
    if #self.stack == 64 then table.remove(self.stack, 1) end
    self.stack[#self.stack + 1] = self.page
    activate(self, child)
end

function Model:back()
    if self.page.query ~= "" then
        self:filter("")
    elseif #self.stack > 0 then
        activate(self, table.remove(self.stack))
    else
        self.sidebar = true
    end
end

function Model:filter(query)
    self.preview = nil
    self.page:filter(query)
end

function Model:jump(label, field)
    for i, item in ipairs(self.menu) do
        if item.label == label then
            self:section(i)
            self.sidebar = false
            if field then
                for index, value in ipairs(self.page.rows) do
                    if value.label == field then
                        self.page.index = index
                        self:enter()
                        break
                    end
                end
            end
            return
        end
    end
    self.notice = "Unavailable in this rulebook"
end

function Model:choices()
    if not self.source.match then return self:jump("Eligibility") end
    local ui = self.source.match:controls()
    local key = ui.answers and #ui.answers > 0 and "answers" or "routes"
    if ui.range then key = "range" end
    if ui.result then key = "result" end
    self:jump("Eligibility", key)
end

function Model:fold(open)
    if self.sidebar or not self.page:fold(open) then return false end
    self.preview = nil
    return true
end

function Model:expand()
    if self:fold() then return end
    local row = self.page:at(self.page.index)
    if self.sidebar or not row or not row.choice or not row.choice.more then return end

    local ui = self.source.match:controls()
    local nextPage, why = ui:choices(row.choice)
    if not nextPage then
        self.notice = tostring(why)
        return
    end
    self:push(Page.open(self.source, "strata", {"Eligibility", "routes"}, nextPage.routes))
end

function Model:prompt()
    if not self.source.match then return end
    local ui = self.source.match:controls()
    if not ui.range then
        self.notice = "No numeric answer requested"
        return
    end
    self.number = {text = "", decision = ui.decision}
end

function Model:commit(undo, answer)
    if not self.source.match then return end
    local ui = self.source.match:controls()
    local ok, why
    if answer then
        ok, why = ui:answer(tonumber(answer.text), answer.decision)
    elseif undo then
        ok, why = ui:undo()
    else
        local row = self.page:at(self.page.index)
        if self.sidebar or not row or not row.choice then
            self.notice = "Press a to select an issued choice"
            return
        end
        if row.choice.more and not row.choice.direct then return self:expand() end
        ok, why = ui:play(row.choice)
    end

    if not ok then
        if self.source.session ~= self.source.match.session then
            self.menu = sections(self.source)
            self:choices()
        end
        self.notice = tostring(why or "Unavailable")
        return
    end
    self.menu = sections(self.source)
    self:choices()
    self.notice = undo and "Move undone" or "Decision committed in memory"
end

function Model:close()
    if self.source.configuration then self.source.configuration:close() end
    if self.source.match then self.source.match:close() end
end

return Model

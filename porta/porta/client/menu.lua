-- Navigate published decisions without interpreting game vocabulary. Keep
-- submitted inputs tied to their original page, including nested selections.
local Menu = {}
Menu.__index = Menu

function Menu:refresh(reason)
    local page, problem = self.client:page()
    self.page, self.stack = page, {}
    self.changed(reason or problem)
end

function Menu:detach()
    self.page, self.stack, self.awaiting = nil, nil, nil
    self.client:cancel_preview()
end

function Menu:invoke(operation, owner, input)
    self.acting = true
    local result, reason = operation(owner, input)
    self.acting = nil
    return result, reason
end

function Menu:expand(row)
    local choices, reason = self:invoke(self.page.choices, self.page, row)
    if not choices then return self:refresh(reason) end
    self.stack[#self.stack + 1] = choices.routes
    self.changed()
end

function Menu:back()
    self.client:cancel_preview()
    table.remove(self.stack)
    self.changed()
end

function Menu:submit(operation, owner, input)
    local result, reason = self:invoke(operation, owner, input)
    self.awaiting = self.client:pending()
    if result and self.accepted then self.accepted(result) end
    if self.stack then self:refresh(reason) end
end

function Menu:reconcile(reason, recovery)
    if self.acting then return end
    if recovery and self.awaiting then
        self.awaiting = nil
        if recovery.status == "accepted" and self.accepted then self.accepted(recovery.receipt) end
        if recovery.status == "unconfirmed" then reason = "unconfirmed" end
    end
    if self.stack then self:refresh(reason) end
end

function Menu:options(add)
    local page = self.page
    if not page then return end
    local expanded = self.stack[#self.stack]
    local function publish(row)
        if row.more then add("expand", row, function() self:expand(row) end) end
        if not row.more or row.direct then
            add("submit", row, function() self:submit(page.submit, page, row) end)
            local request = row.answer and page.state.request
            if self.preview and row.preview ~= false and not (request and request.preview == false) then
                add("preview", row, function() self.client:request_preview(row, self.preview) end)
            end
        end
    end
    if expanded then
        for _, row in ipairs(expanded) do publish(row) end
        add("back", {}, function() self:back() end)
        return
    end
    if page.range then
        add("number", page.state.request, function(n) self:submit(page.answer, page, n) end)
    end
    for _, row in ipairs(page.rows) do publish(row) end
    if page.state.request then
        for _, row in ipairs(page.state.routes) do publish(row) end
    end
end

return function(options, changed)
    return setmetatable({ client = assert(options.client), changed = changed,
        preview = options.preview, accepted = options.accepted }, Menu)
end

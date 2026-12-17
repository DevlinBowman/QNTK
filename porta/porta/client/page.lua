-- Attach scoped operations to a detached decision. The iterator preserves
-- the provider's alternatives while raw rows remain available to menus.
local Page = {}
Page.__index = Page

function Page:actions()
    local i = 0
    return function()
        i = i + 1
        if not self.groups then return self.rows[i] end
        local group = self.groups[i]
        if not group then return end
        local alternatives
        if group.methods then
            alternatives = {}
            for j, position in ipairs(group.methods) do alternatives[j] = self.rows[position] end
        end
        return self.rows[group.first], alternatives
    end
end

function Page:answer(value)
    local request = self.state.request
    if not request then return nil, "no pending decision" end
    return self:submit { answer = request.id, value = value }
end

return function(data, send)
    local page = { state = data.state, rows = data.answers or data.state.routes,
        groups = data.groups, range = data.range }
    for _, kind in ipairs { "choices", "preview", "submit" } do
        page[kind] = function(_, row) return send(kind, row) end
    end
    return setmetatable(page, Page)
end

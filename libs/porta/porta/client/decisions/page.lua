-- Attach scoped operations to a detached decision. The iterator preserves
-- the provider's alternatives while raw rows remain available to menus.
local Page = {}
Page.__index = Page

function Page:canPreview(row)
    if not self:accepts(row) or row.preview==false then return false end
    if row.more and not row.direct then return false end
    local request = row.answer and self.state.request
    return not request or request.preview~=false
end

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

return function(data, send, accepts)
    local request = data.state.request
    local id = request and request.id
    local page = { decision = {}, state = data.state, rows = data.answers or data.state.routes,
        answers = data.answers, groups = data.groups, range = data.range }
    function page:accepts(row) return accepts(row) end
    local function answer(kind, value)
        if not id then return nil, "no pending decision" end
        return send(kind, { answer = id, value = value })
    end
    function page:answer(value) return answer("submit", value) end
    function page:previewAnswer(value) return answer("preview", value) end
    for _, kind in ipairs { "choices", "preview", "submit" } do
        page[kind] = function(_, row) return send(kind, row) end
    end
    return setmetatable(page, Page)
end

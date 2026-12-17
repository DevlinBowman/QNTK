-- Offer the same decisions to local, remote and recorded clients. The live
-- connection and page tickets stay private even when a UI retains old rows.
local Page = require("porta.client.page")

local function projections(client)
    function client:view()
        local data, reason = self:decision()
        if data then return data.state.view end
        return nil, reason
    end
    function client:actions()
        local data, reason = self:decision()
        if data then return data.state.routes end
        return nil, reason
    end
end

local function lifecycle(client, link)
    function client:watch(callback)
        if not link.exchange then return nil, "closed" end
        return link.changes:watch(callback)
    end
    function client:notify(change) return link:notify(change) end
    function client:cancel_preview() link:cancel() end
    function client:pending() return link.pending ~= nil end
    function client:retry()
        if not link.pending then return nil, "nothing to retry" end
        return link:deliver(link.pending)
    end
    function client:close() link:close() end
end

return function(link)
    local client, tickets = {}, setmetatable({}, { __mode = "k" })
    local function remember(rows, ticket)
        for _, row in ipairs(rows) do tickets[row] = ticket end
    end
    local function send(kind, row, ticket)
        local value, reason = link:send(kind, row, ticket)
        if value and kind == "choices" then remember(value.routes, ticket) end
        return value, reason
    end
    local function read()
        local data, reason = link:send("read")
        if not data then return nil, reason end
        local ticket = link.current
        remember(data.state.routes, ticket)
        if data.answers then remember(data.answers, ticket) end
        return data
    end
    function client:decision()
        local data, reason = read()
        if data then data.groups = nil end
        return data, reason
    end
    function client:page()
        local data, reason = read()
        if not data then return nil, reason end
        local ticket = link.current
        return Page(data, function(kind, row)
            if tickets[row] and tickets[row] ~= ticket then return nil, "stale view" end
            return send(kind, row, ticket)
        end)
    end
    projections(client)
    for _, kind in ipairs { "choices", "preview", "submit" } do
        client[kind] = function(_, row) return send(kind, row, tickets[row]) end
    end
    function client:request_preview(row, receive)
        return link:requestPreview(row, tickets[row], receive)
    end
    lifecycle(client, link)
    return client
end

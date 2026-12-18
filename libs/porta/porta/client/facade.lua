-- Offer the same decisions to local, remote and recorded clients. The live
-- connection and page tickets stay private even when a UI retains old rows.
local Issued = require("porta.client.decisions.issued")
local Page = require("porta.client.decisions.page")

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

local function bindPage(data, link, issued, publication, send)
    local function accepts(row)
        return link.current == publication.ticket and issued:lookup(row) == publication
    end
    local function dispatch(kind, row)
        -- A bound page also accepts explicit provider input, including numeric answers.
        local source, problem = issued:lookup(row)
        if problem then return nil, problem end
        if source and source.ticket ~= publication.ticket then return nil, "stale view" end
        return send(kind, row, publication)
    end
    return Page(data, dispatch, accepts)
end

return function(link)
    local client, issued = {}, Issued.new()
    local function send(kind, row, publication)
        local value, reason = link:send(kind, row, publication and publication.ticket)
        if value and kind == "choices" then issued:remember(value.routes, publication) end
        return value, reason
    end
    local function read()
        local data, reason = link:send("read")
        if not data then return nil, reason end
        local publication = {ticket=link.current}
        issued:remember(data.state.routes, publication)
        issued:remember(data.answers, publication)
        return data, nil, publication
    end
    function client:decision()
        local data, reason = read()
        if data then data.groups = nil end
        return data, reason
    end
    function client:page()
        local data, reason, publication = read()
        if not data then return nil, reason end
        return bindPage(data, link, issued, publication, send)
    end
    projections(client)
    for _, kind in ipairs { "choices", "preview", "submit" } do
        client[kind] = function(_, row)
            local publication, problem = issued:lookup(row)
            if problem then return nil, problem end
            return send(kind, row, publication)
        end
    end
    function client:request_preview(row, receive)
        local publication, problem = issued:lookup(row)
        if problem then return nil, problem end
        return link:requestPreview(row, publication and publication.ticket, receive)
    end
    lifecycle(client, link)
    return client
end

-- Supply a tiny independent provider with observable reads, commits and disposal.
-- Only this fixture decides whether a route belongs to its recipient.
return function()
    local counters = { revision = 0, reads = 0, closed = 0 }
    local function read(seat)
        counters.reads = counters.reads + 1
        local at = counters.revision
        local route = seat .. "/" .. at
        local rows = { { name = "Pick", route = route, more = true, direct = true } }
        local page = { state = { version = 1, revision = at, routes = rows, view = { seat = seat, count = at } } }
        function page:choices(row)
            if row.route ~= route then return nil, "unknown choice" end
            return { routes = { { name = "Child", route = route .. "/child" } }, revision = at }
        end
        function page:preview(row)
            if row.route ~= route and row.route ~= route .. "/child" then return nil, "unavailable" end
            return { revision = at, view = { count = at + 1 }, route = row.route }
        end
        function page:submit(row)
            if at ~= counters.revision then return nil, "stale view" end
            local ok, reason = self:preview(row)
            if not ok then return nil, reason end
            counters.revision = at + 1
            return { revision = at + 1 }
        end
        return page
    end
    local function observe()
        return { version = 1, revision = counters.revision, view = { count = counters.revision } }
    end
    return { read = read, observe = observe, close = function() counters.closed = counters.closed + 1 end }, counters
end

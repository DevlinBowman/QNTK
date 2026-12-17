-- Reconcile the visible slice of a keyed population. Only new occurrences
-- need declarations, and their activation runs after successful publication.
local Structure = require("forma.authoring.structure")

return function(parent, items, first, last, key, build)
    local order, rows, arrivals = {}, {}, {}
    for i = first, last do
        local item = assert(items[i], "missing item in visible range")
        local id = key(item, i)
        assert(type(id) == "string" and not rows[id], "invalid or duplicate window key")
        rows[id] = i
        if parent:item(id) then
            order[#order + 1] = id
        else
            local body, start = build(item, i)
            order[#order + 1] = Structure.key(id, body)
            if start then arrivals[#arrivals + 1] = { id, start } end
        end
    end
    local changed = parent:reconcile(order)
    for _, pair in ipairs(arrivals) do pair[2](parent:item(pair[1])) end
    return rows, changed
end

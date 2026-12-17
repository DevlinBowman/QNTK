-- Pair the trusted Permanent query with the detached board by projection order
-- so end-to-end tests use only the recipient's own references in player messages.
local read={kind="view",version=1}
return function(s,endpoint,id)
    local rows=endpoint(read).view.permanents
    for i,entity in ipairs(s:query_items(1,"Permanents",{})) do
        if entity==id then return rows[i].id end
    end
    error("expected visible Permanent")
end

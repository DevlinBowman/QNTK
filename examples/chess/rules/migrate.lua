-- Upgrade a trusted earlier session by resubmitting its committed moves to a
-- fresh rulebook. Keep both supplied sessions unchanged on any failure.
local B = require("rules.board")

local function compare(old,current,at)
    for _,key in ipairs({"turn","quiet","ep"}) do
        assert(old:get(1,key,at)==current:get(1,key),"changed board "..key)
    end
    for id=3,66 do
        for _,key in ipairs({"side","kind","virgin"}) do
            assert(old:get(id,key,at)==current:get(id,key),"changed "..key.." on "..B.name(id))
        end
    end
end

return function(legacy,fresh)
    assert(#fresh:events("Moved")==0,"expected a fresh destination")
    compare(legacy,fresh,0)
    local candidate = fresh:fork()
    for _,id in ipairs(legacy:events("Moved")) do
        local move = legacy:occurrence(id)
        local p = move.inputs
        assert(candidate:get(p.source,"kind")==p.piece,"wrong original piece")
        assert(candidate:submit(move.actor,"Move",{p.source,p.target,p.promotion}))
    end
    compare(legacy,candidate)
    assert(candidate:replay():save()==candidate:save(),"migration replay diverged")
    return candidate
end

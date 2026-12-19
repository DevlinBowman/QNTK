-- An exhaustive query is the reference for each indexed projection.
local C = require("chess")
local candidates = require("candidates")
local project = require("position")

local function destinations(session,p)
    for _,unit in pairs(p.board) do
        if unit.side==p.turn then
            local sign = session:at(nil,unit.side,C.forward)
            assert(#C.moves(session,unit.cell,unit.kind,sign)<64,unit.square)
            assert(#C.attacks(session,unit.cell,unit.kind,sign)<64,unit.square)
            local full = session:query(p.turn,C.Destinations,{unit.cell})
            local narrow = candidates(session,unit)
            assert(table.concat(full,",")==table.concat(narrow,","),unit.square)
        end
    end
end

local function threats(session,p,view)
    for target,unit in pairs(p.occupied) do
        local expected = {}
        for origin,other in pairs(p.occupied) do
            if unit.side~=other.side and session:query(p.turn,C.Range,{origin,target})==1 then
                expected[#expected+1] = origin
            end
        end
        table.sort(expected)
        assert(table.concat(expected,",")==table.concat(view.attacks[target] or {},","),unit.square)
    end
end

return function(session,view)
    local p = project(session)
    destinations(session,p)
    if view then threats(session,p,view) end
end

-- An exhaustive query is the reference for each indexed projection.
local C = require("chess")
local project = require("position")

local function destinations(session,p)
    for _,unit in pairs(p.board) do
        if unit.side==p.turn then
            assert(#session:query(p.turn,C.moves,{unit.cell})<64,unit.square)
            assert(#session:query(p.turn,C.attacks,{unit.cell})<64,unit.square)
            local full = {}
            for _,target in ipairs(session:query(p.turn,C.Board.cells,{})) do
                if session:query(p.turn,C.Reach,{unit.cell,target})==1 then full[#full+1]=target end
            end
            local narrow = session:query(p.turn,C.Move.choices.target,{unit.cell})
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

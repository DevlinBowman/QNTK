-- Use the same pair queries as the rules. Geometry narrows the search,
-- then Reach checks occupancy and the command checks king safety.
local C = require("chess")

return function(session,unit,attack)
    local search = attack and C.attacks or C.moves
    local cells = search(session,unit.cell,unit.kind,session:at(nil,unit.side,C.forward))
    if attack then return cells end
    local moves = {}
    for _,target in ipairs(cells) do
        if session:query(unit.side,C.Legality.requires,{unit.cell,target})==1 then moves[#moves+1]=target end
    end
    return moves
end

-- A movement using the piece's attack pattern can restrict its destination
-- and optionally designate a displaced square. The transfer owns the result.
local a = require("lua.standard").Author

local function qualify(test)
    return function(_,context,derive)
        local attacks = derive("pattern",function(pattern)
            local piece = context.piece
            assert(#piece.attacks==1 and pattern==piece.attacks[1],
                piece.name.." capture requires its attack pattern")
            return context.attacks
        end)
        local allowed,victim,consumed = test(context.target,context)
        return {allowed=a.and_then(attacks,allowed),victim=victim,consumed=consumed}
    end
end

return function(move,grid)
    return function(name,test)
        return move:define(name) {pattern=grid.offsets,build=qualify(test)}
    end
end

-- Castling couples the king's route to a second transfer. Keep its
-- eligibility and companion move together as a chess rule.
local a = require("lua.author")
local B = require("rules.board")
local eq, get, both, either = a.eq, a.get, a.both, a.either
local from, to = a.arg("source"), a.arg("target")
local side, kind = get(from,"side"), get(from,"kind")
local x, y = get(from,"file"), get(from,"rank")
local tx, ty = get(to,"file"), get(to,"rank")
local dx = a.abs(a.sub(tx,x))
local home = a.sub(a.mul(side,7),6)
local M = {}
local function empty(square) return eq(get(square,"kind"),0) end

local function castle(file, rookFile, crossing)
    local rook = a.invoke("Square",rookFile,y)
    local middle = a.invoke("Square",crossing,y)
    local clear = both(empty(to),empty(middle))
    if file==3 then clear = both(clear,empty(a.invoke("Square",2,y))) end
    local valid = both(get(rook,"virgin"),both(eq(get(rook,"side"),side),eq(get(rook,"kind"),B.rook)))
    return a.and_then(eq(tx,file),both(both(clear,valid),
        a.negate(a.invoke("Threatened",side,middle))))
end

function M.allowed()
    local origin = both(eq(kind,B.king),both(eq(x,5),eq(y,home)))
    local route = both(eq(ty,y),both(eq(dx,2),get(from,"virgin")))
    return a.and_then(both(origin,route),a.and_then(a.negate(a.invoke("InCheck",side)),
        either(castle(7,8,6),castle(3,1,4))))
end

function M.transfer()
    local castle = both(eq(kind,B.king),eq(dx,2))
    return a.when(castle,{
        a.when(eq(tx,3),{a.invoke("Transfer",a.invoke("Square",1,y),a.invoke("Square",4,y))}),
        a.when(eq(tx,7),{a.invoke("Transfer",a.invoke("Square",8,y),a.invoke("Square",6,y))}),
    })
end

return M

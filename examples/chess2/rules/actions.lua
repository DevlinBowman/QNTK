-- Each special action does only its own work. The same grid operation
-- moves the chosen piece and the second piece in castling.
local S = require("strata").Std
local C = require("chess")
local B = require("rules.reach")
local a = S.Author
local from,to = B.from,B.to
local move = S.Move(C.Board,"Relocate",{public=false,write={a.set(a.arg("unit"),C.unmoved,false)}})
local capture = S.LeaveGrid(C.Board,C.Capture,{public=false})
local attack = S.Procedure(C.Attack,"target:ref",{
    capture.invoke(a.nth(B.units(to),1)),
})
local double = S.Procedure(C.DoubleAdvance,"source:ref",{
    a.set(B.state,C.passed,B.square(B.file,a.add(B.rank,B.forward))),
})
local enPassant = S.Procedure(C.EnPassant,B.pair,{
    S.Invoker(attack)(B.square(a.get(to,"file"),B.rank)),
})

-- A right survives an obstruction. Only the attempted castle tests the path.
local side,corner = a.arg("side"),a.arg("corner")
local function unmoved(file,piece)
    local unit = a.var("candidate")
    local home = B.square(file,a.get(side,C.home))
    local eligible = a.both(B.is(unit,piece),a.get(unit,C.unmoved))
    return a.any(B.units(home),"candidate",a.both(eligible,a.eq(a.get(unit,C.side),side)))
end
local left,right = C.Castle.flanks[1],C.Castle.flanks[2]
local valid = a.either(a.eq(corner,left.corner),a.eq(corner,right.corner))
C.CastlingRight = C.definitions:query("CastlingRight","side:ref corner:int","bool",
    a.and_then(a.both(C.Player(side),valid),
        a.both(unmoved(C.Castle.home,C.Castle.piece),unmoved(corner,C.Castle.partner))))

local function castleSide(flank)
    local rook = B.square(flank.corner,B.rank)
    local cross = B.square(flank.cross,B.rank)
    return a.when(a.eq(a.get(to,"file"),flank.finish),{
        a.guard(C.CastlingRight(B.side,flank.corner),"no castling right"),
        a.guard(C.Travel(rook,cross),"obstructed castle"),
        a.guard(a.negate(C.Threat(B.side,cross)),"crossing attacked"),
        move.to(a.nth(B.units(rook),1),cross),
    })
end

local castle = S.Procedure(C.Castle,B.pair,{
    a.guard(a.both(a.eq(B.file,C.Castle.home),a.eq(B.rank,B.home)),"king away from home"),
    a.guard(a.negate(C.Check(B.side)),"castling out of check"),
    castleSide(left), castleSide(right),
})

local promote = a.arg("promotion")
local choices = S.Options(C.Promotion.choices,function(piece) return C.Piece:code(piece) end)
local promotion = S.Procedure(C.Promotion,"unit:ref promotion:int",{
    a.guard(choices:test(promote),"choose a promotion"),
    a.set(a.arg("unit"),C.kind,promote),
})

return {
    library=S.Compose(move,capture,{definitions={attack,double,enPassant,castle,promotion}}),
    attack=S.Invoker(attack)(to),
    double=S.Invoker(double)(from),
    enPassant=S.Invoker(enPassant)(from,to),
    castle=S.Invoker(castle)(from,to),
    relocate=move.to(a.var("moving"),to),
    promote=S.Invoker(promotion)(a.var("moving"),promote),
}

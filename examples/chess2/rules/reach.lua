-- Threats ignore pins. A proposed move must also respect occupancy and ownership.
local S = require("strata").Std
local C = require("chess")
local B = require("rules.board")
local a,D = S.Author,C.definitions
local from,to = B.from,B.to

local squares = a.both(C.Square(from),C.Square(to))
local ready = a.both(squares,a.both(B.occupied(from),a.negate(a.eq(from,to))))
local function pair(name,value)
    return D:query(name,B.pair,"bool",a.and_then(ready,value))
end

local function pattern(field)
    return C.grid:match {
        items=C.Piece:items(), selector=B.kind, field=field,
        halfTurn=function(n,piece) return piece.relative and a.mul(n,B.forward) or n end,
    }
end
C.Travel = pair("Travel",pattern("move"))
C.Range = pair("AttackRange",pattern(C.Attack.pattern))

local unit = a.var("unit")
C.Sources = D:query("Sources","","list",a.map_refs(
    a.lookup_pair(C.Board.field,true,C.side,B.turn),"unit",B.cell(unit)))
local side = a.arg("side")
local enemies = a.filter(C.Board.members(),"unit",
    a.negate(a.eq(a.get(a.var("unit"),C.side),side)))
C.Threat = D:query("Threat","side:ref target:ref","bool",
    a.and_then(C.Player(side),a.any(enemies,"enemy",C.Range(B.cell(a.var("enemy")),to))))
local king = a.nth(a.lookup_pair(C.side,side,C.kind,C.Piece:code(C.King)),1)
C.Check = D:query("Check","side:ref","bool",a.and_then(C.Player(side),C.Threat(side,B.cell(king))))

local start = a.eq(B.rank,a.add(B.home,B.forward))
local stride = S.CanAdvance(C.grid,C.DoubleAdvance.offset,{orient=function(n) return a.mul(n,B.forward) end})
C.CanDouble = pair("CanDouble",
    a.and_then(a.both(B.is(B.unit,C.DoubleAdvance.piece),start),stride))
C.CanPass = pair("CanPass",a.and_then(
    a.both(B.is(B.unit,C.EnPassant.piece),a.eq(to,a.get(B.state,C.passed))),C.Range(from,to)))

local flanks = {}
for i,side in ipairs(C.Castle.flanks) do flanks[i]={side.finish-C.Castle.home,0} end
local flank = C.grid:offset(S.Offsets(C.Castle.name)(flanks))
C.IsCastle = pair("IsCastle",a.both(B.is(B.unit,C.Castle.piece),flank))
C.Promotes = pair("Promotes",a.both(B.is(B.unit,C.Promotion.piece),a.eq(a.get(to,"rank"),B.last)))
local pawn = a.and_then(B.is(B.unit,C.Pawn),a.either(C.CanDouble(from,to),C.CanPass(from,to)))
local vacant = a.either(C.Travel(from,to),a.either(C.IsCastle(from,to),pawn))
local victim = a.var("victim")
local opponent = a.negate(a.eq(a.get(victim,C.side),B.side))
local enemy = a.any(B.units(to),"victim",a.both(opponent,a.negate(B.is(victim,C.King))))
local capture = a.and_then(enemy,C.Range(from,to))
local empty = a.negate(B.occupied(to))
C.Reach = pair("Reach",a.either(capture,a.and_then(empty,vacant)))
C.moves = S.Symbol("Query","MoveCells",{params="source:ref",returns="list"})
C.attacks = S.Symbol("Query","AttackCells",{params="source:ref",returns="list"})
C.Destinations = D:query("Destinations","source:ref","list",
    a.filter(C.moves(from),"cell",C.Reach(from,a.var("cell"))))
return B

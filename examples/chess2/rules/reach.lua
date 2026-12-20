-- Movement and attack patterns are independent. Threats ignore pins,
-- while Reach also requires a vacant square or a capturable opponent.
local S = require("strata").Std
local C = require("chess")
local B = require("rules.board")
local a, D = S.Author, C.definitions
local from, to = B.from, B.to

local squares = a.both(C.Square(from), C.Square(to))
local distinct = a.negate(a.eq(from, to))
local ready = a.both(squares, a.both(B.occupied(from), distinct))
local function pair(name, test)
    return D:query(name, B.pair, "bool", a.and_then(ready, test))
end

local function orient(amount)
    return a.mul(amount, B.forward)
end

local function pattern(field)
    return C.grid:match {
        items = C.Piece:items(), selector = B.kind, field = field,
        halfTurn = function(n, piece) return piece.relative and orient(n) or n end,
    }
end

C.Travel = pair("Travel", pattern("move"))
C.Range = pair("AttackRange", pattern(C.Attack.pattern))

local side, unit = a.arg("side"), a.var("unit")
local own = a.lookup_pair(C.Board.field, true, C.side, B.turn)
C.Sources = D:query("Sources", "", "list", a.map_refs(own, "unit", B.cell(unit)))

local enemies = a.filter(C.Board.members(), "unit", a.negate(a.eq(a.get(unit, C.side), side)))
local attacked = a.any(enemies, "enemy", C.Range(B.cell(a.var("enemy")), to))
C.Threat = D:query("Threat", "side:ref target:ref", "bool", a.and_then(C.Player(side), attacked))

local king = a.nth(a.lookup_pair(C.side, side, C.kind, C.Piece:code(C.King)), 1)
local kingAttacked = C.Threat(side, B.cell(king))
C.Check = D:query("Check", "side:ref", "bool", a.and_then(C.Player(side), kingAttacked))

local start = a.eq(B.rank, a.add(B.home, B.forward))
local stride = S.CanAdvance(C.grid, C.DoubleAdvance.offset, {orient = orient})
local canStart = a.both(B.is(B.unit, C.DoubleAdvance.piece), start)
C.CanDouble = pair("CanDouble", a.and_then(canStart, stride))

local reply = a.both(B.is(B.unit, C.EnPassant.piece), a.eq(to, B.passed))
C.CanPass = pair("CanPass", a.and_then(reply, C.Range(from, to)))
C.Promotes = pair("Promotes", a.and_then(B.is(B.unit, C.Promotion.piece), a.eq(B.targetRank, B.last)))

local flanks = {}
for i, flank in ipairs(C.Castle.flanks) do
    flanks[i] = {flank.finish - C.Castle.home, 0}
end
local castle = C.grid:offset(S.Offsets(C.Castle.name)(flanks))
C.IsCastle = pair("IsCastle", a.both(B.is(B.unit, C.Castle.piece), castle))

local victim = a.var("victim")
local opponent = a.negate(a.eq(a.get(victim, C.side), B.side))
local capturable = a.both(opponent, a.negate(B.is(victim, C.King)))
local capture = a.and_then(a.any(B.units(to), "victim", capturable), C.Range(from, to))

local advance = a.either(C.CanDouble(from, to), C.CanPass(from, to))
local special = a.either(C.IsCastle(from, to), advance)
local vacant = a.and_then(a.negate(B.occupied(to)), a.either(C.Travel(from, to), special))
C.Reach = pair("Reach", a.either(capture, vacant))

C.moves = S.Symbol("Query", "MoveCells", {params = "source:ref", returns = "list", predicate = C.Reach})
C.attacks = S.Symbol("Query", "AttackCells", {params = "source:ref", returns = "list", predicate = C.Range})
return B

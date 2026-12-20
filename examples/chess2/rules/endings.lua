-- The result owns game closure. A claim may rely on a proposed move,
-- but only the claim itself is committed.
local S = require("strata").Std
local C = require("chess")
local B = require("rules.board")
local a, D = S.Author, C.definitions

-- Sufficient dead positions only. An empty set also covers bare kings.
local piece = a.var("piece")
local others = a.filter(C.Board.members(), "piece", a.negate(B.is(piece, C.King)))
local knight = a.both(a.eq(a.count(others), 1), a.any(others, "piece", B.is(piece, C.Knight)))
local sum = a.add(a.get(piece, C.grid.x), a.get(piece, C.grid.y))
local even = a.eq(a.mul(2, a.div(sum, 2)), sum)
local function onlyBishops(color)
    local fits = a.both(B.is(piece, C.Bishop), color)
    return a.negate(a.any(others, "piece", a.negate(fits)))
end

local bishops = a.either(onlyBishops(even), onlyBishops(a.negate(even)))
C.DeadPosition = D:query("DeadPosition", "", "bool", a.either(knight, bishops))
C.Resign = S.Symbol("Action", "Resign", {player = C.Player})
C.ClaimDraw = S.Symbol("Action", "ClaimDraw", {
    grounds = {C.Repetition, C.MoveLimit},
    current = {source = C.Position.state, target = C.Position.state, promotion = C.Promotion.none},
})
C.Checkmate = S.Symbol("Query", "Checkmate", {params = "", returns = "bool"})
C.Stalemate = S.Symbol("Query", "Stalemate", {params = "", returns = "bool"})

local opponent = D:query("Opponent", "", "ref", B.next)
local resigned, claimed = a.seen(C.Resign), a.seen(C.ClaimDraw)
local playing = a.negate(a.either(resigned, claimed))
local outcomes = {
    {reason = C.Resign, when = resigned, winner = opponent},
    {reason = C.ClaimDraw, when = claimed},
    {reason = C.Checkmate, when = a.and_then(playing, C.Check(B.turn)), exhausted = C.Move, winner = opponent},
    {reason = C.Stalemate, when = a.and_then(playing, C.KingSafe(B.turn)), exhausted = C.Move},
    {reason = C.DeadPosition},
}

local claimable = false
for _, rule in ipairs(C.ClaimDraw.grounds) do
    local value = rule.clock and a.get(B.state, rule.clock) or C.Visits()
    local function reached(level)
        return a.negate(a.lt(value, a.constant(rule, level)))
    end

    outcomes[#outcomes + 1] = {reason = rule, when = reached("automatic")}
    claimable = a.either(claimable, reached("claim"))
end
C.Result = S.MatchOutcomes("Result", outcomes)

local active = {
    a.guard(C.Move.admission(), "wrong turn"),
    a.guard(a.eq(C.Result(), 0), "game over"),
}
local resign = S.Command(C.Resign, "", active)
local choice = a.arg("promotion")
local after = S.Procedure("ClaimAfter", C.Move.params, {
    a.invoke(C.Move, B.from, B.to, choice),
    a.guard(claimable, "no claim"),
})

local current = C.ClaimDraw.current
local now = a.eq(B.from, a.ref(current.source))
local noMove = a.both(a.eq(B.to, a.ref(current.target)), a.eq(choice, current.promotion))
local proposed = a.permits(after.name, B.from, B.to, choice)
local claim = S.Command(C.ClaimDraw, C.Move.params, S.Steps(active, {
    a.when(now, {a.guard(noMove, "invalid claim"), a.guard(claimable, "no claim")}),
    a.when(a.negate(now), {a.guard(proposed, "no claim")}),
}))
return S.Compose(C.Result, {definitions = {resign, after, claim}})

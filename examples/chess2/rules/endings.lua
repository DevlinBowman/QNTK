-- Only the rulebook decides whether a game is closed. A draw claim is
-- a committed command, even when its evidence is a move never played.
local S = require("strata").Std
local C = require("chess")
local B = require("rules.board")
local a,D = S.Author,C.definitions

-- Sufficient cases only. Proving every possible dead position needs more.
local unit = a.var("piece")
local other = a.filter(C.Board.members(),"piece",a.negate(B.is(unit,C.King)))
local knight = a.both(a.eq(a.count(other),1),a.any(other,"piece",B.is(unit,C.Knight)))
local sum = a.add(a.get(unit,"file"),a.get(unit,"rank"))
local even = a.eq(a.mul(2,a.div(sum,2)),sum)
local function onlyBishops(color)
    local fits = a.both(B.is(unit,C.Bishop),color)
    return a.negate(a.any(other,"piece",a.negate(fits)))
end
C.DeadPosition = D:query("DeadPosition","","bool",
    a.either(knight,a.either(onlyBishops(even),onlyBishops(a.negate(even)))))

C.Resign = S.Symbol("Action","Resign",{player=C.Player})
C.ClaimDraw = S.Symbol("Action","ClaimDraw",{grounds={C.Repetition,C.MoveLimit}})
local function threshold(rule,level)
    local value = rule.clock and a.get(B.state,rule.clock) or C.Visits()
    return a.negate(a.lt(value,a.constant(rule,level)))
end

local finished = a.either(a.seen(C.Resign),a.seen(C.ClaimDraw))
C.Checkmate = S.Symbol("Query","Checkmate",{params="",returns="bool"})
C.Stalemate = S.Symbol("Query","Stalemate",{params="",returns="bool"})
local opponent = D:query("Opponent","","ref",B.next)
local outcomes = {
    {reason=C.Resign,when=a.seen(C.Resign),winner=opponent},
    {reason=C.ClaimDraw,when=a.seen(C.ClaimDraw)},
    {reason=C.Checkmate,when=a.and_then(a.negate(finished),C.Check(B.turn)),exhausted=C.Move,winner=opponent},
    {reason=C.Stalemate,when=a.and_then(a.negate(finished),C.KingSafe(B.turn)),exhausted=C.Move},
    {reason=C.DeadPosition},
}
local claimable=false
for _,rule in ipairs(C.ClaimDraw.grounds) do
    outcomes[#outcomes+1]={reason=rule,when=threshold(rule,"automatic")}
    claimable=a.either(claimable,threshold(rule,"claim"))
end
C.Result = S.MatchOutcomes("Result",outcomes)
local active = {a.guard(C.YourTurn(),"wrong turn"),a.guard(a.eq(C.Result(),0),"game over")}
local resign = S.Command(C.Resign,"",active)
local params = C.Move.params
local from,to,choice = B.from,B.to,a.arg("promotion")
local after = S.Procedure("ClaimAfter",params,{
    a.invoke(C.Move,from,to,choice),
    a.guard(claimable,"no claim"),
})
local claim = S.Command(C.ClaimDraw,params,S.Steps(active,{
    a.when(a.eq(from,B.state),{
        a.guard(a.both(a.eq(to,B.state),a.eq(choice,0)),"invalid claim"),
        a.guard(claimable,"no claim"),
    }),
    a.when(a.negate(a.eq(from,B.state)),{
        a.guard(a.permits(after.name,from,to,choice),"no claim"),
    }),
}))
return S.Compose(C.Result,{definitions={resign,after,claim}})

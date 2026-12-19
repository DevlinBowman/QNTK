-- Only the rulebook decides whether a game is closed. A draw claim is
-- a committed command, even when its evidence is a move never played.
local S = require("strata").Std
local C = require("chess")
local B = require("rules.board")
local a,D = S.Author,C.definitions
local source,target = a.var("source"),a.var("target")
-- Promotion cannot unblock a line to the moving king. A single declared
-- choice is sufficient when asking whether any reply exists.
local test = S.Procedure("TryReply",B.pair,{
    a.guard(C.Legality.requires(B.from,B.to),"unreachable"),
    a.let("choice",0),
    a.when(C.Promotes(B.from,B.to),{a.assign("choice",C.PromotionOptions:values()[1])}),
    a.invoke(C.Apply,B.from,B.to,a.var("choice")),
})
C.BoardReply = D:query("BoardReply","","bool",a.any(C.Sources(),"source",
    a.any(C.moves(source),"target",a.permits(test.name,source,target))))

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

-- A player without a legal reply cannot move in any event. Other outcomes
-- need an explicit gate on Move. Mate takes priority on the final move.
local finished = a.either(a.seen(C.Resign),a.seen(C.ClaimDraw))
local stuck = a.and_then(a.negate(finished),a.negate(C.BoardReply()))
C.Checkmate = D:query("Checkmate","","bool",a.and_then(C.Check(B.turn),stuck))
C.Stalemate = D:query("Stalemate","","bool",a.and_then(C.KingSafe(B.turn),stuck))
local outcomes,body = {},{a.let("result",0)}
local function outcome(reason,test,winner)
    outcomes[#outcomes+1] = {reason=reason,winner=winner}
    local applies = a.and_then(a.eq(a.var("result"),0),test)
    body[#body+1] = a.when(applies,{a.assign("result",#outcomes)})
end
outcome(C.Resign,a.seen(C.Resign),C.players.next)
outcome(C.ClaimDraw,a.seen(C.ClaimDraw))
outcome(C.Checkmate,C.Checkmate(),C.players.next)
outcome(C.Stalemate,C.Stalemate())
outcome(C.DeadPosition,C.DeadPosition())
local stopped,claimable = a.either(finished,C.DeadPosition()),false
for _,rule in ipairs(C.ClaimDraw.grounds) do
    local automatic = threshold(rule,"automatic")
    outcome(rule,automatic)
    stopped = a.either(stopped,automatic)
    claimable = a.either(claimable,threshold(rule,"claim"))
end
body[#body+1] = a.finish(a.var("result"))
C.Result = S.Symbol("Query","Result",{params="",returns="int",outcomes=outcomes})
local result = {kind="query",name=C.Result.name,declaration=C.Result,params="",result="int",body=body}
C.Stopped = D:query("Stopped","","bool",stopped)
local active = {
    a.guard(a.eq(B.turn,a.actor()),"wrong turn"),
    a.guard(a.eq(C.Result(),0),"game over"),
}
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
return {definitions={result,test,resign,after,claim}}

-- A position distinguishes player, legal en passant, castling rights and
-- occupied squares by side and kind. Identical pieces may trade places.
local S = require("strata").Std
local C = require("chess")
local B = require("rules.board")
local a,D = S.Author,C.definitions
local side,unit = a.var("side"),a.var("unit")
local passed = a.get(B.state,C.Position.reply)
local origin = a.var("origin")
local canPass = a.and_then(C.CanPass(origin,passed),a.permits(C.Apply,origin,passed,0))
C.Reply = D:query("Reply","","bool",a.and_then(C.Square(passed),
    a.any(C.Sources(),"origin",canPass)))

-- Side identities separate the sorted groups and cannot be square IDs.
local key,group = a.var("key"),a.var("group")
local function append(item) return a.assign("key",a.append(key,item)) end
local groups = {append(side)}
for _,flank in ipairs(C.Castle.flanks) do
    groups[#groups+1] = a.when(C.CastlingRight(side,flank.corner),{
        append(B.square(flank.corner,a.get(side,C.home)))
    })
end
for code in ipairs(C.Piece:items()) do
    local pieces = a.lookup_pair(C.side,side,C.kind,code)
    groups[#groups+1] = append(side)
    groups[#groups+1] = a.assign("group",a.empty())
    groups[#groups+1] = a.each(pieces,"unit",{
        a.assign("group",a.merge_ids(group,C.Board.cellsOf(unit))),
    })
    groups[#groups+1] = a.each(group,"square",{append(a.var("square"))})
end
C.PositionKey = S.Symbol("Query","PositionKey",{position=C.Repetition.position,params="",returns="list"})
local signature = {kind="query",name=C.PositionKey.name,declaration=C.PositionKey,params="",result="list",body={
    a.let("key",a.list(B.turn)),a.let("group",a.empty()),
    a.when(C.Reply(),{append(passed)}),
    a.each(C.players(),"side",groups),
    a.finish(key),
}}

-- Each reversible move records the position it left. A pawn move or capture
-- excludes every earlier position, including the one just left.
local previous = a.events_by(C.Played.name,"player",B.turn,a.history_by(C.Played.name,"reset",true))
local same = a.eq(a.event_arg(C.Played.name,a.var("play"),"position"),key)
C.Visits = S.Symbol("Query","Visits",{rule=C.Repetition,params="",returns="int"})
local visits = {kind="query",name=C.Visits.name,declaration=C.Visits,params="",result="int",body={
    a.let("prior",previous),a.let("count",1),
    a.when(a.lt(0,a.count(a.var("prior"))),{
        a.let("key",C.PositionKey()),
        a.each(a.var("prior"),"play",{
            a.when(same,{a.assign("count",a.add(a.var("count"),1))}),
        }),
    }),
    a.finish(a.var("count")),
}}
return {definitions={signature,visits}}

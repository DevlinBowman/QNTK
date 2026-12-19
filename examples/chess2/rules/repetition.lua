-- A position distinguishes player, legal en passant, castling rights and
-- occupied squares by side and kind. Identical pieces may trade places.
local S = require("strata").Std
local C = require("chess")
local B = require("rules.board")
local a,D = S.Author,C.definitions
local unit = a.var("unit")
local passed = a.get(B.state,C.Position.reply)
local origin = a.var("origin")
local canPass = a.and_then(C.CanPass(origin,passed),a.permits(C.Apply,origin,passed,0))
C.Reply = D:query("Reply","","bool",a.and_then(C.Square(passed),
    a.any(C.Sources(),"origin",canPass)))

local function observations(player)
    local parts={{identity=passed,when=a.and_then(a.eq(player,B.turn),C.Reply())}}
    for _,flank in ipairs(C.Castle.flanks) do
        parts[#parts+1]={when=C.CastlingRight(player,flank.corner),
            identity=B.square(flank.corner,a.get(player,C.home))}
    end
    for code in ipairs(C.Piece:items()) do
        local pieces=a.lookup_pair(C.side,player,C.kind,code)
        parts[#parts+1]={set=a.flat_refs(pieces,"unit",C.Board.cellsOf(unit))}
    end
    return parts
end

C.PositionKey = S.HistoryKey("PositionKey",{
    owner=C.Repetition.position,subject=B.turn,each=C.players(),parts=observations,
})
C.Visits = S.HistoryVisits("Visits",{
    owner=C.Repetition,event=C.Played.name,field="position",key=C.PositionKey,
    by="player",match=B.turn,since=a.history_by(C.Played.name,"reset",true),
})
return S.Compose(C.PositionKey,C.Visits)

-- Compare legal possibilities and occupied squares. Exchanging two
-- identical pieces cannot on its own create a different position.
local S = require("strata").Std
local C = require("chess")
local B = require("rules.board")
local a = S.Author
local position = C.Repetition.position

local origin = a.var("origin")
local legal = a.permits(C.Move.operation, origin, B.passed, C.Promotion.none)
local canPass = a.and_then(C.CanPass(origin, B.passed), legal)
local reply = a.any(C.Sources(), "origin", canPass)
C.Reply = C.definitions:query("Reply", "", "bool", a.and_then(C.Square(B.passed), reply))

local function observations(player)
    local available = a.and_then(a.eq(player, B.turn), C.Reply())
    local parts = {{identity = B.passed, when = available}}

    for _, flank in ipairs(C.Castle.flanks) do
        parts[#parts + 1] = {
            when = C.CastlingRight(player, flank.corner),
            identity = B.square(flank.corner, a.get(player, C.home)),
        }
    end

    for code in ipairs(C.Piece:items()) do
        local pieces = a.lookup_pair(position.owners, player, position.pieces, code)
        local squares = position.board.cellsOf(a.var("unit"))
        parts[#parts + 1] = {set = a.flat_refs(pieces, "unit", squares)}
    end
    return parts
end

C.PositionKey = S.HistoryKey("PositionKey", {
    owner = position, subject = B.turn, each = C.players(), parts = observations,
})
C.Visits = S.HistoryVisits("Visits", {
    owner = C.Repetition, event = C.Played, field = "position", key = C.PositionKey,
    by = "player", match = B.turn, since = a.history_by(C.Played, "reset", true),
})
return S.Compose(C.PositionKey, C.Visits)

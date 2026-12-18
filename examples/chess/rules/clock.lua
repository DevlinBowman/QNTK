-- Count half-moves. Pawn movement and a committed capture each break
-- the run of quiet moves, including a capture away from the destination.
local P = require("rules.position")
local Std = require("lua.standard")
local a = Std.Author
local Chess = require("chess")
local pawn = require("pieces.catalog").code(Chess.Pawn)
local board = P.board
local quiet = a.get(board,P.quiet)
local function reset() return a.set(board,P.quiet,0) end

local Clock = {limit=100}
local pawnMoved = a.eq(a.get(P.grid.source,P.kind),pawn)
Clock.advance = Std.Steps(
    a.set(board,P.quiet,a.add(quiet,1)),
    a.when(pawnMoved,{reset()})
)
Clock.onCapture = Std.EventRule("after","CaptureResetsClock",Chess.Capture.publish,{
    a.when(a.lt(0,quiet),{reset()}),
})
return Clock

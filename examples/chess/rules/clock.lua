-- Count half-moves. Pawn movement and a committed capture each break
-- the run of quiet moves, including a capture away from the destination.
local Grid = require("rules.grid")
local Turn = require("rules.turn")
local Occupant = require("rules.occupant")
local Std = require("lua.standard")
local a = Std.Author
local Chess = require("chess")
local pawn = Chess.Piece:code(Chess.Pawn)
local fields = Std.Definitions()
local counter = fields:field("quiet","int",0).name
local board = Turn.state
local quiet = a.get(board,counter)
local function reset() return a.set(board,counter,0) end

local Clock = {limit=100,quiet=counter,library=fields:library()}
function Clock.current(session)
    return session:get(Turn.stateId,counter)
end

local pawnMoved = a.eq(a.get(Occupant.at(Grid.source),Occupant.kind),pawn)
Clock.advance = Std.Steps(
    a.set(board,counter,a.add(quiet,1)),
    a.when(pawnMoved,{reset()})
)
Clock.onCapture = Std.EventRule("after","CaptureResetsClock",Chess.Capture.publish,{
    a.when(a.lt(0,quiet),{reset()}),
})
return Clock

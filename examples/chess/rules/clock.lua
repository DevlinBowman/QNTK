-- Count half-moves. Pawn movement and a committed capture each break
-- the run of quiet moves, including a capture away from the destination.
local a = require("lua.author")
local D = require("lua.standard.definition")
local Chess = require("chess")
local pawn = require("pieces.catalog").code(Chess.Pawn)
local board = a.ref(1)
local quiet = a.get(board,"quiet")
local function reset() return a.set(board,"quiet",0) end

local Clock = {limit=100}
Clock.tick = a.set(board,"quiet",a.add(quiet,1))
Clock.onPawnMove = a.when(a.eq(a.get(a.arg("source"),"kind"),pawn),{reset()})
Clock.onCapture = D.rule("after","CaptureResetsClock",Chess.Capture.publish,{
    a.when(a.lt(0,quiet),{reset()}),
})
return Clock

-- Combine the position, move and its dependencies in one standard rulebook.
-- Only the initial position varies between matches of this rulebook.
local Std = require("lua.standard")
local Board = require("rules.board")
local Turn = require("rules.turn")
local Clock = require("rules.clock")
local Pawn = require("rules.pawn")
local Chess = require("chess")
local Play = require("rules.play")
local Transfer = require("rules.transfer")
local Threats = require("rules.threats")
local Movement = require("rules.movement")

return function(initial,graph)
    local setup = {entities=Board.position(initial)}
    local game = Std.Compose(setup,
        Turn.library,Clock.library,Pawn.library,Chess.grid,Chess.Occupant.library,
        Play.admission,Transfer,Play.execution,
        Threats,Board.library,Movement.library)
    return (graph or Chess):compile(game)
end

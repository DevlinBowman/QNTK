-- Assemble the declared programs and consequences in the piece catalog.
-- Only the initial position varies between matches of this rulebook.
local D = require("lua.standard.definition")
local Board = require("rules.board")
local catalog = require("pieces.catalog")
local Play = require("rules.play")
local Transfer = require("rules.transfer")
local Clock = require("rules.clock")
local Movers = require("rules.movers")
local Geometry = require("rules.geometry")
local Movement = require("rules.movement")

return function(fen,graph)
    local setup = {fields=Board.fields,entities=Board.position(fen),definitions={Play.ValidateMove}}
    local play = {definitions={Play.Move,Play.Moved},rules={Clock.onCapture}}
    local game = D.compose(setup,Transfer,play,Movers,Geometry,Movement)
    return (graph or catalog.graph):compile(game)
end

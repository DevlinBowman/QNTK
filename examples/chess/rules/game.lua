-- Combine the position, move and its dependencies in one standard rulebook.
-- Only the initial position varies between matches of this rulebook.
local Std = require("lua.standard")
local Board = require("rules.board")
local Position = require("rules.position")
local catalog = require("pieces.catalog")
local Play = require("rules.play")
local Transfer = require("rules.transfer")
local Movers = require("rules.movers")
local Geometry = require("rules.geometry")
local Movement = require("rules.movement")

return function(fen,graph)
    local setup = {entities=Board.position(fen)}
    local game = Std.Compose(setup,Position.library,Play.admission,Transfer,Play.execution,
        Movers.library,Geometry,Movement)
    return (graph or catalog.graph):compile(game)
end

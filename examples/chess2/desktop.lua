-- Both desktop seats play the same rulebook and use the same turn reader.
local rules = require("rules.game")
local C = require("chess")
local position = require("position")
local format = "chess2-v4"

return {
    rules = rules, surface = require("surface"),
    players = #C.Setup.players, entityNames = require("ui.coordinates").entityNames,
    seat = position.turn,
    result = function(view) return view.ending end,
    save = {name = format, format = format}, undo = true,
}

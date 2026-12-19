-- Chess chooses the rules, active participant, ending and local save policy.
local Board = require("rules.board")
return {
    rules = require("rules.game"),
    surface = require("surface"),
    players = #Board.playerNames,
    entityNames = Board.playerNames,
    seat = require("rules.turn").current,
    result = require("rules.result"),
    save = {name="chess-v8",format="chess-v8"},
    undo = true,
}

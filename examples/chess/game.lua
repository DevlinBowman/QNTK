-- Chess chooses the rules, active participant, ending and local save policy.
return {
    rules = require("rules.game"),
    surface = require("surface"),
    players = 2,
    entityNames = require("rules.board").playerNames,
    seat = function(session) return session:get(1,"turn") end,
    result = require("rules.result"),
    save = {name="chess",format="chess-v6"},
    undo = true,
}

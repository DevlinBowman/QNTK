-- Chess chooses the rules, active participant, ending and local save policy.
return {
    rules = require("rules.game"),
    surface = require("surface"),
    players = 2,
    entityNames = require("rules.board").playerNames,
    seat = function(session) return session:get(1,"turn") end,
    result = require("rules.result"),
    save = {
        name="chess",format="chess-v5",
        migrations={
            ["chess-v4"]={
                rules=function(initial) return require("migrations.v4.game")(initial) end,
                convert=require("rules.migrate"),
            },
            ["chess-v3"]={
                rules=function(initial) return require("migrations.v3.game")(initial) end,
                convert=require("rules.migrate"),
            },
            ["chess-v2"]={
                rules=function(initial) return require("migrations.v2.game")(initial) end,
                convert=require("rules.migrate"),
            },
            ["chess-v1"]={
                rules=function(initial) return require("migrations.v1.game")(initial) end,
                convert=require("rules.migrate"),
            },
        },
    },
    undo = true,
}

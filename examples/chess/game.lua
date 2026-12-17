-- Chess chooses the rules, active participant, ending and local save policy.
return {
    rules = require("rules.game"),
    surface = require("surface"),
    players = 2,
    seat = function(session) return session:get(1,"turn") end,
    result = require("rules.result"),
    save = {
        name="chess",format="chess-v2",
        migrations={
            ["chess-v1"]={
                rules=function(initial) return require("migrations.v1.game")(initial) end,
                convert=require("rules.migrate"),
            },
        },
    },
    undo = true,
}

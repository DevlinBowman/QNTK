-- Compose movement and a relative Role using only the game's public operations.
local a=require("lua.author")
local D=require("lua.standard.definition")

return function(game)
    local unit=a.arg("unit")
    return {
        D.ability("Advance","unit:ref to:ref",{},"event",game.Move{unit=unit,to=a.arg("to")}),
        D.ability("Follow","unit:ref prior:event rival:ref",{
            a.guard(game.Enemy{origin=a.controller(),subject=a.arg("rival")},"expected enemy"),
        },"event",game.Move{unit=unit,to=game.Destination{move=a.arg("prior")}}),
    }
end

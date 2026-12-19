-- Run the same Chess2 rulebook through QNTK's local player and save controls.
local rules = require("rules.game")
local C = require("chess")
local B = require("ui.coordinates")

return {
    rules=rules, surface=require("surface"),
    players=#B.playerNames, entityNames=B.playerNames,
    seat=function(s) return s:at(nil,C.Position.state,C.Turn) end,
    result=function(view) return view.ending end,
    save={name="chess2-v2",format="chess2-v2"}, undo=true,
}

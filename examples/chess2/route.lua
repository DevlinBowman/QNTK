-- The screen selects exactly the inputs of Move, including underpromotion.
require("rules.game")
local C = require("chess")
return require("strata").Std.Route(C.Move) {
    source={input="source",as="from"}, target={input="target",as="to"}, choice="promotion",
}

-- The screen selects exactly the inputs of Move, including underpromotion.
local C = require("chess")
return require("strata").Std.Route(C.Move.name) {
    source={input="source",as="from"}, target={input="target",as="to"}, choice="promotion",
}

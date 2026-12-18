-- Declare the public chess coordinates and move choice once.
-- Square numbers are public board labels shared by both players.
local S = require("lua.standard")
return S.Route(require("chess").Move.symbol.name) {
    source = {input="source",as="from"},
    target = {input="target",as="to"},
    choices = require("rules.choice").fields,
}

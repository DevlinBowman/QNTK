-- Declare the public chess coordinates and move choice once.
-- Square numbers are public board labels shared by both players.
local Q = require("qntk")
return Q.Route "Move" {
    source = {input="source",as="from"},
    target = {input="target",as="to"},
    choice = require("rules.choice").field,
}

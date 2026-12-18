-- Declare the public chess coordinates and move choice once.
-- Square numbers are public board labels shared by both players.
local Std = require("lua.standard")
local Choice = require("rules.choice")
local coords = Std.Parameters(Choice.params)
return Std.Inspection.Route(require("chess").Move.symbol.name) {
    source = {input=coords[1],as="from"},
    target = {input=coords[2],as="to"},
    choices = Choice.fields,
}

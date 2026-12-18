-- Transfer the occupant of one fixed square to another. The displaced
-- square is supplied by the selected movement, including en passant.
local Std = require("lua.standard")
local a = Std.Author
local Chess = require("chess")
local Turn = require("rules.turn")
local P = require("rules.position")
local source,target = P.grid.source,P.grid.target
local square = a.arg("square")

local Vacate = Std.Procedure("Vacate","square:ref",{
    a.set(square,P.unit,0), a.set(square,P.side,0),
    a.set(square,P.kind,0), a.set(square,P.virgin,false),
})
local vacate = Std.Invoker(Vacate)
local Transfer = Std.Procedure(Chess.Transfer,"source:ref target:ref square:ref step:event",{
    a.when(a.negate(a.eq(square,target)),{vacate(square)}),
    a.set(target,P.unit,a.get(source,P.unit)),
    a.set(target,P.side,Turn.side),
    a.set(target,P.kind,a.get(source,P.kind)),
    a.set(target,P.virgin,false),
    vacate(source),
})
local relocate = Std.Invoker(Transfer)

return {
    relocate=relocate,
    land=relocate(source,target,a.var("square"),a.var("step")),
    definitions={Vacate,Transfer}, rules={Chess.Capture},
}

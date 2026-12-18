-- Moving an occupant preserves its identity. A step may designate a
-- displaced square distinct from the landing square.
local a = require("lua.author")
local D = require("lua.standard.definition")
local Chess = require("chess")
local source,target,square = a.arg("source"),a.arg("target"),a.arg("square")
local Vacate = D.procedure("Vacate","square:ref",{
    a.set(square,"unit",0), a.set(square,"side",0),
    a.set(square,"kind",0), a.set(square,"virgin",false),
})
local vacate = D.invoker(Vacate)
local Transfer = D.procedure(Chess.Transfer,"source:ref target:ref square:ref step:event",{
    a.when(a.negate(a.eq(square,target)),{vacate(square)}),
    a.set(target,"unit",a.get(source,"unit")),
    a.set(target,"side",a.get(a.actor(),"seat")),
    a.set(target,"kind",a.get(source,"kind")),
    a.set(target,"virgin",false),
    vacate(source),
})

return {Vacate=Vacate, Transfer=Transfer, definitions={Vacate,Transfer}, rules={Chess.Capture}}

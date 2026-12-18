-- Record the displaced unit before its square changes. The taking move
-- owns the fact, including when the victim is away from the destination.
local a = require("lua.author")
local D = require("lua.standard.definition")
local Capture = {}

function Capture.fact()
    return D.fact("Captured","source:ref target:ref square:ref attacker:int victim:int victimKind:int victimSide:int step:event")
end

function Capture.record(source,target,square,step)
    return a.emit("Captured",source,target,square,a.get(source,"unit"),a.get(square,"unit"),
        a.get(square,"kind"),a.get(square,"side"),step)
end

return Capture

-- Restore the frozen chess-v3 rulebook solely for verified migration.
-- A move is one Strata transaction. The final guard rolls back every change
-- if the resulting board exposes the moving king, including en passant.
local a = require("lua.author")
local D = require("lua.standard.definition")
local B = require("migrations.v3.board")
local eq, get, set = a.eq, a.get, a.set
local source, target = a.arg("source"), a.arg("target")
local board, side = a.ref(1), get(a.actor(),"seat")
local catalog = require("migrations.v3.catalog")
local Choice = require("migrations.v3.choice")
local Movers = require("migrations.v3.movers")
local resetClock = require("migrations.v3.clock")

local function admit()
    return D.procedure("ValidateMove",Choice.params,{
        a.guard(eq(get(board,"turn"),side),"wrong turn"),
        a.guard(eq(get(source,"side"),side),"not your piece"),
        a.guard(a.invoke("Reachable",source,target),"unreachable square"),
        a.guard(Choice.valid(),Movers.manual and "invalid move choice" or "invalid promotion"),
    })
end

local function clear(square)
    return D.procedure("Vacate","square:ref",{
        set(square,"unit",0),set(square,"side",0), set(square,"kind",0), set(square,"virgin",false),
    })
end

local function transfer()
    return D.procedure("Transfer","source:ref target:ref",{
        set(target,"unit",get(source,"unit")),
        set(target,"side",side),set(target,"kind",get(source,"kind")),set(target,"virgin",false),
        a.invoke("Vacate",source),
    })
end

local function move()
    local body = {
        a.invoke("ValidateMove",source,target,Choice.input),
        a.let("piece",get(source,"kind")),a.let("unit",get(source,"unit")),
        a.let("step",a.opening()),
        set(board,"quiet",a.add(get(board,"quiet"),1)),
        resetClock(board,source,target),
    }
    local promotion = Choice.promotion(body)
    Movers.apply(body,Choice.input)
    body[#body+1] = a.invoke("Transfer",source,target)
    body[#body+1] = a.when(a.lt(0,promotion),{set(target,"kind",promotion)})
    body[#body+1] = a.guard(a.negate(a.invoke("InCheck",side)),"king in check")
    body[#body+1] = set(board,"turn",a.sub(3,side))
    body[#body+1] = Choice.record(promotion)
    return D.command("Move",Choice.params,body)
end

return function(fen)
    local definitions = {admit(),clear(a.arg("square")),transfer(),move(),Choice.fact()}
    for _,def in ipairs(Movers.definitions) do definitions[#definitions+1] = def end
    for _,group in ipairs({"geometry","movement"}) do
        for _,definition in ipairs(require("migrations.v3."..group)) do
            definitions[#definitions+1] = definition
        end
    end
    local legacy = require("migrations.legacy_catalog")(catalog.graph)
    return legacy:compile { fields=B.fields, entities=B.position(fen), definitions=definitions }
end

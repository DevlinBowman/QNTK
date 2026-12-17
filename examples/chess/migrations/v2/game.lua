-- Frozen v2 reader from 45876de. Used only to restore saves before migration.
-- A move is one Strata transaction. The final guard rolls back every change
-- if the resulting board exposes the moving king, including en passant.
local a = require("lua.author")
local D = require("lua.standard.definition")
local B = require("migrations.v2.board")
local eq, get, both, set = a.eq, a.get, a.both, a.set
local source, target, promotion = a.arg("source"), a.arg("target"), a.arg("promotion")
local board, side = a.ref(1), get(a.actor(),"seat")
local x, y = get(source,"file"), get(source,"rank")
local catalog = require("migrations.v2.catalog")
local tx, ty = get(target,"file"), get(target,"rank")
local pawn = eq(get(source,"kind"),B.pawn)
local Promotion = require("migrations.v2.promotion")
local Pawn = require("migrations.v2.pawn")
local params = "source:ref target:ref promotion:int"

local function admit()
    return D.procedure("ValidateMove",params,{
        a.guard(eq(get(board,"turn"),side),"wrong turn"),
        a.guard(eq(get(source,"side"),side),"not your piece"),
        a.guard(a.invoke("Reachable",source,target),"unreachable square"),
        a.guard(Promotion.valid(pawn,ty,promotion),"invalid promotion"),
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

local function rook()
    local castle = both(eq(get(source,"kind"),B.king),eq(a.abs(a.sub(tx,x)),2))
    return a.when(castle,{
        a.when(eq(tx,3),{a.invoke("Transfer",a.invoke("Square",1,y),a.invoke("Square",4,y))}),
        a.when(eq(tx,7),{a.invoke("Transfer",a.invoke("Square",8,y),a.invoke("Square",6,y))}),
    })
end

local function move()
    return D.command("Move",params,{
        a.invoke("ValidateMove",source,target,promotion),
        a.let("piece",get(source,"kind")),a.let("unit",get(source,"unit")),
        a.let("step",a.opening()),
        set(board,"quiet",a.add(get(board,"quiet"),1)),
        a.when(a.either(pawn,a.lt(0,get(target,"kind"))),{set(board,"quiet",0)}),
        a.when(pawn,{a.assign("step",a.invoke("ApplyPawn",source,target))}),
        a.when(a.negate(pawn),{set(board,"ep",board),set(board,"grant",a.opening())}),
        rook(),
        a.invoke("Transfer",source,target),
        a.when(a.lt(0,promotion),{set(target,"kind",promotion)}),
        a.guard(a.negate(a.invoke("InCheck",side)),"king in check"),
        set(board,"turn",a.sub(3,side)),
        a.emit("Moved",source,target,promotion,a.var("piece"),a.var("unit"),a.var("step")),
    })
end

return function(fen)
    local definitions = {admit(),clear(a.arg("square")),transfer(),move(),
        D.fact("Moved",params.." piece:int unit:int step:event")}
    for _,def in ipairs(Pawn.definitions) do definitions[#definitions+1] = def end
    for _,group in ipairs({"geometry","movement"}) do
        for _,definition in ipairs(require("migrations.v2."..group)) do
            definitions[#definitions+1] = definition
        end
    end
    return catalog.graph:compile { fields=B.fields, entities=B.position(fen), definitions=definitions }
end

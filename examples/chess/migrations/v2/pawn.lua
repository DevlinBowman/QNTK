-- Frozen v2 reader from 45876de. Used only to restore saves before migration.
-- Choose from the authored movement uses on the unchanged board. Only
-- the selected use can publish a step, consume a victim or grant a reply.
local a = require("lua.author")
local D = require("lua.standard.definition")
local Symbols = require("lua.standard.symbols")
local Chess = require("migrations.v2.chess")
local pawn = Chess.Pawn
local step = require("migrations.v2.steps")
local from,to = a.arg("source"),a.arg("target")
local x,y = a.get(from,"file"),a.get(from,"rank")
local tx,ty = a.get(to,"file"),a.get(to,"rank")
local board = a.ref(1)
local scope = require("migrations.v2.catalog").graph:scope(pawn)
local event = Symbols.define("Fact","PawnStep")
local params = "source:ref target:ref"

local function alternatives(assemble)
    assert(pawn.movement,"Pawn requires a movement list")
    local attacks = pawn.attacks
    assert(#attacks==1,"Pawn requires one attack pattern")
    local forward = pawn.relative and step.rankStep() or 1
    local context = {
        forward=forward,nextRank=a.add(y,forward),source=from,
        file=x,rank=y,targetRank=ty,target=to,
        home=a.sub(a.mul(a.get(from,"side"),7),6),
    }
    return Chess.Move:compose(pawn,"movement",context,scope,assemble)
end

local function eligible(part,distances,derive)
    if part.advance then
        assert(not distances[part.distance],"Pawn.Advance ambiguous distance "..part.distance)
        distances[part.distance] = true
        return a.and_then(a.both(a.eq(x,tx),step.empty(to)),part.advance)
    end
    local attacks = derive("pattern",function(pattern)
        assert(pattern==pawn.attacks[1],"Capture requires the pawn attack pattern")
        return a.invoke("Attacks",from,to)
    end)
    return a.and_then(attacks,assert(part.capture))
end

local function perform(part)
    local grant = part.grant or board
    local consumed = part.victim and a.get(board,"grant") or a.opening()
    local hit = a.publish(event,from,to,a.get(from,"unit"),grant,consumed)
    local steps = {a.assign("step",hit)}
    if part.victim then steps[#steps+1] = a.invoke("Vacate",part.victim) end
    steps[#steps+1] = a.set(board,"ep",grant)
    steps[#steps+1] = a.set(board,"grant",part.grant and a.var("step") or a.opening())
    return steps
end

local function build()
    local distances,choose = {},{a.let("matched",0),a.let("count",0)}
    local apply = {a.let("choice",a.invoke("PawnChoice",from,to)),a.let("step",a.opening())}
    local function assemble(part,_,derive)
        return {allowed=eligible(part,distances,derive),steps=perform(part)}
    end
    for i,part in ipairs(alternatives(assemble)) do
        choose[#choose+1] = a.when(part.allowed,{
            a.assign("matched",i),a.assign("count",a.add(a.var("count"),1)),
        })
        apply[#apply+1] = a.when(a.eq(a.var("choice"),i),part.steps)
    end
    -- No implicit first winner when two uses fit the same command.
    choose[#choose+1] = a.when(a.lt(1,a.var("count")),{a.assign("matched",0)})
    choose[#choose+1] = a.finish(a.var("matched"))
    apply[#apply+1] = a.guard(a.lt(0,a.var("choice")),"unresolved pawn movement")
    local action = D.procedure("ApplyPawn",params,apply,"event",a.var("step"))
    action.declaration = pawn
    return {
        {kind="query",name="PawnChoice",params=params,result="int",body=choose},
        action,D.fact(event,params.." unit:int grant:ref consumed:event"),
    }
end

return {
    definitions=build(),
    reachable=a.lt(0,a.invoke("PawnChoice",from,to)),
}

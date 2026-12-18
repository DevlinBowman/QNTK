-- Compile one piece's ordered movement uses against an unchanged board.
-- Choice, execution and the step fact share the same application ordinals.
local a = require("lua.author")
local D = require("lua.standard.definition")
local Symbols = require("lua.standard.symbols")
local Chess = require("chess")
local step = require("rules.steps")
local from,to = a.arg("source"),a.arg("target")
local x,y = a.get(from,"file"),a.get(from,"rank")
local ty = a.get(to,"rank")
local Pawn = require("rules.pawn")
local Geometry = require("rules.geometry")
local params = Geometry.Attacks.params
local square = D.invoker(Geometry.Square)
local transfer = D.invoker(require("rules.transfer").Transfer)

local vulnerable = Pawn.vulnerable(require("pieces.catalog").items(),Chess.EnPassantVulnerability)

local function context(piece)
    local forward = piece.relative and step.rankStep() or 1
    local attacks = D.invoker(Geometry.Attacks)(from,to)
    return {
        piece=piece,transfer=Chess.Transfer,kinds=Chess.roster.codes,grid=Chess.grid,
        square=square,relocate=transfer,threatened=D.invoker(Geometry.Threatened),inCheck=D.invoker(Geometry.InCheck),
        orient=function(n) return step.orient(n,piece.relative) end,
        forward=forward,nextRank=a.add(y,forward),source=from,
        file=x,rank=y,targetRank=ty,target=to,
        home=a.sub(a.mul(a.get(from,"side"),7),6),
        attacks=attacks,emptyTarget=step.empty(to),vulnerable=vulnerable,
    }
end

local fields = {allowed=true,steps=true,grant=true,victim=true,consumed=true}
local function perform(event,part)
    for key in pairs(part) do
        assert(fields[key],"unknown movement contribution "..tostring(key))
    end
    assert(part.grant~=false and part.victim~=false,"expected a square reference for grant or victim")
    assert(part.consumed~=false,"expected a consumed movement event")
    local hit = D.publish(event,{
        source=from,target=to,unit=a.get(from,"unit"),square=part.victim or to,
        grant=part.grant or a.ref(1),consumed=part.consumed or a.opening(),
    })
    local extra = part.steps
    if extra==nil then extra = {} end
    return D.steps(a.assign("step",hit),require("lua.sequence")(extra,"movement steps"),Pawn.reply(part.grant))
end

local function compose(piece,event,scope)
    local ctx = context(piece)
    local function assemble(part)
        assert(part.allowed~=nil,piece.name.." movement requires an eligibility test")
        return {allowed=part.allowed,steps=perform(event,part)}
    end
    return Chess.Move:compose(piece,"movement",ctx,scope,assemble)
end

local function selectSite(plan,i)
    local steps = {}
    if not plan.options then
        local function label(index)
            return Chess.Move:site("movement",index).." ("..plan.piece.movement[index].definition.name..")"
        end
        for j=1,i-1 do
            local why = plan.piece.name.." conflict between "..label(j).." and "..label(i)
            steps[#steps+1] = a.guard(a.negate(a.eq(a.var("matched"),j)),
                why..". Refine the conditions or set chooseMovement=true")
        end
    end
    steps[#steps+1] = a.assign("matched",i)
    if plan.options then steps[#steps+1] = a.assign("count",a.add(a.var("count"),1)) end
    return steps
end

-- An automatic mover must match exactly one site. For a chosen mover
-- zero asks whether any site fits, and is never an executable choice.
local function chooser(plan,parts)
    local choose = {a.let("matched",0)}
    if plan.options then choose[#choose+1] = a.let("count",0) end
    local choice = a.arg("option")
    for i,part in ipairs(parts) do
        local test = part.allowed
        if plan.options then
            test = a.and_then(a.either(a.eq(choice,0),a.eq(choice,i)),test)
        end
        choose[#choose+1] = a.when(test,selectSite(plan,i))
    end
    if plan.options then
        choose[#choose+1] = a.when(a.eq(choice,0),{a.assign("matched",a.var("count"))})
    end
    choose[#choose+1] = a.finish(a.var("matched"))
    return {kind="query",name=plan.query,params=plan.params,result="int",body=choose}
end

local function procedure(plan,parts)
    local apply = {a.let("choice",plan.resolve(a.arg("option"))),a.let("step",a.opening())}
    if plan.options then
        apply[#apply+1] = a.guard(plan.options:test(a.arg("option")),"unknown movement option")
    end
    for i,part in ipairs(parts) do
        apply[#apply+1] = a.when(a.eq(a.var("choice"),i),part.steps)
    end
    apply[#apply+1] = a.guard(a.lt(0,a.var("choice")),"unresolved "..plan.piece.name:lower().." movement")
    local action = D.procedure(plan.apply,plan.params,apply,"event",a.var("step"))
    action.declaration = plan.piece
    return action
end

return function(piece,scope)
    local plan = {piece=piece,query=piece.name.."Choice",apply="Apply"..piece.name,params=params}
    plan.event = Symbols.define("Fact",piece.name.."Step")
    local event = D.fact(plan.event,params.." unit:int grant:ref consumed:event square:ref")
    local parts = compose(piece,event,scope)
    assert(#parts>0,piece.name.." requires a movement use")
    if piece.chooseMovement then
        local ids = {}
        for i in ipairs(parts) do ids[i] = i end
        plan.options = require("lua.standard").Options(ids)
        plan.params = params.." option:int"
    end
    local query = chooser(plan,parts)
    local function bind(definition)
        local invoke = D.invoker(definition)
        return function(option)
            if plan.options then return invoke(from,to,option) end
            return invoke(from,to)
        end
    end
    plan.resolve = bind(query)
    local apply = procedure(plan,parts)
    plan.perform = bind(apply)
    plan.definitions = {query,apply,event}
    return plan
end

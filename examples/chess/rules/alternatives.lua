-- Compile one piece's ordered movement uses against an unchanged board.
-- Choice, execution and the step fact share the same application ordinals.
local a = require("lua.author")
local D = require("lua.standard.definition")
local Capture = require("rules.capture")
local Symbols = require("lua.standard.symbols")
local Chess = require("chess")
local step = require("rules.steps")
local from,to = a.arg("source"),a.arg("target")
local x,y = a.get(from,"file"),a.get(from,"rank")
local ty = a.get(to,"rank")
local board = a.ref(1)
local params = "source:ref target:ref"

local vulnerable = require("rules.pawn").vulnerable(require("pieces.catalog").items(),Chess.EnPassantVulnerability)

local function context(piece)
    local forward = piece.relative and step.rankStep() or 1
    local attacks = a.invoke("Attacks",from,to)
    local function capture(derive,condition)
        local test = derive("pattern",function(pattern)
            local patterns = piece.attacks
            assert(#patterns==1 and pattern==patterns[1],piece.name.." capture requires its attack pattern")
            return attacks
        end)
        return a.and_then(test,condition)
    end
    return {
        kinds=Chess.roster.codes,grid=Chess.grid,orient=function(n) return step.orient(n,piece.relative) end,
        forward=forward,nextRank=a.add(y,forward),source=from,
        file=x,rank=y,targetRank=ty,target=to,
        home=a.sub(a.mul(a.get(from,"side"),7),6),
        attacks=attacks,emptyTarget=step.empty(to),capture=capture,vulnerable=vulnerable,
    }
end

local fields = {allowed=true,steps=true,grant=true,victim=true}
local function perform(event,part)
    for key in pairs(part) do
        assert(fields[key],"unknown movement contribution "..tostring(key))
    end
    assert(part.grant~=false and part.victim~=false,"expected a square reference for grant or victim")
    local grant = part.grant or board
    local consumed = part.victim and a.get(board,"grant") or a.opening()
    local hit = a.publish(event,from,to,a.get(from,"unit"),grant,consumed)
    local steps = {a.assign("step",hit)}
    if part.steps~=nil then
        for _,action in ipairs(require("lua.sequence")(part.steps,"movement steps")) do
            steps[#steps+1] = action
        end
    end
    if part.victim then
        steps[#steps+1] = Capture.record(from,to,part.victim,a.var("step"))
        steps[#steps+1] = a.invoke("Vacate",part.victim)
    end
    steps[#steps+1] = a.set(board,"ep",grant)
    steps[#steps+1] = a.set(board,"grant",part.grant and a.var("step") or a.opening())
    return steps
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
    local event = Symbols.define("Fact",piece.name.."Step")
    local parts = compose(piece,event,scope)
    assert(#parts>0,piece.name.." requires a movement use")
    if piece.chooseMovement then
        local ids = {}
        for i in ipairs(parts) do ids[i] = i end
        plan.options = require("lua.standard").Options(ids)
        plan.params = params.." option:int"
    end
    function plan.resolve(option)
        if plan.options then return a.invoke(plan.query,from,to,option) end
        return a.invoke(plan.query,from,to)
    end
    plan.definitions = {
        chooser(plan,parts),procedure(plan,parts),D.fact(event,params.." unit:int grant:ref consumed:event"),
    }
    return plan
end

-- Compile one piece's ordered movement uses against an unchanged board.
-- Choice, execution and the step fact share the same application ordinals.
local Grid = require("rules.grid")
local Turn = require("rules.turn")
local Occupant = require("rules.occupant")
local Std = require("lua.standard")
local a = Std.Author
local Chess = require("chess")
local Board = require("rules.board")
local step = require("rules.steps")
local from,to = Grid.source,Grid.target
local x,y = a.get(from,Grid.x),a.get(from,Grid.y)
local ty = a.get(to,Grid.y)
local Pawn = require("rules.pawn")
local Threats = require("rules.threats")
local params = Threats.Attacks.params
local square = Std.Invoker(Board.Square)
local transfer = require("rules.transfer").relocate

local vulnerable = Pawn.vulnerable(Chess.Piece:items(),Chess.EnPassantVulnerability)

local function context(piece)
    local forward = piece.relative and step.rankStep() or 1
    local attacks = Threats.attacks(from,to)
    return {
        piece=piece,transfer=Chess.Transfer,kinds=Board,grid=Grid,
        square=square,relocate=transfer,threatened=Threats.threatened,inCheck=Threats.inCheck,
        orient=function(n) return step.orient(n,piece.relative) end,
        forward=forward,nextRank=a.add(y,forward),source=from,
        file=x,rank=y,targetRank=ty,target=to,
        home=a.sub(a.mul(a.get(Occupant.at(from),Occupant.side),Grid.height-1),Grid.height-2),
        attacks=attacks,emptyTarget=Occupant.empty(to),vulnerable=vulnerable,
    }
end

local fields = {allowed=true,steps=true,grant=true,victim=true,consumed=true}
local function perform(event,part)
    for key in pairs(part) do
        assert(fields[key],"unknown movement contribution "..tostring(key))
    end
    assert(part.grant~=false and part.victim~=false,"expected a square reference for grant or victim")
    assert(part.consumed~=false,"expected a consumed movement event")
    local hit = Std.Publish(event,{
        source=from,target=to,unit=a.get(Occupant.at(from),Occupant.unit),square=part.victim or to,
        grant=part.grant or Turn.state,consumed=part.consumed or a.opening(),
    })
    local extra = part.steps
    if extra==nil then extra = {} end
    return Std.Steps(a.assign("step",hit),extra,Pawn.reply(part.grant))
end

local function compose(piece,event,scope)
    local ctx = context(piece)
    local function assemble(part)
        assert(part.allowed~=nil,piece.name.." movement requires an eligibility test")
        return {allowed=part.allowed,steps=perform(event,part)}
    end
    return Chess.Move:compose(piece,"movement",ctx,scope,assemble)
end

local option = a.arg("option")
local matched = a.var("matched")
local count = a.var("count")

local function label(piece,index)
    local action = piece.movement[index].definition.name
    return Chess.Move:site("movement",index).." ("..action..")"
end

-- An automatic movement must have exactly one interpretation. Report the
-- two conflicting applications, even if both use the same action.
local function automatic(piece,parts)
    local tests = {a.let("matched",0)}
    for i,part in ipairs(parts) do
        local accept = {}
        for earlier=1,i-1 do
            local conflict = piece.name.." conflict between "..label(piece,earlier).." and "..label(piece,i)
            accept[earlier] = a.guard(a.negate(a.eq(matched,earlier)),
                conflict..". Refine the conditions or set chooseMovement=true")
        end
        accept[i] = a.assign("matched",i)
        tests[#tests+1] = a.when(part.allowed,accept)
    end
    return tests
end

-- With player choice, zero asks how many movements are available.
-- Execution always requires a specific, legal option.
local function selected(parts)
    local tests = {a.let("matched",0),a.let("count",0)}
    local surveying = a.eq(option,0)
    for i,part in ipairs(parts) do
        local requested = a.either(surveying,a.eq(option,i))
        tests[#tests+1] = a.when(a.and_then(requested,part.allowed),{
            a.assign("matched",i),
            a.assign("count",a.add(count,1)),
        })
    end
    tests[#tests+1] = a.when(surveying,{a.assign("matched",count)})
    return tests
end

local function chooser(plan,parts)
    local tests = plan.options and selected(parts) or automatic(plan.piece,parts)
    local result = Std.Query(plan.query,plan.params,"int",matched)
    return Std.Admit(result,tests)
end

local function procedure(plan,parts)
    local chosen = a.var("choice")
    local apply = {a.let("choice",plan.resolve(option)),a.let("step",a.opening())}
    if plan.options then
        apply[#apply+1] = a.guard(plan.options:test(option),"unknown movement option")
    end
    for i,part in ipairs(parts) do
        apply[#apply+1] = a.when(a.eq(chosen,i),part.steps)
    end
    apply[#apply+1] = a.guard(a.lt(0,chosen),"unresolved "..plan.piece.name:lower().." movement")
    local action = Std.Procedure(plan.apply,plan.params,apply,"event",a.var("step"))
    action.declaration = plan.piece
    return action
end

return function(piece,scope)
    local plan = {piece=piece,query=piece.name.."Choice",apply="Apply"..piece.name,params=params}
    plan.event = Std.Symbol("Fact",piece.name.."Step")
    local event = Std.Fact(plan.event,params.." unit:int grant:ref consumed:event square:ref")
    local parts = compose(piece,event,scope)
    assert(#parts>0,piece.name.." requires a movement use")
    if piece.chooseMovement then
        local ids = {}
        for i in ipairs(parts) do ids[i] = i end
        plan.options = Std.Options(ids)
        plan.params = params.." option:int"
    end
    local query = chooser(plan,parts)
    query.declaration = piece
    local function bind(definition)
        local invoke = Std.Invoker(definition)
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

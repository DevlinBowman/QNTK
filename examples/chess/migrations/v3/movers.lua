-- Restore the frozen chess-v3 rulebook solely for verified migration.
-- Build reachability and dispatch from the same ordered set of movement
-- declarations. A piece without a list keeps the game's default movement.
local a = require("lua.author")
local catalog = require("migrations.v3.catalog")
local compile = require("migrations.v3.alternatives")
local from,to = a.arg("source"),a.arg("target")
local plans,options = {},{}
local M = {definitions={}}
local authored

local function union(previous,test)
    return previous and a.either(previous,test) or test
end

local function register(code,piece)
    local plan = compile(piece,catalog.graph:scope(piece))
    plan.matches = a.eq(a.get(from,"kind"),code)
    authored = union(authored,plan.matches)
    if plan.options then
        M.manual = union(M.manual,plan.matches)
        options[code] = plan
    end
    plans[#plans+1] = plan
    for _,def in ipairs(plan.definitions) do M.definitions[#M.definitions+1] = def end
end

for code,piece in ipairs(catalog.items()) do
    if piece.chooseMovement then
        assert(piece.movement,piece.name.." needs movement choices")
        assert(not piece.promotion,piece.name.." needs separate movement and promotion choices")
    end
    if piece.movement then register(code,piece) end
end

function M.options(kind)
    if options[kind] then return options[kind].options:values() end
end

-- Publish only the choice that this proposal refers to. Identical names
-- still need distinguishable slots when a piece repeats an action.
function M.describe(kind,option,application)
    local plan = options[kind]
    if not plan then return end
    local uses = plan.piece.movement
    local action = uses[option].definition
    if application then
        assert(application.owner==plan.piece.id and application.definition==action.id
            and application.site==require("migrations.v3.chess").Move:site("movement",option),
            "recorded movement does not match the selected use")
    end
    for i,use in ipairs(uses) do
        if i~=option and use.definition.name==action.name then
            return action.name.." "..option
        end
    end
    return action.name
end

function M.reachable(fallback)
    local move = fallback
    for i=#plans,1,-1 do
        local plan = plans[i]
        move = a.either(a.and_then(plan.matches,a.lt(0,plan.resolve(0))),
            a.and_then(a.negate(plan.matches),move))
    end
    return move
end

function M.validChoice(input,otherwise)
    if not M.manual then return otherwise end
    local valid = a.and_then(a.negate(M.manual),otherwise)
    for _,plan in ipairs(plans) do
        if plan.options then
            local fits = a.and_then(plan.options:test(input),a.lt(0,plan.resolve(input)))
            valid = a.either(valid,a.and_then(plan.matches,fits))
        end
    end
    return valid
end

function M.apply(body,choice)
    for _,plan in ipairs(plans) do
        local step
        if plan.options then step = a.invoke(plan.apply,from,to,choice)
        else step = a.invoke(plan.apply,from,to) end
        body[#body+1] = a.when(plan.matches,{a.assign("step",step)})
    end
    local board = a.ref(1)
    local expire = {a.set(board,"ep",board),a.set(board,"grant",a.opening())}
    if authored then
        body[#body+1] = a.when(a.negate(authored),expire)
    else
        for _,action in ipairs(expire) do body[#body+1] = action end
    end
end

return M

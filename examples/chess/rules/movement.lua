-- Only an ability declared by the source piece can authorize a move.
-- The same use supplies destinations, execution and the player's choice.
local Std = require("lua.standard")
local a = Std.Author
local Chess = require("chess")
local Grid,Occupant = Chess.grid,Chess.Occupant
local Board = require("rules.board")
local Threats = require("rules.threats")
local Turn = require("rules.turn")
local compile = require("rules.alternatives")
local from,to = Grid.source,Grid.target
local source = Occupant.at(from)
local target = Occupant.at(to)
local kind = a.get(source,Occupant.kind)
local Movement = {}
local choices,steps,fragments = {},{},{}
local available = false

local function register(code,piece)
    local plan = compile(piece,Chess:scope(piece))
    fragments[#fragments+1] = plan
    local matches = a.eq(a.var("piece"),code)
    local permitted = a.and_then(matches,a.lt(0,plan.resolve(0)))
    available = a.either(available,permitted)
    if plan.options then
        choices[code] = plan
        Movement.manual = true
    end
    local choice = plan.options and a.arg("option") or nil
    steps[#steps+1] = a.when(matches,{
        a.assign("step",plan.perform(choice)),
        a.assign("square",a.event_arg(plan.event,a.var("step"),"square")),
    })
end

for code,piece in ipairs(Chess.Piece:items()) do
    assert(not piece.chooseMovement or piece.movement,piece.name.." needs movement choices")
    if piece.movement then register(code,piece) end
end

local friendly = a.eq(a.get(source,Occupant.side),a.get(target,Occupant.side))
local king = a.eq(a.get(target,Occupant.kind),Board.king)
local forbidden = a.and_then(Occupant.occupied(to),a.either(friendly,king))
local valid = a.both(Occupant.occupied(from),a.get(to,Grid.marker))
local query = Std.Query("Reachable",Threats.Attacks.params,"bool",a.var("reachable"))
local Reachable = Std.Admit(query,{
    a.let("reachable",false),
    a.when(valid,{
        a.let("piece",kind),
        a.assign("reachable",a.and_then(a.negate(forbidden),available)),
    }),
})
local reachable = Std.Invoker(Reachable)
local Destinations = Std.Query("Destinations","source:ref","list",
    a.filter(Grid.zone.cells(),"square",reachable(from,a.var("square"))))

function Movement.options(code)
    if choices[code] then return choices[code].options:values() end
end

function Movement.validChoice(input)
    local valid = false
    local manual = false
    for code in ipairs(Chess.Piece:items()) do
        local plan = choices[code]
        if plan then
            local matches = a.eq(kind,code)
            manual = a.either(manual,matches)
            local fits = a.and_then(plan.options:test(input),a.lt(0,plan.resolve(input)))
            valid = a.either(valid,a.and_then(matches,fits))
        end
    end
    return a.either(valid,a.both(a.negate(manual),a.eq(input,0)))
end

function Movement.describe(code,option,application)
    local plan = choices[code]
    if not plan then return end
    local uses = plan.piece.movement
    local action = uses[option].definition
    if application then
        assert(application.owner==plan.piece.id and application.definition==action.id
            and application.site==Chess.Move:site("movement",option),
            "recorded movement does not match the selected use")
    end
    for i,use in ipairs(uses) do
        if i~=option and use.definition==action then return action.name.." "..option end
    end
    return action.name
end

local unpackValues = table.unpack or rawget(_G,"unpack")
Movement.library = Std.Compose({definitions={Reachable,Destinations}},unpackValues(fragments))
Movement.Reachable,Movement.Destinations = Reachable,Destinations
Movement.requireReachable = a.guard(reachable(from,to),"unreachable square")
Movement.requireSafeKing = a.guard(a.negate(Threats.inCheck(Turn.side)),"king in check")
Movement.apply = steps
return Movement

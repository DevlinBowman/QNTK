-- Compare generated and complete routes, then check how a change to the
-- pawn declaration reaches the rules, input and recovery in an isolated match.
local q = require("qntk")
local S = require("lua.standard")
local D = require("lua.standard.definition")
local a = require("lua.author")
local define = S.Symbols.define
local defs = S.Definitions()
local board = defs:gridZone("Board",{cell="Square",member="Piece"})
local flag = defs:field("isPawn","bool",false)
local Pawn = defs:concept("Pawn",{extends=board.member,where=function(unit) return a.get(unit,flag) end})
local advance = S.Space.movement.move(board,"Advance",{requires={
    {"pawn",Pawn(a.arg("unit"))},
    {"forward",a.both(a.eq(a.arg("dx"),0),a.eq(a.arg("dy"),1))},
}})
local pawns = define("Selector","Pawns",{result=Pawn,query=define("Query","PawnsOnBoard")})
local spots = define("Selector","Destinations",{result=board.cell,query=define("Query","Steps"),anchor=Pawn})
local Move = define("Action","Move")

local function rules(reject)
    local graph = S.Symbols.catalog()
    defs:declare(graph)
    local unit = S.Targets.bind("unit",pawns)
    local to = S.Targets.bind("to",spots,{anchor=unit})
    local steps = {advance.to(unit,to)}
    if reject then steps[#steps+1] = a.guard(false,"late refusal") end
    local command = S.Targets.command(graph,Move,{targets={unit,to},defer=false,apply=steps})
    local size = {width=3,height=3}
    local entities = {{id=1},{id=2,isPawn=true,[board.field.name]=true,[board.x.name]=2,[board.y.name]=1}}
    S.Zone.populate(board,entities,size)
    return graph:compile(S.compose({entities=entities,definitions={
        D.query(pawns.query,"","list",a.lookup(flag,true)),
        D.query(spots.query,"unit:ref","list",advance.destinations(a.arg("unit"))),
    }},defs:library(),board:build(size),advance,command))
end

local function generated(session)
    return {disclosure="legal",candidates=function(view,actor)
        return S.Targets.offers(session,actor,{Move})(view)
    end}
end

-- The control supplies the fixture's single complete proposal. Omitting
-- a query shortcut makes the legal surface probe the whole command.
local function complete(session)
    local record = session:record("Targets",Move.id)
    local _,units = S.Targets.choices(session,1,record,{},{})
    local _,cells = S.Targets.choices(session,1,record,{},{unit=units[1]})
    assert(#units==1 and #cells==1)
    local proposal = {unit=units[1],to=cells[1]}
    local route,args = S.Targets.request(session,1,record,{},proposal)
    return {disclosure="legal",candidates={
        {command=route..".play",args=args,data=proposal,references={"unit","to"}},
    }}
end

local function observe(session)
    local event = session:events(board.moved)[1]
    if not event then return print("No movement recorded") end
    local move = S.Space.movement.inspect(session,board,event)
    print("Unit, origin, destination",move.unit,move.fromX,move.fromY,move.toX,move.toY)
end

local function inspectBranch(match)
    local ui = match:controls()
    local sources = assert(ui:choices(ui.routes[1]))
    local targets = assert(ui:choices(sources.routes[1]))
    print("Generated sources and destinations",#sources.routes,#targets.routes)
    local leaf = targets.routes[1]
    if not leaf then return end
    local before = match.session:save()
    local preview,reason = ui:preview(leaf)
    print("Scoped preview",preview and true or reason)
    assert(match.session:save()==before)
    local accepted,issue = ui:play(leaf)
    print("Scoped play",accepted or issue)
    observe(match.session)
    return leaf
end

local function inspectComplete(match)
    local ui = match:controls()
    print("Complete routes",#ui.routes)
    local row = ui.routes[1]
    if not row then return end
    local before = match.session:save()
    assert(ui:preview(row))
    assert(match.session:save()==before)
    assert(ui:play(row))
    observe(match.session)
    return row
end

local function compare(surface,inspect,reject)
    local game = {rules=rules,surface=surface,save={name="audit",format="audit-v1"}}
    local options = {backend=q.memoria.memory(),initial=reject}
    local match = assert(q.match(game,options))
    local old = inspect(match)
    match:close()
    local reopened = assert(q.match(game,options))
    print("After reopening")
    observe(reopened.session)
    if old then assert(not reopened:play(old)) end
    reopened:close()
end

-- Replace only the pawn declaration before loading the rulebook in this
-- isolated process. Leave a gap in the promotion codes and change the order.
local function variant()
    local Chess = require("chess")
    local pawn = Chess.Pawn
    local moves = pawn.movement
    table.remove(moves,2)
    Chess.Pawn = Chess.Piece "Pawn" {
        appearance=pawn.appearance,attacks=pawn.attacks,relative=pawn.relative,movement=moves,
        promotion=Chess.Promote {
            when=pawn.promotion.when,choices={Chess.Knight,Chess.Rook},
        },
    }
end

local function promotion(changed)
    package.path = package.path..";examples/chess/?.lua"
    local B = require("rules.board")
    if changed then variant() end
    local game = require("game")
    local options = {initial="7k/P7/1p6/8/8/8/8/4K3 w - - 0 1",backend=q.memoria.memory()}
    local match = assert(q.match(game,options))
    local keys = require("ui.keys")
    local input = require("ui.input").new(match:controls())
    local from,to = B.id("a7"),B.id("a8")
    input:activate(keys.square(from))
    input:activate(keys.square(to))
    local first = changed and B.knight or B.queen
    assert(input:home()==keys.promotion(first) and input:scope()[input:home()])
    assert(#input.move.order==(changed and 2 or 4))
    for _,kind in ipairs({B.queen,B.rook,B.bishop,B.knight}) do
        local expected = not changed or kind==B.knight or kind==B.rook
        local accepted = match.session:fork():submit(1,"Move",{source=from,target=to,promotion=kind})
        assert((accepted~=nil)==expected and (input.move.choices[kind]~=nil)==expected)
    end
    input:point(input:home())
    assert(input.preview.promotion==first)
    input:activate(input:home())
    match:close()
    local restored = assert(q.match(game,options))
    assert(restored.view.moves[1].promotion==first and restored.view.board[to]==first)
    restored:close()
    local opening = assert(q.match(game,{backend=q.memoria.memory()}))
    local move = q.bindRoute(require("rules.route")):selection(opening:controls())
    assert(move:activate(B.id("e2")) and move.targets[B.id("e3")])
    assert((move.targets[B.id("e4")]~=nil)==(not changed))
    opening:close()
    print("Pawn movement, promotion admission, order, focus, preview and resume passed")
end

if arg[1]=="chess" or arg[1]=="variant" then
    promotion(arg[1]=="variant")
else
    for _,reject in ipairs({false,true}) do
        print(reject and "Late refusal" or "Ordinary advance")
        compare(generated,inspectBranch,reject)
        compare(complete,inspectComplete,reject)
    end
end

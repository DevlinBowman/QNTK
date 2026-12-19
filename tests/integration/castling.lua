-- Give ordinary Travel the exact geometry of a castle. Only a selected
-- Castle may move another occupant. Run each variant in its own process.
local Q = require("qntk")
package.path = package.path..";examples/chess/?.lua"
local Chess = require("chess")
local B = require("rules.board")
local id = B.id
local mode = arg[2]
local a = require("lua.author")

local function variant(name,spec)
    if name~="King" then return end
    local pattern = Q.Offsets "TwoFiles" {{2,0},{-2,0}}
    local travel = Chess.Move.Travel {pattern=pattern}
    spec.movement[1] = travel
    if mode=="manual" then
        spec.chooseMovement = true
        spec.movement = {Chess.Move.Castle {},travel}
    elseif mode=="guard" or mode=="unsupported" then
        local custom = Chess.Move:define "CautiousTravel" {
            build=function(_,context)
                local field = mode=="guard" and "steps" or "stepz"
                return {allowed=context.grid:offset({2,0}),[field]={a.guard(false,"blocked by CautiousTravel")}}
            end,
        }
        spec.movement = {custom {}}
    end
end
Chess.Piece:variant(variant)
local both = "4k3/p7/8/8/8/8/8/4K2R w K - 0 1"

local function inspect(s,piece,corner,middle,action)
    local event = s:occurrence(s:events("KingStep")[1])
    assert(event.application.definition==action.symbol.id)
    assert(Chess.Occupant.read(s,corner,"unit")==(action==Chess.Move.Castle and 0 or corner))
    assert(Chess.Occupant.read(s,middle,"unit")== (action==Chess.Move.Castle and corner or 0))
    assert(Chess.Occupant.read(s,piece,"kind")==B.king)
end

local function play(fen,from,to,corner,middle,choice,action)
    local game = require("game")
    local options = {backend=Q.memoria.memory(),library=arg[1],initial=fen}
    local m = assert(Q.match(game,options))
    local ui = Q.bindRoute(require("rules.route")):selection(m:controls())
    assert(ui:activate(id(from)) and ui.targets[id(to)] and ui:activate(id(to)))
    if choice then
        assert(#ui.order==2 and ui:activate(choice))
    end
    inspect(m.session,id(to),id(corner),id(middle),action)
    assert(m:undo() and Chess.Occupant.read(m.session,id(corner),"unit")==id(corner))
    assert(Chess.Occupant.read(m.session,id(middle),"unit")==0)
    local again = Q.bindRoute(require("rules.route")):selection(m:controls())
    assert(again:activate(id(from)) and again:activate(id(to)))
    if choice then assert(again:activate(choice)) end
    m:close()
    m = assert(Q.match(game,options))
    inspect(m.session:replay(),id(to),id(corner),id(middle),action)
    m:close()
end

local function refuses(fen,...)
    local ok,why = pcall(function()
        return assert(Q.match(require("game"),{backend=Q.memoria.memory(),library=arg[1],initial=fen}))
    end)
    assert(not ok,"expected a declaration conflict")
    for _,text in ipairs({...}) do assert(tostring(why):find(text,1,true),tostring(why)) end
end

-- The conflict is only visible after Black hands off. Keep the trusted
-- diagnostic and retire the failed publication without saving the move.
local function lateConflict()
    local game,detail = require("game")
    game.diagnostic = function(operation,problem)
        if operation=="read" then detail=tostring(problem) end
    end
    local options = {library=arg[1],backend=Q.memoria.memory(),initial="4k3/p7/8/8/8/8/8/4K2R b K - 0 1"}
    local match = assert(Q.match(game,options))
    local prior = match.session:save()
    local attempted
    for _,row in ipairs(match.routes) do
        if row.data.from==id("a7") and row.data.to==id("a6") then attempted=row end
    end
    local ok,why = match:controls():play(assert(attempted))
    assert(not ok and detail:find("King conflict",1,true))
    assert(not tostring(why):find("King conflict",1,true))
    assert(match.seat==2 and match.session:save()==prior and not match:play(attempted))
    match:close()
    local reopened = assert(Q.match(game,options))
    assert(reopened.session:save()==prior)
    reopened:close()
    game.diagnostic = nil
end

if mode=="manual" then
    play(both,"e1","g1","h1","f1",1,Chess.Move.Castle)
    play(both,"e1","g1","h1","f1",2,Chess.Move.Travel)
elseif mode=="guard" then
    local s = Q.strata.open(arg[1],require("game").rules(both))
    local before = s:save()
    local ok,why = s:submit(1,"Move",{id("e1"),id("g1"),0})
    assert(not ok and why=="blocked by CautiousTravel",tostring(why))
    assert(before==s:save() and #s:events("KingStep")==0)
elseif mode=="unsupported" then
    local valid,issues = Q.strata.check(arg[1],function() return require("game").rules(both) end)
    assert(not valid and #issues==1)
    local app = assert(issues[1].application,issues[1].message)
    assert(app.owner=="Concept.King" and app.site=="movement.1" and app.role=="movement")
    assert(app.definition=="Action.CautiousTravel" and issues[1].phase=="assemble")
    assert(issues[1].message:find("King.movement.1",1,true) and issues[1].cause:find("stepz",1,true))
else
    play("4k3/p7/8/8/8/8/8/4K2B w - - 0 1","e1","g1","h1","f1",nil,Chess.Move.Travel)
    play("b3k3/8/8/8/8/8/P7/4K3 b - - 0 1","e8","c8","a8","d8",nil,Chess.Move.Travel)
    refuses(both,"King","movement.1 (Travel)","movement.2 (Castle)","chooseMovement")
    lateConflict()
end
print("Castling ownership passed",mode or "automatic")

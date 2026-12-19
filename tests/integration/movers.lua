-- In an isolated rulebook a rook can slide or leap to the same square.
-- Only the declared leap grants the opposing pawn a one-turn reply.
local Q = require("qntk")
local S = require("lua.standard.symbols")
package.path = package.path..";examples/chess/?.lua"
local Chess = require("chess")
local B = require("rules.board")
Chess.Piece:variant(function(name,spec)
    if name~="Rook" then return end
    spec.relative = true
    spec.chooseMovement = true
    spec.movement = {
        Chess.Move.Travel {pattern=Chess.grid.orthogonal},
        Chess.Move.Advance {
            offset={0,2},jump=true,requires=Chess.OnStartingRank,grants=Chess.EnPassantVulnerability,
        },
        Chess.Move.Attack {pattern=Chess.grid.orthogonal},
    }
end)
local game = require("game")
game.save = {name="stride",format="stride-v1"}
local Move = Q.bindRoute(require("rules.route"))
local id = B.id

local function rejected(match,from,to,choice)
    local s = match.session
    local before = s:save()
    assert(not s:submit(match.seat,"Move",{from,to,choice,0}))
    assert(s:save()==before)
end

local function inspect(s,index,piece,use)
    local move = s:occurrence(s:events("Moved")[index])
    local step = s:occurrence(move.inputs.step)
    local app = step.application
    assert(app.owner==piece.id and app.site=="movement."..use)
    assert(app.definition==piece.movement[use].definition.id)
    assert(S.describe(s,app.owner).applications[app.site].definition==app.definition)
    assert(step.inputs.unit==move.inputs.unit and move.inputs.promotion==0)
    return step
end

local function choose(match,from,to,option)
    local selection = Move:selection(match:controls())
    local before = match.session:save()
    assert(selection:activate(from) and selection:activate(to))
    assert(#selection.order==2 and selection.order[1]==1 and selection.order[2]==2)
    assert(selection:point(option).row.data.option==option and match.session:save()==before)
    local ok,why,receipt = selection:activate(option)
    assert(ok and not why and #receipt.evidence.moves==1)
    local actual = receipt.evidence.moves[1]
    assert(actual.movement==Chess.Rook.movement[option].definition.name)
    assert(actual.option==option and actual.promotion==0 and actual.unit==from)
    assert(actual.site=="movement."..option and actual.site==match.view.moves[1].site)
    assert(match.view.quiet==10 and Chess.Occupant.read(match.session,to,"kind")==B.rook)
    return inspect(match.session,1,Chess.Rook,option)
end

local function captured(s,from,to,reply,destination)
    local leap = inspect(s,1,Chess.Rook,2)
    local capture = inspect(s,2,Chess.Pawn,4)
    assert(leap.inputs.unit==from and capture.inputs.unit==reply)
    assert(capture.inputs.consumed==leap.event and leap.inputs.grant==destination)
    assert(Chess.Occupant.read(s,to,"unit")==0 and Chess.Occupant.read(s,destination,"unit")==reply)
    assert(s:get(1,"grant")==0 and s:get(1,"ep")==1)
end

local function overlap(position,from,to,reply,destination)
    local options = {backend=Q.memoria.memory(),library=arg[1],initial=position}
    local match = assert(Q.match(game,options))
    rejected(match,from,to,0)
    rejected(match,from,to,3)
    local slide = choose(match,from,to,1)
    assert(slide.inputs.grant==1 and match.session:get(1,"grant")==0)
    rejected(match,reply,destination,0)
    assert(match:undo())
    local leap = choose(match,from,to,2)
    assert(leap.inputs.grant==destination and match.session:get(1,"grant")==leap.event)
    match:close()
    match = assert(Q.match(game,options))
    assert(match.view.moves[1].option==2 and match.view.moves[1].promotion==0)
    local selection = Move:selection(match:controls())
    assert(selection:activate(reply) and selection:activate(destination))
    captured(match.session,from,to,reply,destination)
    captured(match.session:replay(),from,to,reply,destination)
    assert(match:undo() and match.session:get(1,"grant")==leap.event)
    for _,row in ipairs(match.routes) do
        if math.abs(match.view.board[row.data.from])==B.king then
            assert(match:play(row) and match.session:get(1,"grant")==0)
            match:close()
            return
        end
    end
    error("expected a quiet reply")
end

local function restricted(position,from,to,expected)
    local match = assert(Q.match(game,{library=arg[1],backend=Q.memoria.memory(),initial=position}))
    local selection = Move:selection(match:controls())
    assert(selection:activate(from))
    local target = selection.targets[to]
    if expected then
        assert(target.count==1 and target.direct.data.option==expected)
        rejected(match,from,to,3-expected)
        assert(selection:activate(to))
        inspect(match.session,1,Chess.Rook,expected)
    else
        assert(not target)
        rejected(match,from,to,1)
        rejected(match,from,to,2)
        assert(#match.session:events("RookStep")==0)
    end
    match:close()
end

local function previewChoices()
    local Input,Keys = require("ui.input"),require("ui.keys")
    local inspect = require("ui.inspect")
    local function preview(fen,from,to,options)
        local m = assert(Q.match(game,{library=arg[1],backend=Q.memoria.memory(),initial=fen}))
        local ui = Input.new(m:controls())
        local before = m.session:save()
        ui:activate(Keys.square(id(from)))
        if options then
            ui:activate(Keys.square(id(to)))
            for i,code in ipairs(ui.move.order) do
                ui:point(Keys.promotion(code))
                local _,label = inspect(ui)
                assert(ui.preview.movement==options[i] and label==options[i])
                assert(ui.preview.promotion==0)
            end
        else
            ui:point(Keys.square(id(to)))
            assert(ui.preview.promotion==0 and not ui.preview.movement and inspect(ui))
        end
        assert(m.session:save()==before)
        m:close()
    end
    preview(nil,"e2","e4")
    preview("7k/8/8/8/2p5/8/3R4/7K w - - 9 1","d2","d4",{"Travel","Advance"})
end

local function promotion()
    local options = {library=arg[1],backend=Q.memoria.memory(),initial="7k/P7/8/8/8/8/8/7K w - - 0 1"}
    local match = assert(Q.match(game,options))
    local selection = Move:selection(match:controls())
    assert(selection:activate(id("a7")) and selection:activate(id("a8")))
    assert(selection:activate(B.rook))
    local move = match.view.moves[1]
    assert(move.option==0 and move.promotion==B.rook and move.site=="movement.1")
    match:close()
end

overlap("7k/8/8/8/2p5/8/3R4/7K w - - 9 1",id("d2"),id("d4"),id("c4"),id("d3"))
overlap("7k/3r4/8/2P5/8/8/8/7K b - - 9 1",id("d7"),id("d5"),id("c5"),id("d6"))
-- Away from home only the slide fits. A blocker stops only the slide.
restricted("7k/8/8/8/8/3R4/8/7K w - - 0 1",id("d3"),id("d5"),1)
restricted("7k/8/8/8/8/3P4/3R4/7K w - - 0 1",id("d2"),id("d4"),2)
-- Moving the pinned rook exposes its king after either step has run.
restricted("7k/8/8/8/8/8/r2R3K/8 w - - 0 1",id("d2"),id("d4"))
promotion()
previewChoices()
print("Two movement owners kept overlapping choices, grants and recovery separate")

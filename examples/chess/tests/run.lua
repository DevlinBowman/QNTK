-- Exercise a real Strata session and both Porta players through the same
-- match API as the desktop game. Pass an empty test directory to try disk.
local qntk = require("qntk")
local chess = require("game")
local B = require("rules.board")
local Memoria = qntk.memoria

local function open(fen,backend,location)
    if not location and not backend then backend = Memoria.memory() end
    return assert(qntk.match(chess,{
        backend=backend,location=location,initial=fen,library=arg[1],
    }))
end

local function find(match,move,promotion)
    for _,route in ipairs(match.routes) do
        local m = route.data
        if B.name(m.from)..B.name(m.to)==move and m.promotion==(promotion or 0) then
            return route
        end
    end
end

local function play(match,move,promotion)
    assert(match:play(assert(find(match,move,promotion),move)))
end

local function opening()
    local game = open()
    assert(#game.routes==20)
    assert(#game.host:client(2):decision().state.routes==0)
    local total = 0
    for i=1,#game.routes do
        assert(game:play(game.routes[i]))
        total = total+#game.routes
        assert(game:undo())
    end
    assert(total==400,total)
    game:close()
    local position = open("r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1")
    assert(#position.routes==48,#position.routes)
    position:close()
end

local function special()
    local game = open("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1")
    assert(find(game,"e1c1") and find(game,"e1g1"))
    play(game,"e1g1")
    assert(game.view.board[B.id("f1")]==B.rook)
    play(game,"e8c8")
    assert(game.view.board[B.id("d8")]==-B.rook)
    game:close()
    game = open("k4r2/8/8/8/8/8/8/4K2R w K - 0 1")
    assert(not find(game,"e1g1"))
    game:close()
    game = open()
    for _,move in ipairs({"e2e4","a7a6","e4e5","d7d5","e5d6"}) do play(game,move) end
    assert(game.view.board[B.id("d5")]==0 and game.view.board[B.id("d6")]==B.pawn)
    game:close()
    game = open("k7/8/8/4KPpr/8/8/8/8 w - g6 0 1")
    assert(not find(game,"f5g6"))
    local before = game.session:save()
    assert(not game.session:submit(1,"Move",{B.id("f5"),B.id("g6"),0}))
    assert(game.session:save()==before)
    game:close()
end

local function endings()
    local game = open()
    for _,move in ipairs({"f2f3","e7e5","g2g4","d8h4"}) do play(game,move) end
    assert(game.result=="Checkmate" and game.view.check and #game.routes==0)
    assert(game.session:save()==game.session:replay():save())
    game:close()
    game = open("7k/5Q2/6K1/8/8/8/8/8 b - - 0 1")
    assert(game.result=="Stalemate")
    game:close()
    game = open("7k/8/8/8/8/8/8/4KB2 w - - 0 1")
    assert(game.result=="Draw by material")
    game:close()
    game = open("7k/8/8/8/8/8/8/R3K3 w - - 99 1")
    play(game,"a1a2")
    assert(game.result=="50-move draw")
    game:close()
end

local function resume(location)
    local backend
    if not location then backend = Memoria.memory() end
    local game = open(nil,backend,location)
    local stale = open(nil,backend,location)
    play(game,"e2e4")
    local expected = game.session:save()
    game:close()
    assert(not stale:play(find(stale,"a2a4")))
    assert(stale.view.turn==1 and #stale.view.moves==0)
    stale:close()
    game = open(nil,backend,location)
    assert(game.session:save()==expected and game.view.turn==2)
    play(game,"e7e5")
    assert(game:undo())
    assert(game.session:save()==expected)
    game:close()
end

opening()
special()
endings()
resume(arg[2])
require("tests.capture")(open,play)
require("tests.ownership")(qntk,open,play)
require("tests.migration")(qntk,chess,arg[1] or os.getenv("QNTK_STRATA"))
require("tests.guide")(open,play)
require("tests.screen")(open)
require("tests.application")(qntk,chess)
require("tests.devices")(qntk,open)
require("tests.identity")(qntk,open)
print("Chess passed: opening, special moves, endings, replay, save conflicts, resume, threats, previews and Forma input")

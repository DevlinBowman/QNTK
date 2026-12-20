-- Exercise the public game and check that its legal moves, native trace and
-- retained board all describe the same actions.
local open = require("game")
local C = require("chess")
local S = require("strata").Std
local project = require("position")
local Squares = require("squares")
local lib = assert(arg[1] or os.getenv("QNTK_STRATA"))

local function puzzle(white,black,options)
    options = options or {}
    options.armies = {white,black}
    return open(lib,options)
end

local function play(game,moves)
    for move in moves:gmatch("%S+") do assert(game:Move(move:sub(1,2),move:sub(3))) end
    return game
end

local function cell(s,name)
    return Squares.cell(s, C.Setup.first, name)
end

local function opening()
    local game = open(lib)
    local s = game:inspect()
    local concepts = [[Board Square Player Piece Pawn Knight Bishop Rook Queen King Position
        Move Attack Capture DoubleAdvance EnPassant Promotion Castle Resign ClaimDraw
        Setup Turn Occupancy Obstruction Threat Check Legality Checkmate Stalemate DeadPosition Repetition MoveLimit]]
    for name in concepts:gmatch("%S+") do
        local symbol = name=="Piece" and C.Piece.symbol or C[name]
        assert(S.DescribeSymbol(s,symbol.id),name)
    end
    local empty,target = cell(s,"e3"),cell(s,"e4")
    for _,query in ipairs({C.Travel,C.Range,C.CanDouble,C.CanPass,C.Reach}) do
        assert(s:query(1,query,{empty,target})==0)
    end
    assert(not s:submit(2,C.Move,{cell(s,"e2"),target,0}))
    assert(not game:Move("e2","e5") and not game:Move("c1","h6"))
    local moves,total = game:position().moves,0
    assert(#moves==20)
    for _,move in ipairs(moves) do
        local branch = s:fork()
        assert(branch:submit(1,move.command,move.args))
        require("tests.indexes")(branch)
        total = total + #project(branch).moves
    end
    assert(total==400,total)
end

local function captures()
    local g = open(lib)
    local s = g:inspect()
    local source = cell(s,"e2")
    for _,name in ipairs({"d3","e3"}) do
        local square = cell(s,name)
        assert(s:query(1,C.Travel,{source,square})==(name=="e3" and 1 or 0))
        assert(s:query(1,C.Range,{source,square})==(name=="d3" and 1 or 0))
    end
    play(g,"e2e4 d7d5 e4d5")
    s = g:inspect()
    assert(#s:events(C.Attack)==1 and #s:events(C.Capture)==1)
    assert(#s:events(C.Board.moved)==3 and #s:events(C.Played)==3)
    local key = g:position().key
    assert(project(s:replay()).key==key and project(s:restore(s:save())).key==key)
    local ep = play(open(lib),"e2e4 a7a6 e4e5 d7d5")
    require("tests.indexes")(ep:inspect())
    assert(ep:position().reply=="d6")
    play(ep,"e5d6")
    local p = ep:position()
    assert(not p.board.d5 and p.board.d6.piece==C.Pawn and p.quiet==0)
    assert(#ep:inspect():events(C.EnPassant)==1)
    local pin = puzzle({e1=C.King,e5=C.Pawn},{a8=C.King,e8=C.Rook,d7=C.Pawn},{turn=2})
    play(pin,"d7d5")
    assert(not pin:position().reply and not pin:Move("e5","d6"))
    local late = play(open(lib),"e2e4 a7a6 e4e5 d7d5 g1f3 a6a5")
    assert(not late:Move("e5","d6"))
end

local K,R,N = C.King,C.Rook,C.Knight
local function special()
    local g = puzzle({e1=K,h1=R},{e8=K})
    play(g,"e1g1")
    assert(g:position().board.f1.piece==R and #g:inspect():events(C.Board.moved)==2)
    assert(not puzzle({e1=K,h1=R},{e8=K,f8=R}):Move("e1","g1"))
    assert(not puzzle({e1=K,h1=R},{e8=K},{moved={h1=true}}):Move("e1","g1"))
    local pinned = puzzle({e1=K,e2=R},{a8=K,e8=R,d2=N}):inspect()
    local before = pinned:save()
    assert(not pinned:submit(1,C.Move,{cell(pinned,"e2"),cell(pinned,"d2"),0}))
    assert(before==pinned:save() and #pinned:events(C.Capture)==0)
    local pawn = puzzle({e1=K,a7=C.Pawn},{h8=K})
    assert(not pawn:Move("a7","a8") and not pawn:Move("a7","a8",K))
    assert(pawn:Move("a7","a8",N))
    assert(pawn:position().board.a8.piece==N and pawn.result=="DeadPosition")
end

-- Kiwipete exercises sliding attacks, both castling flanks and a crowded board.
local function crowded()
    local B,P = C.Bishop,C.Pawn
    local g = puzzle({
        a1=R,e1=K,h1=R,a2=P,b2=P,c2=P,d2=B,e2=B,f2=P,g2=P,h2=P,c3=N,f3=C.Queen,e4=P,d5=P,e5=N,
    },{
        a8=R,e8=K,h8=R,a7=P,c7=P,d7=P,e7=C.Queen,f7=P,g7=B,a6=B,b6=N,e6=P,f6=N,g6=P,c5=P,b4=P,h3=P,
    })
    require("tests.indexes")(g:inspect())
    assert(#g:position().moves==48)
    play(g,"e1c1")
    assert(g:position().board.d1.piece==R)
end

local function endings()
    local mate = play(open(lib),"f2f3 e7e5 g2g4 d8h4")
    assert(mate.result=="Checkmate" and mate.winner==2 and not mate:Move("a2","a3"))
    assert(puzzle({g6=K,f7=C.Queen},{h8=K},{turn=2}).result=="Stalemate")
    assert(puzzle({e1=K},{e8=K}).result=="DeadPosition")
    assert(puzzle({e1=K,c1=C.Bishop},{e8=K,f8=C.Bishop}).result=="DeadPosition")
    assert(not puzzle({e1=K,c1=C.Bishop},{e8=K,c8=C.Bishop}).result)
    local g = puzzle({e1=K,a1=R},{e8=K},{quiet=99})
    assert(not g:ClaimDraw() and g:ClaimDraw("a1","a2"))
    assert(g.result=="ClaimDraw" and g:position().board.a1)
    local limit = puzzle({e1=K,a1=R},{e8=K},{quiet=149})
    assert(play(limit,"a1a2").result=="MoveLimit")
    local cycle = "b1c3 g8f6 c3b1 f6g8 "
    local three = play(puzzle({a1=K,b1=N},{h8=K,g8=N}),cycle:rep(2))
    assert(three:position().visits==3 and three:ClaimDraw())
    local five = play(puzzle({a1=K,b1=N},{h8=K,g8=N}),cycle:rep(4))
    assert(five.result=="Repetition")
    local resign = open(lib)
    assert(resign:Resign() and resign.winner==2 and not resign:Move("a2","a3"))
    assert(#resign:inspect():events(C.Resign)==1 and #resign:position().moves==0)
end

opening()
captures()
special()
crowded()
endings()
require("tests.consequences")(lib)
require("tests.authority")(lib)
require("tests.desktop")(lib)
print("Chess2 passed: Forma screen, consequence identity, 20/400 opening moves, captures, specials, rollback and endings")

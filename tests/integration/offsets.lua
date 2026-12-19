-- Share a deliberately asymmetric offset between two pieces to catch
-- accidental rotation, mirroring or substitution of the standard attacks.
local Q = require("qntk")
local S = require("lua.standard")
package.path = package.path..";examples/chess/?.lua"
local Chess = require("chess")
local B = require("rules.board")

local function contracts()
    local action = Chess.Move.Advance
    local fields = action:describe().inputs
    assert(fields.offset.kind=="offset" and not fields.offset.optional)
    assert(fields.jump.role=="setup" and fields.jump.optional)
    local double = Chess.Pawn.movement[2]
    assert(double.definition==action.symbol and double.jump==false)
    assert(double.requires==Chess.OnStartingRank and double.grants==Chess.EnPassantVulnerability)
    assert(not pcall(action,{offset={0,2},jump=1}))
    assert(not pcall(action,{}))
    assert(not pcall(action,{offset={0,2},through="Empty"}))
    assert(fields.requires.choices[1]==Chess.OnStartingRank)
    fields.requires.choices[1] = false
    assert(action:describe().inputs.requires.choices[1]==Chess.OnStartingRank)
    assert(Chess.Piece:describe().inputs.relative.default==false)
    assert(Q.Parameter.describe(function() end).kind=="custom")
end

local function declarations()
    local pairs = {{-2,1},Q.Offset(0,-1)}
    local pattern = Q.Offsets "Test" (pairs)
    pairs[1][1] = 9
    local points = pattern.offsets
    assert(points[1][1]==-2 and points[2][2]==-1)
    local entities = {}
    local catalog = S.Space.patterns("Reach",entities)
    catalog:add(1,points)
    assert(#entities==2)
    assert(not pcall(Q.Offsets "Repeated",{{1,0},{1,0}}))
    assert(not pcall(Q.Offsets "Sparse",{[2]={1,0}}))
    assert(not pcall(Q.Offsets "Partial",{{0}}))
    assert(not pcall(Q.Offset,1.5,0))
    assert(not pcall(Chess.Move.Advance,{offset={1,2,3}}))
    assert(not pcall(Chess.grid.offset,Chess.grid,{0,0}))
    assert(not pcall(Chess.grid.offset,Chess.grid,{8,0}))
    assert(not pcall(Chess.grid.offset,Chess.grid,{0,-8}))
end

local function pieces()
    local offset = Q.Offsets "Single" {{1,1}}
    local Move = Chess.Move
    Chess.King = Chess.Piece "King" {appearance=Chess.sprites.king,movement={Move.Attack {pattern=offset}}}
    Chess.Pawn = Chess.Piece "Pawn" {
        appearance=Chess.sprites.pawn,relative=true,
        movement={
            Move.Advance {offset={0,1}},
            Move.Advance {offset={2,2}},
            Move.Advance {offset={-1,3}},
            Move.Attack {pattern=offset},
        },
    }
end

local function check(turn,source,destination,advance)
    local match = assert(Q.match(require("game"),{
        initial="8/8/4k3/3p4/2P1p3/3P4/4K3/8 "..turn.." - - 0 1",
        backend=Q.memoria.memory(),library=arg[1],
    }))
    local function attacks(from,to)
        return match.session:query(match.seat,"Attacks",{B.id(from),B.id(to)})==1
    end
    assert(attacks("d3","e4") and not attacks("d3","c4"))
    assert(attacks("d5","c4") and not attacks("d5","e4"))
    assert(attacks("e2","f3") and not attacks("e2","d1"))
    assert(attacks("e6","f7") and not attacks("e6","d5"))
    local move = Q.bindRoute(require("rules.route")):selection(match:controls())
    assert(move:activate(B.id(source)) and move.targets[B.id(advance)])
    assert(move:point(B.id(destination)) and move:activate(B.id(destination)))
    assert(match.view.moves[1].to==B.id(destination))
    match:close()
end

local function displacement()
    local game = require("game")
    local opening = Q.strata.open(arg[1],game.rules())
    local rook = B.id("a1")
    assert(opening:query(1,"Attacks",{rook,rook})==0)
    local function reachable(fen,from,to,expected)
        local s = Q.strata.open(arg[1],game.rules(fen))
        local side = s:get(1,"turn")
        local input = {B.id(from),B.id(to)}
        assert((s:query(side,"Reachable",input)==1)==expected)
        assert((s:submit(side,"Move",{input[1],input[2],0})~=nil)==expected)
    end
    reachable("7k/8/8/8/8/8/3P4/K7 w - - 0 1","d2","f4",true)
    reachable("7k/8/8/8/8/4P3/3P4/K7 w - - 0 1","d2","f4",false)
    reachable("7k/3p4/8/8/8/8/8/K7 b - - 0 1","d7","b5",true)
    reachable("7k/3p4/8/8/8/8/8/K7 b - - 0 1","d7","e4",true)
end

contracts()
declarations()
pieces()
displacement()
check("w","d3","e4","d4")
check("b","d5","c4","d4")
print("Offset validation, shared patterns, board and side-relative moves passed")

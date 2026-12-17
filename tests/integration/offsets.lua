-- Share a deliberately asymmetric offset between two pieces to catch
-- accidental rotation, mirroring or substitution of the standard attacks.
local Q = require("qntk")
local S = require("lua.standard")
package.path = package.path..";examples/chess/?.lua"
local Chess = require("chess")
local B = require("rules.board")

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
end

local function pieces()
    local offset = Q.Offsets "Single" {{1,1}}
    local Move = Chess.Move
    Chess.King = Chess.Piece "King" {appearance=Chess.sprites.king,attacks=offset}
    Chess.Pawn = Chess.Piece "Pawn" {
        appearance=Chess.sprites.pawn,relative=true,attacks=offset,
        movement={
            Move.Advance {direction=Chess.forward,distance=1},
            Move.Capture {pattern=offset},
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
    local move = require("rules.route"):selection(match:controls())
    assert(move:activate(B.id(source)) and move.targets[B.id(advance)])
    assert(move:point(B.id(destination)) and move:activate(B.id(destination)))
    assert(match.view.moves[1].to==B.id(destination))
    match:close()
end

declarations()
pieces()
check("w","d3","e4","d4")
check("b","d5","c4","d4")
print("Offset validation, shared patterns, board and side-relative moves passed")

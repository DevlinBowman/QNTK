-- A capture with the same rank displacement as a double advance must
-- never acquire that advance's grant, even after a durable round trip.
local Q = require("qntk")
package.path = package.path..";examples/chess/?.lua"
local Chess = require("chess")
local B = require("rules.board")
local leaps = Q.Offsets "Leap" {{1,2},{-1,2}}
-- Explicitly designating a displaced square does not exercise a grant.
-- This knight can take the last pawn to advance without using en passant.
local jump = Chess.Move:define "Jump" {
    build=function(_,ctx) return {allowed=ctx.attacks,victim=ctx.target} end,
}
require("pieces.standard")(Chess,function(name,spec)
    if name=="Knight" then spec.movement = {jump {}} end
    if name=="Pawn" then
        spec.attacks = leaps
        spec.movement[3] = Chess.Move.Capture {pattern=leaps}
        spec.movement[4] = Chess.Move.EnPassant {pattern=leaps}
    end
end)
local game = require("game")

local function probe(position,from,to,reply,destination,rook)
    local options = {backend=Q.memoria.memory(),library=arg[1],initial=position}
    local match = assert(Q.match(game,options))
    local chosen
    for _,row in ipairs(match.routes) do
        if row.data.from==B.id(from) and row.data.to==B.id(to) then chosen = row end
    end
    assert(match:play(assert(chosen)))
    match:close()
    match = assert(Q.match(game,options))
    local s = match.session
    local step = s:occurrence(s:events("PawnStep")[1])
    assert(step.application.definition==Chess.Move.Capture.symbol.id)
    assert(s:get(1,"ep")==1 and s:get(1,"grant")==0)
    local before = s:save()
    assert(not s:submit(match.seat,"Move",{B.id(reply),B.id(destination),0}))
    assert(s:save()==before and s:get(B.id(rook),"kind")==B.rook)
    match:close()
end

probe("7k/8/8/3pR3/5n2/8/4P3/4K3 w - - 0 1","e2","f4","d5","e3","e5")
probe("4k3/4p3/8/5N2/3Pr3/8/8/7K b - - 0 1","e7","f5","d4","e6","e4")
local function ordinaryCapture()
    local s = Q.strata.open(arg[1],game.rules("7k/8/8/2n5/8/8/4P3/4K3 w - - 0 1"))
    assert(s:submit(1,"Move",{B.id("e2"),B.id("e4"),0}))
    assert(s:get(1,"grant")~=0)
    assert(s:submit(2,"Move",{B.id("c5"),B.id("e4"),0}))
    for _,session in ipairs({s,s:restore(s:save()),s:replay()}) do
        local capture = session:latest(Chess.Capture.publish.name).inputs
        local step = session:occurrence(capture.step)
        assert(capture.victim==B.id("e2") and step.application.definition==jump.symbol.id)
        assert(step.inputs.consumed==0 and session:get(1,"grant")==0)
    end
end
ordinaryCapture()
print("Both sides kept overlapping displacement and grant ownership separate")

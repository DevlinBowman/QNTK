-- Exercise the same QNTK match and Forma screen the desktop launcher mounts.
local qntk = require("qntk")
local desktop = require("desktop")
local B = require("ui.coordinates")
local C = require("chess")

local function move(match,from,to)
    for _,row in ipairs(match.routes) do
        if row.data.from==B.id(from) and row.data.to==B.id(to) then
            local preview = assert(match:preview(row))
            assert(match:play(row))
            require("tests.indexes")(match.session,match.view)
            assert(preview.movement==match.view.moves[#match.view.moves].movement)
            local target = row.data.to
            assert(table.concat(preview.attacks[target] or {},",")==table.concat(match.view.attacks[target] or {},","))
            return
        end
    end
    error("missing route "..from..to)
end

local function resume(open)
    local backend = qntk.memoria.memory()
    local match = open(nil,backend)
    move(match,"e2","e4")
    move(match,"d7","d5")
    move(match,"e4","d5")
    move(match,"g8","f6")
    match:close()
    match = open(nil,backend)
    assert(match.view.turn==1 and #match.view.moves==4)
    assert(match.view.board[B.id("d5")]==B.pawn and match.view.board[B.id("f6")]==-B.knight)
    assert(#match.session:events(C.Capture)==1)
    assert(match.view.moves[1].movement=="DoubleAdvance")
    assert(match.view.moves[3].movement=="Capture" and not match.view.moves[4].movement)
    match:close()
end

return function(library)
    local function open(initial,backend)
        return assert(qntk.match(desktop,{
            library=library,initial=initial,backend=backend or qntk.memoria.memory(),
        }))
    end
    resume(open)
    local special = open()
    move(special, "e2", "e4")
    move(special, "a7", "a6")
    move(special, "e4", "e5")
    move(special, "d7", "d5")
    move(special, "e5", "d6")
    assert(special.view.moves[5].movement == C.EnPassant.name)
    special:close()

    require("tests.screen")(open)
    require("tests.application")(qntk,desktop)
end

-- Compare displayed mobility with the legal routes and attack information
-- with the exact positions before and after a speculative move.
local Input = require("ui.input")
local B = require("rules.board")
local inspect = require("ui.inspect")
local function key(name) return "s"..B.id(name) end

local function pinned(open)
    local game = open("k3r3/8/8/8/8/5pp1/4N3/4K3 w - - 0 1")
    local input = Input.new(game)
    local knight = input.guide.pieces[B.id("e2")]
    local pawn = input.guide.pieces[B.id("f3")]
    assert(knight.mobility=="blocked" and knight.moves==0)
    assert(not pawn.active and not pawn.mobility)
    assert(#knight.attackers==2 and input.guide.attacked==2)
    assert(input.guide.pieces[B.id("g3")].attackers[1]==B.id("e2"))
    input:point(key("e2"))
    local _,detail,threats = inspect(input)
    assert(detail=="No legal moves" and threats=="Attacked by f3, e8")
    input:activate(key("e2"))
    assert(not input.move.selected and not next(input.move.targets))
    game:close()
end

local function preview(open,play)
    local game = open()
    play(game,"e2e4")
    play(game,"d7d5")
    local input = Input.new(game)
    assert(input.guide.attacked==2)
    input:activate(key("e4"))
    local saved = game.session:save()
    input:point(key("d5"))
    assert(input.preview.attackers[1]==B.id("d8"))
    assert(not input.preview.check and game.view.turn==1)
    assert(game.session:save()==saved and #game.view.moves==2)
    input:clear()
    assert(not input.preview and not input.move.selected)
    input:activate(key("e4"))
    input:activate(key("d5"))
    assert(input.guide.pieces[B.id("d5")].attackers[1]==B.id("d8"))
    assert(not input.guide.pieces[B.id("e4")])
    assert(game.view.turn==2 and #game.view.moves==3)
    input:activate("undo")
    assert(input.guide.attacked==2 and game.session:save()==saved)
    game:close()
end

local function check(open)
    local game = open("4k3/8/8/8/8/8/8/R6K w - - 0 1")
    local input = Input.new(game)
    input:activate(key("a1"))
    input:point(key("e1"))
    assert(input.preview.check and not game.view.check)
    input:activate(key("e1"))
    assert(game.view.check and not input.preview)
    local title,_,sources = inspect(input)
    assert(title=="Black king   e8" and sources=="Attacked by e1")
    game:close()
end

return function(open,play)
    pinned(open)
    preview(open,play)
    check(open)
end

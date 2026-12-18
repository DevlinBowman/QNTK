-- Exercise an extra piece through the ordinary chess rules and surface
-- with Strata alone, including both sides and saved application identity.
local Chess = require("chess")
local B = require("rules.board")
local engine = require("lua.strata")
local register = Chess.roster.register
local probe = Chess.Piece "Probe" {appearance=Chess.sprites.pawn,attacks=Chess.Diagonals}
local white = "7k/8/8/8/3S4/8/8/7K w - - 0 1"
assert(not pcall(B.position,white))
assert(not pcall(register,probe,1,"S","sufficient"))
assert(not pcall(register,probe,7,"K","sufficient"))
assert(not pcall(register,probe,7,"S"))
assert(not Chess.Probe and not B.probe)
local scout = require("pieces.scout")
assert(not pcall(register,scout,8,"T","sufficient"))
local game = require("rules.game")
assert(not pcall(register,probe,8,"T","sufficient"))
assert(Chess.Scout==scout and B.scout==7 and B.letter(7)=="S" and B.pieceNames[7]=="scout")
assert(require("pieces.catalog").code(scout)==7)
for _,entity in ipairs(B.position()) do assert(entity.kind~=7) end

local function play(position,side,from,to)
    local session = engine.open(arg[1],game(position))
    local surface = require("surface")(session)
    local player = assert(require("lua.player").read(require("lua.viewer")(session,side,surface)))
    local route
    for _,row in ipairs(player.rows) do
        if row.data.from==from and row.data.to==to then route=row end
    end
    assert(route and player:preview(route))
    assert(player:submit(route))
    for _,s in ipairs({session,session:restore(session:save()),session:replay()}) do
        assert(s:get(to,"kind")==B.scout and s:get(to,"side")==side)
        local step = s:occurrence(s:latest("Moved").inputs.step)
        assert(step.name=="ScoutStep" and step.application.owner==scout.id)
        assert(step.application.definition==scout.movement[1].definition.id)
        assert(s:save()==session:save())
    end
end
play(white,1,B.id("d4"),B.id("d6"))
play("7k/8/8/3s4/8/8/8/7K b - - 0 1",2,B.id("d5"),B.id("d3"))
print("Scout registration, FEN, moves and restored identity passed with Strata alone")

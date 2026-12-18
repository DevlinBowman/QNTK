-- Verify the ordinary match, inspection and headless drawing paths pick
-- up a registered variant without adding a separate display mapping.
local Q = require("qntk")
require("pieces.scout")
require("tests.screen")
local game = require("game")
game.save = {name="scout",format="scout-v1"}
local match = assert(Q.match(game,{library=arg[1],backend=Q.memoria.memory(),
    initial="7k/8/8/8/3S4/8/8/7K w - - 0 1"}))
assert(not match.result)
local id = require("rules.board").id("d4")
local title = require("ui.inspect")({match=match,focus={value=match.view.board[id],id=id,moves=8,active=true}})
assert(title=="White scout   d4")
local screen = Q.screen(require("ui.screen")(match:controls()))
screen:draw()
screen:close()
match:close()
print("Scout material, name and sprite passed through the chess screen")

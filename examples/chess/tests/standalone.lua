-- Play through the chess surface using only the game and Strata. The
-- framework and other libraries are absent from the runner's module path.
local session = require("lua.strata").open(arg[1],require("rules.game")())
local surface = require("surface")(session)
local bind = require("lua.viewer")
local Player = require("lua.player")
local white = assert(Player.read(bind(session,1,surface)))
assert(#white.rows==20)
local move = white.rows[1]
assert(white:preview(move) and session:revision()==0)
local receipt = assert(white:submit(move))
local black = assert(Player.read(bind(session,2,surface)))
local evidence = require("lua.standard").View.receipts(surface)(black.state,receipt.revision)
assert(#black.rows==20 and #evidence.moves==1)
assert(evidence.moves[1].from==move.data.from and evidence.moves[1].to==move.data.to)
assert(session:save()==session:replay():save())
print("Chess opening, preview, history and replay passed with Strata alone")

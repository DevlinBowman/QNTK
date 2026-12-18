-- Play through the chess surface using only the game and Strata. The
-- framework and other libraries are absent from the runner's module path.
local session = require("strata").open(arg[1],require("rules.game")())
local id = require("rules.board").id
local opening = session:save()

-- Direct submissions bypass the UI. All four admission checks must
-- reject before any clock, occupant, turn or history change survives.
local function rejected(actor,from,to,promotion,reason)
    local ok,why = session:submit(actor,"Move",{source=id(from),target=id(to),promotion=promotion})
    assert(not ok and why==reason,why)
    assert(session:save()==opening)
end
rejected(2,"e7","e5",0,"wrong turn")
rejected(1,"e7","e5",0,"not your piece")
rejected(1,"e2","e5",0,"unreachable square")
rejected(1,"e2","e4",3,"invalid promotion")

local surface = require("surface")(session)
local bind = require("lua.viewer")
local Player = require("lua.player")
local white = assert(Player.read(bind(session,1,surface)))
assert(#white.rows==20)
local move = white.rows[1]
assert(white:preview(move) and session:revision()==0)
local receipt = assert(white:submit(move))
local black = assert(Player.read(bind(session,2,surface)))
local evidence = require("lua.standard").Inspection.ViewReceipts(surface)(black.state,receipt.revision)
assert(#black.rows==20 and #evidence.moves==1)
assert(evidence.moves[1].from==move.data.from and evidence.moves[1].to==move.data.to)
assert(session:save()==session:replay():save())
print("Chess opening, preview, history and replay passed with Strata alone")

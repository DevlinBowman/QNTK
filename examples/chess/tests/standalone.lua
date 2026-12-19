-- Play through the chess surface using only the game and Strata. The
-- framework and other libraries are absent from the runner's module path.
local session = require("strata").open(arg[1],require("rules.game")())
assert(not package.loaded["import.fen"],"ordinary setup should not load the FEN importer")
local Board = require("rules.board")
local id = Board.id
local Chess = require("chess")
local grid = Chess.grid
assert(Chess.Bishop.movement[2].pattern[1]==grid.diagonal and Chess.Rook.movement[2].pattern[1]==grid.orthogonal)
assert(Chess.Queen.movement[2].pattern[1]==grid.orthogonal and Chess.Queen.movement[2].pattern[2]==grid.diagonal)
local pieces = Chess.Piece:items()
assert(#pieces==6)
for code,piece in ipairs(pieces) do
    local letter = Board.letter(code)
    assert(Board.pieceNames[code]==piece.name:lower() and Chess.Piece:code(piece)==code)
    assert(letter==(piece.name=="Knight" and "N" or piece.name:sub(1,1)))
end
-- An unplaced piece remains known to the game. Only setup assigns units.
local imported = require("strata").open(arg[1],require("rules.game")(
    "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"))
assert(imported:save()==session:save())
local bare = require("strata").open(arg[1],require("rules.game")("4k3/8/8/8/8/8/8/4K3 w - - 0 1"))
assert(#bare:find("kind",Board.knight)==0)
assert(require("lua.standard").DescribeSymbol(bare,Chess.Knight.id))
local knights = session:find("kind",Board.knight)
assert(#knights==4)
local zone = grid.zone
local function member(s,square)
    local units = s:query_items(1,zone.occupants.name,{square})
    assert(#units<=1)
    return units[1]
end
for _,unit in ipairs(knights) do
    assert(member(session,session:get(unit,"unit"))==unit)
end
local function consistent(s)
    local cells = s:find(grid.marker,1)
    assert(#cells==grid.width*grid.height)
    local units = {}
    for _,square in ipairs(cells) do
        local unit = member(s,square)
        if unit then
            assert(not units[unit] and s:get(unit,"kind")>0 and s:get(unit,"side")>0)
            assert(s:query_items(1,zone.cellsOf.name,{unit})[1]==square)
            units[unit] = true
        end
    end
    for _,unit in ipairs(s:find(zone.field.name,1)) do assert(units[unit]) end
end
local function exercise(fen,from,to,promotion)
    local s = require("strata").open(arg[1],require("rules.game")(fen))
    consistent(s)
    local moving = member(s,id(from))
    local square = to=="d6" and id("d5") or id(to)
    local victim = member(s,square)
    assert(s:submit(1,"Move",{id(from),id(to),promotion or 0}))
    assert(member(s,id(to))==moving and not member(s,id(from)))
    local events = s:events(zone.moved)
    assert(#events==(to=="g1" and 2 or 1))
    local departures = s:events(zone.departed)
    assert(#departures==#events+(victim and 1 or 0))
    if victim then
        local left = require("lua.standard").InspectMovement(s,zone,departures[1])
        assert(left.unit==victim and not left.toX and not left.toY)
    end
    assert(s:occurrence(events[#events]).inputs.unit==moving)
    if victim then assert(s:get(victim,zone.field.name)==0) end
    consistent(s)
    consistent(s:restore(s:save()))
    consistent(s:replay())
end
exercise("7k/8/8/3pP3/8/8/8/4K3 w - d6 0 1","e5","d6")
exercise("4k3/8/8/8/8/8/8/4K2R w K - 0 1","e1","g1")
exercise("1r5k/P7/8/8/8/8/8/4K3 w - - 0 1","a7","b8",Board.queen)
local function castle(fen,actor,from,to,allowed)
    local s = require("strata").open(arg[1],require("rules.game")(fen))
    local before = s:save()
    local ok = s:submit(actor,"Move",{id(from),id(to),0})
    assert((not not ok)==allowed,fen)
    if not allowed then assert(s:save()==before) end
end
castle("r3k3/8/8/8/8/8/8/4K3 b q - 0 1",2,"e8","c8",true)
castle("4k3/8/8/8/8/8/8/RN2K3 w Q - 0 1",1,"e1","c1",false)
castle("4kr2/8/8/8/8/8/8/4K2R w K - 0 1",1,"e1","g1",false)
castle("4k3/8/8/8/8/8/8/4K2R w - - 0 1",1,"e1","g1",false)
-- An enemy straight ahead blocks both advances. Only a declared diagonal
-- capture may remove a unit. The same checks apply after rotating the board.
local function blocked(actor,white,black,from,step,double,capture)
    local game = require("rules.game")({turn=actor,white=white,black=black})
    local s = require("strata").open(arg[1],game)
    for _,to in ipairs({step,double}) do
        assert(s:query(actor,"Reachable",{id(from),id(to)})==0)
        assert(not s:submit(actor,"Move",{id(from),id(to),0}))
        assert(s:revision()==0 and #s:events("Captured")==0)
    end
    assert(s:submit(actor,"Move",{id(from),id(capture),0}))
    assert(#s:events("Captured")==1 and Chess.Occupant.read(s,id(capture),"unit")==id(from))
end
blocked(1,{[1]={"King"},[2]={[4]="Pawn"}},{[8]={"King"},[3]={[4]="Pawn",[5]="Pawn"}},
    "d2","d3","d4","e3")
blocked(2,{[1]={"King"},[6]={[3]="Pawn",[4]="Pawn"}},{[8]={"King"},[7]={[4]="Pawn"}},
    "d7","d6","d5","c6")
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

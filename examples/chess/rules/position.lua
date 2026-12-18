-- Define the position once for setup, move expressions and the player view.
-- Occupants travel between fixed squares. A unit keeps its original identity.
local Std = require("lua.standard")
local a = Std.Author
local definitions = Std.Definitions()
local Position = {id=1}
Position.board = a.ref(Position.id)

-- v6 programs and public session reads address fields by their declared names.
local function field(name,kind,initial)
    Position[name] = definitions:field(name,kind,initial).name
end

field("seat","int",0)
field("turn","int",1)
field("quiet","int",0)
field("ep","ref",1)
field("unit","int",0)
field("grant","event",0)
field("cell","bool",false)
field("file","int",0)
field("rank","int",0)
field("rising","int",0)
field("falling","int",0)
field("kind","int",0)
field("side","int",0)
field("virgin","bool",false)

Position.library = definitions:library()
Position.grid = Std.Space.MatchGrid {
    source=a.arg("source"), target=a.arg("target"),
    x=Position.file, y=Position.rank, width=8, height=8,
    blocked=function(square) return a.lt(0,a.get(square,Position.kind)) end,
}
return Position

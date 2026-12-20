-- Chess declares the board, the pieces and the distinctions a move can make.
local S = require("strata").Std
local C = S.Catalog()
local D = S.Definitions()
C.definitions = D

C.grid = S.Grid {
    name = "Board", width = 8, height = 8,
    cell = "Square", member = "Unit", x = "file", y = "rank",
    publicTransitions = true,
}
C.Board = C.grid.zone
C.Square = C.Board.cell
C.Occupancy = C.Board.occupants
C.Obstruction = C.Board.blockers

C.Player, C.players = D:participants("Player", {seats = {1, 2}})
C.Turn = D:field("Turn", "ref", 1)
C.forward = D:field("forward", "int", 0)
C.home = D:field("home", "int", 0)
C.side = D:field("side", "ref", 1)
C.kind = D:field("kind", "int", 0)
C.unmoved = D:field("unmoved", "bool", true)
C.passed = D:field("passed", "ref", 1)
C.quiet = D:field("quiet", "int", 0)

C.Position = S.Symbol("Concept", "Position", {
    state = 1, board = C.Board, turn = C.Turn,
    pieces = C.kind, owners = C.side, rights = C.unmoved, reply = C.passed,
})

local jump = S.Offsets "KnightJump" {
    {-2, 1}, {-1, 2}, {1, 2}, {2, 1}, {-2, -1}, {-1, -2}, {1, -2}, {2, -1},
}
local step = S.Offsets "KingStep" {
    {-1, 1}, {0, 1}, {1, 1}, {-1, 0}, {1, 0}, {-1, -1}, {0, -1}, {1, -1},
}
local straight, diagonal = C.grid.orthogonal, C.grid.diagonal
local lines = {straight, diagonal}
local forward = S.Offsets "Forward" {{0, 1}}
local corners = S.Offsets "ForwardDiagonals" {{-1, 1}, {1, 1}}

C.Piece = S.Thing(C, "Piece") {
    move = C.grid.patterns, attack = C.grid.patterns,
    relative = S.ParameterOptional(S.ParameterOneOf {true, false}, false),
}
C.Piece:defineAll {
    Pawn   = {move = forward, attack = corners, relative = true},
    Knight = {move = jump, attack = jump},
    Bishop = {move = diagonal, attack = diagonal},
    Rook   = {move = straight, attack = straight},
    Queen  = {move = lines, attack = lines},
    King   = {move = step, attack = step},
}

C.Relocate = S.Symbol("Action", "Relocate", {board = C.Board})
C.Attack = S.Symbol("Operation", "Attack", {pattern = "attack"})
C.Capture = S.Symbol("Action", "Capture", {board = C.Board, notation = true})
C.DoubleAdvance = S.Symbol("Operation", "DoubleAdvance", {
    piece = C.Pawn, offset = {0, 2}, notation = true,
})
C.EnPassant = S.Symbol("Operation", "EnPassant", {
    piece = C.Pawn, reply = C.passed, notation = true,
})
C.Promotion = S.Symbol("Operation", "Promotion", {
    piece = C.Pawn, none = 0, choices = {C.Queen, C.Rook, C.Bishop, C.Knight},
})
C.PromotionOptions = S.Options(C.Promotion.choices, function(piece)
    return C.Piece:code(piece)
end)
C.Castle = S.Symbol("Operation", "Castle", {
    piece = C.King, partner = C.Rook, home = 5, notation = true,
    flanks = {
        {corner = 1, cross = 4, finish = 3},
        {corner = 8, cross = 6, finish = 7},
    },
})

C.MoveLimit = S.Symbol("Rule", "MoveLimit", {clock = C.quiet, claim = 100, automatic = 150})
C.Repetition = S.Symbol("Rule", "Repetition", {position = C.Position, claim = 3, automatic = 5})
return C

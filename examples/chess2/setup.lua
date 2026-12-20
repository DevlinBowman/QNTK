-- Instantiate each army in square order so opening play and puzzle setup
-- use the same board, player directions and piece definitions.
local S = require("strata").Std
local C = require("chess")
local Squares = require("squares")

local function opening(setup, player)
    local army = {}
    local pawns = player.home + player.forward
    for file, piece in ipairs(setup.home) do
        army[Squares.name(file, player.home)] = piece
        army[Squares.name(file, pawns)] = setup.pawn
    end
    return army
end

local function place(entities, player, army, occupied, moved)
    local names = {}
    for square in pairs(army) do names[#names + 1] = square end
    table.sort(names)

    local kings = 0
    for _, square in ipairs(names) do
        local file, rank = Squares.coordinates(square)
        assert(file, "invalid square")
        assert(not occupied[square], "duplicate square " .. square)
        occupied[square] = true

        local piece = army[square]
        if piece == C.King then kings = kings + 1 end

        local id = #entities + 1
        entities[id] = {
            id = id, [C.grid.x] = file, [C.grid.y] = rank, [C.Board.field.name] = true,
            side = player.id, kind = C.Piece:code(piece), unmoved = not moved[square],
        }
    end
    assert(kings == 1, "each player needs one king")
end

local function build(setup, position)
    position = position or {}
    local players = setup.players
    local turn = position.turn or setup.first
    assert(players[turn], "invalid turn")

    local entities = {}
    for i, player in ipairs(players) do entities[i] = player end
    local state = entities[C.Position.state]
    state[C.Position.turn.name] = turn
    state[C.MoveLimit.clock.name] = position.quiet or 0
    C.grid:populate(entities)

    local occupied = {}
    for side, player in ipairs(players) do
        local army = position.armies and assert(position.armies[side], "missing army") or opening(setup, player)
        place(entities, player, army, occupied, position.moved or {})
    end
    return entities
end

C.Setup = S.Executable("Rule", "Setup", {
    first = 1,
    players = {{id = 1, forward = 1, home = 1}, {id = 2, forward = -1, home = C.grid.height}},
    home = {C.Rook, C.Knight, C.Bishop, C.Queen, C.King, C.Bishop, C.Knight, C.Rook},
    pawn = C.Pawn,
    build = build,
})
return C.Setup

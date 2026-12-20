-- Read the live board once. The headless player also asks for legal
-- choices and the observations used to compare positions.
local C = require("chess")
local Move = require("route")
local result = require("adjudicate")
local Squares = require("squares")
local spec = C.Position
local zone = spec.board
local pieces = C.Piece:items()
local fields = {spec.pieces, spec.owners, spec.rights, C.grid.x, C.grid.y}
local Position = {}

function Position.turn(session)
    return session:at(nil, spec.state, spec.turn)
end

function Position.board(session)
    local turn = Position.turn(session)
    local p = {turn = turn, board = {}, occupied = {}, moves = {}}
    p.ending, p.winner = result(session, turn)

    for _, id in ipairs(session:query(turn, zone.members, {})) do
        local unit = session:at(nil, id, fields)
        unit.id = id
        unit.piece = pieces[unit.kind]
        unit.square = Squares.name(unit.file, unit.rank)
        unit.cell = session:query(turn, zone.cellsOf, {id})[1]
        p.board[unit.square] = unit
        p.occupied[unit.cell] = unit
    end
    return p
end

local function legal(session, p)
    local options = Move:candidates(session)(p, p.turn)
    local mask = session:viability(p.turn, options)
    for i, row in ipairs(options) do
        assert(not mask.invalid[i], "invalid movement program")
        if mask[i] then
            row.from = p.occupied[row.data.from].square
            row.to = Squares.read(session, row.data.to)
            row.promotion = pieces[row.data.promotion]
            p.moves[#p.moves + 1] = row
        end
    end
end

local function read(_, session, mode)
    local p = Position.board(session)
    if mode == "desktop" then return p end

    p.quiet = session:at(nil, spec.state, C.MoveLimit.clock)
    p.passed = session:at(nil, spec.state, spec.reply)
    p.visits = session:query(p.turn, C.Visits, {})
    p.key = table.concat(session:query(p.turn, C.PositionKey, {}), "/")
    if session:query(p.turn, C.Reply, {}) == 1 then p.reply = Squares.read(session, p.passed) end
    if not p.ending then legal(session, p) end
    return p
end

return setmetatable(Position, {__call = read})

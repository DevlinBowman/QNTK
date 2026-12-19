-- Project board members from the zone. Headless callers can additionally
-- inspect the legal routes and the exact position used for repetition.
local C = require("chess")
local candidates = require("candidates")
local result = require("adjudicate")
local spec = C.Position
local zone = spec.board
local pieces = C.Piece:items()
local fields = {spec.pieces,spec.owners,spec.rights,C.grid.x,C.grid.y}

local function name(file,rank) return string.char(file+96)..rank end
local function square(session,cell)
    return name(session:get(cell,C.grid.x),session:get(cell,C.grid.y))
end

local function legal(session,p)
    local options = candidates(session)(p,p.turn)
    local mask = session:viability(p.turn,options)
    for i,row in ipairs(options) do
        assert(not mask.invalid[i],"invalid movement program")
        if mask[i] then
            local data = row.data
            row.from,row.to = square(session,data.from),square(session,data.to)
            row.promotion = pieces[data.promotion]
            p.moves[#p.moves+1] = row
        end
    end
end

return function(session,mode)
    local p = {turn=session:at(nil,spec.state,spec.turn),board={},occupied={},moves={}}
    p.ending,p.winner = result(session,p.turn)
    for _,id in ipairs(session:query(p.turn,zone.members,{})) do
        local unit = session:at(nil,id,fields)
        unit.id,unit.piece,unit.square = id,pieces[unit.kind],name(unit.file,unit.rank)
        unit.cell = session:query(p.turn,zone.cellsOf,{id})[1]
        p.board[unit.square],p.occupied[unit.cell] = unit,unit
    end
    if mode=="desktop" then return p end
    p.quiet,p.passed = session:at(nil,spec.state,C.MoveLimit.clock),session:at(nil,spec.state,spec.reply)
    p.visits = session:query(p.turn,C.Visits,{})
    p.key = table.concat(session:query(p.turn,C.PositionKey,{}),"/")
    if session:query(p.turn,C.Reply,{})==1 then p.reply = square(session,p.passed) end
    if not p.ending then legal(session,p) end
    return p
end

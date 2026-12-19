-- Project the actual grid into chess squares. Only Strata's full command
-- probe decides whether a proposed destination survives king safety.
local C = require("chess")
local destinations = require("candidates")
local spec = C.Position
local zone = spec.board
local pieces = C.Piece:items()
local fields = {spec.pieces,spec.owners,spec.rights,"file","rank"}

local function square(file,rank)
    return string.char(file+96)..rank
end

local function candidates(session,p,unit)
    local source = unit.cell
    local options = destinations(session,unit)
    for _,target in ipairs(options) do
        local file,rank = session:get(target,"file"),session:get(target,"rank")
        local function add(piece)
            local code = piece and C.Piece:code(piece) or 0
            local row = {command=C.Legality.command,args={source,target,code}}
            row.from,row.to,row.promotion = unit.square,square(file,rank),piece
            p.moves[#p.moves+1] = row
        end
        if session:query(p.turn,C.Promotes,{source,target})==1 then
            for _,piece in ipairs(C.Promotion.choices) do add(piece) end
        else
            add()
        end
    end
end

local function legal(session,p)
    local mask = session:viability(p.turn,p.moves)
    local moves = {}
    for i,move in ipairs(p.moves) do
        assert(not mask.invalid[i],"invalid movement program")
        if mask[i] then
            moves[#moves+1] = move
            if move.args[2]==p.passed and session:query(p.turn,C.CanPass,{move.args[1],p.passed})==1 then
                p.reply = move.to
            end
        end
    end
    p.moves = moves
end

local function identity(session,p)
    local key = {tostring(p.turn),p.reply or "-"}
    for side=1,2 do
        for _,flank in ipairs(C.Castle.flanks) do
            if session:query(p.turn,C.CastlingRight,{side,flank.corner})==1 then
                key[#key+1] = "castle"..side..flank.corner
            end
        end
    end
    for name,unit in pairs(p.board) do
        key[#key+1] = name..unit.side..unit.piece.name
    end
    table.sort(key)
    return table.concat(key,"/")
end

return function(session,mode)
    local p = {turn=session:at(nil,1,spec.turn),quiet=session:at(nil,1,C.MoveLimit.clock),board={},occupied={},moves={}}
    p.passed = session:at(nil,1,spec.reply)
    -- Rebuilding a saved position key needs legal moves only for en passant.
    local probe = mode~="identity" or session:at(nil,p.passed,C.grid.marker)==1
    for _,id in ipairs(session:query(p.turn,zone.members,{})) do
        local unit = session:at(nil,id,fields)
        unit.id,unit.piece,unit.square = id,pieces[unit.kind],square(unit.file,unit.rank)
        unit.cell = session:query(p.turn,zone.cellsOf,{id})[1]
        p.board[unit.square],p.occupied[unit.cell] = unit,unit
        if probe and unit.side==p.turn then candidates(session,p,unit) end
    end
    if probe then legal(session,p) end
    p.key = identity(session,p)
    return p
end

-- En passant is a pawn capture against an opposing piece that can
-- grant the reply. The live square is set by the actual granting use.
local P = require("rules.position")
local Std = require("lua.standard")
local a = Std.Author
local step = require("rules.steps")
local M = {}
local board = P.board

-- The grant lasts exactly one reply. Both an unadorned move and a
-- movement without a grant clear the square and its originating step.
function M.reply(grant)
    return {
        a.set(board,P.ep,grant or board),
        a.set(board,P.grant,grant and a.var("step") or a.opening()),
    }
end

function M.grant(_,context,dx,dy)
    assert(dx==0 and dy==2,"en passant requires a forward double step")
    return context.square(context.file,context.nextRank)
end

local function grantsReply(piece,grant)
    for _,use in ipairs(piece.movement or {}) do
        if use.grants==grant then return true end
    end
end

function M.vulnerable(pieces,grant)
    local eligible = {}
    for code,piece in ipairs(pieces) do
        if grantsReply(piece,grant) then eligible[#eligible+1] = code end
    end
    local types = Std.Options(eligible)
    return function(kind) return types:test(kind) end
end

function M.enPassant(_,context)
    local victim = context.square(a.get(context.target,P.file),context.rank)
    local opposite = a.eq(a.get(victim,P.side),a.sub(3,a.get(context.source,P.side)))
    local eligible = a.both(context.vulnerable(a.get(victim,P.kind)),opposite)
    local behind = a.eq(context.targetRank,a.add(context.rank,context.forward))
    local offered = a.both(step.empty(context.target),a.eq(a.get(board,P.ep),context.target))
    local capture = a.both(offered,a.both(behind,eligible))
    return capture,victim,a.get(board,P.grant)
end

return M

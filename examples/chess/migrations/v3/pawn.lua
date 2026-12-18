-- Restore the frozen chess-v3 rulebook solely for verified migration.
-- En passant is a pawn capture against an opposing piece that can
-- grant the reply. The live square is set by the actual granting use.
local a = require("lua.author")
local step = require("migrations.v3.steps")
local M = {}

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
    local types = require("qntk").Options(eligible)
    return function(kind) return types:test(kind) end
end

function M.enPassant(_,context,derive)
    local victim = a.invoke("Square",a.get(context.target,"file"),context.rank)
    local opposite = a.eq(a.get(victim,"side"),a.sub(3,a.get(context.source,"side")))
    local eligible = a.both(context.vulnerable(a.get(victim,"kind")),opposite)
    local behind = a.eq(context.targetRank,a.add(context.rank,context.forward))
    local offered = a.both(step.empty(context.target),a.eq(a.get(a.ref(1),"ep"),context.target))
    local capture = a.both(offered,a.both(behind,eligible))
    return {allowed=context.capture(derive,capture),victim=victim}
end

return M

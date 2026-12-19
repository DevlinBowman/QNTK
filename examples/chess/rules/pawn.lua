-- En passant is a pawn capture against an opposing piece that can
-- grant the reply. The live square is set by the actual granting use.
local Grid = require("rules.grid")
local Turn = require("rules.turn")
local Occupant = require("rules.occupant")
local Std = require("lua.standard")
local a = Std.Author
local fields = Std.Definitions()
local ep = fields:field("ep","ref",Turn.stateId).name
local grantEvent = fields:field("grant","event",0).name
local M = {target=ep,library=fields:library()}
local board = Turn.state

-- The grant lasts exactly one reply. A new step replaces it.
function M.reply(grant)
    return {
        a.set(board,ep,grant or board),
        a.set(board,grantEvent,grant and a.var("step") or a.opening()),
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
    local victim = context.square(a.get(context.target,Grid.x),context.rank)
    local opposite = a.eq(a.get(Occupant.at(victim),Occupant.side),a.sub(3,a.get(Occupant.at(context.source),Occupant.side)))
    local eligible = a.both(context.vulnerable(a.get(Occupant.at(victim),Occupant.kind)),opposite)
    local behind = a.eq(context.targetRank,a.add(context.rank,context.forward))
    local offered = a.both(Occupant.empty(context.target),a.eq(a.get(board,ep),context.target))
    local capture = a.and_then(a.both(offered,behind),a.and_then(Occupant.occupied(victim),eligible))
    return {allowed=a.and_then(context.attacks,capture),victim=victim,consumed=a.get(board,grantEvent)}
end

return M

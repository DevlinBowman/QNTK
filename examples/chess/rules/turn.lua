-- Both the command and the offer list use the active seat and ownership
-- of the source square. Only a completed legal move passes the turn.
local a = require("lua.standard").Author
local P = require("rules.position")
local side = a.get(a.actor(),P.seat)
local active = a.get(P.board,P.turn)
local owner = a.get(P.grid.source,P.side)

local Turn = {
    side = side,
    requireActive = a.guard(a.eq(active,side),"wrong turn"),
    requireOwner = a.guard(a.eq(owner,side),"not your piece"),
    pass = a.set(P.board,P.turn,a.sub(3,side)),
}

function Turn.current(session)
    return session:get(P.id,P.turn)
end

function Turn.sources(session,actor,view)
    if actor~=view.turn then return {} end
    return session:find(P.side,actor)
end

return Turn

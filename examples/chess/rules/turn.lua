-- Both the command and the offer list use the active seat and ownership
-- of the source square. Only a completed legal move passes the turn.
local Std = require("lua.standard")
local a = Std.Author
local Grid = require("rules.grid")
local Occupant = require("rules.occupant")
-- Shared turn state lives on the first seat.
local stateId = 1
local state = a.ref(stateId)
local fields = Std.Definitions()
local seat = fields:field("seat","int",0).name
local turn = fields:field("turn","int",1).name
local side = a.get(a.actor(),seat)
local active = a.get(state,turn)
local owner = a.get(Occupant.at(Grid.source),Occupant.side)

local Turn = {
    library = fields:library(),
    stateId = stateId, state = state,
    seat = seat, active = turn, side = side,
    requireActive = a.guard(a.eq(active,side),"wrong turn"),
    requireOwner = a.guard(a.and_then(Occupant.occupied(Grid.source),a.eq(owner,side)),"not your piece"),
    pass = a.set(state,turn,a.sub(3,side)),
}

function Turn.current(session)
    return session:get(stateId,turn)
end

function Turn.sources(session,actor,view)
    if actor~=view.turn then return {} end
    return Occupant.squares(session,actor)
end

return Turn

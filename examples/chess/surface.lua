-- Publish the position, move history and threats. The full Move command
-- checks king safety before Porta offers a destination to the player.
local Grid = require("rules.grid")
local Occupant = require("rules.occupant")
local Std = require("lua.standard")
local Clock = require("rules.clock")
local Turn = require("rules.turn")
local Move = require("rules.route")
local Choice = require("rules.choice")
local Threats = require("rules.threats")
local Movement = require("rules.movement")

local function pieces(session)
    local squares = {}
    for _,id in ipairs(session:find(Grid.marker,1)) do
        squares[id] = 0
    end
    for _,unit in ipairs(session:find(Grid.zone.field.name,1)) do
        local square = session:query_items(1,Grid.zone.cellsOf.name,{unit})[1]
        local sign = session:get(unit,Occupant.side)==2 and -1 or 1
        squares[square] = sign * session:get(unit,Occupant.kind)
    end
    return squares
end

local function attacks(session,actor)
    local white,black = Occupant.squares(session,1),Occupant.squares(session,2)
    return Std.Inspection.ViewIncoming(session,actor,Threats.Attacks.name,{
        {sources=black,targets=white},
        {sources=white,targets=black},
    })
end

local function check(session)
    local side = Turn.current(session)
    return session:query(side,Threats.InCheck.name,{side})==1
end

local moves = Move:history("moves",Choice.Moved.name,function(row,entry,_,session)
    row.piece,row.side,row.unit = entry.inputs.piece,entry.actor,entry.inputs.unit
    local application
    if entry.inputs.step~=0 then
        application = session:occurrence(entry.inputs.step).application
        row.site = application.site
    end
    Choice.describe(row,row.piece,application)
    if row.movement then assert(application,"missing movement evidence") end
    row.promotion = entry.inputs.promotion
end):withReceipts()

local captures = Std.Inspection.ViewFacts("captures",require("chess").Capture.publish.name,function(entry)
    local p = entry.inputs
    return {from=p.source,to=p.target,square=p.square,attacker=p.attacker,victim=p.victim,
        victimKind=p.victimKind,victimSide=p.victimSide}
end):withReceipts()

local function proposals(session)
    local candidates = Move:candidates(session,{sources=Turn.sources,targets=Movement.Destinations.name,choices=Choice.selectors})
    return function(view,actor)
        local rows = candidates(view,actor)
        for _,row in ipairs(rows) do
            Choice.describe(row.data,Occupant.read(session,row.data.from,Occupant.kind))
        end
        return rows
    end
end

return function(session)
    local danger = {key="attacks",project=attacks}
    local inCheck = {key="check",project=check}
    return {
        disclosure="legal",
        fields={
            {key="turn",project=Turn.current},
            {key="quiet",project=Clock.current},
            {key="board",project=pieces},
            moves,captures,inCheck,danger,
        },
        preview={inCheck,danger},
        candidates=proposals(session),
    }
end

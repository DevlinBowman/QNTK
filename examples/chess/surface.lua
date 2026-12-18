-- Publish the position, move history and threats. The full Move command
-- checks king safety before Porta offers a destination to the player.
local P = require("rules.position")
local Std = require("lua.standard")
local Turn = require("rules.turn")
local Move = require("rules.route")
local Choice = require("rules.choice")
local Geometry = require("rules.geometry")
local Movement = require("rules.movement")

local function pieces(session)
    local squares = {}
    for _,id in ipairs(session:find(P.cell,1)) do
        local sign = session:get(id,P.side)==2 and -1 or 1
        squares[id] = sign * session:get(id,P.kind)
    end
    return squares
end

local function attacks(session,actor)
    local white,black = session:find(P.side,1),session:find(P.side,2)
    return Std.Inspection.ViewIncoming(session,actor,Geometry.Attacks.name,{
        {sources=black,targets=white},
        {sources=white,targets=black},
    })
end

local function check(session)
    local side = Turn.current(session)
    return session:query(side,Geometry.InCheck.name,{side})==1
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
            Choice.describe(row.data,session:get(row.data.from,P.kind))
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
            {key="quiet",project=function(s) return s:get(P.id,P.quiet) end},
            {key="board",project=pieces},
            moves,captures,inCheck,danger,
        },
        preview={inCheck,danger},
        candidates=proposals(session),
    }
end

-- Publish the public position and turn history. Strata probes each proposed
-- move before Porta offers it to the player, including each promotion choice.
local B = require("rules.board")

local function pieces(session)
    local squares = {}
    for id=3,66 do
        local sign = session:get(id,"side")==2 and -1 or 1
        squares[id] = sign * session:get(id,"kind")
    end
    return squares
end

-- Reuse Strata's attack definition, including pinned attackers. Each
-- public square lists the opposing pieces that attack it in this position.
local function attacks(session,actor)
    local occupied = {{},{}}
    for id=3,66 do
        local team = occupied[session:get(id,"side")]
        if team then team[#team+1] = id end
    end
    local sources = {}
    for side,targets in ipairs(occupied) do
        for _,target in ipairs(targets) do
            for _,from in ipairs(occupied[3-side]) do
                if session:query(actor,"Attacks",{from,target})==1 then
                    local list = sources[target] or {}
                    list[#list+1] = from
                    sources[target] = list
                end
            end
        end
    end
    return sources
end

local function check(session)
    local side = session:get(1,"turn")
    return session:query(side,"InCheck",{side})==1
end

local function moves(session)
    local rows = {}
    for i,event in ipairs(session:events("Moved")) do
        local entry = session:entry(session:position(event))
        local args = entry.args
        rows[i] = {from=args[1],to=args[2],promotion=args[3],piece=args[4],side=entry.actor}
    end
    return rows
end

local function choices(rows,from,to,kind)
    local last = to<=10 or to>=59
    local options = kind==B.pawn and last and {B.queen,B.rook,B.bishop,B.knight} or {0}
    for _,promotion in ipairs(options) do
        rows[#rows+1] = { command="Move", args={from,to,promotion},
            data={from=from,to=to,promotion=promotion} }
    end
end

return function(session)
    local danger = {key="attacks",project=attacks}
    local inCheck = {key="check",project=check}
    return {
        disclosure="legal",
        fields={
            {key="turn",project=function(s) return s:get(1,"turn") end},
            {key="quiet",project=function(s) return s:get(1,"quiet") end},
            {key="board",project=pieces},
            {key="moves",project=moves},
            inCheck, danger,
        },
        preview={inCheck,danger},
        candidates=function(view,actor)
            local rows = {}
            if actor~=view.turn then return rows end
            for id=3,66 do
                if session:get(id,"side")==actor then
                    for _,to in ipairs(session:query_items(actor,"Destinations",{id})) do
                        choices(rows,id,to,math.abs(view.board[id]))
                    end
                end
            end
            return rows
        end,
    }
end

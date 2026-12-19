-- Both seats see the same board. Share its public analysis for one revision.
-- The preview branch only needs the attackers of the destination it displays.
local S = require("strata").Std
local C = require("chess")
local B = require("ui.coordinates")
local Move = require("route")
local position = require("position")
local candidates = require("candidates")
local adjudicate = require("adjudicate")

local function attacks(s,p)
    local groups = {}
    for _,unit in pairs(p.board) do
        local targets = {}
        for _,cell in ipairs(candidates(s,unit,true)) do
            local other = p.occupied[cell]
            if other and other.side~=unit.side then targets[#targets+1]=cell end
        end
        if #targets>0 then groups[#groups+1]={sources={unit.cell},targets=targets} end
    end
    table.sort(groups,function(a,b) return a.sources[1]<b.sources[1] end)
    return S.ViewIncoming(s,p.turn,C.Range.name,groups)
end

local function preview(s,actor)
    local target = s:latest("Played").inputs.target
    local sources = {}
    local enemy = s:at(nil,1,C.Turn)
    for _,id in ipairs(s:find(C.Board.field,1,C.side,enemy)) do
        sources[#sources+1] = s:query(actor,C.Board.cellsOf,{id})[1]
    end
    table.sort(sources)
    return S.ViewIncoming(s,actor,C.Range.name,{{sources=sources,targets={target}}})
end

local function check(s,actor)
    return s:query(actor,C.Check,{s:at(nil,1,C.Turn)})==1
end

local function board(p)
    local cells = {}
    for id=B.first,B.last do cells[id] = 0 end
    for cell,unit in pairs(p.occupied) do
        cells[cell] = unit.side==1 and unit.kind or -unit.kind
    end
    return cells
end

return function(session)
    B.bind(session)
    local decide = adjudicate.new()
    local current,revision
    local function read()
        if revision~=session:revision() then
            current = position(session)
            current.ending = decide(session,current)
            current.attacks = attacks(session,current)
            current.check = check(session,current.turn)
            revision = session:revision()
        end
        return current
    end
    local function offers(view,actor)
        local rows = {}
        if view.turn~=actor or view.ending then return rows end
        for i,move in ipairs(read().moves) do
            local args = move.args
            rows[i] = Move:offer {source=args[1],target=args[2],promotion=args[3]}
        end
        return rows
    end
    return {
        disclosure="legal", candidates=offers,
        preview={{key="check",project=check},{key="attacks",project=preview}},
        fields={
            {key="turn",project=function() return read().turn end},
            {key="board",project=function() return board(read()) end},
            {key="ending",project=function() return read().ending end},
            {key="attacks",project=function() return read().attacks end},
            {key="check",project=function() return read().check end},
            Move:history("moves","Played"):withReceipts(),
        },
    }
end

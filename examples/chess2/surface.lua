-- Project the same rulebook into both seats. A preview only needs to
-- show incoming threats at the destination of the proposed move.
local S = require("strata").Std
local C = require("chess")
local B = require("ui.coordinates")
local Move = require("route")
local position = require("position")

local function attacks(session, view)
    local groups = {}
    for source, unit in pairs(view.occupied) do
        local targets = {}
        for _, cell in ipairs(session:query(view.turn, C.attacks, {source})) do
            local other = view.occupied[cell]
            if other and other.side ~= unit.side then targets[#targets + 1] = cell end
        end
        if #targets > 0 then groups[#groups + 1] = {sources = {source}, targets = targets} end
    end
    table.sort(groups, function(a, b) return a.sources[1] < b.sources[1] end)
    return S.ViewIncoming(session, view.turn, C.attacks.predicate, groups)
end

-- Discover notation once from Move. A completed outer action such as
-- EnPassant takes precedence over the Capture it performed.
local function notation(session)
    local labels, seen = {}, {}
    for _, edge in ipairs(session:consequences(C.Move)) do
        local action = edge.target
        if S.SymbolsIs(action) and action.notation and not seen[action] then
            seen[action] = true
            labels[#labels + 1] = action
        end
    end

    return function(branch, played)
        if #labels == 0 then return end
        local latest = branch:recent(labels, 1, played.event)[1]
        if not latest then return end

        local trace = branch:ancestry(latest)
        for _, call in ipairs(trace.calls) do
            if call.event == played.parent then return trace.occurrence.name end
        end
    end
end

local function preview(session, actor)
    local target = session:latest(C.Played).inputs.target
    local sources = session:query(actor, C.Sources, {})
    table.sort(sources)
    return S.ViewIncoming(session, actor, C.attacks.predicate, {{sources = sources, targets = {target}}})
end

local function check(session, actor)
    return session:query(actor, C.Check, {position.turn(session)}) == 1
end

local function board(view)
    local cells = {}
    for id = B.first, B.last do cells[id] = 0 end
    for cell, unit in pairs(view.occupied) do
        cells[cell] = unit.side == 1 and unit.kind or -unit.kind
    end
    return cells
end

return function(session)
    B.bind(session)
    local proposals = Move:candidates(session)
    local movement = notation(session)
    local current, revision

    local function read()
        if revision ~= session:revision() then
            current = position.board(session)
            current.attacks = attacks(session, current)
            current.check = check(session, current.turn)
            revision = session:revision()
        end
        return current
    end

    local function offers(view, actor)
        if view.turn ~= actor or view.ending then return {} end
        return proposals(view, actor)
    end

    local function describe(row, played, _, branch)
        row.movement = movement(branch, played)
    end

    return {
        disclosure = "legal", candidates = offers,
        preview = {
            {key = "check", project = check},
            {key = "attacks", project = preview},
            {key = "movement", project = function(s) return movement(s, s:latest(C.Played)) end},
        },
        fields = {
            {key = "turn", project = function() return read().turn end},
            {key = "board", project = function() return board(read()) end},
            {key = "ending", project = function() return read().ending end},
            {key = "winner", project = function() return read().winner end},
            {key = "attacks", project = function() return read().attacks end},
            {key = "check", project = function() return read().check end},
            Move:history("moves", C.Played, describe):withReceipts(),
        },
    }
end

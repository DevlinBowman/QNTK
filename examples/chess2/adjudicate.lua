-- Share automatic endings and draw claims across headless and desktop play.
-- A resumed match counts only the reversible tail of its retained inputs.
local C = require("chess")
local position = require("position")
local M = {}

local function draw(p,threshold)
    for _,rule in ipairs(C.ClaimDraw.grounds) do
        if p[rule.count]>=rule[threshold] then return rule.name end
    end
end

local function result(s,p)
    if s:query(p.turn,C.Checkmate,{#p.moves})==1 then return "Checkmate",3-p.turn end
    if s:query(p.turn,C.Stalemate,{#p.moves})==1 then return "Stalemate" end
    if s:query(p.turn,C.DeadPosition,{})==1 then return "DeadPosition" end
    return draw(p,"automatic")
end

function M.new()
    local visits,started = {},false
    local function record(p)
        p.visits = (visits[p.key] or 0)+1
        visits[p.key] = p.visits
    end
    local function commit(s,p)
        if p.quiet==0 then visits={} end
        if not started then
            local prior = s
            for _=1,math.min(p.quiet,s:revision()) do
                prior = prior:replay(prior:revision())
                record(position(prior,"identity"))
            end
        end
        started = true
        record(p)
        return result(s,p)
    end
    local function claim(p)
        p.visits = p.visits or (visits[p.key] or 0)+1
        return draw(p,"claim")
    end
    return commit,claim
end

return M

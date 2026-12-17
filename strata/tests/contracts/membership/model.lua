-- The reference inventory uses plain ordered arrays and independent limits.
-- Never infer successful transfers or owners from engine state.
local M={}

function M.initial()
    return {Bay={{3,4,5},{6,7,8}},Van={{},{}}}
end

local function index(list,item)
    for i,value in ipairs(list) do if value==item then return i end end
end

function M.owner(state,zone,item)
    for owner,list in ipairs(state[zone]) do
        if index(list,item) then return owner end
    end
end

function M.route(name)
    if name=="Send" then return "Bay","Van",2 end
    return "Van","Bay",3
end

function M.decide(state,step)
    local name,actor,from,to,item=unpack(step)
    local source,target,limit=M.route(name)
    if actor~=from then return "authority" end
    if not index(state[source][from],item) then return "source" end
    if #state[target][to]>=limit then return "capacity" end
end

function M.apply(state,step)
    local name,_,from,to,item=unpack(step)
    local source,target=M.route(name)
    local list=state[source][from]
    table.remove(list,assert(index(list,item)))
    table.insert(state[target][to],item)
end

-- Bias toward real moves without losing wrong owners, full destinations,
-- stale membership and commands that fail only after publication.
function M.generate(pick,n)
    local state,steps=M.initial(),{}
    for i=1,n do
        local item=3+pick(6)
        local owner=M.owner(state,"Bay",item)
        local name=owner and "Send" or "Return"
        owner=owner or M.owner(state,"Van",item)
        local from=pick(6)==0 and 3-owner or owner
        local actor=pick(5)==0 and 3-from or from
        local step={name,actor,from,1+pick(2),item,pick(6)==0 and "Abort" or "Now"}
        if not M.decide(state,step) and step[6]=="Now" then M.apply(state,step) end
        steps[i]=step
    end
    return steps
end
return M

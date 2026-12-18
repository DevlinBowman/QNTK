-- Check model agreement, isolation and the actual causal evidence for
-- cross-owner transfers, including failures after an otherwise legal move.
local game=require("tests.contracts.membership.game")
local model=require("tests.contracts.membership.model")
local C=require("tests.contracts.check")
local T=require("tests.contracts.trace")
local lib=arg[1]

local function inventory(s,api,state)
    for _,key in ipairs({"Bay","Van"}) do
        local zone=api[key]
        for owner,list in ipairs(state[key]) do
            C.list("ordered membership",s:query_items(1,zone.members.name,{owner}),list)
            C.list("visible inventory",s:items(s:project(owner,owner,key)),list)
            C.equal("private inventory",s:project(3-owner,owner,key),nil)
        end
        for item=3,8 do
            local owner=model.owner(state,key,item)
            C.list("inverse membership",s:query_items(1,zone.owners.name,{item}),{owner})
            C.equal("exclusive presence",s:query(1,zone.assigned.name,{item}),1)
        end
    end
end

local function evidence(s,api,step,since)
    local name,_,from,to,item=unpack(step)
    local source,target=model.route(name)
    local left,l=C.only(s,api[source].left,since)
    local entered,r=C.only(s,api[target].entered,since)
    C.equal("departure owner",left.owner,from)
    C.equal("arrival owner",entered.owner,to)
    C.equal("departure item",left.member,item)
    C.equal("arrival item",entered.member,item)
    local action=s:context(l).action
    C.equal("transfer action",s:context(r).action,action)
    local inputs=s:inputsAt(action,name)
    C.equal("transferred item",inputs.member,item)
end

local function exercise(s,api,state,step)
    local name,actor,from,to,item,ending=unpack(step)
    local args={from,to,item}
    local before,since=s:save(),s:event()
    local cause=model.decide(state,step)
    C.equal("transfer admission",s:query(actor,api[name].decision.name,args),cause and 0 or 1)
    C.unchanged("query isolation",s,before)
    local reason=cause and name..".check."..cause or ending=="Abort" and "abort" or nil
    C.command(s,actor,name..ending,args,reason)
    if reason then return cause or "late" end
    model.apply(state,step)
    evidence(s,api,step,since)
    return name
end

local function run(steps)
    local s,api=game(lib,17)
    local state,counts=model.initial(),{}
    inventory(s,api,state)
    for i,step in ipairs(steps) do
        local kind=exercise(s,api,state,step)
        counts[kind]=(counts[kind] or 0)+1
        if i%31==0 then s=C.recover(s) end
        inventory(s,api,state)
    end
    inventory(C.recover(s),api,state)
    return counts
end

for _,seed in ipairs(T.seeds(arg[2],{17,79,191})) do
    local counts=T.verify(seed,model.generate(T.random(seed),128),run)
    for _,key in ipairs({"Send","Return","authority","source","capacity","late"}) do
        assert(counts[key],"missing path "..key.." for seed "..seed)
    end
end

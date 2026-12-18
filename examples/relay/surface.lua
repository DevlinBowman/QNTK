-- Publish a common scoreboard and shot history. Each participant can
-- inspect only their own reserve, including during speculative previews.
local S = require("lua.standard")
local prices = require("rules.power").prices
local function board(s)
    local rows = {}
    for id=1,2 do
        rows[id]={core=s:get(id,"hp"),escort=s:get(s:get(id,"escort"),"hp"),energy=s:get(id,"energy")}
    end
    return rows
end

local function aim(s)
    local power = s:get(1,"power")
    if power==0 then return end
    local target = s:get(1,"aim")
    return {target=target==s:get(1,"responding") and "Core" or "Escort",cost=power}
end

local function history(name,event)
    return S.View.facts(name,event,function(entry)
        local p = entry.inputs
        return {side=entry.actor,target=p.unit<=2 and "Core" or "Escort",cost=p.requested,
            applied=p.applied,remaining=p.remaining,gain=p.gain}
    end):withReceipts{causes=function(cause) return cause.name=="Strike" or cause.name=="Damage" end}
end

local fields = {
    {key="board",project=board},{key="incoming",project=aim},
    {key="reserve",project=function(s,actor) return s:project(actor,actor,"shields") end},
    history("hits","Hit"),history("losses","Destroyed"),history("rewards","Bounty"),
}

local function attacks(session,actor)
    local enemy = session:get(actor,"enemy")
    local function targets() return {enemy,session:get(enemy,"escort")} end
    return S.Targets.discover(session,actor,{
        {name="target",values=targets},{name="cost",values=function() return prices:values() end},
    },function(input)
        return {command="Fire",args=input,data={cost=input.cost,target=input.target==enemy and "Core" or "Escort"}}
    end)
end

return function(session)
    local function candidates(view,actor)
        if view.incoming then return {{command="Shield"}} end
        if actor~=session:get(1,"turn") then return {} end
        local rows = attacks(session,actor)
        rows[#rows+1]={command="Charge"}
        return rows
    end
    return {disclosure="legal",fields=fields,preview=fields,candidates=candidates}
end

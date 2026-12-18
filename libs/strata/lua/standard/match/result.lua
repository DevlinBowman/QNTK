-- Evaluate a complete roster at a named checkpoint, then close the existing
-- match once. Freeze the qualifying set before the terminal stage runs.
local a=require("lua.author")
local D=require("lua.standard.definition")
local collections=require("lua.standard.collections")
local sequence=require("lua.sequence")
local settlement=require("lua.standard.settlement.waves")
local M={}
local players,qualified=a.var("result.players"),a.var("result.qualified")
local outcome=a.var("result.code")

local function evaluate(rule,pool)
    local seat=a.var("result.seat")
    local position=a.var("result.position")
    local unique=a.eq(a.count(qualified),1)
    return {
        a.let("result.players",pool),
        a.guard(a.lt(0,a.count(players)),"empty participant roster"),
        a.guard(a.eq(a.count(players),a.count(a.unique(players))),"duplicate participant"),
        a.let("result.qualified",a.filter(players,"result.seat",rule.qualifies(seat))),
        a.when(rule.decide(qualified,players),{
            a.assign("result.code",a.add(a.count(players),1)),
            a.when(unique,{
                a.let("result.position",0),
                a.each(players,"result.seat",{
                    a.assign("result.position",a.add(position,1)),
                    a.when(a.contains(qualified,seat),{a.assign("result.code",position)}),
                }),
            }),
        }),
    }
end

local function programs(r,rule,index,pool,scope,enter)
    local evaluation=evaluate(rule,pool)
    local active=a.invoke(r.active)
    local preview={kind="query",name=rule.name..".preview",params="",result="int",body={
        a.let("result.code",0),a.when(active,{unpack(evaluation)}),a.finish(outcome),
    }}
    local finish={
        a.set(scope,r.field,outcome),enter,
        a.emit(r.decided,outcome,index,players,qualified),
    }
    if r.event then finish[#finish+1]=a.emit(r.event,outcome) end
    -- Completion listeners can produce work after terminal stage cleanup.
    finish[#finish+1]=settlement.cancelPending()
    evaluation[#evaluation+1]=a.when(a.lt(0,outcome),finish)
    local check=D.procedure(rule.name,"",{
        a.let("result.code",0),a.when(active,evaluation),
    })
    return preview,check
end

local function subscription(rule)
    local source=rule.on
    if not source then return end
    if type(source)=="string" then source={event=source} end
    if source.changed then source={event=source.changed} end
    local event=assert(source.settled or source.event,"missing result event")
    local step=a.invoke(rule.name)
    if source.when~=nil then step=a.when(source.when,{step}) end
    return D.rule("after",source.name and not source.settled and source.name or rule.name..".on."..event,event,{step})
end

local function compile(name,spec,checks,scope,clock,terminal,signal)
    local r={field=spec.field or name..".outcome",active=name..".active",decided=name..".decided",
        event=spec.event,checks={},policy=spec.policy or "custom",terminal=terminal}
    local defs={
        D.query(r.active,"","bool",a.eq(a.get(scope,r.field),0)),
        D.fact(r.decided,"outcome:int checkpoint:int players:list qualified:list"),
    }
    if r.event then defs[#defs+1]=D.fact(r.event,"outcome:int") end
    local rules={settlement.terminal{name=spec.abort or name..".terminate",event=signal,cleanup=spec.cleanup}}
    local pool=assert(spec.players,"missing result participants")
    pool=collections.items(pool,"members")
    for index,rule in ipairs(checks) do
        local enter=a.invoke(clock..".enter."..terminal)
        local preview,check=programs(r,rule,index,pool,scope,enter)
        local listener=subscription(rule)
        if listener then rules[#rules+1]=listener end
        defs[#defs+1]=preview
        defs[#defs+1]=check
        r.checks[index]={name=rule.name,preview=preview.name,on=listener and listener.on}
    end
    return {fields={{r.field,"int",0}},expose={[r.field]=spec.visibility},definitions=defs,rules=rules,
        records={MatchResult={[name]=r}}}
end

function M.define(name,spec)
    local checks=sequence(spec.checks,"result checks")
    local known={}
    assert(#checks>0,"missing result checks")
    for _,rule in ipairs(checks) do
        assert(type(rule.name)=="string" and rule.name~="" and not known[rule.name],"invalid result checkpoint")
        assert(rule.qualifies and rule.decide,"missing result policy")
        known[rule.name]=true
    end
    local function key(id)
        if id==nil then return checks[1].name end
        assert(known[id],"unknown result checkpoint")
        return id
    end
    return {name=name,
        active=function() return a.invoke(name..".active") end,
        check=function(id) return a.invoke(key(id)) end,
        preview=function(id) return a.invoke(key(id)..".preview") end,
        build=function(scope,clock,terminal,signal) return compile(name,spec,checks,scope,clock,terminal,signal) end,
    }
end

function M.inspect(session,name)
    local match=assert(session:record("Match",name),"unknown match")
    local r=session:record("MatchResult",assert(match.result,"match has no result policy"))
    local decided=session:latest(r.decided)
    if not decided then return {status="ongoing"} end
    local event,inputs=decided.event,decided.inputs
    local seats=inputs.players
    local winner=seats[inputs.outcome]
    return {status=winner and "decided" or "adjudication",event=event,code=inputs.outcome,winner=winner,
        players=seats,qualified=inputs.qualified,check=r.checks[inputs.checkpoint].name}
end
return M

-- Exercise generic prospective prevention with a typed predicate and a nested
-- request. A later subject's one use belongs to the open group even across a pause.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local scope,first,last=a.ref(1),a.ref(2),a.ref(3)
local unit,amount=a.arg("unit"),a.arg("amount")
local policy=S.Prevention.occurrence("Cover",{
    kind=2,scope=scope,params="amount:int",
    applies=function(binding) return a.lt(a.get(binding,"strength"),amount) end,
})

local function calculate(target,items)
    return a.invoke("Apply",a.anchor(),target,amount,items)
end

local function single()
    local steps=policy.single(unit)
    steps[#steps+1]=a.discard(calculate(unit,a.var("responses")))
    return D.scope(D.procedure("Single","unit:ref amount:int",steps),"action")
end

local function group()
    local steps=policy.group(a.list(first,last),calculate)
    return D.scope(D.command("Group","amount:int",steps),"action")
end

local function apply()
    local args="request:event unit:ref amount:int matches:list"
    return D.procedure("Apply",args,{
        a.when(a.eq(unit,first),{
            a.guard(a.eq(a.prompt("continue",a.actor(),0,1),1),"cancelled"),
            a.invoke("Single",last,amount),
        }),
        a.let("passed",a.invoke("Cover.apply",a.arg("request"),unit,amount,a.arg("matches"))),
        a.set(unit,"spent",a.add(a.get(unit,"spent"),a.var("passed"))),
    },"int",a.var("passed"))
end

local book=S.compose({entities={{id=1},{id=2},{id=3}},fields={{"spent","int",0}},definitions={
    D.command("Grant","unit:ref",{},"ref",a.invoke("Bind",2,scope,unit,1,0,2)),
    single(),group(),apply(),
}},S.Bindings.library(1),policy,S.Prevention.occurrence("Plain",{kind=2,scope=scope}))
local s=require("lua.strata").open(arg[1],book)
local grant=assert(s:submit(1,"Grant",{3}))
assert(s:query_items(1,"Plain.matches",{3})[1]==grant)
assert(#s:query_items(1,"Plain.matches",{2})==0)
assert(#s:query_items(1,"Cover.matches",{3,2})==0)
assert(s:query_items(1,"Cover.matches",{3,3})[1]==grant)
assert(s:submit(1,"Group",{3}))
local paused=s:save()
s=s:restore(paused)
assert(not s:answer(1,s:pending(1),0) and s:save()==paused)
assert(s:answer(1,s:pending(1),1))
assert(s:get(2,"spent")==3 and s:get(3,"spent")==3)
assert(#s:query_items(1,"Plain.matches",{3})==0)
local events=s:events("Cover.used")
assert(#events==1)
local row=s:entry(s:position(events[1])).args
assert(row[2]==grant and row[4]==3 and row[6]==3)
assert(s:entry(s:position(row[1])).name=="Group" and s:save()==s:replay():save())

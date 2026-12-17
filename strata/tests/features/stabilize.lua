-- A resumable settlement pass must stop at quiescence, preserve its budget across
-- answers and fail atomically when the rulebook cannot establish a stable state.
local S=require("lua.strata")
local a=require("lua.author")
local D=require("lua.standard.definition")
local count=a.get(a.actor(),"count")
local function settle(limit,pause,again)
    return a.stabilize(limit,{
        a.set(a.actor(),"count",a.add(count,1)),
        a.when(a.eq(count,pause),{a.discard(a.prompt("confirm",a.actor(),0,1))}),
    },again)
end
local game={entities={{id=1}},fields={{"count","int",0}},definitions={
    D.command("Drain","",{settle(12,6,a.lt(count,12))}),
    D.command("Single","",{settle(65536,0,false)}),
    D.command("Spin","",{settle(3,0,true)}),
    D.command("PausedSpin","",{settle(3,2,true)}),
}}
local s=S.open(arg[1],game)
assert(s:submit(1,"Drain",{}) and s:get(1,"count")==6)
s=s:restore(s:save())
assert(s:answer(1,s:pending(1),1) and s:get(1,"count")==12)
assert(s:submit(1,"Single",{}) and s:get(1,"count")==13)
assert(s:save()==s:replay():save())
local function exhausted(session,run)
    local prior=session:save()
    local ok,result,reason=pcall(run)
    assert((not ok or not result) and tostring(reason or result):find("stabilization budget exhausted",1,true))
    assert(prior==session:save())
end
exhausted(s,function() return s:submit(1,"Spin",{}) end)
s=S.open(arg[1],game)
assert(s:submit(1,"PausedSpin",{}) and s:get(1,"count")==2)
s=s:restore(s:save())
exhausted(s,function() return s:answer(1,s:pending(1),1) end)

local function rejected(definition,why)
    local ok,reason=pcall(S.open,arg[1],{entities={{id=1}},definitions={definition}})
    assert(not ok and tostring(reason):find(why,1,true),tostring(reason))
end
rejected(D.ability("Unsafe","",{a.stabilize(3,{},true)}),"ability cannot use stabilize")
rejected(D.command("Unreasoned","",{a.stabilize(1,{},1)}),"operand type mismatch")

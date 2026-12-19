-- Ensure analysis follows queued, rewritten and routed calls only after
-- admission. A guard may terminate a query before a recursive call.
local S=require("lua.strata")
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local function check(definitions,routes)
    return S.check(arg[1],{entities={{id=1}},definitions=definitions,routes=routes},nil,function() end)
end
local accepted=S.check(arg[1],{
    entities={{id=1}},definitions={D.command("Turn","",{})},
    rules={D.rule("before","First","Turn",{a.guard(true,"valid")}),
        D.rule("after","Second","Turn",{a.guard(true,"valid")})},
},nil,function() end)
C.equal("shared program target",accepted,true)
local function query(body,kind)
    return {name="Test",params="",kind="query",result=kind or "bool",body=body,
        source={action="Probe",requirement="valid"}}
end
local valid,errors,warnings=check({
    query({a.guard(false,"closed"),a.finish(a.invoke("Test"))}),
    D.command("Run","",{
        a.queue(a.actor(),"A"),a.rewrite("A","B"),a.rewrite_at(a.work_at(1),"B","C"),
        a.dispatch("Choose",1),1,{op="dispatch",name="Choose"},
    }),
    D.ability("A","",{}),D.ability("B","",{}),D.ability("C","",{}),
    D.procedure("Path","",{}),
},{D.route("Choose",1,"Path")})
assert(valid,errors[1] and errors[1].message)
for _,w in ipairs(warnings) do error(w.code.." "..w.operation) end
for _,body in ipairs({
    {a.finish()},
    {a.finish({op="not"})},
    {a.finish(a.invoke("Bad"))},
    {a.require_available(true,"no"),a.finish(true)},
    {a.finish(a.invoke("Absent"))},
    {a.guard(true,"no")},
}) do
    local ok,failures,findings=check({query(body)})
    C.equal("invalid body",ok,false)
    C.equal("admission error",#failures>0,true)
    C.equal("no speculative findings",#findings,0)
end
local ok,_,issues=check({query({a.finish()},"void")})
C.equal("void admitted",ok,true)
C.equal("no predicate",#issues,0)

-- A literal route and a query before-rule form one eager dependency.
-- A computed key with the same alternatives can still choose a base case.
local function cycle(key)
    local book={entities={{id=1}},definitions={
        D.query("Start","","bool",a.dispatch("Check",key)),
        D.query("Base","","bool",true),D.query("Answer","","bool",true),
    },routes={D.route("Check",1,"Base"),D.route("Check",2,"Answer")},
    rules={D.rule("before","AskAgain","Answer",{a.discard(a.invoke("Start"))})}}
    local accepted,_,warnings=S.check(arg[1],book)
    assert(accepted)
    return warnings
end
local path=cycle(2)
assert(#path==1 and path[1].code=="logic.query_cycle")
assert(table.concat(path[1].path,"/")=="Start/Answer/Start")
assert(#cycle(1)==0 and #cycle(a.add(0,1))==0)

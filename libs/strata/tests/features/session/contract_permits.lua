-- A synchronous eligibility check must use the real body without leaving
-- its writes, decisions, random draws or queued work in the caller.
local Strata = require("strata")
local S,a = Strata.Std,Strata.Std.Author
local owner = a.ref(1)
local value = a.get(owner,"value")
local draw = a.sample(1,1000000)
local try = a.permits("Change",a.arg("accept"))
local game = {entities={{id=1},{id=2}},fields={{"value","int",0},{"pick","int",1}},definitions={
    S.Query("QueueSize","","int",a.queued()),
    S.Procedure("Later","",{}),
    S.Procedure("Change","accept:bool",{
        a.set(owner,"value",a.add(value,1)),
        a.set(owner,"pick",draw),
        a.queue(owner,"Later"),
        a.guard(a.arg("accept"),"refused"),
    }),
    S.Query("Can","accept:bool","bool",try),
    S.Command("Act","accept:bool",{
        a.set(owner,"value",3),
        a.guard(try,"cannot act"),
        a.set(owner,"pick",draw),
    }),
    S.Command("Control","",{a.set(owner,"pick",draw)}),
    S.Procedure("Ask","",{a.discard(a.choose("pick",owner,a.list(owner)))}),
    S.Procedure("Nested","",{
        a.guard(a.permits("Change",true),"expected success"),
        a.guard(a.negate(a.permits("Change",false)),"expected refusal"),
        a.guard(a.eq(value,0),"leaked change"),
    }),
    S.Query("NestedCheck","","bool",a.permits("Nested")),
    S.Procedure("Exhaust","",{a.times(65536,{a.discard(1)})}),
    S.Query("OverBudget","","bool",a.permits("Exhaust")),
    S.Query("Suspending","","bool",a.permits("Ask")),
}}
local s = Strata.open(arg[1],game)
local before = s:save()
assert(s:query(1,"Can",{true})==1 and s:query(1,"Can",{false})==0)
assert(s:query(1,"NestedCheck",{})==1)
assert(not pcall(s.query,s,1,"Suspending",{}))
local worked,errorMessage = pcall(s.query,s,1,"OverBudget",{})
assert(not worked and errorMessage:find("execution budget exhausted",1,true))
assert(s:save()==before)
local control = s:fork()
assert(control:submit(1,"Control",{}))
local ok,why = s:submit(1,"Act",{false})
assert(not ok and why=="cannot act" and s:save()==before)
assert(s:submit(1,"Act",{true}))
for _,view in ipairs({s,s:replay(),s:restore(s:save())}) do
    assert(view:get(1,"value")==3 and view:get(1,"pick")==control:get(1,"pick"))
    assert(view:query(1,"QueueSize",{})==0 and #view:events("Change")==0 and not view:pending(1))
end

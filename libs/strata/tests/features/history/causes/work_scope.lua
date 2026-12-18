-- An occurrence can cross multiple chains and a suspended decision. Only a
-- nested resolution or an interrupt changes which work owns a fact.
local a=require("lua.author")
local D=require("lua.standard.definition")
local engine=require("lua.strata")
local w=a.arg("work")
local step=a.invoke("Step")
local s=engine.open(arg[1],{entities={{id=1}},definitions={
    D.command("Push","",{},"event",a.enqueue(a.actor(),"Outer")),
    D.command("Copy","work:event",{},"event",a.copy_at(w)),
    D.command("Next","work:event",{a.resolve_at(w)}),
    D.interrupt("Other","",{step}),
    D.fact("Observed","owner:event"),
    D.query("Work","event:event","event",a.work_of(a.arg("event"))),
    D.scope(D.procedure("Step","",{a.emit("Observed",a.work_of(a.anchor()))}),"chain"),
    D.procedure("Inner","",{
        step,a.guard(a.eq(a.prompt("allow",a.actor(),0,1),1),"retry"),step,
    }),
    D.scope(D.procedure("Outer","",{
        step,a.let("child",a.enqueue(a.actor(),"Inner")),a.resolve_at(a.var("child")),step,
    }),"chain"),
}})
local function check(index,expected)
    local fact=assert(s:events("Observed")[index])
    local row=s:entry(s:position(fact))
    assert(row.args[1]==expected and s:work_of(fact)==expected)
    assert(s:query(1,"Work",{fact})==expected)
    local context=s:context(fact)
    assert(context.work==expected and context.packet==expected)
    return context.chain
end
local original=assert(s:submit(1,"Push",{}))
local copy=assert(s:submit(1,"Copy",{original}))
assert(s:work_of(copy)==0 and s:work_of(0)==0 and not pcall(s.work_of,s,1))
assert(s:submit(1,"Next",{copy}))
local chain=check(1,copy)
local nested=s:work_of(s:events("Observed")[2])
assert(nested~=0 and nested~=copy and nested~=original and check(2,nested)~=chain)
assert(s:packet_of(nested)==nested and s:packet_of(original)==original)
assert(s:work_of(nested)==copy and s:work_state(nested).status=="suspended")
assert(s:submit(1,"Other",{}))
check(3,0)
local paused=s:save()
s=s:restore(paused)
assert(not s:answer(1,s:pending(1),0) and s:save()==paused)
assert(s:answer(1,s:pending(1),1))
check(4,nested)
assert(check(5,copy)~=chain)
assert(s:work_state(original).status=="pending")
for _,id in ipairs({copy,nested}) do
    local state=s:work_state(id)
    assert(s:work_of(state.transition)==id and s:work_of(state.completion)==id)
end
assert(s:save()==s:replay():save())

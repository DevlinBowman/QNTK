-- Interrupt a choice with a second private decision. Preserve both continuations and transfer only on consent.
local S = require("lua.strata")
local D = require("lua.standard.definition")
local a = require("lua.author")
local x,y=a.ref(1),a.ref(2)
local spec={
    entities={{id=1},{id=2},{id=3}},fields={{"chosen","ref",1}},
    definitions={
        D.command("Select","",{a.set(a.actor(),"chosen",a.choose("subject",x,a.list(y,a.ref(3))))}),
        D.interrupt("Volunteer","",{
            a.guard(a.eq(a.actor(),y),"only volunteer"),
            a.let("accept",a.prompt("consent",x,0,1)),
            a.when(a.eq(a.var("accept"),1),{a.transfer(a.actor())}),
        }),
        D.interrupt("Remove","who:ref",{a.retire(a.arg("who"))}),
    },
}
local s=S.open(arg[1],spec)
assert(s:submit(1,"Select",{}))
local prior=s:pending(1)
assert(s:submit(2,"Volunteer",{}))
local request=s:pending(1)
assert(request.name=="consent" and not s:pending(2))
prior.revision=request.revision
assert(not s:answer(1,prior,2))
assert(not s:submit(1,"Remove",{3}) and not s:submit(1,"Remove",{1}))
local no=s:fork()
assert(no:answer(1,request,0) and no:pending(1).id==prior.id)
s=S.open(arg[1],spec):restore(s:save())
assert(s:answer(1,request,1) and not s:pending(1))
assert(s:pending(2).id==prior.id and s:answer(2,s:pending(2),3))
assert(s:get(1,"chosen")==3 and s:get(2,"chosen")==1)
assert(s:replay():save()==s:save() and not s:answer(1,request,1))

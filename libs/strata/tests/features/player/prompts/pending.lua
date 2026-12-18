-- A suspended operation keeps its actor, captured roll and nested loop after its decision changes hands.
local Session = require("lua.strata")
local a = require("lua.author")
local hero, other, choice = a.ref(1), a.ref(2), a.var("choice")
local spec = {
    seed = 73,
    fields = {{"coins","int",5}, {"total","int",0}, {"eligible","bool",true}},
    entities = {{id=1}, {id=2}, {id=3, eligible=false}},
    expose = {coins="self",total="*"},
    definitions = {
        {kind="procedure",name="Pick",result="int",body={
            a.let("roll",a.sample(2,12)),
            a.let("choice",a.choose("recipient",a.actor(),
                a.filter(a.entities(),"unit",a.get(a.var("unit"),"eligible")))),
            a.set(choice,"total",a.add(a.get(choice,"total"),a.var("roll"))),
            a.finish(a.var("roll")),
        }},
        {kind="command",name="Start",result="int",body={
            a.set(a.actor(),"coins",a.sub(a.get(a.actor(),"coins"),1)),
            a.each(a.list(hero,other),"recipient",{
                a.let("n",a.invoke("Pick")),
                a.guard(a.lt(0,a.var("n")),"invalid roll"),
            }),
            a.finish(a.get(a.actor(),"coins")),
        }},
        {kind="interrupt",name="TransferPendingEffect",params="next:ref",body={
            a.guard(a.eq(a.actor(),a.chooser()),"wrong controller"),
            a.transfer(a.arg("next")),a.finish(),
        }},
    },
}
local s = Session.open(arg[1], spec)
assert(s:submit(1,"Start",{}))
assert(s:project(2,1,"coins")==nil and s:project(1,1,"coins")==4)
assert(not s:pending(2) and not s:submit(1,"Start",{}))
local old = s:pending(1)
assert(table.concat(old.choices,",")=="1,2")
assert(not s:submit(2,"TransferPendingEffect",{2}))
assert(s:submit(1,"TransferPendingEffect",{2}))
local current = s:pending(2)
assert(current.id==old.id and not s:pending(1))
assert(not s:answer(1,old,1) and not s:answer(1,current,1))
assert(not s:answer(2,current,3))
local saved = s:save()
assert(not pcall(s.restore,s,saved:sub(1,-3)))
local different = {entities={{id=1}}, definitions={}}
assert(not pcall(s.restore,Session.open(arg[1],different),saved))
s = Session.open(arg[1],spec):restore(saved)
assert(s:save() == saved)
local preview = s:fork()
assert(preview:answer(2,current,2))
assert(s:get(2,"total")==0)
assert(s:answer(2,current,2))
assert(s:get(2,"total")==preview:get(2,"total"))
assert(s:answer(1,s:pending(1),1)==4)
assert(s:get(1,"coins")==4 and s:get(1,"total")>=2)
local replayed = s:replay()
assert(replayed:size()==s:size())
for i=1,s:size() do
    local x,y = s:entry(i), replayed:entry(i)
    assert(x.name==y.name and x.after==y.after and x.parent==y.parent and x.actor==y.actor)
end

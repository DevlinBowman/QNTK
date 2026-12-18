-- Exercise location constraints below the game API, including rollbacks at a resumed write.
local S=require("lua.strata")
local a=require("lua.author")
local D=require("lua.standard.definition")
local field=require("lua.standard.membership.field")
local x,y=a.ref(1),a.ref(2)
local game={entities={{id=1},{id=2,tracked=true,arena=true}},fields={
    field("hand",{exclusive="Location"}),{"arena","bool",false,claim="Location"},
    {"tracked","bool",false,requires="Location"},
},definitions={
    D.command("BadBounds","",{a.let("n",a.prompt("number",x,3,2))}),
    D.command("Lose","",{a.set(y,"arena",false)}),
    D.command("Double","",{a.set(x,"hand",a.list(y))}),
    D.command("Batch","",{a.batch({a.set(x,"hand",a.list(y)),a.set(x,"arena",true)})}),
    D.command("Move","",{a.batch({a.set(x,"hand",a.list(y)),a.set(y,"arena",false)})}),
    D.command("Pause","",{a.let("target",a.choose("target",x,a.list(y))),a.set(a.var("target"),"arena",true)}),
    D.command("Empty","",{a.let("target",a.choose("target",x,a.empty()))}),
}}
local s=S.open(arg[1],game)
local saved=s:save()
assert(not s:submit(1,"BadBounds",{}) and s:diagnostic().code=="choice.bounds")
assert(not s:submit(1,"Move",{},1) and s:diagnostic().code=="input.stale")
for _,name in ipairs({"Lose","Double","Empty"}) do
    assert(not s:submit(1,name,{}) and s:save()==saved)
    local d=s:diagnostic()
    assert(d.operation==name and d.outcome=="rolled_back" and d.revision==0)
    if name=="Empty" then
        assert(d.code=="choice.empty" and d.minimum==1 and d.eligible==0 and d.chooser==1)
    else
        assert(d.constraint=="Location" and d.subject==2 and d.current=="arena")
        assert(name=="Lose" and d.code=="membership.missing" or d.proposed=="hand")
    end
end
assert(not s:submit(1,"Batch",{}) and s:save()==saved)
assert(s:diagnostic().batch==1 and s:diagnostic().current=="arena" and s:diagnostic().owner==2)
assert(s:diagnostic().proposed=="hand" and s:diagnostic().proposed_owner==1)
local before=s:diagnostic()
local probes=s:probe(1,{{command="Double"},{command="Move"},{command="Empty"}})
assert(probes[1].diagnostic.code=="membership.conflict" and probes[2].ok)
assert(probes[3].diagnostic.code=="choice.empty" and s:diagnostic().attempt==before.attempt)
assert(s:submit(1,"Move",{}) and not s:diagnostic() and s:submit(1,"Pause",{}))
s=s:restore(s:save())
local pending=s:pending(1)
assert(not s:answer(1,pending,1) and s:diagnostic().code=="input.not_offered")
assert(not s:answer(1,pending,2) and s:diagnostic().current=="hand")
assert(s:pending(1).id==pending.id and s:save()==s:replay():save())
game.entities[2].arena=false
assert(not pcall(S.open,arg[1],game))
assert(S.last_diagnostic(arg[1]).code=="membership.missing")

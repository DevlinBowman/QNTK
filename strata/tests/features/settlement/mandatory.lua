-- An unavailable treatment must never abandon running settlement state. An
-- Ability invoked inside a treatment still handles its own ordinary failure.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard")
local engine=require("lua.strata")
local root=a.ref(1)

local function run(item)
    return {
        a.invoke("Optional"),
        a.set(item,"due",false),
        a.let("ready",false),
        a.when(a.get(root,"ask"),{
            a.assign("ready",a.eq(a.prompt("ready",root,0,1),1)),
        }),
        a.invoke("Complete",a.var("ready")),
    }
end
local rule=S.Consequence{
    when=function(item) return a.get(item,"due") end,
    treatments={{name="Finish",where=function() return true end,apply=run}},
}
local book=D.compose({
    fields={{"due","bool",false},{"ask","bool",false},{"value","int",0}},entities={{id=1}},
    definitions={
        D.command("Swap","ask:bool",{
            a.atomic({
                a.set(root,"value",42),
                a.when(a.arg("ask"),{a.invoke("Inspect")}),
                a.discard(a.forced(a.prompt("unique",root,1,1))),
                a.set(root,"value",2),
            }),
            a.invoke("Inspect"),
        }),
        D.procedure("Inspect","",{a.discard(a.prompt("inspect",root,0,1))}),
        D.command("Run","ask:bool",{a.set(root,"ask",a.arg("ask")),a.invoke("Outer")}),
        D.ability("Outer","",{a.invoke("Apply")}),
        D.export(D.procedure("Apply","",{
            a.set(root,"due",true),a.invoke("Cleanup",a.list(root)),a.set(root,"value",1),
        })),
        D.ability("Optional","",{a.require_available(false,"optional action unavailable")}),
        D.procedure("Complete","ready:bool",{a.require_available(a.arg("ready"),"cannot complete")}),
    },
},S.Settlement.define("Cleanup",{scope=root,consequence=rule}))

local s=engine.open(arg[1],book)
local branch=s:fork()
local before=s:save()
assert(not branch:submit(1,"Swap",{1}) and branch:save()==before)
assert(branch:submit(1,"Swap",{0}) and branch:get(1,"value")==2)
assert(branch:pending(1).name=="inspect" and branch:answer(1,branch:pending(1),1))
assert(branch:save()==branch:replay():save())
local ok,why=s:submit(1,"Run",{0})
assert(not ok and why=="cannot complete" and s:save()==before)
assert(s:submit(1,"Run",{1}) and s:query(1,"Cleanup.busy",{})==1)
s=s:restore(s:save())
local waiting=s:save()
ok,why=s:answer(1,s:pending(1),0)
assert(not ok and why=="cannot complete" and s:save()==waiting)
assert(s:answer(1,s:pending(1),1))
assert(s:query(1,"Cleanup.busy",{})==0 and s:get(1,"value")==1)
assert(#s:events("Outer")==1 and #s:events("Optional")==0)
assert(#s:events("Cleanup.settled")==1 and s:save()==s:replay():save())

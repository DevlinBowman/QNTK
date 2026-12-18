-- Read only direct child completions of a selected caller, even when a
-- listener and a nested operation call the same definition.
local a=require("lua.author")
local D=require("lua.standard.definition")
local engine=require("lua.strata")
local function measure(n) return a.discard(a.invoke("Measure",n)) end
local caller,through=a.arg("caller"),a.arg("through")
local value=a.event_result("Measure",a.var("receipt"))
local spec={
    entities={{id=1}},
    definitions={
        D.fact("Mark",""),
        D.procedure("Measure","n:int",{},"int",a.arg("n")),
        D.procedure("Another","",{measure(9)}),
        D.procedure("Collect","",{measure(2),a.invoke("Another"),a.emit("Mark"),measure(3)}),
        D.command("Build","ok:bool",{a.invoke("Collect"),a.guard(a.arg("ok"),"rollback")}),
        D.command("Review","caller:event",{
            a.results("Measure","receipt",caller,a.cursor(),{
                a.guard(a.eq(value,a.prompt("value",a.actor(),0,9)),"incorrect"),
                measure(6),
            }),
        }),
        {kind="query",name="Read",params="caller:event through:event",result="int",body={
            a.let("sum",0),
            a.results("Measure","receipt",caller,through,{a.assign("sum",a.add(a.var("sum"),value))}),
            a.finish(a.var("sum")),
        }},
    },
    rules={
        D.rule("after","Side","Mark",{measure(7)}),
        D.rule("after","Extra","Collect",{measure(5)}),
    },
}
local s=engine.open(arg[1],spec)
local initial=s:save()
assert(not s:submit(1,"Build",{false}) and s:save()==initial)
assert(s:submit(1,"Build",{true}))
local finish=s:events("Collect")[1]
local start=s:event(s:entry(s:position(finish)).parent)
local mark=s:events("Mark")[1]
local function check(branch)
    for _,id in ipairs({start,finish}) do
        assert(branch:query(1,"Read",{id,mark})==2)
        assert(branch:query(1,"Read",{id,branch:event()})==5)
    end
    assert(not pcall(branch.query,branch,1,"Read",{mark,branch:event()}))
end
check(s)
assert(s:submit(1,"Review",{finish}) and s:answer(1,s:pending(1),2))
s=s:restore(s:save())
assert(s:answer(1,s:pending(1),3) and not s:pending(1))
check(s:fork())
check(s:replay())
assert(s:save()==s:replay():save())

-- A trusted rule can finish the current Ability successfully, including inside
-- a loop. It must preserve host cleanup, attempt isolation and normal history.
local S=require("lua.strata")
local a=require("lua.author")
local D=require("lua.standard.definition")
local function add(n)
    return a.set(a.actor(),"score",a.add(a.get(a.actor(),"score"),n))
end
local game={
    entities={{id=1}},fields={{"score","int",0}},
    definitions={
        D.export(D.procedure("Apply","",{
            add(1),a.finish_abilities(),a.discard(a.prompt("cleanup",a.actor(),0,1)),add(2),
        },"int",1)),
        D.export(D.procedure("Pause","",{a.discard(a.prompt("next",a.actor(),0,1))})),
        D.procedure("Refuse","",{a.finish_abilities(),a.deny("no")}),
        D.export(D.procedure("Trial","",{a.discard(a.attempt("Refuse")),add(4)})),
        D.ability("Run","",{
            a.invoke("Trial"),a.invoke("Pause"),
            a.times(10000,{a.discard(a.invoke("Apply"))}),a.invoke("Pause"),
        }),
        D.command("Start","",{a.invoke("Run"),add(8)}),
    },
    rules={D.rule("after","Cleanup","Apply",{add(16)})},
}
local s=S.open(arg[1],game)
assert(s:submit(1,"Start",{}) and s:get(1,"score")==4)
s=s:restore(s:save())
assert(s:answer(1,assert(s:pending(1)),1))
assert(s:pending(1) and s:get(1,"score")==5)
s=s:restore(s:save())
assert(s:answer(1,assert(s:pending(1)),1))
assert(not s:pending(1) and s:get(1,"score")==31 and #s:events("Run")==1)
assert(s:save()==s:replay():save())
table.insert(game.definitions,D.ability("Unauthorized","",{a.finish_abilities()}))
local ok,why=pcall(S.open,arg[1],game)
assert(not ok and tostring(why):find("ability cannot use finish_abilities",1,true))

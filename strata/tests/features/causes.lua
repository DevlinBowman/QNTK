-- Distinguish an invocation's original request, applied amount and descendant fact across a second unlike action.
local a = require("lua.author")
local D = require("lua.standard.definition")
local H = require("lua.standard.history")
local S = require("lua.strata")
local hero = a.ref(1)
local amount = a.arg("amount")
local score = a.get(hero,"score")
local witness = a.history("Earned",2)
local spec = {
    entities={{id=1},{id=2}},fields={{"score","int",0},{"label","int",0}},
    definitions={
        D.procedure("Award","amount:int",{
            a.set(hero,"score",a.add(score,amount)),a.emit("Earned",amount),
        },"int",score),
        D.procedure("Reset","",{a.set(hero,"score",0)}),
        D.fact("Earned","amount:int"),
        D.command("Win","",{a.discard(a.invoke("Award",6))}),
        D.command("Lose","",{a.invoke("Reset")}),
        D.command("RepeatLastAction","",H.repeat_latest({"Award","Reset"})),
        D.query("Unrelated","","event",a.ancestor("Reset",witness)),
        D.query("Requested","","int",a.event_arg("Award",a.ancestor("Award",witness),"amount")),
        D.query("Applied","","int",a.event_arg("Earned",witness,"amount")),
        D.query("Result","","int",a.event_result("Award",a.history("Award",2))),
        D.command("CopySelectedProperties","",{H.copy_at(witness,hero,a.ref(2),{"score"})}),
        D.command("Wrong","",{a.again("Reset",a.history("Award"))}),
    },
    rules={D.rule("before","Tax","Award",{a.amend("amount",a.sub(amount,1))})},
}
local s=S.open(arg[1],spec)
assert(not s:submit(1,"RepeatLastAction",{}))
assert(s:submit(1,"Win",{}) and s:submit(2,"RepeatLastAction",{}))
assert(s:query(1,"Unrelated",{})==0)
assert(s:get(1,"score")==9 and s:query(2,"Requested",{})==6)
assert(s:query(2,"Applied",{})==5 and s:query(2,"Result",{})==5)
assert(not s:submit(1,"Wrong",{}))
assert(s:submit(1,"Lose",{}) and s:submit(1,"RepeatLastAction",{}))
assert(s:get(1,"score")==0)
assert(s:submit(1,"CopySelectedProperties",{}) and s:get(2,"score")==5)
local repeats=0
for i=1,s:size() do
    local row=s:entry(i)
    if row.kind=="repeat" then
        repeats=repeats+1
        local ref=s:entry(row.reference)
        assert(ref.kind=="finish" and ref.name==row.name)
    end
end
assert(repeats==2 and s:save()==s:replay():save())

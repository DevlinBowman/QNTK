-- A denied effect keeps the earlier cost and reason. A structural failure rejects the whole input.
local S = require("lua.strata")
local a = require("lua.author")
local D = require("lua.standard.definition")
local actor,n = a.actor(),a.arg("n")
local function add(x) return a.set(actor,"value",a.add(a.get(actor,"value"),x)) end
local spec = {
    fields={{"value","int",0}},entities={{id=1}},definitions={
        D.query("Quoted","n:int","int",a.add(0,n)),
        D.procedure("Deposit","n:int",{
            add(a.invoke("Quoted",n)),a.when(a.lt(10,n),{a.deny("limit")}),a.guard(a.lt(0,n),"invalid amount"),
        }),
        D.command("Buy","n:int",{add(-1)},"bool",a.attempt("Deposit",n)),
        D.procedure("Double","n:int",{add(a.mul(n,2))}),
        D.command("Issue","n:int",{a.queue(actor,"Deposit",n)}),
        D.command("Rewrite","",{
            a.guard(a.matching("Deposit"),"ineligible"),
            a.guard(a.lt(0,a.pending("Deposit","n")),"invalid proposal"),
            a.rewrite("Deposit","Double"),a.resolve(),
        }),
    },
}
local s=S.open(arg[1],spec)
assert(s:submit(1,"Buy",{11})==0 and s:get(1,"value")==-1)
local denied=s:entry(s:size()-1)
assert(denied.kind=="denied" and denied.member=="limit")
local old=s:save()
assert(not s:submit(1,"Buy",{0}) and s:save()==old)
assert(s:submit(1,"Buy",{2})==1 and s:get(1,"value")==0)
assert(s:submit(1,"Issue",{4}))
assert(s:submit(1,"Rewrite",{}) and s:get(1,"value")==8)
assert(s:replay():save()==s:save())

-- Attribute nested and deferred losses to one invocation, excluding unrelated actions and historical reads.
local a=require("lua.author")
local D=require("lua.standard.definition")
local H=require("lua.standard.history")
local S=require("lua.strata")
local first,second=a.ref(1),a.ref(2)
local function caused(_,pos) return a.caused_by(pos,a.arg("root")) end
local function amount(field) return field("amount") end
local defs={
    D.fact("Loss","who:ref amount:int"),
    D.fact("Boundary",""),
    D.procedure("Deferred","",{a.emit("Loss",second,3)}),
    D.command("Ability","",{a.emit("Loss",first,2),a.queue(first,"Deferred")}),
    D.command("Other","",{a.emit("Loss",second,a.last("Loss","amount"))}),
    D.command("Settle","",{a.resolve()}),
    D.command("Reset","",{a.emit("Boundary")}),
    D.command("Abort","",{a.emit("Loss",second,100),a.guard(false,"abort")}),
    D.command("Iterate","",{
        a.events("Loss","p",a.history("Boundary"),a.cursor(),{
            a.emit("Loss",first,a.prompt("again",first,1,1)),
        }),
    }),
    H.query("Total","root:event",{event="Loss",reduce="sum",where=caused,value=amount}),
    H.query("Who","root:event",{event="Loss",reduce="distinct",where=caused,
        value=function(field) return field("who") end}),
    H.query("InWindow","start:event stop:event",{event="Loss",reduce="count",since=a.arg("start"),
        through=a.arg("stop"),where=function(_,pos) return a.eq(a.publisher(pos),a.id(second)) end}),
    H.query("First","",{event="Loss",reduce="first"}),
    H.query("Recent","",{event="Loss",since=a.history("Boundary"),reduce="last"}),
}
local spec={entities={{id=1},{id=2}},definitions=defs,rules={
    D.rule("after","Splash","Loss",{
        a.when(a.eq(a.arg("amount"),2),{a.emit("Loss",first,4)}),
    }),
}}
local s=S.open(arg[1],spec)
assert(s:query(1,"First",{})==0)
assert(s:submit(1,"Ability",{}))
local root=s:event()
assert(s:query(1,"Total",{root})==6 and s:query(1,"First",{})==s:event(2))
assert(not s:submit(1,"Abort",{}) and s:submit(2,"Other",{}))
assert(s:submit(2,"Settle",{}))
local endPos=s:event()
local saved=s:save()
assert(s:query(1,"Total",{root})==9 and s:query(1,"Total",{s:event(1)})==9)
assert(table.concat(s:query_items(1,"Who",{root}),",")=="1,2")
assert(s:query(1,"InWindow",{root,endPos})==2)
assert(not pcall(s.query,s,1,"InWindow",{endPos,root}) and s:save()==saved)
assert(s:submit(1,"Reset",{}) and s:query(1,"Recent",{})==0)
assert(s:submit(1,"Other",{}) and s:submit(1,"Other",{}))
assert(s:submit(1,"Iterate",{}))
assert(s:answer(1,s:pending(1),1))
s=s:restore(s:save())
assert(s:answer(1,s:pending(1),1) and not s:pending(1))
assert(s:position(s:query(1,"Recent",{}))>s:position(endPos) and s:save()==s:replay():save())

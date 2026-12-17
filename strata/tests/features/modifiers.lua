-- Compare live projections, amendments and consumable replacements under denial, rollback and replay.
local a=require("lua.author")
local D=require("lua.standard.definition")
local W=require("lua.standard.watch")
local M=require("lua.standard.modifiers")
local S=require("lua.strata")
local x,y=a.ref(1),a.ref(2)
local n=a.arg("amount")
local layers={
    {kind=1,operation="add",where=function(grant)
        return a.get(a.get(grant,"source"),"near")
    end},
    {kind=2,operation="multiply"},
    {kind=3,operation="min"},
}
local replace={
    {kind=4,operation="set",consume=true,where=function(_,value) return a.lt(9,value) end},
    {kind=5,operation="add",consume=true,where=function(_,value) return a.eq(value,1) end},
}
assert(not pcall(M.query,"Spend","amount:int","int",y,n,replace))
local defs={
    D.command("Grant","kind:int power:int uses:int",{},"ref",
        a.invoke("Bind",a.arg("kind"),x,y,a.arg("uses"),0,a.arg("power"))),
    D.command("Far","",{a.set(x,"near",false)}),
    M.query("Quote","amount:int","int",y,n,layers),
    M.procedure("Replace","amount:int","int",y,n,replace),
    D.procedure("Hit","amount:int deny:bool",{
        a.set(y,"printed",a.original("amount")),
        a.set(y,"actual",a.invoke("Replace",n)),
        a.when(a.arg("deny"),{a.deny("blocked")}),
    }),
    D.command("Try","amount:int deny:bool",{},"bool",a.attempt("Hit",n,a.arg("deny"))),
}
local spec=D.compose({entities={{id=1},{id=2}},definitions=defs,
    fields={{"near","bool",true},{"printed","int",0},{"actual","int",0}},
    rules={M.amend("Adjust","Hit","amount",y,layers)}},W.library(1))
local s=S.open(arg[1],spec)
local function grant(kind,power,uses) return assert(s:submit(1,"Grant",{kind,power,uses or 0})) end
grant(3,15)
grant(2,2)
grant(1,2)
assert(s:query(1,"Quote",{4})==12 and s:query(1,"Quote",{7})==15)
local far=s:fork()
assert(far:submit(1,"Far",{}) and far:query(1,"Quote",{4})==8)
local first=grant(4,1,1)
local second=grant(4,8,1)
local last=grant(5,4,1)
assert(s:submit(1,"Try",{4,true})==0 and s:get(2,"actual")==0)
assert(s:get(first,"uses")==1 and s:get(last,"uses")==1)
assert(s:submit(1,"Try",{4,false})==1 and s:get(2,"actual")==5 and s:get(2,"printed")==4)
assert(s:get(second,"uses")==1 and s:submit(1,"Try",{4,false})==1 and s:get(2,"actual")==8)
assert(s:submit(1,"Try",{4,false})==1 and s:get(2,"actual")==12)
assert(s:replay():save()==s:save())

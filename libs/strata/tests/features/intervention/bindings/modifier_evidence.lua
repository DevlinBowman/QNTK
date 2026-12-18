-- A quote may depend on the running total. Preserve exactly the contributors
-- that changed it, even if the payment itself removes all of those grants.
local engine=require("lua.strata")
local a=require("lua.author")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local S=require("lua.standard")
local P=S.Payment
local one=a.ref(1)
local price=S.Modifiers.define("Price",{
    params="buyer:ref n:int",target=a.arg("buyer"),base=a.arg("n"),
    layers={
        {kind=1,operation="add",where=function(item)
            return a.get(a.get(item,"source"),"active")
        end},
        {kind=2,operation="min",where=function(_,current) return a.lt(5,current) end},
        {kind=3,operation="max"},
    },
})
local n,credits=a.arg("n"),a.get(one,"credits")
local plan=P.All{payer=one,source=one,terms={
    P.Resource{operation="Spend",subject=one,amount=n,balance=credits,minimum=0,
        adjust=function(base) return price.quote(one,base) end},
}}
plan.params="n:int"
local spec=D.compose({
    fields={{"credits","int",0},{"active","bool",true},{"fail","bool",false}},
    entities={{id=1,credits=7},{id=2}},
    definitions={
        D.command("Check","n:int",{},"bool",a.invoke("Buy.allowed",n)),
        D.command("BuyNow","n:int",{a.invoke("Buy",n)}),
        D.command("Grant","k:int power:int",{},"ref",
            a.invoke("Bind",a.arg("k"),a.ref(2),one,0,0,a.arg("power"))),
        D.command("Disable","",{a.set(a.ref(2),"active",false)}),
        D.command("Reject","",{a.set(one,"fail",true)}),
        D.procedure("Spend","buyer:ref n:int",{
            a.set(one,"credits",a.sub(credits,n)),
            a.guard(a.negate(a.get(one,"fail")),"late rejection"),
        }),
    },
    rules={D.rule("after","RemoveTerms","Payment.opened",{S.Bindings.release(a.ref(2))})},
},S.Bindings.library(1),P.library({"Spend"}),price,R.action("Buy",plan))

local s=engine.open(arg[1],spec)
local function grant(k,power) return assert(s:submit(1,"Grant",{k,power})) end
local floor=grant(3,3)
local cap=grant(2,4)
local first=grant(1,-2)
local noop=grant(1,0)
local second=grant(1,-1)
local key=s:record("Modifier","Price").contributors
local function check(session,base,total,ids)
    local before=session:save()
    assert(session:query(1,"Price",{1,base})==total)
    assert(table.concat(session:query_items(1,key,{1,base}),",")==table.concat(ids,","))
    assert(session:query(1,"Buy.allowed",{base})==(total<=session:get(1,"credits") and 1 or 0))
    assert(session:save()==before)
end
check(s,4,3,{first,second,floor})
check(s,8,5,{first,second})
check(s,9,4,{first,second,cap})
-- Inspect a query from a trusted command to see which operations it invokes.
local preview=s:fork()
assert(preview:submit(1,"Check",{9})==1)
assert(#preview:events("Price")==1 and #preview:events("Price.contributors")==0)
local inactive=s:fork()
assert(inactive:submit(1,"Disable",{}))
check(inactive,8,4,{cap})
local fail=s:fork()
assert(fail:submit(1,"Reject",{}))
local before=fail:save()
local ok,reason=fail:submit(1,"BuyNow",{9})
assert(not ok and reason=="late rejection" and fail:save()==before and fail:get(noop,"strength")==0)
check(fail,9,4,{first,second,cap})
for _,base in ipairs({3,9}) do
    local branch=s:fork()
    assert(branch:submit(1,"BuyNow",{base}))
    branch=branch:restore(branch:save())
    assert(not pcall(branch.get,branch,first,"strength"))
    local bill=P.inspect(branch,1,branch:events("Payment.opened")[1])
    assert(#branch:events("Price.contributors")==1)
    local line=assert(bill.adjustments[1])
    local expected=base==3 and floor or cap
    assert(line.base==base and line.amount==bill.lines[1].amount)
    assert(line.amount==(base==3 and 3 or 4))
    assert(table.concat(line.contributors,",")==table.concat({first,second,expected},","))
    assert(#line.changes==3,#line.changes)
    local totals={base,base-2,base-3,line.amount}
    for index,change in ipairs(line.changes) do
        assert(change.binding==line.contributors[index])
        assert(change.before==totals[index] and change.after==totals[index+1])
        local layer=index<3 and 1 or (base==3 and 3 or 2)
        assert(change.layer==layer)
    end
    check(branch,9,9,{})
    assert(branch:save()==branch:replay():save())
end

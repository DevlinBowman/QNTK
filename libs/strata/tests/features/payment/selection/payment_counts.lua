-- Reserve runtime quantities across overlapping pools. A method may be
-- waived or required at most once, independent of its current readiness.
local S=require("lua.strata")
local std=require("lua.standard")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local a=require("lua.author")
local P=std.Payment
local one,two,three,four,five=a.ref(1),a.ref(2),a.ref(3),a.ref(4),a.ref(5)
local function choose(items,n)
    return P.Selection{subject=one,operation="Return",amount=n,candidates=items}
end
local stamp=P.Operation{subject=one,operation="Stamp",amount=1,
    adjust=function() return a.arg("stamps") end,ready=a.negate(a.get(one,"stamped"))}
local params="items:int stamps:int"
local plan=P.All{payer=one,source=one,terms={
    choose(a.list(two,three,two,four,five),a.arg("items")),choose(a.list(two,three),2),stamp,
}}
plan.params=params
local book=D.compose({
    fields={{"stamped","bool",false},{"returned","bool",false}},
    entities={{id=1},{id=2},{id=3},{id=4},{id=5}},
    definitions={
        D.command("Buy",params,{a.invoke("Checkout",a.arg("items"),a.arg("stamps"))}),
        D.procedure("Stamp","who:ref",{a.set(one,"stamped",true)}),
        D.procedure("Return","who:ref item:ref",{a.set(a.arg("item"),"returned",true)}),
    },
},P.library({"Return","Stamp"}),R.action("Checkout",plan))
local s=S.open(arg[1],book)
local before=s:save()
for _,args in ipairs({{3,1},{2,2},{-1,1},{2147483647,0}}) do
    assert(s:query(1,"Checkout.allowed",args)==0 and not s:submit(1,"Buy",args))
end
assert(s:save()==before and s:submit(1,"Buy",{2,1}))
local first=assert(s:pending(1))
assert(table.concat(first.choices,",")=="4,5" and not s:answer(1,first,2))
assert(s:answer(1,first,5))
assert(#s:events("Payment.opened")==0 and s:get(5,"returned")==0)
s=s:restore(s:save())
local nextPick=assert(s:pending(1))
assert(table.concat(nextPick.choices,",")=="2,3")
assert(s:answer(1,nextPick,3))
local receipt=P.inspect(s,1,s:events("Payment.opened")[1])
assert(#receipt.lines==5 and s:get(1,"stamped")==1)
for i,id in ipairs({5,4,3,2}) do
    local line=receipt.lines[i]
    assert(line.subject==id and line.amount==1 and s:get(id,"returned")==1)
end
assert(s:query(1,"Checkout.allowed",{0,1})==0 and s:query(1,"Checkout.allowed",{0,0})==1)
assert(s:save()==s:replay():save())

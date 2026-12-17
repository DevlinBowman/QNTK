-- Reverse one compound payment, preserving a later spend against the same lots.
-- Require whole-receipt eligibility and atomic compensation in reverse debit order.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local lib=require("lua.standard")
local P=lib.Payment
local a=require("lua.author")
local account,source=a.ref(1),a.ref(2)
local receipt,amount=a.arg("receipt"),a.arg("amount")
local credit=lib.Allocation("Credit",3)
local purchase=P.All{
    payer=account,source=source,terms={
        P.Resource{subject=account,amount=amount,allocation=credit},
        P.Operation{subject=source,ready=true,operation="Stamp"},
    },
}
purchase.params="amount:int"
purchase.public=false

local stamps=a.get(source,"stamps")
local refund=P.reversal("Refund",{
    authorize=function(payer) return a.eq(a.id(a.actor()),payer) end,
    instruments={
        Stamp={
            eligible=function(row) return a.exists(row.subject) end,
            compensate=function(row)
                return {a.set(a.recover(row.subject),"stamps",a.sub(stamps,1)),a.emit("Unstamped",row.event)}
            end,
        },
        ["Credit.debit"]={
            eligible=function(row) return a.exists(row.supplier) end,
            compensate=function(row)
                return {a.guard(a.negate(a.get(source,"blocked")),"late refusal"),a.invoke("Credit.reverse",row.debit)}
            end,
        },
    },
})
local function fund(n)
    return a.discard(a.invoke("Credit.credit",account,n,a.publish("Gift")))
end
local book=D.compose({
    fields={{"stamps","int",0},{"blocked","bool",false}},
    entities={{id=1},{id=2},{id=3}},
    definitions={
        D.fact("Gift",""),D.fact("Unstamped","entry:event"),
        D.command("Fund","",{fund(3),fund(7)}),
        D.command("Buy","amount:int",{a.invoke("Purchase",amount)}),
        D.procedure("Stamp","item:ref",{a.set(source,"stamps",a.add(stamps,1))}),
        D.command("Block","",{a.set(source,"blocked",true)}),
        D.command("Undo","receipt:event",{a.invoke("Refund",receipt)}),
    },
    rules={D.rule("after","NoDoubleSpend","Payment.reversing",{
        a.guard(a.negate(a.invoke("Refund.allowed",receipt)),"reentrant refund"),
    })},
},credit,P.library({"Credit.debit","Stamp"}),R.action("Purchase",purchase),refund)

local s=S.open(arg[1],book)
assert(s:submit(1,"Fund",{}))
assert(s:submit(1,"Buy",{5}) and s:submit(1,"Buy",{2}))
s=s:restore(s:save())
local first=s:query(1,"Payment.by.source",{2,2})
local second=s:query(1,"Payment.by.payer",{1,1})
assert(first~=second and first==s:events("Payment.opened")[1])
local bill=P.inspect(s,1,first)
assert(bill.source==2 and bill.payer==1 and #bill.lines==2 and bill.reversed==0)
assert(bill.lines[1].amount==5 and bill.lines[1].operation=="Credit.debit")
assert(bill.lines[2].operation=="Stamp" and bill.lines[2].subject==2)
local prior=s:save()
for _,invalid in ipairs({0,bill.committed,bill.lines[1].event}) do
    assert(not P.inspect(s,1,invalid) and s:query(1,"Refund.allowed",{invalid})==0)
    assert(not s:submit(1,"Undo",{invalid}) and s:save()==prior)
end
assert(s:query(3,"Refund.allowed",{first})==0 and not s:submit(3,"Undo",{first}))
assert(s:query(1,"Refund.allowed",{first})==1 and s:save()==prior)
local failed=s:fork()
assert(failed:submit(1,"Block",{}))
local closed=failed:save()
local ok,why=failed:submit(1,"Undo",{first})
assert(not ok and why=="late refusal" and failed:save()==closed and failed:get(2,"stamps")==2)
assert(s:probe(1,{{command="Undo",args={first}}})[1].status=="allowed" and s:save()==prior)
assert(s:submit(1,"Undo",{first}))
assert(s:get(2,"stamps")==1 and s:query(1,"Credit.balance",{1})==8)
local reversed=s:events("Credit.reversed")[1]
assert(s:entry(s:position(reversed)).args[1]==bill.lines[1].debit)
assert(s:position(s:events("Unstamped")[1])<s:position(reversed))
s=s:restore(s:save())
assert(P.inspect(s,1,first).reversed~=0 and P.inspect(s,1,second).reversed==0)
assert(not s:submit(1,"Undo",{first}) and s:query(1,"Refund.allowed",{second})==1)
assert(s:submit(1,"Undo",{second}) and s:query(1,"Credit.balance",{1})==10)
assert(s:save()==s:replay():save())

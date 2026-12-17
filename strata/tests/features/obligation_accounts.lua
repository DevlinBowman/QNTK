-- Two commitments and an immediate purchase share one allocation ledger.
-- Assert that reservations, compensation and terminal evidence agree at every edit.
local a=require("lua.author")
local D=require("lua.standard.definition")
local lib=require("lua.standard")
local P=lib.Payment
local units=lib.Allocation("Units",4)
local function contract(name)
    return P.Obligation(name,{
        default=4,allocation=units,
        accept=function(who) return a.get(who,"present") end,
        adjust=function(_,_,_,n) return a.lt(n,12) end,
    })
end
local n,receipt,who=a.arg("n"),a.arg("receipt"),a.arg("who")
local plan=P.All{source=a.actor(),payer=a.actor(),terms={
    P.Resource{subject=a.actor(),amount=n,allocation=units},
    P.Resource{subject=a.actor(),amount=1,allocation=units},
}}
plan.params="n:int"
local purchase=require("lua.standard.rulebook").action("Purchase",plan)
local defs={
    D.command("Abort","receipt:event",{
        a.discard(a.invoke("Rent.settle",receipt)),a.guard(false,"late refusal"),
    }),
    D.command("Buy","n:int",{a.invoke("Purchase",n)}),
    D.command("Fund","n:int",{a.discard(a.invoke("Units.credit",a.actor(),n,a.opening()))}),
    D.command("Spend","n:int",{},"event",a.invoke("Units.debit",a.actor(),n)),
    D.command("Undo","receipt:event",{a.invoke("Units.reverse",receipt)}),
    D.command("Leave","who:ref",{a.set(who,"present",false)}),
    D.command("Retire","who:ref",{a.retire(who)}),
}
for _,name in ipairs({"Rent","Tax"}) do
    local function add(key,params,body,kind,result)
        defs[#defs+1]=D.command(name..key,params,body,kind,result)
    end
    add("Begin","n:int paid:int",{},"event",a.invoke(name..".open",a.actor(),n,a.arg("paid")))
    add("Move","receipt:event who:ref",{a.invoke(name..".transfer",receipt,who)})
    add("Change","receipt:event n:int",{a.invoke(name..".adjust",receipt,n)})
    add("Close","receipt:event",{},"bool",a.invoke(name..".settle",receipt))
end
local s=require("lua.strata").open(arg[1],D.compose({
    fields={{"present","bool",true}},entities={{id=1},{id=2},{id=3},{id=4}},definitions=defs,
},units,contract("Rent"),contract("Tax"),purchase,P.library({"Units.debit"})))
local function balance(session,id,total,reserved)
    assert(session:query(1,"Units.balance",{id})==total)
    assert(session:query(1,"Units.reserved",{id})==reserved)
    assert(session:query(1,"Units.available",{id})==total-reserved)
end
local function bounce(actor,command,args,query)
    local before=s:save()
    if query then assert(s:query(actor,query..".allowed",args)==0) end
    assert(not s:submit(actor,command,args) and s:save()==before)
end
for id,n in ipairs({10,6,5}) do assert(s:submit(id,"Fund",{n})) end
local rent=assert(s:submit(1,"RentBegin",{7,2}))
balance(s,1,8,5)
local initial=P.inspectObligation(s,1,"Rent",rent)
assert(initial.paid==2 and initial.balance==5 and initial.debit~=0 and initial.obligor==1)
bounce(1,"Undo",{initial.debit})
bounce(1,"TaxBegin",{4,1})
assert(s:query(1,"Tax.open.allowed",{1,4,1})==0)
bounce(1,"Spend",{4})
bounce(1,"Buy",{3},"Purchase")
local paid=s:fork()
assert(paid:query(1,"Purchase.allowed",{2})==1 and paid:submit(1,"Buy",{2}))
balance(paid,1,5,5)
assert(paid:submit(1,"RentClose",{rent})==1)
balance(paid,1,0,0)
local bill=P.inspect(paid,1,paid:events("Payment.opened")[1])
assert(#bill.lines==2 and bill.lines[1].amount==2 and bill.lines[2].amount==1)
assert(bill.lines[1].debit~=initial.debit and bill.lines[2].debit~=initial.debit)
local tax=assert(s:submit(2,"TaxBegin",{3,1}))
balance(s,2,5,2)
bounce(1,"RentMove",{rent,2},"Rent.transfer")
bounce(1,"RentMove",{rent,1},"Rent.transfer")
bounce(1,"RentChange",{rent,-1},"Rent.adjust")
bounce(1,"RentChange",{rent,9},"Rent.adjust")
assert(s:submit(1,"RentChange",{rent,3}))
assert(s:submit(1,"RentMove",{rent,2}))
balance(s,1,8,0)
balance(s,2,5,5)
bounce(2,"Spend",{1})
bounce(1,"RentChange",{rent,4},"Rent.adjust")
assert(s:submit(1,"RentMove",{rent,3}))
assert(s:submit(1,"RentChange",{rent,5}))
balance(s,2,5,2)
balance(s,3,5,5)
assert(s:submit(1,"Spend",{3}))
s=s:restore(s:save())
local moved=P.inspectObligation(s,1,"Rent",rent)
assert(moved.status=="active" and moved.obligor==3 and moved.balance==5 and #moved.changes==4)
assert(moved.changes[2].previous==1 and moved.changes[2].obligor==2 and moved.changes[2].balance==3)
assert(not P.inspectObligation(s,1,"Tax",rent))
for _,departure in ipairs({"Retire","Leave"}) do
    local gone=s:fork()
    assert(gone:submit(1,departure,{3}))
    local before=gone:save()
    assert(gone:query(1,"Rent.payable",{rent})==0 and gone:query(1,"Rent.active",{rent})==1)
    assert(gone:probe(1,{{command="RentClose",args={rent}}})[1].ok and gone:save()==before)
    local ok,why=gone:submit(1,"Abort",{rent})
    assert(not ok and why=="late refusal" and gone:save()==before)
    balance(gone,1,5,0)
    if departure=="Leave" then balance(gone,3,5,5) end
    assert(gone:submit(1,"RentClose",{rent})==0)
    local result=P.inspectObligation(gone,1,"Rent",rent)
    assert(result.status=="released" and result.charged==0 and result.debit==initial.debit)
    if departure=="Leave" then balance(gone,3,5,0) end
    balance(gone,1,7,0)
    balance(gone,2,5,2)
    assert(gone:submit(2,"TaxClose",{tax})==1)
    balance(gone,2,3,0)
    assert(not gone:submit(1,"RentClose",{rent}) and gone:save()==gone:replay():save())
end
bounce(1,"Abort",{rent})
balance(s,3,5,5)
assert(s:query(1,"Rent.payable",{rent})==1)
assert(s:submit(1,"RentClose",{rent})==1 and s:query(1,"Rent.payable",{rent})==0)
local result=P.inspectObligation(s,1,"Rent",rent)
assert(result.status=="settled" and result.finalDebit~=0 and result.charged==7)
balance(s,3,0,0)
balance(s,1,5,0)
bounce(1,"Undo",{result.finalDebit})
bounce(1,"RentChange",{rent,1},"Rent.adjust")
bounce(1,"RentClose",{rent})
assert(s:submit(2,"TaxChange",{tax,0}) and s:submit(2,"TaxClose",{tax})==1)
balance(s,2,5,0)
assert(s:save()==s:replay():save())

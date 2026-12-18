-- A workshop asks for consent before collecting material and labor. A failed
-- or suspended second debit must not expose a partly paid job to the host.
local a=require("lua.author")
local D=require("lua.standard.definition")
local P=require("lua.standard.payment")
local engine=require("lua.strata")
local bank=a.ref(2)
local mode=a.arg("mode")
local function spend(field)
    return a.set(bank,field,a.sub(a.get(bank,field),1))
end
local function term(name,field)
    return P.Resource{operation=name,subject=bank,amount=1,balance=a.get(bank,field)}
end
local plan=P.All{payer=bank,source=bank,terms={term("Metal","metal"),term("Labor","hours")}}
local game=D.compose({
    entities={{id=1},{id=2,metal=4,hours=2}},
    fields={{"metal","int",0},{"hours","int",0},{"mode","int",0}},
    definitions={
        D.command("Order","mode:int",{a.set(bank,"mode",mode),a.queue(a.actor(),"Repair"),a.resolve()}),
        D.ability("Repair","",{a.discard(a.invoke("Charge"))}),
        D.procedure("Metal","account:ref amount:int",{spend("metal")}),
        D.procedure("Labor","account:ref amount:int",{
            a.require_available(a.negate(a.eq(a.get(bank,"mode"),1)),"labor unavailable"),
            a.when(a.eq(a.get(bank,"mode"),2),{a.invoke("Ask")}),
            spend("hours"),
        }),
        D.procedure("Ask","",{a.discard(a.prompt("notice",bank,0,1))}),
    },
    rules={D.rule("after","Confirm","Payment.committed",{
        a.when(a.eq(a.get(bank,"mode"),3),{a.invoke("Ask")}),
    })},
},P.library({"Metal","Labor"}),P.Resolution("Charge",{plan=plan,optional=true}))

local base=engine.open(arg[1],game)
for i=1,2 do
    local s=base:fork()
    assert(s:submit(1,"Order",{i}))
    local before=s:save()
    local ok,reason=s:answer(2,s:pending(2),1)
    assert(not ok,"partial input accepted, remaining metal "..s:get(2,"metal"))
    assert(reason==(i==1 and "labor unavailable" or "cannot suspend inside atomic scope"),reason)
    assert(s:save()==before and #s:events("Payment.opened")==0 and s:get(2,"metal")==4)
    assert(s:decline(2,s:pending(2)) and s:save()==s:replay():save())
end
local s=base:fork()
assert(s:submit(1,"Order",{3}) and s:answer(2,s:pending(2),1))
assert(s:pending(2).name=="notice" and s:get(2,"metal")==3 and s:get(2,"hours")==1)
assert(#P.inspect(s,1,s:events("Payment.opened")[1]).lines==2)
s=s:restore(s:save())
assert(s:answer(2,s:pending(2),0) and s:save()==s:replay():save())

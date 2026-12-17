-- A courier spends fuel and shift permits together. Two independently
-- named charges must agree about the protected reserve in the same tank.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local a=require("lua.author")
local engine=require("lua.strata")
local P=S.Payment
local one,two=a.ref(1),a.ref(2)
local tank=S.Resource.define("Fuel",{initial=5,minimum=1,maximum=8,visibility="self"})
local fuel=P.Cost("Fuel",{resource=tank})
local storage=P.Cost("Storage",{resource=tank})
local toll=P.Cost("Toll",{balance=tank.available,debit=function(who,n) return {tank.spend(who,n)} end})
local shift=a.history("Shift")
local permits=S.Allowance.define("Permit",{limit=2,boundary=shift})
local permit=P.Cost("Permit",{resource=permits})
assert(not pcall(S.Quantity.define,"Inverted",{minimum=4,maximum=3}))
assert(not pcall(S.Quantity.define,"Overfull",{initial=3,maximum=2}))
assert(not pcall(P.Cost,"Ambiguous",{resource=tank,balance=tank.available}))
local function charge(method,n,who)
    return method:build(method(n),{origin=who or one})
end
local function payment(terms)
    return P.All{payer=one,source=one,terms=terms,authority={{"dispatcher",a.eq(a.actor(),one)}}}
end
local function action(name,terms) return R.action(name,payment(terms)) end
local function send(name) return D.command(name.."Now","",{a.invoke(name)}) end
local route={charge(permit,1),charge(fuel,2)}
local separate=P.Resource{operation="PayToll",subject=a.ref(1),amount=3,balance=tank.available(a.ref(1))}
local methods=P.Any("Fares",{payer=one,source=one,methods={one,two},options={
    {charge(permit,1)},{P.Resource{resource=tank,subject=one,amount=2}},
}})
local n=a.arg("amount")
local game=S.compose({
    entities={{id=1},{id=2}},fields={{"blocked","bool",false},{"late","bool",false}},
    definitions={
        D.fact("Shift",""),D.command("Start","",{a.emit("Shift")}),
        D.interrupt("Renew","",{a.emit("Shift")}),
        D.command("Block","",{a.set(one,"blocked",true)}),
        D.command("Late","",{a.set(one,"late",true)}),
        D.command("Adjust","amount:int",{a.discard(tank.change(one,n))}),
        D.command("Both","amount:int",{a.batch({tank.write(one,n),tank.write(two,n)})}),
        D.command("Ask","",{a.discard(a.invoke("Confirm"))}),
        D.command("Choose","",{a.discard(a.invoke("ChooseFare"))}),
        send("Freight"),send("Shared"),send("Dispatch"),
    },
    rules={
        D.rule("before","Conserve","Fuel.change",{
            a.when(a.get(one,"blocked"),{a.amend("amount",-1)}),
        }),
        D.rule("after","ChangeShift","Payment.opened",{
            a.when(a.get(one,"late"),{a.emit("Shift")}),
        }),
    },
},tank,permits,P.library{fuel,permit,toll,storage},methods,
    P.Resolution("ChooseFare",{optional=true,direct=true,plan=methods}),
    action("Aliases",{charge(fuel,2),charge(storage,3)}),
    action("Separate",{charge(fuel,2),separate}),
    action("Freight",{charge(fuel,2),charge(toll,3)}),
    action("Shared",{charge(fuel,2),charge(toll,3,two)}),
    action("Dispatch",route),P.Resolution("Confirm",{optional=true,plan=payment(route)}))
local base=engine.open(arg[1],game)

local function bounds()
    local s=base:fork()
    local before=s:save()
    assert(s:record("Quantity","Fuel").maximum==8 and s:record("Resource","Fuel").operation=="Fuel.spend")
    assert(s:query(1,"Fuel.project",{1,2147483647})==8 and s:save()==before)
    assert(s:query(1,"Fuel.project",{1,-12})==1 and s:save()==before)
    assert(s:project(1,1,"Fuel")==5 and not s:project(2,1,"Fuel"))
    assert(s:submit(1,"Adjust",{2147483647}) and s:get(1,"Fuel")==8)
    assert(s:submit(1,"Adjust",{-12}) and s:get(1,"Fuel")==1)
    assert(s:submit(1,"Adjust",{-1}) and s:submit(1,"Both",{3}))
    local function change(index)
        return s:inputs(s:entry(s:position(s:events("Fuel.changed")[index])))
    end
    assert(change(1).applied==3 and change(2).requested==-12 and change(2).applied==-7)
    assert(change(3).applied==0 and s:get(1,"Fuel")==4 and s:get(2,"Fuel")==8)
    assert(s:submit(1,"Block",{}) and s:submit(1,"Adjust",{-3}))
    assert(change(4).requested==-3 and change(4).effective==-1 and change(4).after==3)
    assert(s:save()==s:replay():save())
end

local function accounts()
    local s=base:fork()
    local before=s:save()
    local probe=s:probe(1,{{query="Freight.allowed",args={}}})[1]
    assert(probe.reason=="insufficient combined balance" and s:save()==before)
    assert(s:query(1,"Aliases.allowed",{})==0)
    assert(s:query(1,"Separate.allowed",{})==0,"independent expressions for the same account")
    assert(not s:submit(1,"FreightNow",{}) and s:save()==before)
    assert(s:query(1,"Shared.allowed",{})==1 and s:submit(1,"SharedNow",{}))
    assert(s:get(1,"Fuel")==3 and s:get(2,"Fuel")==2)
    local bill=P.inspect(s,1,s:events("Payment.opened")[1])
    assert(bill.payer==1 and bill.lines[1].supplier==1 and bill.lines[2].supplier==2)
    assert(s:save()==s:replay():save())
end
local function alternative()
    local s=base:fork()
    assert(s:submit(1,"Start",{}) and s:submit(1,"Choose",{}))
    assert(s:submit(2,"Renew",{}))
    s=s:restore(s:save())
    local before=s:save()
    assert(not s:answer(1,s:pending(1),1) and before==s:save())
    assert(s:answer(1,s:pending(1),2) and s:get(1,"Fuel")==3)
    assert(s:query(1,"Permit.used",{1})==0 and s:save()==s:replay():save())
end

local function dispatch()
    local s=base:fork()
    assert(s:query(1,"Dispatch.allowed",{})==0 and s:submit(1,"Start",{}))
    assert(s:query(2,"Dispatch.allowed",{})==0 and not s:submit(2,"DispatchNow",{}))
    local blocked=s:fork()
    assert(blocked:submit(1,"Block",{}))
    local prior=blocked:save()
    assert(not blocked:submit(1,"DispatchNow",{}) and blocked:save()==prior)
    assert(blocked:query(1,"Permit.used",{1})==0 and #blocked:events("Payment.committed")==0)
    local late=s:fork()
    assert(late:submit(1,"Late",{}))
    local saved=late:save()
    assert(not late:submit(1,"DispatchNow",{}) and late:save()==saved,"intervention changed shift")
    assert(s:submit(1,"DispatchNow",{}) and s:submit(1,"DispatchNow",{}))
    assert(s:get(1,"Fuel")==1 and s:query(1,"Permit.available",{1})==0)
    assert(s:query(1,"Permit.available",{2})==2 and not s:submit(1,"DispatchNow",{}))
    assert(s:submit(1,"Start",{}) and s:query(1,"Permit.available",{1})==2)
    assert(s:query(1,"Dispatch.allowed",{})==0 and s:save()==s:replay():save())
end

local function consent()
    local s=base:fork()
    assert(s:submit(1,"Start",{}) and s:submit(1,"Ask",{}) and not s:pending(2))
    s=s:restore(s:save())
    local accepted=s:fork()
    assert(accepted:answer(1,accepted:pending(1),1) and accepted:get(1,"Fuel")==3)
    assert(accepted:query(1,"Permit.used",{1})==1 and accepted:save()==accepted:replay():save())
    assert(s:submit(2,"Renew",{}))
    local before=s:save()
    assert(not s:answer(1,s:pending(1),1) and s:save()==before,"consent crossed a shift")
    assert(s:decline(1,s:pending(1)) and s:query(1,"Permit.used",{1})==0)
    assert(s:get(1,"Fuel")==5 and s:save()==s:replay():save())
end
bounds()
accounts()
dispatch()
consent()
alternative()

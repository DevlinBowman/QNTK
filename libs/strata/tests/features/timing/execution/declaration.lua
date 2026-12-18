-- Exercise admission, payment and a delayed recipient on the same declaration.
-- Interruptions distinguish an unavailable target from work already removed.
local engine=require("lua.strata")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local T,Declaration=S.Timing,S.Declaration
local player,source,root=a.ref(1),a.ref(3),a.ref(5)
local profiles={
    Order=T.define{activation=T.Requested,execution=T.Queued,interruption=T.Open,
        allowance={a.invoke("Round.canDeclare")}},
    Urgent=T.define{activation=T.Requested,execution=T.Immediate,interruption=T.Exclusive,
        allowance={a.invoke("Round.canDeclare")}},
}
local function recipients() return a.lookup("ready",true) end
assert(not pcall(Declaration.define,"Mistake",{
    profiles=profiles,timing="Order",source=source,requirement=false,work={controller=player,proc="Deliver"},
}))
local function dispatch(timing)
    local cost=S.Payment.Resource{
        operation="Spend",subject=player,amount=a.arg("amount"),balance=a.get(player,"fuel"),
    }
    return Declaration.define(timing,{
        params="amount:int",profiles=profiles,timing=timing,source=source,origin=player,
        requires={{"recipient",a.lt(0,a.count(recipients())),reason="no recipient"}},
        payment=S.Payment.All{payer=player,source=source,terms={cost}},
        viable=function(c) return a.exists(c.source) end,
        work={controller=player,proc="Deliver",args={a.empty()},queued={a.invoke("Round.respond")},
            slots={{name="recipient",items=recipients}}},
        admitted=function(c,work) return {a.emit("Sent",c.payment,work)} end,
    })
end
local who=a.arg("who")
local spec=S.compose({
    entities={{id=1,fuel=4},{id=2},{id=3},{id=4,ready=true,fuel=3},{id=5}},
    fields={{"fuel","int",0},{"ready","bool",false},{"retire","bool",false},{"veto","bool",false}},
    definitions={
        D.procedure("Spend","who:ref amount:int",{a.set(who,"fuel",a.sub(a.get(who,"fuel"),a.arg("amount")))}),
        D.procedure("Deliver","targets:list",{a.invoke("Spend",a.nth(a.arg("targets"),1),1)}),
        D.command("Veto","",{a.set(root,"veto",true)}),
        D.command("Sacrifice","",{a.set(root,"retire",true)}),
        D.command("Abort","",{a.invoke("Order",4),a.guard(false,"abort")}),
        D.interrupt("Remove","",{a.cancel_at(a.request_work())}),
        D.interrupt("Disable","",{a.set(a.ref(4),"ready",false)}),
        D.interrupt("Delegate","",{a.transfer(a.ref(2))}),
        D.fact("Sent","payment:event work:event"),
    },
    rules={D.rule("after","RetireAfterPayment","Declaration.committed",{
        a.when(a.get(root,"retire"),{a.retire(a.recover(a.arg("source")))}),
    }),D.rule("after","PreventPush","Declaration.pushed",{
        a.when(a.get(root,"veto"),{a.cancel_at(a.arg("work"))}),
    })},
},S.Payment.library({"Spend"}),T.library(profiles),Declaration.library(),
    S.Priority.define("Round",{scope=root,first=1,participants=a.list(player,a.ref(2))}),
    dispatch("Order"),dispatch("Urgent"))
local base=engine.open(arg[1],spec)
local meta=base:record("Declaration","Order")
local function inspect(s,by,key) return assert(Declaration.inspect(s,1,by,key)) end

local function intervened()
    local s=base:fork()
    assert(s:submit(1,"Veto",{}) and s:submit(1,meta.command,{1}))
    local d=inspect(s,"payment",s:events("Payment.opened")[1])
    assert(d.status=="withdrawn" and s:work_state(d.work).status=="cancelled")
    assert(not s:pending(1) and #s:events("Sent")==0 and #s:events("Declaration.finished")==1)
    assert(s:get(1,"fuel")==3 and s:save()==s:replay():save())
end

local function rejected()
    local s=base:fork()
    local before=s:save()
    assert(s:query(1,meta.allowed,{3})==1 and s:query(2,meta.allowed,{3})==0)
    assert(s:probe(1,{{command=meta.command,args={3}}})[1].status=="waiting")
    assert(not s:submit(1,meta.command,{5}) and not s:submit(2,meta.command,{3}))
    assert(s:save()==before and #s:events("Declaration.committed")==0)
    assert(s:submit(1,"Sacrifice",{}))
    before=s:save()
    assert(not s:submit(1,"Abort",{}) and s:save()==before)
    assert(s:submit(1,meta.command,{2}) and s:get(1,"fuel")==2)
    local receipt=s:events("Payment.opened")[1]
    local d=inspect(s,"payment",receipt)
    assert(d.status=="stopped" and not d.work and not d.push and d.actor==1 and d.source==3)
    assert(inspect(s,"request",d.request).finish==d.finish and not s:pending(1))
    assert(s:save()==s:replay():save())
end

local function run(interrupt,expected,urgent)
    local s=base:fork()
    assert(s:submit(1,urgent and "Urgent.play" or meta.command,{3}))
    local work=s:pending(1).work
    local d=inspect(s,"work",work)
    assert(d.status=="targeting" and not d.finish and d.origin==1 and d.source==3)
    assert(d.packet==d.request and d.packet==s:packet_of(work))
    assert(s:packet_of(s:work_state(work).request)==d.packet)
    local bill=S.Payment.inspect(s,1,d.payment)
    assert(bill.cause==d.request and bill.lines[1].amount==3 and s:get(1,"fuel")==1)
    assert(s:position(bill.committed)<s:position(d.commitment) and s:position(d.commitment)<s:position(d.push))
    if urgent then assert(not s:submit(1,"Delegate",{})) end
    if interrupt then assert(s:submit(1,interrupt,{})) end
    s=s:restore(s:save())
    local actor=interrupt=="Delegate" and 2 or 1
    assert(s:answer(actor,s:pending(actor),4))
    local final=inspect(s,"payment",d.payment)
    assert(final.packet==d.packet and s:packet_of(final.finish)==d.packet)
    local state=s:work_state(work)
    assert(state.transition==0 or s:packet_of(state.transition)==d.packet)
    assert(final.status==expected and final.work==work and final.commitment==d.commitment)
    assert(#s:events("Declaration.finished")==1 and #s:events("Payment.committed")==1)
    if expected=="admitted" then
        if not urgent then
            assert(s:get(4,"fuel")==3 and s:submit(2,"Round.pass",{}) and s:submit(1,"Round.pass",{}))
        end
        assert(s:packet_of(s:events("Spend")[2])==d.packet)
        assert(#s:events("Sent")==1 and s:get(4,"fuel")==2 and #s:events("Spend")==2)
        assert(#s:events("Payment.Spend.paid")==1 and inspect(s,"work",work).status=="admitted")
    else
        assert(#s:events("Sent")==0 and s:get(4,"fuel")==3 and s:get(5,"Round.holder")==1)
    end
    assert(s:save()==s:replay():save())
end
intervened()
rejected()
run("Delegate","admitted")
run("Remove","withdrawn")
run("Disable","cancelled")
run(nil,"admitted",true)

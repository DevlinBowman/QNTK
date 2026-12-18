-- Follow a field-priced order through the public quote, one adjusted bill
-- and a nested reward that can suspend independently in each copy.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local P,T,Param=S.Payment,S.Timing,S.Parameter
local one,target=a.ref(1),a.ref(2)
local defs=S.Definitions()
local balance=defs:field("balance","int",6)
local price=defs:field("price","int",3)
local fare=P.Cost("Fare",{balance=balance})
local rate=S.Modifiers.define("Tariff",{
    params="origin:ref base:int category:int",target=a.arg("origin"),base=a.arg("base"),
    layers={{operation="add",bindings=function() return a.list(target) end,
        value=function() return a.arg("category") end}},
})
local prices=P.pricing("Shop",{costs={fare},layers={fare=rate}})
local function row(s) return s:record("Offer","Order") end
local quotes=prices:quotes{members={method=row},context=function(_,_,offer)
    return 1,offer.category
end}
local profile=T.define{activation=T.Requested,execution=T.Queued,interruption=T.Open,allowance={true}}
local reward=S.Symbols.define("Operation","Reward")
local Award=S.Action "Award" {
    bonus=Param.optional(Param.role("argument",Param.integer(0,3))),
    build=function(use,_,get)
        local value=a.arg("paid")
        if use.bonus~=nil then value=a.add(value,get("bonus")) end
        return a.invoke(reward,value)
    end,
}
local Offer=S.Concept "Offer" {steps=Param.many(Award.check)}
local function delivery(scope)
    local steps=Award:compose(scope.owner,"steps",nil,scope)
    local proc=D.procedure("Deliver","paid:int",steps)
    proc.declaration=scope.owner
    return proc
end

local function paidAmount(ctx)
    local commit=a.invoke("Payment.completion",ctx.payment)
    local line=a.event_arg("Payment.committed",commit,"last")
    return {a.event_arg(P.events(fare).fact,line,"amount")}
end

local function open(bonus)
    local graph=S.Symbols.catalog()
    local owner=Offer "Order" {steps={Award{bonus=bonus}}}
    local scope=graph:scope(owner)
    local costs=P.link(scope,{fare(price)})
    local offer={route="Order",costs=costs,category=2}
    local plan=prices:plan(costs,{payer=one,target=target,category=offer.category})
    local request=S.Declaration.define("Order",{
        profiles={Open=profile},timing="Open",source=one,payment=plan,
        requires={{"available",a.get(target,"available"),reason="closed"}},
        work={proc="Deliver",controller=one,args=paidAmount},
    })
    local work=a.arg("work")
    local book=S.compose({fields={{"available","bool",true}},entities={{id=1},{id=2}},
        records={Offer={Order=offer}},definitions={
            delivery(scope),D.procedure(reward,"n:int",{
                a.guard(a.eq(a.prompt("confirm",a.controller(),0,1),1),"declined"),
                a.emit("Awarded",a.arg("n")),
            }),D.fact("Awarded","n:int"),
            D.command("Change","n:int open:bool",{
                a.set(target,price,a.arg("n")),a.set(target,"available",a.arg("open")),
            }),
            D.command("Copy","work:event",{},"event",a.copy_at(work)),
            D.command("Run","work:event",{a.resolve_at(work)}),
        }},defs:library(),rate,prices:library(),request)
    return require("lua.strata").open(arg[1],graph:compile(book))
end
local function quote(s,project,base)
    local before=s:save()
    local public=project(row(s),2)
    local trusted=quotes.inspect(s,1,{},true,2).fare
    assert(#public==1 and public[1].resource==fare.name and public[1].amount==base+2)
    assert(not public[1].contributors and not public[1].base)
    assert(trusted.base==base and trusted.amount==public[1].amount and trusted.contributors[1]==2)
    assert(s:save()==before)
    return trusted
end

local function checkBill(s,original,expected)
    local declaration=S.Declaration.inspect(s,1,"work",original)
    local bill=P.inspect(s,1,declaration.payment)
    assert(#s:events("Payment.committed")==1 and #bill.lines==1 and #bill.adjustments==1)
    local line,adjustment=bill.lines[1],bill.adjustments[1]
    assert(line.amount==expected.amount and s:get(1,"balance")==6-line.amount)
    assert(adjustment.base==expected.base and adjustment.amount==expected.amount)
    local change=adjustment.changes[1]
    assert(#adjustment.changes==1 and change.binding==expected.contributors[1])
    assert(change.before==expected.base and change.after==expected.amount)
    for _,item in ipairs({line,adjustment}) do
        assert(item.application.site=="costs.1" and item.application.definition==fare.id)
        assert(item.application.owner=="Concept.Order" and item.application.role=="cost")
    end
    return declaration.request
end

local function resolve(s,item)
    assert(s:submit(1,"Run",{item}))
    assert(s:work_state(item).status=="suspended")
    local saved=s:save()
    s=s:restore(saved)
    assert(not s:answer(1,s:pending(1),0) and s:save()==saved)
    assert(s:answer(1,s:pending(1),1))
    return s
end

local function verify(s,original,copy,order,expected,bonus)
    local request=checkBill(s,original,expected)
    assert(not S.Declaration.inspect(s,1,"work",copy))
    local owner=S.Symbols.describe(s,"Concept.Order")
    for _,program in ipairs({"Order","Order.allowed","Order.check.fare","Deliver"}) do
        assert(s:record("SymbolProgram",program).id=="Concept.Order")
    end
    local site=owner.applications["steps.1"]
    assert(site.values.bonus==bonus and (site.reads~=nil and site.reads.bonus~=nil)==(bonus~=nil))
    assert(#s:events("Awarded")==2)
    for i,item in ipairs(order) do
        local call=s:occurrence(s:events("Reward")[i])
        local event=s:events("Awarded")[i]
        assert(call.application.site=="steps.1" and call.application.definition==site.definition)
        assert(s:work_of(event)==item and s:packet_of(item)==(item==copy and copy or request))
        assert(s:inputsAt(event,"Awarded").n==expected.amount+(bonus or 0))
    end
end

local function run(bonus)
    local s=open(bonus)
    local project=quotes.projection(s,1)
    quote(s,project,3)
    for _,case in ipairs({{5,true,"insufficient fare"},{4,false,"closed"},{4,true}}) do
        assert(s:submit(1,"Change",{case[1],case[2]}))
        local before=s:save()
        local expected=quote(s,project,case[1])
        local allowed=s:query(1,"Order.allowed",{})
        local ok,why=s:submit(1,"Order.play",{})
        if case[3] then
            assert(allowed==0 and not ok and why==case[3] and s:save()==before)
        else
            assert(allowed==1 and ok)
            local original=s:latest("Declaration.pushed").inputs.work
            checkBill(s,original,expected)
            assert(s:submit(1,"Change",{1,false}))
            quote(s,project,1)
            local copy=assert(s:submit(1,"Copy",{original}))
            for _,order in ipairs({{original,copy},{copy,original}}) do
                local branch=s:fork()
                for _,item in ipairs(order) do branch=resolve(branch,item) end
                for _,host in ipairs({branch,branch:restore(branch:save()),branch:replay()}) do
                    verify(host,original,copy,order,expected,bonus)
                end
            end
        end
    end
end
local check=require("tests.contracts.check")
local function charge(name)
    local owner=S.Symbols.define("Action",name)
    local graph=S.Symbols.catalog()
    local linked=P.link(graph:scope(owner),{fare(1)})
    return fare:build(linked[1],{payer=one,origin=one})
end
local mixed={payer=one,source=one,terms={charge("First"),charge("Second")}}
check.rejects("conflicting payment owners",P.All,mixed)
local action=require("lua.standard.rulebook").action
local other=S.Symbols.define("Action","Other")
mixed.terms[2]=nil
check.rejects("conflicting action declaration",action,other,P.All(mixed))

run(nil)
run(0)
run(3)

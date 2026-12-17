-- Free transport becomes chargeable only while a station fee applies.
-- Check payment authority, a denied charge and canonical debit order.
local S=require("lua.standard")
local a=require("lua.author")
local D=require("lua.standard.definition")
local P=S.Payment
local field=S.Symbols.define("Field","credit",{type="int"})
local fuel=S.Symbols.define("Field","fuel",{type="int"})
local Fee=P.Cost("Fee",{balance=field})
local Fuel=P.Cost("Fuel",{balance=fuel})
local station=a.ref(3)
local function rate(cost,ctx)
    return function(base)
        if not ctx.category then return base end
        -- An inactive tariff must never be consulted, even while another
        -- tariff is collecting a fee on the same ticket.
        if cost==Fuel and base==0 then return a.invoke("InactiveRate"),a.invoke("InactiveClaims") end
        if cost==Fuel then return base end
        return a.add(base,a.get(station,"fee"))
    end
end
local tariff=P.pricing("Transit",{
    costs={Fuel,Fee},adjust=rate,
    active=function(cost) return cost==Fee and a.lt(0,a.get(station,"fee")) or false end,
    eligible=function(_,ctx) return a.eq(ctx.payer,a.ref(1)) end,
})

local function book()
    local function action(name,terms)
        local plan=tariff:plan(terms,{category=1})
        return S.Declaration.route(name,{requires=plan.requires,apply=plan.apply})
    end
    local offers=P.offers{fuel=Fuel,fee=Fee}
    local steps={offers.Pay("fare",a.actor(),a.actor(),{Fuel(2)})}
    local entities={{id=1},{id=2},{id=3}}
    local choices=offers.library(steps,entities,function(costs,ctx)
        ctx.category=1
        return tariff:option(costs,ctx)
    end)
    return S.compose({
        fields={{"credit","int",3},{"fuel","int",2},{"fee","int",0}},
        entities=entities,
        definitions={
            D.command("Purchase","",steps),
            D.command("SetFee","n:int",{a.set(station,"fee",a.arg("n"))}),
            D.query("InactiveRate","","int",2),
            D.query("InactiveClaims","","list",a.list(station)),
        },
    },tariff:library(),choices,action("Ride",{}),action("Freight",{Fee(1),Fuel(2)}))
end

return function(lib)
    assert(not tariff:plan({}))
    assert(not pcall(tariff.plan,tariff,{Fee(1),Fee(2)}))
    local s=require("lua.strata").open(lib,book())
    assert(s:submit(2,"Ride.play",{}) and #s:events("Payment.opened")==0)
    assert(s:submit(1,"SetFee",{2}))
    local before=s:save()
    assert(s:query(2,"Ride.allowed",{})==0 and not s:submit(2,"Ride.play",{}))
    assert(s:query(1,"Ride.allowed",{})==1 and s:save()==before)
    local purchase=s:fork()
    assert(not purchase:submit(2,"Purchase",{}) and purchase:save()==before)
    assert(purchase:submit(1,"Purchase",{}))
    assert(purchase:get(1,"fuel")==0 and purchase:get(1,"credit")==1)
    assert(purchase:replay():save()==purchase:save())
    local freight=s:fork()
    assert(freight:submit(1,"Freight.play",{}))
    local bill=P.inspect(freight,1,freight:events("Payment.opened")[1])
    assert(bill.lines[1].operation==Fuel.operation.name and bill.lines[2].operation==Fee.operation.name)
    assert(freight:get(1,"credit")==0 and freight:get(1,"fuel")==0)
    assert(s:submit(1,"Ride.play",{}) and s:get(1,"credit")==1)
    assert(s:get(1,"fuel")==2)
    local receipt=P.inspect(s,1,s:events("Payment.opened")[1])
    assert(#receipt.lines==1 and #receipt.adjustments==1)
    before=s:save()
    assert(s:query(1,"Ride.allowed",{})==0 and not s:submit(1,"Ride.play",{}))
    assert(s:save()==before and s:replay():save()==before and #s:events("Payment.opened")==1)
end

-- Hold the payer, supplier and priced subject apart. A late operation must
-- roll back the debit and its evidence even after affordability succeeded.
local S=require("lua.standard")
local R=require("lua.standard.rulebook")
local D=require("lua.standard.definition")
local a=require("lua.author")
local C=require("tests.contracts.check")
local P=S.Payment
local payer,supplier,target=a.ref(1),a.ref(2),a.ref(3)
local ctx={payer=payer,origin=target,source=supplier,target=target}
local defs=S.Definitions()
local credits=defs:field("credits","int",0)
local money=P.Cost("Credit",{
    name="balance",balance=credits,reason="over budget",supplier=function(context) return context.source end,
    policy={visible=true},
})
local stamp=P.Cost("Stamp",{
    ready=function(who) return a.negate(a.get(who,"marked")) end,
    debit=function(who) return {a.set(who,"marked",true)} end,
    fulfilled=function(who) return a.negate(a.get(who,"blocked")) end,
    reason="already stamped",key="unused",
})
local function route(name,term)
    local steps={money:build(term,ctx),stamp:build(stamp(),ctx)}
    return R.action(name,P.All{payer=payer,source=supplier,terms=steps})
end
local game=S.compose({
    entities={{id=1,credits=2},{id=2,credits=7},{id=3,price=5}},
    fields={{"marked","bool",false},{"blocked","bool",false},{"price","int",0}},
    definitions={
        D.query("Quote","who:ref n:int","int",a.add(a.get(a.arg("who"),credits),a.arg("n"))),
        D.command("Bid","",{a.invoke("Quoted")}),
        D.command("Sale","",{a.invoke("Priced")}),
        D.command("Price","n:int",{a.set(target,"price",a.arg("n"))}),
        D.command("Lock","",{a.set(target,"blocked",true)}),
    },
},defs:library(),P.library{money,stamp},
    route("Quoted",{resource="balance",amount=1,baseQuery="Quote"}),
    route("Priced",{resource="balance",targetField="price"}))
local base=require("lua.strata").open(arg[1],game)
C.equal("policy retained",money.visible,true)
local function accepted(s,command,price)
    C.command(s,1,command,{})
    s=C.recover(s)
    C.equal("frozen price",s:get(2,"credits"),7-price)
    C.equal("payer retained",s:get(1,"credits"),2)
    C.equal("operation fulfilled",s:get(3,"marked"),1)
    local _,id=C.only(s,"Payment.opened")
    local receipt=P.inspect(s,1,id)
    C.equal("payer evidence",receipt.payer,1)
    C.equal("debit evidence",receipt.lines[1].amount,price)
    C.equal("supplier evidence",receipt.lines[1].supplier,2)
    C.equal("operation evidence",receipt.lines[2].supplier,3)
    C.equal("operation amount",receipt.lines[2].amount,1)
end
accepted(base:fork(),"Bid",3)
for _,price in ipairs({-1,0,1,5,7,8,2147483647}) do
    local s=base:fork()
    assert(s:submit(1,"Price",{price}))
    local allowed=price>0 and price<=7
    C.equal("target quote",s:query(1,"Priced.allowed",{}),allowed and 1 or 0)
    if allowed then accepted(s,"Sale",price)
    else C.command(s,1,"Sale",{},"over budget") end
end
local paid=base:fork()
C.command(paid,1,"Bid",{})
C.command(paid,1,"Bid",{},"already stamped")
C.equal("one settled receipt",#paid:events("Payment.committed"),1)
local late=base:fork()
C.command(late,1,"Lock",{})
C.equal("affordable before failure",late:query(1,"Quoted.allowed",{}),1)
C.command(late,1,"Bid",{},"unfulfilled Stamp")
C.equal("no failed receipt",#late:events("Payment.opened"),0)
C.recover(late)

-- Fail at the declaration boundary before a term can be linked to a bill.
local function refuses(reason,fn,...)
    local ok,why=pcall(fn,...)
    C.equal("invalid term",ok,false)
    assert(why:find(reason,1,true),why)
end
for _,n in ipairs({1.5,"1",true,0/0,math.huge,2147483648}) do
    refuses("invalid cost amount",money.build,money,money(n),ctx)
end
local other=P.Cost("Other",{name="balance",balance=credits})
refuses("wrong cost type",money.build,money,other(1),ctx)
refuses("invalid quoted resource",money.build,money,{resource="balance",baseQuery="Quote",targetField="price"},ctx)
refuses("invalid target-priced resource",money.build,money,{resource="balance",amount=1,targetField="price"},ctx)
refuses("payment requires a target",money.build,money,{resource="balance",targetField="price"},{})
refuses("operation cost requires one use",stamp.build,stamp,stamp(2),ctx)
local function ticket(alias)
    return P.Cost("Ticket",{
        candidates=function() return a.list(target) end,debit=function() return {} end,
        product=S.Symbols.define("Concept","Token"),as=alias,invalid="invalid ticket",
    })
end
for _,alias in ipairs({1,"bad name","amount","resource","product","bind","declaration"}) do
    refuses("invalid payment product alias",ticket,alias)
end
local pass=ticket("item")
local ticketTerm=pass("fare")
C.equal("alias identity",ticketTerm.item,ticketTerm.product)
local linked=pass:build(ticketTerm,ctx)
C.equal("named input",linked.product.name,"fare")
C.equal("bound rejection",linked.check.reason,"invalid ticket")

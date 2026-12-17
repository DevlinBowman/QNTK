-- Compare the admission limits of counters, schedules and ordered
-- collections, then spend custom and default resources in one transaction.
local S=require("lua.standard")
local R=require("lua.standard.rulebook")
local D=require("lua.standard.definition")
local a=require("lua.author")
local C=require("tests.contracts.check")
local reject=C.rejects
for _,v in ipairs({0,1.5,2147483648}) do
    reject("invalid allowance limit",S.Allowance.define,"Limit",{manual=true,limit=v})
    reject("invalid interval",S.Time.schedule,"Tick",{event="Done",interval=v})
    reject("invalid drain limit",S.Prefabs.queue,"Queue",{limit=v})
end
for _,v in ipairs({-1,65537,1.5}) do
    reject("invalid capacity",S.Zone.field,"Bag",{capacity=v})
end
for _,shape in ipairs({{0,2},{2,0},{1.5,1},{1,1.5},{65536,65536}}) do
    reject("invalid grid dimensions",S.Space.grid,"Grid",{width=shape[1],height=shape[2]})
end
for _,v in ipairs({-1,1.5}) do
    reject("invalid range",S.Space.range,{},a.ref(1),v)
end
reject("invalid participant seat",S.Participants.define,"Seat",{seats={1,1.5}})
reject("invalid quantity bound",S.Quantity.define,"Stock",{maximum=2147483648})
reject("resolution requires at least one tier",R.resolution,"Order",{tiers={}})
reject("expected a nonempty resolution tier",R.resolution,"Order",{tiers={{}}})
reject("expected resolution receipt name",R.resolution,"Order",{order="oldest",started=""})
reject("invalid participant seat",S.Participants.define,"Seat",{seats={1,"2"}})
reject("invalid quantity bound",S.Quantity.define,"Stock",{minimum="1"})
reject("expected integer quantity",S.Quantity.define,"Stock",{field=S.Symbols.define("Concept","Card")})
reject("invalid allowance limit",S.Allowance.define,"Limit",{manual=true,limit="1"})
reject("expected resolution receipt name",R.resolution,"Order",{order="oldest",started=1})
local budget=S.Allowance.define("Steps",{manual=true,limit=1,field="used",publish=false,reason="spent"})
local pool=S.Resource.define("Pool",{initial=2,subject="seat",reason="dry",debit="Pay"})
local stock=S.Resource.define("Stock")
local one=a.ref(1)
local game=S.compose({entities={{id=1}},definitions={
    D.command("Start","",{budget.renew(one)}),
    D.command("PayThenMove","",{pool.spend(one,1),budget.spend(one,1)}),
    D.command("Spend","",{pool.spend(one,1)}),
}},pool,budget,stock,S.Participants.define("Players",{seats={1},list="Roster"}))
local s=require("lua.strata").open(arg[1],game)
C.equal("default resource",s:get(1,"Stock"),0)
C.list("named participants",s:query_items(1,"Roster",{}),{1})
C.command(s,1,"Start",{})
C.command(s,1,"PayThenMove",{})
C.command(s,1,"PayThenMove",{},"spent")
C.equal("prior debit undone",s:get(1,"Pool"),1)
C.equal("one use",s:get(1,"used"),1)
C.command(s,1,"Spend",{})
C.command(s,1,"Spend",{},"dry")
C.recover(s)

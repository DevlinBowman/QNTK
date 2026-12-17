-- Compare incremental reservation with a full sum under the strictest
-- quoted balance. A new account starts its own independent total.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local P=require("lua.standard").Payment
local claims={
    {account=a.ref(1),limit=a.arg("first"),amount=a.arg("x")},
    {account=a.arg("other"),limit=a.arg("second"),amount=a.arg("y")},
}
local params="first:int x:int second:int y:int other:ref"
local game={entities={{id=1},{id=2}},definitions={
    D.query("Forward",params,"bool",a.within_limits(claims)),
    D.query("Reverse",params,"bool",a.within_limits({claims[2],claims[1]})),
}}
local s=require("lua.strata").open(arg[1],game)
local values={-2147483648,-1,0,1,2,2147483646,2147483647}
local function check(u,x,v,y,other)
    local args={u,x,v,y,other}
    local ok=x>=0 and y>=0 and x<=u and y<=v
    if other==1 then ok=ok and x+y<=math.min(u,v) end
    for _,name in ipairs({"Forward","Reverse"}) do
        C.equal("reservation capacity",s:query(1,name,args),ok and 1 or 0,args)
    end
end
local before=s:save()
for _,u in ipairs(values) do for _,v in ipairs(values) do
    for _,x in ipairs(values) do for _,y in ipairs(values) do
        check(u,x,v,y,1)
        check(u,x,v,y,2)
    end end
end end
C.unchanged("capacity projection",s,before)

local function fee(pool)
    return P.Resource{operation="Pay",subject=a.ref(1),amount=1,balance=1,pool=pool}
end
for _,invalid in ipairs({"",false}) do
    local ok,why=pcall(fee,invalid)
    assert(not ok and why:find("invalid resource pool",1,true),why)
end
local plan=P.All{payer=a.ref(1),source=a.ref(2),terms={fee(),fee()}}
local action=require("lua.standard.rulebook").action("Bill",plan)
local bill=require("lua.strata").open(arg[1],D.compose({
    entities=game.entities,definitions={D.procedure("Pay","agent:ref n:int",{}),
        D.command("Checkout","",{a.invoke("Bill")})},
},P.library({"Pay"}),action))
C.command(bill,1,"Checkout",{},"insufficient combined balance")

-- An omitted cost can become payable. Compare independent rate arithmetic
-- with eligibility, aggregate capacity, receipts and actual spending.
local a=require("lua.author")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local S=require("lua.standard")
local P=S.Payment
local C=require("tests.contracts.check")
local one=a.ref(1)
local defs=S.Definitions()
local balance=defs:field("balance","int",4)
local fare=P.Cost("Fare",{balance=balance})
local levy=P.Cost("Levy",{balance=balance})
local function adjust(cost,ctx)
    return function(base)
        if cost==levy then return a.add(base,ctx.category) end
        return base
    end
end
local function active(cost) return cost==levy and a.get(one,"active") or false end
local function pricing(costs,policy)
    return P.pricing("Rate",{costs=costs,adjust=policy,active=active})
end
for _,bad in ipairs({{fare,fare},{one}}) do
    local ok,why=pcall(pricing,bad,adjust)
    assert(not ok and why:find("invalid or duplicate pricing cost",1,true),why)
end
assert(not pcall(pricing,{fare},true))
local tariff=pricing({fare,levy},adjust)
C.equal("empty uncategorized",tariff:plan({}),nil)
C.equal("no implicit charge",#tariff:option({fare(2)}).terms,1)
local function sale(name,base)
    local plan=tariff:plan(base,{category=a.arg("n")})
    plan.params="n:int"
    return R.action(name,plan)
end
local book=S.compose({
    entities={{id=1}},fields={{"active","bool",false}},definitions={
        D.command("Enable","",{a.set(one,"active",true)}),
        D.command("Free","n:int",{a.invoke("Gift",a.arg("n"))}),
        D.command("Paid","n:int",{a.invoke("Buy",a.arg("n"))}),
    },
},defs:library(),tariff:library(),sale("Gift",nil),sale("Buy",{fare(2)}))
local s=require("lua.strata").open(arg[1],book)
local function exercise(command,price,on,n)
    local branch=s:fork()
    if on then C.command(branch,1,"Enable",{}) end
    local total=price+(on and n or 0)
    local reason
    if on and (n<0 or n>4) then reason="insufficient levy"
    elseif total>4 then reason="insufficient combined balance" end
    C.command(branch,1,command,{n},reason)
    if reason then return end
    C.equal("combined debit",branch:get(1,"balance"),4-total)
    C.equal("skip empty payment",#branch:events("Payment.opened"),total==0 and 0 or 1)
    if total>0 then
        local _,id=C.only(branch,"Payment.opened")
        local receipt=P.inspect(branch,1,id)
        local sum=0
        for _,line in ipairs(receipt.lines) do sum=sum+line.amount end
        C.equal("receipt sum",sum,total)
    end
    C.recover(branch)
end
for _,on in ipairs({false,true}) do
    for n=-1,5 do
        exercise("Free",0,on,n)
        exercise("Paid",2,on,n)
    end
end

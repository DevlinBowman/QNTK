-- A decision belongs to one payment. A later purchase with the other
-- method cannot replace the first receipt or debit a declined offer.
local S=require("lua.standard")
local a=require("lua.author")
local D=require("lua.standard.definition")
local P=S.Payment
local C=require("tests.contracts.check")
local defs=S.Definitions()
local coins=defs:field("coins","int",6)
local price=P.Cost("Coins",{balance=coins})
local offer=P.offers()
local one=a.ref(1)
local function rejects(reason,f,...)
    local ok,why=pcall(f,...)
    assert(not ok and why:find(reason,1,true),tostring(why))
end
local low={id="low",costs={price(1)}}
local high={id="high",costs={price(2)}}
local options=offer.Methods({low,high})
rejects("invalid or duplicate method",offer.Methods,{low,low})
rejects("invalid or duplicate method",offer.Methods,{{id="!"}})
rejects("invalid payment name",offer.Payment,"bad name",one,one,options)
rejects("expected payment source and payer",offer.Payment,"Fee",one,nil,options)
for _,key in ipairs({"selected","waived","parameter"}) do
    rejects("bind owns the payment input",P.Selection,{candidates=a.entities(),bind="item",[key]=one})
end
rejects("expected a payment binding name",P.Selection,{candidates=a.entities(),bind="1"})
local function historical()
    local contract={proc="Job",products={item=1}}
    local s=require("lua.strata").open(arg[1],{
        entities={{id=1},{id=2}},records={Products={Job=contract}},definitions={
            D.procedure("Job","item:optional_ref",{}),
            D.command("Post","item:optional_ref",{},"event",a.enqueue(one,"Job",a.arg("item"))),
            D.command("Cancel","",{a.cancel()}),
        },
    })
    for _,item in ipairs({0,2}) do
        local work=assert(s:submit(1,"Post",{item}))
        C.command(s,1,"Cancel",{})
        s=C.recover(s)
        local value=P.products(s,work,"Products").item
        C.equal("retained product",value.present,item~=0)
        C.equal("original subject",value.subject,item~=0 and item or nil)
        C.equal("empty contract",next(P.products(s,work,{proc="Job"})),nil)
        rejects("does not match work",P.products,s,work,{proc="Other"})
        rejects("does not match work",P.products,s,work,nil)
        rejects("expected pending or historical work",P.products,s,s:events("Cancel")[1],contract)
    end
end
historical()
local graph=S.Symbols.catalog()
local function pay() return offer.Payment("Fee",a.controller(),a.controller(),options,true) end
local function report(key)
    return a.emit("Receipt",offer.Paid(a.var(key),"low"),offer.Paid(a.var(key),"high"))
end
local buy=S.Symbols.define("Action","Buy")
local action=S.Targets.command(graph,buy,{targets={},apply={
    a.let("first",pay()),a.let("second",pay()),report("first"),report("second"),
}})
local book=graph:compile(S.compose({entities={{id=1}},definitions={
    D.fact("Receipt","low:bool high:bool"),
}},defs:library(),action))
local base=require("lua.strata").open(arg[1],book)
assert(S.Targets.submit(base,1,base:record("Targets",buy.id),{},{}))
local function answer(s,n)
    local q=s:pending(1)
    if n==0 then assert(s:decline(1,q)) else assert(s:answer(1,q,q.choices[n])) end
    return C.recover(s)
end
for first=0,2 do
    local half=answer(base:fork(),first)
    for second=0,2 do
        local s=answer(half:fork(),second)
        C.equal("two debits",s:get(1,"coins"),6-first-second)
        local events=s:events("Receipt")
        C.equal("distinct decisions",#events,2)
        for i,n in ipairs({first,second}) do
            local receipt=s:inputsAt(events[i],"Receipt")
            C.equal("low method",receipt.low,n==1 and 1 or 0)
            C.equal("high method",receipt.high,n==2 and 1 or 0)
        end
    end
end

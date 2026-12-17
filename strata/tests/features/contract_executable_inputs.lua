-- A declaration must keep authority over its scalar after a scoped read.
-- Neither a cached value nor a different operation may change the quote.
local S=require("lua.standard.symbols")
local D=require("lua.standard.definition")
local a=require("lua.author")
local Session=require("lua.strata")
local C=require("tests.contracts.check")
local rate=S.define("Scale","Freight",{price=3,enabled=false})
local quote=S.define("Query","Quote")

local function build(scoped)
    local graph=S.catalog()
    local amount=a.constant(rate,"price")
    if scoped then amount=graph:scope(quote):lower(amount,"price") end
    local book=graph:compile{entities={{id=1}},definitions={
        D.query(quote,"","int",amount),
    }}
    return book,amount
end

for _,scoped in ipairs({false,true}) do
    local book,amount=build(scoped)
    local session=Session.open(arg[1],book)
    for _,s in ipairs({session,C.recover(session)}) do
        local price=S.describe(s,rate).contract.price
        C.equal("declared price",s:query(1,"Quote",{}),price)
        local uses=S.usedBy(s,rate)
        C.equal("one source",#uses,1)
        C.equal("price owner",uses[1].id,quote.id)
        if scoped then C.equal("price field",uses[1].details.property,"price") end
    end
    amount.value=9
    C.rejects("changed constant Scale.Freight.price",Session.open,arg[1],book)
    assert(not Session.check(arg[1],book))
end

local disabled=a.constant(rate,"enabled")
disabled.value=1
C.rejects("changed constant Scale.Freight.enabled",a.lower,{disabled})
local wrong=a.constant(rate,"price")
wrong.op="bool"
C.rejects("changed constant Scale.Freight.price",a.lower,{wrong})

-- The same typed reference must read the nearest application. A missing
-- child value cannot borrow a matching spelling from an outer scope.
local option=S.define("Option","Rate",{literals={enabled="boolean"}})
local other=S.define("Option","Rate",{literals={enabled="boolean"}})
local graph=S.catalog()
local scope=graph:scope(quote)
local parent=scope:application("outer",option,{values={enabled=true}})
local child=scope:application("inner",option,{parent="outer",values={enabled=false}})
parent("body","charge")
child("body.child","waiver")
local value=S.argument(option,"enabled")
C.rejects("unbound application argument",scope.lower,scope,value,"outside")
C.rejects("unbound application argument",scope.lower,scope,S.argument(other,"enabled"),"body.child")
C.rejects("expected scalar argument",S.argument,option,"unknown")
local read=scope:lower({outer=value,child=value},"body")
local enabled=a.and_then(read.outer,a.negate(read.child))
local game=graph:compile{entities={{id=1}},definitions={D.query(quote,"","bool",enabled)}}
local session=Session.open(arg[1],game)
C.equal("independent overrides",session:query(1,"Quote",{}),1)
local uses=S.describe(C.recover(session),quote).applications
C.list("parent value",uses.outer.reads.enabled,{"body.outer"})
C.list("child value",uses.inner.reads.enabled,{"body.child"})

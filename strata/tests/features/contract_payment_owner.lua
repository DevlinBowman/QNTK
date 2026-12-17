-- The debit named on a receipt must be the operation the cost declared.
-- Exercise a raw bill without relying on the symbol catalog to reject a swap.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local Session=require("lua.strata")
local P=S.Payment
local defs=S.Definitions()
local coins=defs:field("coins","int",5)
local alternate=defs:field("alternate","int",6)
local spec={balance=coins}
C.rejects("unknown cost property",P.Cost,"Fee",{balance=coins,suplier=function() return a.ref(2) end})
C.rejects("reserved cost property",P.Cost,"Fee",{balance=coins,policy={supplier="other"}})
local fee=P.Cost("Fee",spec)
local fake=P.Cost("Fee",{balance=alternate})
local function build(operation)
    local term=fee:build(fee(2),{origin=a.actor()})
    local bill=P.All{payer=a.actor(),source=a.actor(),terms={term}}
    local command=D.command("Purchase","",bill.apply)
    local library=P.library({fee})
    for i,def in ipairs(library.definitions) do
        if def.name==fee.operation.name then library.definitions[i]=operation or def end
    end
    return S.compose({entities={{id=1},{id=2}},definitions={command}},defs:library(),library)
end

local replacement=fake.operation:build()
C.rejects("foreign declaration",Session.open,arg[1],build(replacement))
replacement.declaration=nil
C.rejects("foreign declaration",Session.open,arg[1],build(replacement))

spec.balance=alternate
spec.supplier=function() return a.ref(2) end
local game=S.Symbols.catalog():compile(build())
local s=Session.open(arg[1],game)
assert(s:submit(1,"Purchase",{}))
local function verify(session)
    assert(session:get(1,"coins")==3 and session:get(2,"coins")==5)
    assert(session:get(1,"alternate")==6 and session:get(2,"alternate")==6)
    local paid=P.inspect(session,1,C.only(session,"Payment.committed").receipt)
    assert(paid.lines[1].symbol==fee.operation.id)
    local _,event=C.only(session,fee.operation.name)
    assert(session:occurrence(event).symbol==fee.operation.id)
end
verify(s)
verify(C.recover(s))
verify(s:replay())

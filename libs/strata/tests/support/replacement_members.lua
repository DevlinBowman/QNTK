-- A courier can use a single voucher on one shipment. Two physical copies
-- share the printed discount, but spending one cannot consume the other.
local T=require("lua.standard.timing")
local S=require("lua.standard.symbols")
local D=require("lua.standard.definition")
local a=require("lua.author")
local ship=S.define("Action","Ship")
local voucher=S.define("Coupon","Half")
local function book()
    local target,amount=a.arg("target"),a.arg("amount")
    local rules=T.replacements("Voucher",{
        actions={ship},chooser=a.get(target,"customer"),
        bindings=a.lookup("shipment",target),key=function(item) return a.get(item,"offer") end,
    })
    local terms={value=a.div(amount,2),optional=true,uses=1,when=a.lt(0,amount),declaration=voucher}
    local info=rules:add(ship,1,terms)
    assert(not pcall(rules.add,rules,ship,1,terms))
    assert(not pcall(rules.add,rules,S.define("Action","Ship"),2,terms))
    assert(not pcall(rules.add,rules,ship,2,{value=0,uses=0}))
    local fragment,methods=rules:compile()
    local charge=a.invoke(methods[ship.name],a.ref(3),8)
    return D.compose({
        entities={{id=1},{id=2},{id=3,customer=2},{id=4,shipment=3,offer=1},{id=5,shipment=3,offer=1}},
        fields={{"customer","ref",1},{"shipment","ref",1},{"offer","int",0},{"paid","int",0}},
        definitions={D.command("Bill","",{a.set(a.ref(3),"paid",charge)})},
    },fragment),info
end

return function(lib)
    local spec,info=book()
    local s=require("lua.strata").open(lib,spec)
    assert(s:submit(1,"Bill",{}) and not s:pending(1))
    assert(s:answer(2,s:pending(2),5))
    s=s:restore(s:save())
    local ask=s:pending(2)
    assert(ask.requirement=="may" and not s:answer(1,ask,1))
    assert(s:decline(2,ask) and s:answer(2,s:pending(2),1))
    assert(s:get(3,"paid")==4 and T.remaining(s,4,info)==0 and T.remaining(s,5,info)==1)
    local events=s:events(info.receipt)
    local declined=s:inputsAt(events[1],info.receipt)
    assert(#events==2 and declined.member==5 and declined.accepted==0 and declined.after==8)
    assert(s:submit(1,"Bill",{}) and s:answer(2,s:pending(2),1))
    assert(s:submit(1,"Bill",{}) and not s:pending(2) and s:get(3,"paid")==8)
    assert(#s:events(info.receipt)==3 and s:save()==s:replay():save())
end

-- A declaration owns its data. Mutating a source table or a returned view
-- cannot redirect a typed input, alter its application schema or replace a binding.
local S=require("lua.standard.symbols")
local Symbol=require("lua.symbol")
local D=require("lua.standard.definition")
local Session=require("lua.strata")
local C=require("tests.contracts.check")
local original=S.define("Concept","Carrier")
local other=S.define("Concept","Cargo")
local inputs={original}
local schema={amount="integer"}
local subject=S.binding("subject",original)
local source={inputs=inputs,literals=schema,attributes={rate=2}}
local named=S.define("Pattern","Travel",source)
inputs[1],schema.amount,source.attributes.rate=other,"string",0
assert(named.inputs[1]==original and named.literals.amount=="integer" and named.attributes.rate==2)
named.inputs[1]=other
named.attributes.rate=0
Symbol.fields(named).literals.amount="string"
assert(named.inputs[1]==original and named.literals.amount=="integer" and named.attributes.rate==2)
local terms={links={subject},filter={result=original}}
local nextSlot=S.binding("next",other,terms)
terms.links[1]=nil
nextSlot.filter.result=other
assert(nextSlot.links[1]==subject and nextSlot.filter.result==original)

local graph=S.catalog()
local owner=S.define("Action","TravelOrder")
local scope=graph:scope(owner)
C.rejects("expected integer",scope.application,scope,"rate",named,{values={amount="two"}})
scope:application("rate",named,{values={amount=2}})
local spec=graph:compile{entities={{id=1}},definitions={D.command(owner,"",{})}}
local s=Session.open(arg[1],spec)
local function verify(session)
    local info=S.describe(session,named)
    assert(info.contract.inputs[1]=="Carrier" and info.contract.attributes.rate==2)
    assert(S.usedBy(session,original)[1].id==named.id)
    assert(S.describe(session,owner).applications.rate.values.amount==2)
end
verify(s)
verify(C.recover(s))

-- Changing a fact's order must never swap equal-typed operands. Exercise
-- inline and retained publication in a game that has no QNTK host.
local D=require("lua.standard.definition")
local a=require("lua.author")
local S=require("lua.standard")
local Session=require("lua.strata")
local fact=S.Symbols.define("Fact","Parcel")
local packet=D.fact(fact,"recipient:int sender:int insured:bool")
local delivered=D.fact("Delivered","sender:int recipient:int insured:bool parcel:event")
local values={sender=8,recipient=3,insured=false}
local publish=a.let("parcel",D.publish(packet,values))
local confirm=D.emit(delivered,{
    sender=8,recipient=3,insured=false,parcel=a.var("parcel"),
})
local steps=D.steps({publish},{},confirm)
assert(steps[1]==publish and steps[2]==confirm and #steps==2)
assert(not pcall(D.steps,{},nil))
assert(not pcall(D.steps,{[2]=publish}))
assert(not pcall(D.steps,{ignored=confirm}))
assert(not pcall(D.steps,{{}}))
assert(not pcall(D.steps,{op="return",confirm}))
assert(not pcall(D.emit,D.fact(S.Symbols.define("Operation","Other"),""),{}))
assert(not pcall(D.emit,packet,{sender=8,recipient=3}))
assert(not pcall(D.publish,packet,{sender=8,recipient=3,insured=false,other=4}))
assert(not pcall(D.publish,packet,values,1))
assert(not pcall(D.emit,D.command("Bad","",{}),{}))
local game=S.Symbols.catalog():compile {
    entities={{id=1}},definitions={packet,delivered,D.command("Send","",steps)},
}
local s=Session.open(arg[1],game)
assert(s:submit(1,"Send",{}))
for _,session in ipairs({s,s:restore(s:save()),s:replay()}) do
    local receipt=session:latest("Delivered").inputs
    local parcel=session:occurrence(receipt.parcel)
    assert(parcel.name==fact.name and parcel.inputs.sender==8 and parcel.inputs.recipient==3)
    assert(receipt.sender==8 and receipt.recipient==3)
    assert(receipt.insured==parcel.inputs.insured and receipt.insured==0)
end

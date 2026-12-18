-- An unrelated game carries one measured quantity into an award. Keep
-- unpublished fields, competing measurements and stage-local arguments separate.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("lua.standard.content")
local S=require("lua.strata")
local P=require("lua.prose")

local fact=D.fact("Delivery","shipped:int ordered:int internal:int recipient:ref")
local shipped={role="quantity",admission="stock",resolution="credit"}
local fields={shipped=shipped,ordered={role="quantity"},recipient={role="subject"}}
local book={
    entities={{id=1}},fields={{"points","int",0}},
    definitions={
        D.context(fact,fields),D.fact("Internal","value:int"),
        D.export(D.procedure("Reward","points:int",{a.set(a.actor(),"points",a.arg("points"))})),
        D.command("Ship","",{a.emit("Delivery",3,9,45,a.actor())}),
    },
}

assert(not fact.context)
assert(not pcall(D.context,fact,{missing={}}))
assert(not pcall(D.context,fact,{ordered={concept="Person"}}))
assert(not pcall(D.context,fact,{shipped=shipped,ordered=shipped}))
assert(not pcall(D.context,fact,{shipped={resoluton="credit"}}))
assert(#C.describe(book)==1 and #C.describe(book,{semantics=true})==1)
assert(not C.interface(book).Delivery)
local rows=C.describe(book,{occurrences=true})
assert(#rows==2 and rows[1].name=="Delivery" and #rows[1].fields==3)
assert(not rows[1].params and not rows[1].inputs)
assert(rows[1].fields[3].name=="recipient")
rows[1].fields[1].bindings.resolution="wrong"
local reader=P.new(book,{actions={Reward={forms={"award {points} points"}}},
    roles={int={points="Count"}},rules={Count={{"context","that many"}}}})
assert(not reader.events.Internal and not reader.actions.Delivery)
local requirement=reader.actions.Reward.inputs.points
local function bind(stage)
    return reader:evidence("Delivery",stage,requirement,"quantity")
end
local none,why=bind("capture")
assert(not none and why:find("Delivery.shipped",1,true) and why:find("Delivery.ordered",1,true))
assert(not bind("other") and not reader:evidence("Internal","resolution",requirement))
assert(not reader:evidence("Delivery","resolution",{type="ref"},"subject"))
assert(bind("admission").name=="stock" and bind("resolution").name=="credit")

local tree=assert(reader:parse("Award that many points."))
local step=assert(reader:call(tree,{},function(r,slot,env,def,key)
    assert(slot.name=="context")
    return r:evidence("Delivery","resolution",def.inputs[key],"quantity")
end))
local game=C.install(book,{D.ability("Pay","credit:int",{step})})
local stock=assert(bind("admission"))
table.insert(game.definitions,D.procedure("Accept","stock:int",{
    a.guard(a.lt(0,stock),"empty delivery"),a.invoke("Pay",stock),
}))
game.rules={D.rule("after","RewardDelivery","Delivery",{a.invoke("Accept",a.arg("shipped"))})}
local s=S.open(arg[1],game)
assert(s:submit(1,"Ship",{}))
assert(s:get(1,"points")==3 and s:save()==s:replay():save())

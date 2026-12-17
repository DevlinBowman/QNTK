-- Use the same transfer twice, including a skipped first branch. Editing
-- only executable inputs or attribution must never change the admitted rule.
local a=require("lua.author")
local S=require("lua.standard.symbols")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local Session=require("lua.strata")
local C=require("tests.contracts.check")
local owner=S.define("Action","Dispatch",{present={"buyer"}})
local debit=S.define("Action","Debit")
local fee=S.define("Cost","Fee",{literals={amount="integer"}})
local present=S.define("Query","Present")

local function build(transform,indirect)
    local graph=S.catalog()
    local scope=graph:scope(owner)
    local function charge(site)
        local terms={amount=3}
        local bind=scope:application(site,fee,{values=terms})
        bind(site..".body","apply")
        return scope:lower(a.invoke(debit,a.arg("buyer"),S.argument(fee,"amount")),site..".body")
    end
    local first,second=charge("first"),charge("second")
    if transform then transform(second) end
    local guard=a.arg("both")
    local route=D.command(owner,"buyer:ref other:ref both:bool",{
        a.when(indirect and a.var("enabled") or guard,{first}),second,
    })
    if indirect then table.insert(route.body,1,a.let("enabled",guard)) end
    local payer=a.arg("payer")
    local book=graph:compile{entities={{id=1},{id=2}},fields={{"balance","int",10}},definitions={
        route,D.query(present,"item:ref","bool",a.live(a.arg("item"))),
        D.procedure(debit,"payer:ref price:int",{
            a.set(payer,"balance",a.sub(a.get(payer,"balance"),a.arg("price"))),
        }),
    }}
    return book,first,second,route
end

local function verify(s)
    local event=s:events("Debit")[1]
    local hit=s:occurrence(event)
    local site=hit.application.site
    local app=S.describe(s,owner).applications[site]
    C.list("price input",app.reads.amount,{"second.body.inputs.2"})
    C.equal("second only",#s:events("Debit"),1)
    C.equal("right site",site,"second")
    C.equal("right explanation",S.explain(s,event).operation.application.site,site)
    C.equal("declared amount",hit.inputs.price,app.values.amount)
    C.equal("right payer",s:get(1,"balance"),10-app.values.amount)
    C.equal("other unchanged",s:get(2,"balance"),10)
end

local function play(book)
    local s=Session.open(arg[1],book)
    C.command(s,1,"Dispatch",{1,2,0})
    verify(s)
    verify(C.recover(s))
end

local function reject(change)
    local book,first,second,route=build()
    change(first,second,route)
    C.rejects("invalid call site",Session.open,arg[1],book)
    assert(not Session.check(arg[1],book))
end

local book=build()
play(book)
play(D.compose(book,{definitions={D.query("Extra","","int",1)}}))
play(R.publish(book,{present=present}))
play(build(function(call) call.inputs[2]=a.add(0,call.inputs[2]) end))
play(build(nil,true))
C.rejects("application argument",build,function(call) call.inputs[2]=9 end)
C.rejects("application argument",build,function(call) call.inputs[2]=a.add(0,9) end)
C.rejects("application argument",build,function(call) call.inputs[2].value=9 end)
C.rejects("application argument",build,function(call) call.inputs[2]=3 end)
reject(function(first,second)
    first.sourceUse.index,second.sourceUse.index=second.sourceUse.index,first.sourceUse.index
end)
reject(function(first,second) first.sourceUse,second.sourceUse=second.sourceUse,first.sourceUse end)
reject(function(_,second) second.inputs[2]=9 end)
reject(function(_,second) second.inputs[1]=a.arg("other") end)
reject(function(_,second) second.sourceUse=nil end)
reject(function(_,_,route) route.body[1].inputs[1]=true end)
reject(function(_,_,route) table.remove(route.body,2) end)
local changed,_,call=build()
call.inputs[2]=9
C.rejects("invalid call site",D.compose,changed,{definitions={D.query("Another","","int",2)}})
C.rejects("invalid call site",R.publish,changed,{present=present})

-- Both call sites, their arguments and their attribution remain exact.
-- A different earlier assignment or callee can still change the charge.
local function indirectEdit(change,name)
    local book,_,_,route=build(nil,true)
    change(route,book.definitions[3])
    C.rejects(name,Session.open,arg[1],book)
    assert(not Session.check(arg[1],book))
    C.rejects(name,D.compose,book,{definitions={D.query("Unrelated","","int",7)}})
    C.rejects(name,R.publish,book,{present=present})
end
indirectEdit(function(route) route.body[1].inputs[1]=true end,"Dispatch")
indirectEdit(function(_,procedure) procedure.body[1].inputs[2].inputs[2]=9 end,"Debit")

-- A constructor can extend a published proposal. Rebuilding the insertion
-- must account for its arguments and leave the old effect intact.
local function proposal()
    local effect=a.set(a.arg("payer"),"balance",7)
    local base=D.proposal(debit,"payer:ref",{},{effect})
    local game=S.catalog():compile{entities={{id=1}},fields={{"balance","int",10}},definitions={
        base,D.command("Go","",{a.invoke(debit,a.ref(1))}),
    }}
    return game,base
end
local game,base=proposal()
local pause=a.guard(true,"halt")
game.definitions[1]=D.intercept(D.admit(base,{a.guard(true,"entry")}),pause)
local result=D.compose(game)
local s=Session.open(arg[1],result)
C.command(s,1,"Go",{})
C.equal("after intervention",C.recover(s):get(1,"balance"),7)
pause.inputs[1]=false
C.rejects("proposal insertion",D.compose,game)
C.rejects("changed program Debit",Session.open,arg[1],result)

local altered,original=proposal()
local old=original.body[original.intervention]
original.body[original.intervention]=a.set(a.arg("payer"),"balance",1)
altered.definitions[1]=D.intercept(original,a.guard(true,"halt"))
C.rejects("changed program Debit",D.compose,altered)
original.body[original.intervention]=old
C.rejects("proposal insertion",D.compose,altered)

-- Keep raw fragments usable without a catalog. The resolved instruction
-- executes on its own but cannot claim an application from a missing book.
local plain=build()
plain.records=nil
local raw=Session.open(arg[1],plain)
C.command(raw,1,"Dispatch",{1,2,0})
C.equal("plain charge",raw:get(1,"balance"),7)
assert(not raw:occurrence(raw:events("Debit")[1]).application)

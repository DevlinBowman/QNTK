-- Bind a selector and its payload once. Admission-only checks must stay
-- on the command and deferred selection must preserve the accepted payload.
local S=require("lua.standard")
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local T,Timing=S.Targets,S.Timing
local define=S.Symbols.define
local unit=define("Concept","Unit")
local choice=define("Selector","Other",{result=unit})
local profile=Timing.define{activation=Timing.Requested,allowance={true},
    execution=Timing.Immediate,interruption=Timing.Exclusive}
local who={name="sender",type="ref",value=a.arg("from")}
local amount={name="amount",type="int",value=a.add(a.original("quantity"),1)}
local plan=T.define{
    context={who,amount},origin="sender",targets={T.bind("dest",choice)},
    items=function(_,ctx) return a.erase(a.list(a.ref(1),a.ref(2)),ctx.origin) end,
}
C.rejects("duplicate work input",T.define,{context={who,who}})
C.rejects("missing work input",T.define,{context={{name="x",type="int"}}})
C.rejects("already bound",plan.pack,plan,{})
C.rejects("duplicate input dest",plan.install,plan,{params="dest:ref"})
-- The effect may read the context in a new lexical scope. Reusing a plan
-- must never mutate a caller's prefix when it appends its target arguments.
local prefix={a.arg("sender"),a.arg("amount")}
local signature,values,params=plan:resolution(prefix)
C.equal("unchanged argument prefix",#prefix,2)
C.equal("same work arity",#plan:enqueue(prefix),#D.parameters(params))
C.equal("second installation",#select(2,plan:resolution(prefix)),#values)
local definitions={
    D.procedure("Apply",signature,{
        a.set(a.arg("dest"),"total",a.arg("amount")),
        a.set(a.arg("dest"),"giver",a.arg("sender")),
    }),
    D.procedure("Deliver",params,{a.invoke("Apply",unpack(values))}),
}
local row=plan:install{
    route="Send",definitions=definitions,params="quantity:int permit:int from:ref",
    requires={{"allowed",a.eq(a.arg("permit"),1)}},
    commit=function(slots,intent)
        return {Timing.admit(profile,{proc="Deliver",plan=plan,controller=a.actor(),slots=slots,intent=intent})}
    end,
}
-- Another route uses the same plan but admission depends on the selected
-- destination. An earlier fixed argument must reach that decision unchanged.
local quoted=plan:install{
    route="Quote",definitions=definitions,params="quantity:int permit:int from:ref",
    requires={{"limit",a.lt(a.get(a.arg("dest"),"total"),a.arg("quantity")),reason="full"}},
    commit=function(_,intent) return {a.set(a.nth(intent,1),"total",a.arg("quantity"))} end,
}
local commit
for _,def in ipairs(definitions) do
    if def.name=="Send.commit" then commit=def end
end
C.list("forwarded arguments",D.parameters(assert(commit).params),{"quantity","from","intent"})
local game=require("lua.strata").open(arg[1],{
    definitions=definitions,entities={{id=1},{id=2}},fields={{"total","int",0},{"giver","ref",1}},
})
local before=game:save()
C.list("quoted subject",select(2,T.choices(game,1,quoted,{1,1,1})),{2})
C.list("blocked quote",select(2,T.choices(game,1,quoted,{0,1,1})),{})
C.equal("quoted reason",T.check(game,1,quoted,{0,1,1},{dest=2}).reason,"full")
local purchase=game:fork()
assert(T.submit(purchase,1,quoted,{1,1,1},{dest=2}))
C.equal("applied quote",C.recover(purchase):get(2,"total"),1)
assert(not T.submit(game,1,row,{6,0,1}))
assert(not T.submit(game,1,row,{6,1,1},{dest=1}))
C.unchanged("failed admission",game,before)
local _,options=T.choices(game,1,row,{6,1,1})
C.list("bound viewpoint",options,{2})
assert(T.submit(game,1,row,{6,1,1}))
game=game:restore(game:save())
assert(game:answer(1,game:pending(1),2))
assert(game:get(2,"total")==7 and game:get(2,"giver")==1)
assert(T.submit(game,1,row,{8,1,2},{dest=1}))
assert(game:get(1,"total")==9 and game:get(1,"giver")==2)
C.recover(game)

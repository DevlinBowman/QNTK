-- A pass grants access to a second destination. Redeeming it cannot
-- change the pending choice, while closing a destination still matters.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local C=require("tests.contracts.check")
local T,Timing=S.Targets,S.Timing
local define,filter=S.Symbols.define,S.Selection.filter
local room=define("Concept","Room")
local rooms=define("Query","Rooms",{result=room})
local access=define("Query","Access",{returns="bool"})
local open=filter("Open",rooms,{requires=define("Query","Available")})
local public=filter("Public",open,{requires=define("Query","PublicRoom")})
local selectors={Open=open,Public=public}
local policy=T.refinement("Pass",{base=open,yes=open,no=public,input="pass",test=access})
local graph=S.Symbols.catalog{selectors=selectors}
local owner=define("Ability","Visit")
local bound=T.bind("room",open)
local linked=T.link(graph:scope(owner),bound,selectors,{[open]={policy=policy,printed=false}})
assert(linked.selector=="Public" and bound.selector==open)
C.rejects("unknown target context",T.define,{targets={linked},selectors=selectors})
C.rejects("refinement",T.refinement,"Escape",{base=open,yes=filter("All",rooms),no=public,input="pass",test=access})
local pass=a.get(a.actor(),"pass")
local plan=T.define{selectors=selectors,targets={linked},
    context={{name="pass",type="bool",preview=pass,value=a.var("held")}}}
local profile=Timing.define{activation=Timing.Requested,allowance={true},
    execution=Timing.Queued,interruption=Timing.Open}
local _,_,params=plan:resolution()
local valid,complete=plan:recheck(a.arg,a.controller())
local defs={
    D.query(rooms,"","list",a.list(a.ref(2),a.ref(3),a.ref(4))),
    D.query(open.requires,"room:ref","bool",a.get(a.arg("room"),"open")),
    D.query(public.requires,"room:ref","bool",a.eq(a.arg("room"),a.ref(2))),
    D.query(access,"pass:bool","bool",a.arg("pass")),
    D.procedure("Enter",params,{
        a.guard(a.both(complete,valid),"not eligible"),
        a.set(a.controller(),"destination",a.nth(a.arg("targets"),1)),
    }),
    D.command("Finish","",{a.resolve_at(a.work_at(1))}),
    D.interrupt("Close","room:ref",{a.set(a.arg("room"),"open",false)}),
}
local row=plan:install{route="Visit",definitions=defs,commit=function(slots,intent)
    return {a.let("held",pass),a.set(a.actor(),"pass",false),
        Timing.admit(profile,{proc="Enter",plan=plan,controller=a.actor(),slots=slots,intent=intent})}
end}
local game=graph:compile{fields={{"open","bool",true},{"pass","bool",false},{"destination","ref",1}},
    entities={{id=1,pass=true},{id=2},{id=3},{id=4,open=false}},definitions=defs}
local s=require("lua.strata").open(arg[1],game)
local function choices(session,expected)
    C.list("legal rooms",select(2,T.choices(session,1,row,{})),expected)
end
choices(s,{2,3})
assert(not T.submit(s,1,row,{},{room=4}))
local direct=s:fork()
assert(T.submit(direct,1,row,{},{room=3}))
choices(C.recover(direct),{2})
assert(not T.check(direct,1,row,{},{room=3}).ok)
assert(T.submit(s,1,row,{}))
s=C.recover(s)
C.equal("pass redeemed",s:get(1,"pass"),0)
C.list("admitted rooms",s:pending(1).choices,{2,3})
local closed=s:fork()
assert(closed:submit(1,"Close",{3}))
assert(closed:answer(1,closed:pending(1),3))
C.equal("no visit",C.recover(closed):get(1,"destination"),1)
assert(s:answer(1,s:pending(1),3))
assert(s:submit(1,"Finish",{}))
C.equal("admitted visit",C.recover(s):get(1,"destination"),3)

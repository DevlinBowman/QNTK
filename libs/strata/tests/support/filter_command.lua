-- Use one composed filter in a direct command and in a later question.
-- A game supplies neither selector registration nor a second legality test.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local Session=require("lua.strata")
local a=require("lua.author")
local T=S.Targets
local define=S.Symbols.define
local Depot=define("Concept","Depot")
local All=define("Query","Depots",{result=Depot})
local HasRoom=define("Query","HasRoom")
local Depots=S.Selection.filter("Depots",All)
local Authorized=define("Query","Authorized")
local Open=S.Selection.filter("Open",Depots,{requires=HasRoom,where=Authorized})
local Route=define("Action","Route")

local function build()
    local graph=S.Symbols.catalog()
    local to=T.bind("to",Open)
    local command=T.command(graph,Route,{
        targets={to},requires={{name="ready",test=a.get(a.actor(),"room")}},
        apply={
            a.set(to,"room",false),
            a.let("inspection",S.Selection.from(Open,"reserve",{mode="sample",count=1})),
            S.Selection.may("backup",{
                a.let("next",S.Selection.from(Open,"reserve")),
                a.set(a.var("next"),"room",false),
            }),
        },
    })
    return graph:compile(S.compose({
        fields={{"room","bool",false},{"depot","bool",false}},
        entities={{id=1,room=true},{id=2,depot=true},{id=3,depot=true,room=true},
            {id=4,depot=true,room=true},{id=5,depot=true,room=true}},
        definitions={
            D.query(Authorized,"item:ref player:ref","bool",a.eq(a.arg("player"),a.ref(1))),
            D.query(All,"","list",a.lookup("depot",true)),
            D.query(HasRoom,"item:ref","bool",a.get(a.arg("item"),"room")),
        },
    },command))
end

local function captures()
    local plan=T.define{context="actor:ref active:bool",captures={
        {name="declaredAt",type="event",value=a.anchor()},
        {name="bonus",type="int",value=3,effect=true},
    }}
    local args=plan:pack{active=false,actor=1}
    assert(#args==5 and args[1]==1 and args[2]==false and args[5]==3)
    local signature,values,work=plan:resolution()
    assert(signature=="actor:ref active:bool bonus:int" and #values==3)
    assert(work=="actor:ref active:bool targets:list declaredAt:event bonus:int")
    assert(not pcall(plan.pack,plan,{actor=1}))
    assert(not pcall(plan.pack,plan,{actor=1,active=true,extra=true}))
    assert(not pcall(T.define,{context="actor:ref",captures={{name="actor",type="ref",value=1}}}))
    assert(not pcall(T.define,{captures={{name="bonus",type="int",value=1,effect=1}}}))
end

return function(lib)
    captures()
    local session=Session.open(lib,build())
    local record=session:record("Targets",Route.id)
    local before=session:save()
    local name,options=T.choices(session,1,record,{},{})
    assert(name=="to" and #options==3 and options[1]==3 and options[3]==5)
    local _,denied=T.choices(session,2,record,{},{})
    assert(#denied==0 and not T.submit(session,2,record,{},{to=3}))
    assert(not T.check(session,1,record,{},{to=1}).ok)
    assert(not T.submit(session,1,record,{},{to=2}))
    assert(session:save()==before)
    assert(T.submit(session,1,record,{},{to=3}))
    local sample=session:record("Selection","Select.Open.reserve.exact.sample")
    local event=session:events(sample.receipt)[1]
    local inputs=session:inputs(session:entry(session:position(event)))
    local jobs=session:items(inputs.selected)
    assert(#jobs==1 and (jobs[1]==4 or jobs[1]==5) and not inputs.offeredTo)
    local confirm=session:pending(1)
    assert(confirm.name=="backup" and session:answer(1,confirm,1))
    local restored=Session.open(lib,build()):restore(session:save())
    local reserve=restored:pending(1)
    assert(reserve.name=="reserve" and not restored:answer(1,reserve,3))
    assert(restored:answer(1,reserve,4))
    local applied=restored:events("Route.resolve.apply")[1]
    assert(S.Symbols.explain(restored,applied).calls[1].symbol==Route.id)
    assert(restored:get(3,"room")==0 and restored:get(4,"room")==0)
    assert(restored:get(5,"room")==1 and restored:save()==restored:replay():save())
end

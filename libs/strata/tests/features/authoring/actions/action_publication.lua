-- A loading dock uses the same admission for its public booking decision
-- and a live shipment. A second intervention can stop it before dispatch.
local a=require("lua.author")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local C=require("lua.standard.content")
local S=require("lua.standard.symbols")
local Engine=require("lua.strata")
local here=S.define("Concept","Docked")
local load=S.define("Action","Load",{public=true,present={"ship","tug"}})
local unload=S.define("Action","Unload",{public=true,present={"ship"}})
local secret=S.define("Action","Audit",{public=false})
local ship,tug,n=a.arg("ship"),a.arg("tug"),a.arg("amount")
local shipment=R.action(load,{
    params="ship:ref tug:ref amount:int",
    requires={{"amount",a.lt(0,n),reason="empty shipment"}},
    apply={a.set(ship,"cargo",n),a.emit("Loaded",ship,n)},
})
local audit=R.action(secret,{requires={},apply={}})
local remove=D.scope(D.procedure(unload,"ship:ref",{a.set(ship,"cargo",0)}),"chain")
local function docked(unit) return a.get(unit,"docked") end
local function dock(where)
    return D.compose({
        fields={{"docked","bool",false},{"cargo","int",0}},
        entities={{id=1},{id=2,docked=true},{id=3,docked=true}},
        definitions={
            R.concept(here,{where=where}),remove,
            D.fact("Loaded","ship:ref amount:int"),
            D.command("Dispatch","ship:ref tug:ref amount:int",{a.invoke(load,ship,tug,n)}),
            D.command("Ask","ship:ref tug:ref",{a.invoke(load,ship,tug,a.prompt("weight",a.actor(),1,5))}),
        },
    },shipment,audit)
end

local function publish(base)
    local count=0
    local function inspect(owner)
        if owner==load then
            count=count+1
            return a.guard(a.lt(n,5),"overloaded")
        end
    end
    local book=R.publish(base,{present=here,intervention=inspect})
    assert(count==1 and not remove.exported)
    assert(not pcall(R.publish,book,{present=here}))
    local api=C.interface(book)
    assert(api.Load and api["Load.allowed"] and api.Unload)
    assert(not api.Audit and not api["Audit.allowed"] and not api["Load.check.amount"])
    for _,row in ipairs(C.describe(book,{semantics=true})) do
        if row.name=="Load" then
            assert(row.category=="action" and row.allowed=="Load.allowed")
            assert(row.inputs[1].concepts[1]=="Docked" and row.inputs[2].concepts[1]=="Docked")
        elseif row.name=="Unload" then assert(row.category=="chain") end
    end
    for i,def in ipairs(book.definitions) do
        if def.name=="Load" then
            book.definitions[i]=D.intercept(def,a.guard(a.lt(n,4),"late sailing"))
        end
    end
    return S.catalog():compile(book)
end

local function reject(s,unit,vessel,weight,why,legal)
    local before=s:save()
    local args={unit,vessel,weight}
    assert(s:query(1,"Load.allowed",args)==(legal and 1 or 0))
    local probe=s:probe(1,{{command="Dispatch",args=args}})[1]
    assert(probe.status=="blocked" and s:save()==before)
    local ok,reason=s:submit(1,"Dispatch",args)
    assert(not ok and reason==why and s:save()==before)
end

local base=dock(docked)
assert(not pcall(R.publish,base))
local s=Engine.open(arg[1],publish(base))
reject(s,1,1,0,"absent ship")
reject(s,2,1,0,"absent tug")
reject(s,2,3,0,"empty shipment")
reject(s,2,3,5,"overloaded",true)
reject(s,2,3,4,"late sailing",true)
assert(s:submit(1,"Ask",{2,3}))
s=s:restore(s:save())
assert(s:answer(1,s:pending(1),3))
assert(s:get(2,"cargo")==3)
local event=s:events("Loaded")[1]
local trace=S.explain(s,event)
assert(trace.calls[2].symbol==load.id and trace.context.action==trace.calls[2].event)
assert(s:save()==s:replay():save())

local other=Engine.open(arg[1],publish(dock(function() return true end)))
assert(other:submit(1,"Dispatch",{1,3,2}) and other:get(1,"cargo")==2)
for _,keys in ipairs({{"missing"},{"amount"},{"ship","ship"}}) do
    local op=S.define("Action","Invalid",{public=true,present=keys})
    local bad={definitions={D.procedure(op,"ship:ref amount:int",{})}}
    assert(not pcall(R.publish,bad,{present=here}))
end

-- One depot issues crates to two trucks by alternating deliveries or whole
-- loads. A late refusal must restore both inventories and the assignment log.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local engine=require("lua.strata")
local objects=S.Definitions()
local fleet=objects:participants("Fleet",{seats={1,2,3}})
local crate=objects:concept("Crate",{where=function(item) return a.negate(fleet(item)) end})
local depot=objects:zone("Depot",{owner=fleet,accepts=crate,exclusive="Place",visibility="self"})
local truck=objects:zone("Truck",{owner=fleet,accepts=crate,exclusive="Place",capacity=2,visibility="self"})
local yard,left,right=a.ref(1),a.ref(3),a.ref(2)
local recipients=objects:query("Recipients","","list",a.list(left,right))
local function route(name,order)
    return S.Prefabs.deal(name,{
        source=depot,destination=truck,recipients=recipients,perRecipient=2,order=order,
        requires={{"dispatcher",a.eq(a.actor(),a.arg("from"))}},
    })
end
local invalid=S.Prefabs.deal("Invalid",{
    source=depot,destination=truck,recipients=a.list(left,a.ref(8)),
})
local dispatch=S.Symbols.define("Action","Load",{public=true,present={"from"}})
local load,pack=route(dispatch),route("Pack","blocks")
local supply=a.list(a.ref(4),a.ref(5),a.ref(6),a.ref(7),a.ref(8))
local spec=S.compose({
    entities={{id=1},{id=2},{id=3},{id=4},{id=5},{id=6},{id=7},{id=8}},
    fields={{"deny","bool",false}},
    definitions={
        D.command("Prepare","size:int",{a.each(a.take(supply,a.arg("size")),"item",{
            a.invoke(depot.add,yard,a.var("item")),
        })}),
        D.command("Block","",{a.invoke(truck.add,right,a.ref(8))}),
        D.command("Refuse","",{a.set(right,"deny",true)}),
        D.command("Go","",{load.distribute(yard)}),
        D.command("PackAll","",{pack.distribute(yard)}),
    },
    rules={D.rule("after","CheckLoad",truck.entered,{
        a.when(a.get(a.arg("owner"),"deny"),{a.deny("refused")}),
    })},
},objects:library(),load,pack,invalid)
local R=require("lua.standard.rulebook")
local C=require("lua.standard.content")
local published=R.publish(spec,{present=fleet})
local api=C.interface(published)
assert(api.Load and not api["Load.allowed"] and not api["Load.transfer"] and not api.Pack)
local base=engine.open(arg[1],S.Symbols.catalog():compile(published))
assert(not base:submit(1,"Go",{}))
assert(base:query(1,"Load.allowed",{4})==0)
local function ready(n)
    local s=base:fork()
    assert(s:submit(1,"Prepare",{n}))
    return s
end
local function reject(s,actor,why)
    local before=s:save()
    local result=s:probe(actor,{{query="Load.allowed",args={1}}})[1]
    assert(result.reason=="Load.check."..why,tostring(result.reason))
    assert(not s:submit(actor,"Go",{}) and s:save()==before)
end
local denied=ready(3):probe(1,{{query="Invalid.allowed",args={1}}})[1]
assert(denied.reason=="Invalid.check.assignment")
reject(ready(3),1,"supply")
reject(ready(4),2,"dispatcher")
local blocked=ready(4)
assert(blocked:submit(1,"Block",{}))
reject(blocked,1,"accepts")
local refused=ready(5)
assert(refused:submit(1,"Refuse",{}))
local before=refused:save()
local ok,reason=refused:submit(1,"Go",{})
assert(not ok and reason=="distribution denied" and refused:save()==before,tostring(reason))
assert(#refused:events(load.assigned)==0 and #refused:events(truck.entered)==0)

local function contents(s,zone,id)
    return table.concat(s:query_items(1,zone.members.name,{id}),",")
end
local function check(name,command,first,second)
    local s=ready(5)
    local r=s:record("Distribution",name)
    assert(r.source==depot.name and r.destination==truck.name and s:query(1,r.allowed,{1})==1)
    assert(s:submit(1,command,{}))
    assert(contents(s,truck,3)==first and contents(s,truck,2)==second and contents(s,depot,1)=="8")
    assert(not s:project(2,3,truck.name) and s:project(3,3,truck.name))
    assert(#s:events(depot.left)==4 and #s:events(truck.entered)==4)
    local event=s:events(r.completed)[1]
    local receipt=s:inputs(s:entry(s:position(event)))
    assert(table.concat(s:items(receipt.items),",")=="4,5,6,7" and receipt.perRecipient==2)
    assert(s:entry(s:position(receipt.distribution)).name==name)
    if name==dispatch.name then
        assert(base:record("SymbolProgram",name).id==dispatch.id)
    end
    local rows=s:events(r.assigned)
    assert(#rows==4)
    for i,id in ipairs(rows) do
        local row=s:inputs(s:entry(s:position(id)))
        assert(row.index==i and row.item==i+3 and row.distribution==receipt.distribution)
        assert(row.recipient==(first:find(tostring(row.item),1,true) and 3 or 2))
    end
    assert(s:save()==s:restore(s:save()):replay():save())
end
check("Load","Go","4,6","5,7")
check("Pack","PackAll","4,5","6,7")

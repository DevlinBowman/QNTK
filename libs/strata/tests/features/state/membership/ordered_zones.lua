-- A depot stages crates for loading. Use the same zone declarations for
-- authoring, private inspection, transfer checks and paired observations.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local engine=require("lua.strata")
local defs=S.Definitions()
local depot=defs:participants("Depot",{seats={1,2}})
local crate=defs:concept("Crate",{where=function(item) return a.negate(a.invoke(depot,item)) end})
local yard=defs:zone("Yard",{owner=depot,accepts=crate,exclusive="Place",visibility="self"})
local van=defs:zone("Van",{owner=depot,accepts=crate,exclusive="Place",capacity=1})
local load=S.Symbols.define("Action","Load")
local from,to,item=a.arg("from"),a.arg("to"),a.arg("member")
local move=S.transfer(load,yard,van,{public=true,requires={{"authority",a.eq(from,a.actor())}}})
local owner=a.actor()
local order=a.list(a.arg("first"),a.arg("second"))
local split=S.Zone.reorderPrefix(yard,owner,order,{destination=van,count=a.arg("count")})
local setup={entities={{id=1},{id=2},{id=3},{id=4},{id=5},{id=6}},definitions={
    D.command("Prepare","",{
        a.each(a.list(a.ref(3),a.ref(4),a.ref(5),a.ref(6)),"crate",{
            a.invoke(yard.add,a.actor(),a.var("crate")),
        }),
    }),
    D.command("Send","from:ref to:ref member:ref",{a.invoke(load,from,to,item)}),
    D.command("Sort","first:ref second:ref",{S.Zone.reorderPrefix(yard,owner,order)}),
    D.command("Split","first:ref second:ref count:int",{split}),
    D.command("Repeat","first:ref second:ref count:int",{split,split}),
    D.command("Shuffle","",{S.Zone.shuffle(yard,owner)}),
    D.command("Order","",{S.Zone.reorder(yard,owner,owner)}),
    D.interrupt("Recall","",{a.invoke(yard.remove,a.ref(1),a.ref(6))}),
    D.interrupt("Return","",{a.invoke(yard.add,a.ref(1),a.ref(6))}),
    D.query("Paired","","bool",a.eq(a.group_member(a.group_of(a.history(yard.left)),2),a.history(van.entered))),
}}
local graph=S.Symbols.catalog()
defs:declare(graph)
graph:programs(move)
setup.records=graph:records()
local s=engine.open(arg[1],S.compose(setup,defs:library(),move))
assert(s:submit(1,"Prepare",{}))
local ready=s:fork()
assert(s:project(1,1,yard.name) and not s:project(2,1,yard.name))
local function deny(actor,args,check)
    local before=s:save()
    local result=s:probe(actor,{{query="Load.allowed",args=args}})[1]
    assert(result.reason=="Load.check."..check,result.reason)
    assert(not s:submit(actor,"Send",args) and before==s:save())
end
deny(2,{1,2,4},"authority")
deny(1,{1,3,4},"owner")
deny(1,{1,2,2},"source")
assert(s:query(1,"Load.allowed",{1,2,4})==1 and s:submit(1,"Send",{1,2,4}))
deny(1,{1,2,5},"capacity")
assert(table.concat(s:query_items(1,yard.members.name,{1}),",")=="3,5,6")
assert(s:query(1,van.contains.name,{2,4})==1)
assert(s:query_items(1,van.owners.name,{4})[1]==2 and s:query(1,yard.assigned.name,{4})==1)
assert(#s:events(yard.left)==1 and #s:events(van.entered)==1 and s:query(1,"Paired",{})==1)
for _,zone in ipairs({yard,van}) do
    local indexed=false
    for _,use in ipairs(S.Symbols.usedBy(s,zone)) do
        if use.id==load.id and use.site=="set" then indexed=true end
    end
    assert(indexed)
end
assert(s:save()==s:restore(s:save()):replay():save())

local function members(session,zone)
    return table.concat(session:query_items(1,zone.members.name,{1}),",")
end
local function edited()
    local branch=ready:fork()
    local before=branch:save()
    for _,args in ipairs({{4,4,1},{3,6,1},{4,3,-1},{4,3,3},{4,3,2}}) do
        assert(not branch:submit(1,"Split",args) and before==branch:save())
    end
    assert(branch:submit(1,"Repeat",{4,3,0}) and members(branch,yard)=="4,3,5,6")
    assert(branch:submit(1,"Sort",{4,3}) and members(branch,yard)=="4,3,5,6")
    assert(branch:submit(1,"Split",{3,4,1}) and members(branch,yard)=="4,5,6")
    assert(members(branch,van)=="3" and #branch:events(yard.left)==0 and #branch:events(van.entered)==0)
    assert(branch:submit(1,"Shuffle",{}))
    local items=branch:query_items(1,yard.members.name,{1})
    table.sort(items)
    assert(table.concat(items,",")=="4,5,6" and branch:save()==branch:replay():save())
end

local function interrupted()
    local branch=ready:fork()
    assert(branch:submit(1,"Order",{}) and not branch:pending(2))
    assert(branch:answer(1,branch:pending(1),5) and branch:answer(1,branch:pending(1),4))
    assert(branch:submit(2,"Recall",{}))
    branch=branch:restore(branch:save())
    local before=branch:save()
    local ok,why=branch:answer(1,branch:pending(1),3)
    assert(not ok and why=="ordering changed" and before==branch:save())
    assert(members(branch,yard)=="3,4,5")
    assert(branch:submit(2,"Return",{}) and branch:answer(1,branch:pending(1),3))
    assert(members(branch,yard)=="5,4,3,6" and branch:save()==branch:replay():save())
end
edited()
interrupted()

-- Mix traditional and symbolic storage. A grid slot on an owned shelf
-- survives denial and clears on departure. Shared cells have no owner list.
local function placement()
    local layout=S.Space.grid("Layout",{width=2,height=1})
    local shelf=defs:zone("Shelf",{owner=depot,accepts=crate,exclusive="Place",grid=layout})
    local bin=S.Zone.define("Bin",{exclusive="Place",field="stored"})
    local put=S.transfer("Put",bin,shelf)
    local take=S.transfer("Take",shelf,bin)
    local one,box=a.ref(1),a.ref(3)
    local book=S.compose({entities=setup.entities,definitions={
        D.command("Stock","",{a.invoke("Bin.add",one,box)}),
        D.command("Store","x:int",{a.invoke("Put",one,one,box,a.arg("x"),1)}),
        D.command("Empty","",{a.invoke("Take",one,one,box)}),
    }},defs:library(),layout,bin,put,take)
    local session=engine.open(arg[1],book)
    assert(shelf.add.params=="owner:ref member:ref x:int y:int")
    assert(session:submit(1,"Stock",{}) and not session:submit(1,"Store",{3}))
    assert(session:submit(1,"Store",{2}) and session:get(3,shelf.slot)==2)
    assert(session:submit(1,"Empty",{}) and session:get(3,shelf.slot)==0)
    assert(session:save()==session:replay():save())
    local floor=defs:gridZone("Floor",{cell="Tile",member="Occupant"})
    assert(not pcall(S.transfer,"Wrong",floor,yard))
    assert(not pcall(S.transfer,"Wrong",yard,floor))
    assert(not pcall(S.Zone.reorderPrefix,yard,one,order,{destination=shelf,count=1}))
end
placement()

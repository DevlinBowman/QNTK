-- Test the standard library independently of any Quali module. The same
-- indexed coordinates drive sharing, neighborhood lookup and rollback.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local Session=require("lua.strata")

local function open(lib)
    local objects=S.Definitions()
    local field=objects:gridZone("Meadow",{cell="Tile",member="Animal",adjacency="diagonal"})
    local size={width=3,height=2}
    local animals={{id=1},{id=2}}
    for _,animal in ipairs(animals) do
        animal[field.field.name],animal[field.x.name],animal[field.y.name]=true,1,1
    end
    S.Zone.populate(field,animals,size)
    local graph=S.Symbols.catalog()
    objects:declare(graph)
    local gate=S.Symbols.define("Permission","Graze")
    local float=S.Symbols.define("Query","Float",{ignoreOccupancy=true,prevents=gate})
    local sleep=S.Symbols.define("Query","Sleep",{prevents=gate})
    local traits={float,sleep}
    graph:declare(float)
    graph:declare(sleep)
    local meadow=field:build(size,{traits=traits})
    graph:programs(meadow)
    local Grid=S.Space.movement
    local spec=S.compose({
        entities=animals,records=graph:records(),
        fields={{"airborne","bool",false},{"asleep","bool",false}},
        definitions={
            D.query(float,"animal:ref","bool",a.get(a.arg("animal"),"airborne")),
            D.query(sleep,"animal:ref","bool",a.get(a.arg("animal"),"asleep")),
            D.query("CannotGraze","","bool",S.Traits.prevents(traits,gate,a.ref(2))),
            D.command("Change","air:bool rest:bool",{
                a.set(a.ref(2),"airborne",a.arg("air")),a.set(a.ref(2),"asleep",a.arg("rest")),
            }),
            D.query("Nearby","tile:ref","list",S.Space.neighbors(field,a.arg("tile"),{order="identity"})),
            D.query("Reach","tile:ref","list",S.Space.range(field,a.arg("tile"),1,{cells=true})),
            D.query("Wide","tile:ref","list",S.Space.range(field,a.arg("tile"),2,{cells=true})),
            D.query("Radius","tile:ref n:int","list",S.Space.range(field,a.arg("tile"),a.arg("n"))),
            D.command("Enter","",{a.invoke("Hop",a.ref(2),1,0)}),
            D.command("Swap","",{a.invoke("SwapAnimals",a.ref(1),a.ref(2))}),
            D.command("Travel","approve:bool",{
                a.invoke("Hop",a.ref(1),1,0),a.guard(a.arg("approve"),"cancelled"),
            }),
        },
    },objects:library(),meadow,Grid.move(field,"Hop"),Grid.exchange(field,"SwapAnimals"))
    return Session.open(lib,spec),field
end

-- Losing one of two restrictions leaves the other in force. Only Float
-- changes entry, and it gives no other animal permission to pass.
local function traits(s)
    assert(s:query(1,"CannotGraze",{})==0)
    assert(s:submit(1,"Change",{true,true}) and s:query(1,"Hop.allowed",{2,1,0})==1)
    assert(s:query(1,"CannotGraze",{})==1)
    assert(s:submit(1,"Change",{false,true}) and not s:submit(1,"Enter",{}))
    assert(s:query(1,"CannotGraze",{})==1)
    assert(s:submit(1,"Change",{true,false}) and s:submit(1,"Enter",{}))
    assert(s:query(1,"CannotGraze",{})==1)
    assert(s:submit(1,"Change",{false,false}) and s:query(1,"CannotGraze",{})==0)
end

return function(lib)
    local s,field=open(lib)
    local function list(query,...) return s:query_items(1,query.name,{...}) end
    assert(#list(field.cells)==6 and #list(field.members)==2)
    assert(#list(field.at,1,1)==2 and #list(field.occupants,3)==2)
    assert(#list(field.cellsAt,4,1)==0 and #s:query_items(1,"Nearby",{3})==3)
    assert(s:query(1,field.contains.name,{1})==1 and s:query(1,field.contains.name,{3})==0)
    assert(table.concat(s:query_items(1,"Reach",{3}),",")=="3,4,6,7")
    assert(#s:query_items(1,"Wide",{3})==6 and #s:query_items(1,"Radius",{5,2})==2)
    assert(#s:query_items(1,"Radius",{5,1})==0)
    assert(s:query(1,field.unoccupied.name,{4})==1 and s:query(1,field.unoccupied.name,{1})==0)
    assert(s:query(1,field.clear.name,{4,1})==0 and #list(field.blockers,1,1)==2)
    local same=s:fork()
    assert(same:submit(1,"Swap",{}) and #same:events(field.departed)==0)
    local before=s:save()
    assert(not s:submit(1,"Travel",{false}) and s:save()==before)
    assert(s:submit(1,"Travel",{true}))
    assert(list(field.cellsOf,1)[1]==4 and list(field.occupants,3)[1]==2)
    assert(#list(field.at,1,1)==1 and list(field.occupants,4)[1]==1)
    local function record(name,i)
        return table.concat(s:entry(s:position(s:events(name)[i])).args,",")
    end
    assert(record(field.moved,1)=="1,1,1,2,1")
    local saved=s:save()
    assert(s:query(1,"Hop.allowed",{2,1,0})==0 and not s:submit(1,"Enter",{}) and s:save()==saved)
    traits(s:fork())
    assert(s:submit(1,"Swap",{}) and #s:events(field.moved)==1)
    local function inspect(i)
        local event=s:events(field.departed)[i]
        local row=S.Space.movement.inspect(s,field,event)
        return table.concat({row.unit,row.fromX,row.fromY,row.toX,row.toY},",")
    end
    assert(inspect(1)=="1,1,1,2,1" and inspect(2)=="1,2,1,1,1" and inspect(3)=="2,1,1,2,1")
    assert(#s:events(field.departed)==3 and list(field.occupants,4)[1]==2)
    assert(s:replay():save()==s:save())
end

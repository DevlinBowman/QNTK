-- Compare inline footprints, stored offsets and single-subject membership
-- against hand enumerated points, including inactive and off-board origins.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local P=S.Space
local defs=S.Definitions()
local board=defs:gridZone("Board",{cell="Tile",member="Unit",field="inside",x="x",y="y"})
local entities={
    {id=1,x=2,y=1,inside=true},
    {id=2,x=3,y=1,inside=true},
    {id=3,x=2,y=2,inside=true},
    {id=4,x=3,y=1,inside=true},
    {id=5,x=4,y=1},
    {id=6,forward=1},{id=7,right=1},{id=8,right=2},
}
local size={width=3,height=2}
S.Zone.populate(board,entities,size)
local function reject(reason,fn,...)
    local ok,why=pcall(fn,...)
    assert(not ok and tostring(why):find(reason,1,true),tostring(why))
end
reject("invalid pattern catalog name",P.patterns,1,{})
for _,spec in ipairs({{x="alt"},{y="alt"},{grid="Foreign"}}) do
    spec.zone=board
    reject("zone owns projection coordinates",P.project,spec)
end
for _,spec in ipairs({{},{points=a.empty()},{points=a.empty(),origin=a.ref(1)}}) do
    reject("expected points, origin and pattern parameters",P.pattern,"Missing",spec)
end
local catalog=P.patterns("Path",function(row)
    row.id=#entities+1
    entities[row.id]=row
end)
for _,invalid in ipairs({"1",0.5,2147483648}) do
    reject("expected integer right, forward",catalog.add,catalog,1,{{0,1},{invalid,1}})
end
C.equal("all offsets checked before allocation",#entities,14)
catalog:add(1,{{0,1},{1,0},{2,0}})
local points=a.list(a.ref(6),a.ref(7),a.ref(8))
local offsets={{forward=1,right=0},{forward=0,right=1},{forward=0,right=2}}
local one=a.ref(1)
local function where(item) return a.negate(a.eq(item,a.ref(4))) end
local function pair(name,options)
    options.origin,options.params,options.offsets=options.origin or one,"",offsets
    local inline=D.query(name.."Inline","","list",P.project(options))
    local stored
    if options.zone then
        options.pattern=1
        stored=catalog:project(name,options)
    else
        options.points=points
        stored=P.pattern(name,options)
    end
    return S.compose({definitions={inline}},stored)
end
local active=a.get(one,"enabled")
local source=a.filter(a.list(one),"unit",active)
local dx,dy=P.displacement(one,1,2)
local game=S.compose({
    entities=entities,fields={{"fx","int",0},{"fy","int",1},{"enabled","bool",true},
        {"right","int",0},{"forward","int",0}},
    definitions={
        D.query("At","","list",P.at(3,1)),
        D.query("DX","","int",dx),D.query("DY","","int",dy),
        D.command("Off","",{a.set(one,"enabled",false)}),
        D.command("Leave","",{a.set(one,"inside",false)}),
        D.command("Extreme","",{a.set(one,"x",2147483647)}),
    },
},defs:library(),board:build(size),catalog:library(),
    pair("Local",{zone=board,active=active,where=where}),
    pair("Scoped",{zone=board,origin=a.nth(source,1),active=active,where=where}),
    pair("Conditional",{origin=a.nth(source,1),active=active}),
    pair("Raw",{}),pair("Clipped",{grid=board.grid.name,order="identity"}))
local s=require("lua.strata").open(arg[1],game)
local function verify(name,expected)
    local before=s:save()
    C.list(name.." stored",s:query_items(1,name,{}),expected)
    C.list(name.." inline",s:query_items(1,name.."Inline",{}),expected)
    local included={}
    for _,id in ipairs(expected) do included[id]=1 end
    for id=1,#entities do
        C.equal(name.." membership",s:query(1,name..".contains",{id}),included[id] or 0,{id})
    end
    C.unchanged("footprint isolation",s,before)
end
C.list("coordinates",s:query_items(1,"At",{}),{2,4,11})
C.equal("right",s:query(1,"DX",{}),2)
C.equal("forward",s:query(1,"DY",{}),1)
verify("Raw",{3,13,2,4,11,5})
verify("Conditional",{3,13,2,4,11,5})
verify("Local",{3,2})
verify("Scoped",{3,2})
C.command(s,1,"Off",{})
verify("Local",{})
verify("Conditional",{})
verify("Scoped",{})
verify("Clipped",{2,3,4,11,13})
C.command(s,1,"Leave",{})
C.command(s,1,"Extreme",{})
s=C.recover(s)
verify("Local",{})
verify("Clipped",{})

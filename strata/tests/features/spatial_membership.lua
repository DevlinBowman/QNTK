-- A surveyor can share a square with a beacon. A wall blocks passage,
-- and retained coordinates after departure must grant no spatial rights.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local defs=S.Definitions()
local solid=defs:field("solid","bool",false)
local map=defs:gridZone("Map",{
    cell="Square",member="Piece",x="col",y="row",field="onBoard",
    blocks=function(item) return a.get(item,solid) end,
})
local size={width=3,height=2}
local entities={
    {id=1,onBoard=true,col=1,row=1,solid=true},
    {id=2,onBoard=true,col=2,row=1,solid=true},
    {id=3,onBoard=true,col=1,row=2},
}
S.Zone.populate(map,entities,size)
local masks=S.Space.patterns("Footprint",entities)
masks:add(1,{{0,0},{1,0}})
local origin,target=a.arg("origin"),a.arg("target")
local inline=S.Space.project{zone=map,result=map.cell,origin=origin,
    offsets={{forward=0,right=0},{forward=0,right=1}}}
local M=S.Space.movement
local distance=a.add(a.abs(a.arg("dx")),a.abs(a.arg("dy")))
local walk=M.move(map,"Walk",{requires={{"oneStep",a.eq(distance,1)}}})
local parts={
    D.query("Together","origin:ref target:ref","bool",M.same(map,origin,target)),
    D.query("Inline","origin:ref","list",inline),
    D.query("Options","origin:ref","list",walk.destinations(origin)),
    D.query("Nearby","origin:ref","list",S.Space.neighbors(map,origin,{members=true,center=true})),
    D.query("Fixed","origin:ref","list",S.Space.range(map,origin,2,{cells=true})),
    D.query("Variable","origin:ref n:int","list",S.Space.range(map,origin,a.arg("n"),{cells=true})),
    D.query("Within","origin:ref target:ref","bool",S.Space.within(map,origin,target,2)),
    D.command("Go","origin:ref target:ref",{
        a.guard(a.eq(a.actor(),origin),"wrong surveyor"),
        a.guard(map.cell(target),"expected square"),
        walk.to(origin,target),
    }),
    D.command("Store","",{a.set(a.ref(1),map.x,2147483647)}),
    D.command("Leave","origin:ref",{a.set(origin,map.field,false)}),
}
local paths=S.Space.traversal("Paths",{zone=map})
local east=S.Space.traversal("East",{zone=map,enter=function(_,from,to)
    return a.lt(a.get(from,map.x),a.get(to,map.x))
end})
local scan=masks:project("Scan",{zone=map,result=map.cell})
local spec=S.compose({
    entities=entities,definitions=parts,fields={{"fx","int",0},{"fy","int",1}},
},defs:library(),map:build(size),walk,paths,east,masks:library(),scan)
local s=require("lua.strata").open(arg[1],spec)
local function list(name,...) return table.concat(s:query_items(1,name,{...}),",") end
local r=s:record("Zone","Map")
assert(list("Inline",1)=="4,5" and list("Scan",1,1)==list("Inline",1))
assert(s:query(1,"Scan.contains",{1,1,5})==1)
assert(s:query(1,r.located,{1})==1 and s:query(1,r.same,{1,4})==1)
assert(s:query(1,r.distance,{1,6})==2 and s:query(1,r.adjacent,{1,8})==0)
assert(list(r.neighbors,1)=="5,7" and list("Options",1)=="7")
assert(list(r.occupants,7)=="3" and s:query(1,r.unoccupied,{7})==1)
assert(list("Fixed",1)=="4,5,6,7,8" and list("Variable",1,2)==list("Fixed",1))
local before=s:save()
assert(s:record("Traversal","Paths").zone=="Map")
assert(list(paths.reachable.name,1,0)=="" and list("Paths",1,2)=="7,8")
assert(list("Paths",1,4)=="7,8,9,6" and list("Paths",4,2147483647)=="7,8,9,6")
assert(list("East",1,2)=="5,6" and list("East",6,2)=="")
assert(before==s:save())
assert(not s:submit(1,"Go",{1,5}) and not s:submit(1,"Go",{1,6}) and before==s:save())
assert(s:submit(1,"Go",{1,7}) and list(r.occupants,7)=="1,3")
assert(s:query(1,"Together",{1,3})==1 and s:query(1,r.same,{1,3})==1 and list(r.blockers,1,2)=="1")
assert(s:submit(1,"Leave",{1}) and s:get(1,"row")==2)
s=s:restore(s:save())
assert(s:query(1,r.located,{1})==0 and s:query(1,"Together",{1,3})==0 and s:query(1,r.same,{1,3})==0)
assert(s:query(1,r.distance,{1,7})==-1 and s:query(1,r.adjacent,{1,8})==0)
assert(s:query(1,"Within",{1,3})==0 and s:query(1,"Within",{3,1})==0)
assert(list("Paths",1,2)=="")
assert(list("Inline",1)=="" and list("Scan",1,1)=="" and s:query(1,"Scan.contains",{1,1,8})==0)
assert(list("Options",1)=="" and list(r.neighbors,1)=="" and list("Nearby",1)=="")
assert(list("Fixed",1)=="" and list("Variable",1,2)=="" and list(r.occupants,7)=="3")
assert(s:submit(1,"Store",{}) and list(r.neighbors,1)=="" and list("Fixed",1)=="")
assert(list("Inline",1)=="" and list("Scan",1,1)=="")
assert(list(r.offsetCells,7,2147483647,0)=="")
assert(not s:submit(1,"Go",{1,4}) and s:save()==s:replay():save())

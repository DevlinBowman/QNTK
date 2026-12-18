-- Distinguish an obstructed tile from a resident whose exemption can
-- be suppressed. Neither policy changes the occupants returned by range.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local C=require("tests.contracts.check")
local defs=S.Definitions()
local grid=defs:gridZone("Arena",{
    cell="Tile",member="Unit",field="inside",x="x",y="y",
    entry="Admit",unoccupied="Open",neighbors="Nearby",
    obstructed=function(_,x) return a.eq(x,2) end,
})
local size={width=2,height=2}
local list=S.Symbols.define("Zone","List",{owner="Player",entered="Join"})
C.rejects("expected a grid zone",S.Zone.populate,list,{},size)
C.rejects("expected grid zone",S.Space.offsetRange,"Reach",{zone=list})
C.rejects("expected integer pattern",S.Space.offsetRange,"Reach",{zone=grid,field=grid.x.name})
C.rejects("expected a material grid",S.Space.traversal,"Walk",{zone=list})
for _,shape in ipairs({{0,1},{1,0},{1.5,1},{1,1.5},{65536,65536}}) do
    C.rejects("invalid grid dimensions",S.Zone.populate,grid,{},{width=shape[1],height=shape[2]})
end
C.rejects("expected a grid zone",S.Zone.populate,{}, {},size)
C.rejects("expected grid zone",S.Space.offsetRange,"Reach",{zone={}})
C.rejects("expected a material grid",S.Space.traversal,"Walk",{zone={}})
local one=a.ref(1)
C.rejects("expected an owned zone",S.Zone.shuffle,S.Symbols.define("Field","Cards"),one)
C.rejects("expected a zone or relationship",S.Zone.shuffle,{},one)
C.rejects("invalid range",S.Space.range,grid,one,0.5)
C.rejects("invalid neighbor order",S.Space.neighbors,grid,one,{order="cost"})
C.rejects("expected an owned zone",S.Zone.shuffle,list,one)
for _,row in ipairs({{field="x"},{field="x",entered="Join"}}) do
    C.rejects("expected a zone or relationship",S.Zone.shuffle,row,one)
end
local function split(change,reason)
    local from={name="A",field="x",entered="In",left="Out",owner="Player",accepts="Card"}
    local to={name="B",field="y",entered="In",left="Out",owner="Player",accepts="Card"}
    for k,v in pairs(change) do to[k]=v end
    C.rejects(reason,S.Zone.reorderPrefix,from,one,a.empty(),{destination=to,count=0})
end
split({owner="Other"},"split requires matching")
split({name="A"},"split requires distinct")
C.rejects("split requires lists",S.Zone.reorderPrefix,{field="x",entered="I",left="O",grid=true},
    one,a.empty(),{destination={field="y",entered="I",left="O"},count=1})
split({grid=true},"split requires lists")
split({accepts="Tile"},"split requires matching")
split({field="x"},"split requires distinct")
local entities={{id=1,x=1,y=1,inside=true}}
S.Zone.populate(grid,entities,size)
local invalid=S.Symbols.define("Query","Invalid",{ignoreOccupancy=1})
C.rejects("invalid occupancy grant",grid.build,grid,size,{traits={invalid}})
local light=S.Symbols.define("Query","Light",{nonblocking=true,suppressedBy="Heavy"})
local game=S.compose({entities=entities,fields={{"heavy","bool",false}},definitions={
    D.query(light,"unit:ref","bool",true),
    D.query("Heavy","unit:ref","bool",a.get(a.arg("unit"),"heavy")),
    D.query("Here","","list",S.Space.range(grid,one,0)),
    D.command("Weigh","",{a.set(one,"heavy",true)}),
}},defs:library(),grid:build(size,{traits={light}}))
local s=require("lua.strata").open(arg[1],S.Symbols.catalog():compile(game,{chooser=one,public=true}))
C.equal("nonblocking",s:query(1,"Open",{2}),1)
C.equal("obstructed",s:query(1,"Open",{3}),0)
C.list("resident",s:query_items(1,"Here",{}),{1})
assert(s:submit(1,"Weigh",{}))
C.equal("suppressed exemption",s:query(1,"Open",{2}),0)
C.list("still resident",s:query_items(1,"Here",{}),{1})
C.recover(s)

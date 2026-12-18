-- Separate the unit providing position and facing from the item providing
-- offsets. Placement, suppression and departure must affect the right queries.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local defs=S.Definitions()
local mask=defs:field("mask","int",0)
local board=defs:gridZone("Arena",{
    cell="Tile",member="Unit",field="inside",x="x",y="y",
    cells="TilesHere",members="Residents",occupants="Standing",marker="tile",grid="Bounds",
    departed="Exited",moved="Shifted",
    blocks=function(unit) return a.negate(a.eq(unit,a.ref(3))) end,
})
local light=S.Symbols.define("Query","Light",{nonblocking=true})
local size={width=3,height=3}
local entities={
    {id=1,x=2,y=2,inside=true,mask=1},
    {id=2,x=3,y=2,inside=true},
    {id=3,x=2,y=3,inside=true},
    {id=4,mask=2},
}
S.Zone.populate(board,entities,size)
local catalog=S.Space.patterns("Reach",entities)
catalog:add(1,{{1,0}})
catalog:add(2,{{0,1},{1,0}})
local reach=S.Space.offsetRange("Reach",{
    zone=board,field=mask,enabled=function(source) return a.get(source,"enabled") end,
})
local raw=S.Space.offsetRange("Raw",{
    zone=board,field=mask,members="InRaw",cells="RawTiles",parameter="piece",
})
local plain=S.Space.patterns("Raw",entities)
plain:add(1,{{1,0}})
plain:add(2,{{0,1},{1,0}})
local function invalid(zone,field,reason)
    local ok,why=pcall(S.Space.offsetRange,"Bad",{zone=zone,field=field})
    assert(not ok and why:find(reason,1,true),tostring(why))
end
invalid(S.Symbols.define("Zone","Pile"),mask,"expected grid zone")
invalid(board,board.marker,"expected integer pattern field")
local one,tool=a.ref(1),a.ref(4)
local place=S.Space.movement.place(board,"Place")
local around=S.Selection.filter("Around",reach.members)
local graph=S.Symbols.catalog()
local choose=S.Selection.from(around,"scan")
local function ask(name,source)
    local context={origin=one,source=source}
    local scope=graph:scope(S.Symbols.define("Action",name),context)
    return D.command(name,"",{},"ref",scope:lower(choose,"choice"))
end
local game=graph:compile(S.compose({
    entities=entities,fields={{"fx","int",0},{"fy","int",1},{"enabled","bool",true}},
    definitions={
        ask("Scan",tool),ask("Own",nil),
        D.query(light,"unit:ref","bool",a.eq(a.arg("unit"),a.ref(2))),
        D.query("OwnTile","","bool",S.Space.contains(raw.members,one,a.ref(2))),
        D.query("Borrowed","","list",reach.members(one,tool)),
        D.query("Tiles","","list",reach.cells(one,tool)),
        D.query("Covers","target:ref","bool",S.Space.contains(reach.members,one,a.arg("target"),tool)),
        D.query("Effective","","int",reach(tool)),
        D.command("PlaceAt","unit:ref tile:ref",{a.invoke("Place",a.arg("unit"),a.arg("tile"))}),
        D.command("Enable","flag:bool",{a.set(tool,"enabled",a.arg("flag"))}),
        D.command("East","",{a.batch({a.set(one,"fx",1),a.set(one,"fy",0)})}),
        D.command("Leave","",{a.set(one,"inside",false)}),
    },
},defs:library(),board:build(size,{traits={light}}),reach:build(catalog),raw:build(plain),place),{chooser=one,public=true})
local s=require("lua.strata").open(arg[1],game)
local record=s:record("Zone","Arena")
C.equal("geometry",record.grid,"Bounds")
C.equal("occupants",record.occupants,"Standing")
C.equal("departure",record.departed,"Exited")
C.equal("movement",record.moved,"Shifted")
C.list("participants",s:query_items(1,"Residents",{}),{1,2,3})
C.list("tile occupants",s:query_items(1,"Standing",{9}),{1})
C.list("named cells",s:query_items(1,"RawTiles.current",{1}),{10})
local function check(own,borrowed,tiles)
    local before=s:save()
    C.list("projected filter",s:query_items(1,around.items.name,{1,4}),borrowed)
    C.list("unguarded range",s:query_items(1,"InRaw.current",{1}),own)
    C.equal("implicit source",s:query(1,"OwnTile",{}),#own)
    C.list("own reach",s:query_items(1,reach.members.current.name,{1}),own)
    C.list("borrowed reach",s:query_items(1,"Borrowed",{}),borrowed)
    C.list("offset tiles",s:query_items(1,"Tiles",{}),tiles)
    local present={}
    for _,id in ipairs(borrowed) do present[id]=1 end
    for id=1,4 do
        C.equal("contained member",s:query(1,"Covers",{id}),present[id] or 0)
        C.equal("projected membership",s:query(1,around.matches.name,{1,4,id}),present[id] or 0)
    end
    C.unchanged("pure projection",s,before)
end
C.list("ordinary blocker",s:query_items(1,board.blockers.name,{2,2}),{1})
C.list("trait exemption",s:query_items(1,board.blockers.name,{3,2}),{})
C.list("predicate exemption",s:query_items(1,board.blockers.name,{2,3}),{})
check({2},{3,2},{12,10})
for _,command in ipairs({"Scan","Own"}) do
    local branch=s:fork()
    assert(branch:submit(1,command,{}))
    branch=C.recover(branch)
    local q=branch:pending(1)
    C.list("projected question",q.choices,command=="Scan" and {3,2} or {2})
    C.equal("projected answer",branch:answer(1,q,2),2)
    C.recover(branch)
end
C.command(s,1,"PlaceAt",{2,1},"expected cell")
C.command(s,1,"PlaceAt",{2,6})
s=C.recover(s)
check({},{3},{12,10})
C.command(s,1,"Enable",{false})
C.equal("disabled source",s:query(1,"Effective",{}),0)
C.equal("stored mask",s:get(4,"mask"),2)
check({},{},{})
C.command(s,1,"Enable",{true})
C.command(s,1,"East",{})
check({2},{2},{10,6})
C.command(s,1,"Leave",{})
check({},{},{})
C.command(s,1,"PlaceAt",{1,9},"off grid")
C.recover(s)

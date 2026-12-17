-- Check reusable footprints with two scanner orientations and a valid empty
-- pattern. Malformed footprints must not leave partially allocated offsets.
local S=require("lua.standard")
local a=require("lua.author")
local D=require("lua.standard.definition")
local entities={{id=1,x=1,y=1,fy=1},{id=2,x=1,y=2},{id=3,x=2,y=1}}
local masks=S.Space.patterns("Sweep",entities)
local function reject(offsets)
    assert(not pcall(masks.add,masks,1,offsets) and #entities==3)
end
reject({{1,0},{1,0}})
reject({{0,1},{2.5,1}})
reject({{1,2,3}})
assert(masks:add(1,{{0,1}})==1)
masks:add(2,{{1,0}})
masks:add(3,{})
local game=S.compose({
    entities=entities,
    fields={{"x","int",0},{"y","int",0},{"fx","int",0},{"fy","int",0}},
    definitions={
        D.query("Known","key:int","bool",masks:known(a.arg("key"))),
        D.command("Rotate","",{a.set(a.actor(),"fx",1),a.set(a.actor(),"fy",0)}),
    },
},masks:library(),masks:project("Scan",{}))
assert(not pcall(masks.add,masks,4,{}))
local s=require("lua.strata").open(arg[1],game)
assert(s:record("Pattern","Scan").catalog=="Sweep")
assert(s:record("Sweep.patterns","1").size==1)
assert(s:query(1,"Known",{3})==1 and s:query(1,"Known",{4})==0)
assert(#s:query_items(1,"Scan",{1,3})==0)
assert(s:query_items(1,"Scan",{1,1})[1]==2 and s:query_items(1,"Scan",{1,2})[1]==3)
assert(s:query(1,"Scan.contains",{1,2,2})==0)
assert(s:submit(1,"Rotate",{}))
assert(s:query(1,"Scan.contains",{1,1,3})==1)
assert(s:replay():save()==s:save())

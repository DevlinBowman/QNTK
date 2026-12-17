-- A warehouse scanner has a configurable sweep over sparse shelves. Clipping,
-- overlap and allocation order must agree with a single parcel check.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local engine=require("lua.strata")
local unit=a.arg("unit")
local spec={
    grid="Warehouse",params="unit:ref mask:int",origin=unit,
    x="aisle",y="bay",fx="along",fy="across",forward="reach",right="side",
    points=a.lookup("mask",a.arg("mask")),active=a.lt(0,a.arg("mask")),
    where=function(item) return a.get(item,"parcel") end,
}
local plan=S.Space.pattern("Scan",spec)
local config=S.compose({
    entities={
        {id=1,aisle=999,bay=999,along=1},
        {id=2,mask=1,reach=1},{id=3,mask=1,side=1},{id=4,mask=1,reach=1},
        {id=5,mask=2,reach=2},
        {id=6,aisle=999,bay=998,parcel=true},
        {id=7,aisle=1000,bay=999,parcel=true},
        {id=8,aisle=1000,bay=999,parcel=true},
        {id=9,aisle=1000,bay=999},
        {id=10,aisle=1001,bay=999,parcel=true},
    },
    fields={{"aisle","int",0},{"bay","int",0},{"along","int",0},{"across","int",0},
        {"mask","int",0},{"reach","int",0},{"side","int",0},{"parcel","bool",false}},
    definitions={
        D.command("Turn","",{a.batch({a.set(a.actor(),"along",0),a.set(a.actor(),"across",-1)})}),
        D.command("Shift","",{a.set(a.ref(6),"bay",990)}),
    },
},S.Space.grid("Warehouse",{width=1000,height=1000}),plan)
local s=engine.open(arg[1],config)
local record=s:record("Pattern","Scan")
assert(record.grid=="Warehouse" and record.order=="offset")
local function check(mask,expected)
    local before=s:save()
    local found=s:query_items(1,record.project,{1,mask})
    assert(table.concat(found,",")==expected)
    local seen={}
    for _,id in ipairs(found) do seen[id]=true end
    for id=1,10 do
        assert(s:query(1,record.contains,{1,mask,id})==(seen[id] and 1 or 0))
    end
    assert(before==s:save())
end
check(0,"")
check(1,"7,8,6")
check(2,"")
assert(s:submit(1,"Turn",{}))
check(1,"6")
s=s:restore(s:save())
assert(s:submit(1,"Shift",{}))
check(1,"")
assert(s:save()==s:replay():save())

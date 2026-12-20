-- A material grid composes directly with a rulebook. A moving member
-- changes both the permissions for entry and the sight line across it.
local Strata=require("strata")
local S=Strata.Std
local a=S.Author
local simple=S.Grid {width=2,height=3}
local sites={}
simple:populate(sites)
assert(#sites==6 and sites[4].cell and sites[4].x==2 and sites[4].y==2)
assert(not pcall(simple.cell,simple,1,1,{cell=false}))
assert(not pcall(S.Grid,{width=2,height=2,typo=1}))
assert(not pcall(S.Grid,{width=2,height=2,member="Unit"}))
assert(not pcall(S.Grid,{width=2,height=2,marker="x"}))

assert(not pcall(S.Grid, {width = 2, height = 2, publicTransitions = true}))
assert(not pcall(S.Grid, {
    name = "Invalid", width = 2, height = 2, member = "Robot", cell = "Tile", publicTransitions = 1,
}))

local floor=S.Grid {
    name="Floor",width=3,height=2,member="Robot",cell="Tile",
    x="column",y="row",field="present",
}
local drive=S.Move(floor.zone,"Drive")
local leave=S.LeaveGrid(floor.zone,"Withdraw",{public=false})
assert(not pcall(S.LeaveGrid,floor.zone,"Invalid",{requiers={}}))
local entities={{id=1,present=true,column=2,row=1}}
floor:populate(entities)
local sight=floor:match {
    field="range",items={{range={floor.orthogonal,floor.diagonal}}},selector=1,
}
local pair="source:ref target:ref"
assert(not pcall(S.CanAdvance,floor,{1,0},{jupm=true}))
assert(not pcall(S.CanAdvance,floor,{1,0},{jump=1}))
local game=S.Compose({entities=entities,definitions={
    S.Query("Step",pair,"bool",S.CanAdvance(floor,{1,0})),
    S.Query("Stride",pair,"bool",S.CanAdvance(floor,{2,0})),
    S.Query("Leap",pair,"bool",S.CanAdvance(floor,{2,0},{jump=true})),
    S.Query("Sight","source:ref target:ref","bool",sight),
    S.Query("Robots","","list",S.At(2,2,{zone=floor.zone})),
    S.Query("Tiles","","list",S.At(2,2,{zone=floor.zone,result=floor.zone.cell})),
    S.Command("Go","",{drive.invoke(a.ref(1),0,1)}),
    S.Command("Remove","",{leave.invoke(a.ref(1))}),
}},floor,drive,leave)
local s=Strata.open(arg[1],game)
assert(#s:produces("Drive") == 0 and #s:produces("Withdraw") == 0)
local function check(session,moved)
    assert(session:query(1,"Step",{2,3})==(moved and 1 or 0))
    assert(session:query(1,"Stride",{2,4})==(moved and 1 or 0))
    assert(session:query(1,"Leap",{2,4})==1)
    assert(session:query(1,"Leap",{2,3})==0)
    assert(session:query(1,"Step",{2,1})==0)
    assert(session:query(1,"Stride",{5,7})==(moved and 0 or 1))
    assert(session:query(1,"Sight",{2,4})==(moved and 1 or 0))
    assert(session:query(1,"Sight",{5,7})==(moved and 0 or 1))
    assert(session:query(1,"Sight",{2,6})==1)
    assert(session:query(1,floor.zone.clear,{2,1})==(moved and 1 or 0))
    assert(#session:find(floor.marker,1)==6)
    assert(session:query_items(1,"Tiles",{})[1]==6)
    assert(session:query_items(1,"Robots",{})[1]==(moved and 1 or nil))
end
check(s,false)
assert(s:submit(1,"Go",{}))
check(s,true)
check(s:replay(),true)
check(s:restore(s:save()),true)

local first=s:events(floor.zone.departed)[1]
assert(s:submit(1,"Remove",{}))
local after=s:save()
assert(not s:submit(1,"Remove",{}) and s:save()==after)
for _,view in ipairs({s,s:restore(after),s:replay()}) do
    local departures=view:events(floor.zone.departed)
    assert(#departures==2 and #view:events(floor.zone.moved)==1)
    local moved=S.InspectMovement(view,floor.zone,first)
    assert(moved.toX==2 and moved.toY==2)
    local last=S.InspectMovement(view,floor.zone,departures[2])
    assert(last.unit==1 and last.fromX==2 and last.fromY==2 and not last.toX and not last.toY)
    assert(view:query(1,floor.zone.clear,{2,2})==1)
    assert(#view:query_items(1,"Robots",{})==0)
end

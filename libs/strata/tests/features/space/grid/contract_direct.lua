-- A warehouse robot can move into an empty cell. Build and execute the
-- whole rulebook using the short package and the standard declarations.
local Strata = require("strata")
local Std = Strata.Std
local definitions = Std.Definitions()
local floor = definitions:gridZone("Floor",{
    member="Robot", cell="Tile", x="x", y="y", field="onFloor",
})
local shape = {width=3,height=1}
local entities = {
    {id=1,onFloor=true,x=1,y=1},
    {id=2,onFloor=true,x=3,y=1},
}
Std.Populate(floor,entities,shape)
local geometry = Std.Grid("Geometry",shape)
for _,make in ipairs({Std.Move,Std.Place,Std.Exchange}) do
    local ok,reason = pcall(make,geometry,"Drive")
    assert(not ok and tostring(reason):find("gridZone",1,true))
end
local drive = Std.Space.Move(floor,"Drive")
local a = Std.Author
local game = Std.Compose({entities=entities,definitions={
    Std.Command("Go",drive.operation.params,{drive.invoke(a.arg("unit"),a.arg("dx"),a.arg("dy"))}),
    Std.Query("Options","unit:ref","list",drive.destinations(a.arg("unit"))),
}},definitions:library(),floor:build(shape),drive)

local session = Strata.open(arg[1],game)
local options = session:query_items(1,"Options",{1})
assert(#options==1 and session:get(options[1],"x")==2)
local before = session:save()
assert(not session:submit(1,"Go",{1,-1,0}))
assert(not session:submit(1,"Go",{1,2,0}))
assert(session:save()==before)
assert(session:submit(1,"Go",{1,1,0}))
for _,s in ipairs({session,session:restore(session:save()),session:replay()}) do
    local result = Std.InspectMovement(s,floor,s:events(floor.moved)[1])
    assert(result.unit==1 and result.fromX==1 and result.toX==2)
    assert(s:get(1,"x")==2 and s:get(2,"x")==3)
end

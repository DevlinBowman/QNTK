-- Verify shared baselines, historical identities and forecast rollback against explicitly calculated outcomes.
local s = require("lua.strata")
local a = require("lua.author")
local x,y = a.ref(1), a.ref(2)
local function n(id) return a.get(id,"n") end
local function action(name, steps, result)
    table.insert(steps,a.finish(result or 0))
    return {name=name,kind="command",result="int",body=steps}
end

local spec = {
    fields={{"n","int",0},{"ids","list",0}},
    entities={{id=1,n=5},{id=2,n=11}},
    definitions={
        action("Switch",{a.batch({a.set(x,"n",n(y)),a.set(y,"n",n(x))})}),
        action("Conflict",{a.batch({a.set(x,"n",1),a.set(x,"n",0)})}),
        action("Copy",{
            a.let("id",a.create()), a.set(a.var("id"),"n",n(y)),
            a.emit("Created",a.var("id")),a.retire(a.var("id")),
        },a.at(a.history("Created"),a.last("Created","id"),"n")),
        {name="Created",kind="fact",params="id:ref"},
        action("Abort",{a.set(x,"n",a.sample(1,20)),a.guard(false,"rejected")}),
        action("Roll",{},a.sample(1,20)),
        action("Shuffle",{a.set(x,"ids",a.shuffle(a.list(x,y,x,y)))}),
        action("Rotate",{a.set(y,"n",a.add(1,n(y)))}),
        {name="Recent",kind="query",result="int",body={
            a.finish(a.event_count("Created",a.history("Switch"))),
        }},
    },
}
local match = s.open(arg[1],spec)
local origin = match:save()
assert(not match:submit(1,"Conflict",{}))
assert(not match:submit(1,"Abort",{}))
assert(match:save()==origin)
assert(match:submit(1,"Roll",{})==match:restore(origin):submit(1,"Roll",{}))
assert(match:submit(1,"Switch",{}))
for p=1,match:size() do
    assert(match:get(1,"n",p)+match:get(2,"n",p)==16)
end
assert(match:get(1,"n")==11)
assert(match:submit(1,"Copy",{})==5 and match:submit(1,"Copy",{})==5)
assert(match:query(1,"Recent",{})==2)
assert(not pcall(match.get,match,3,"n"))
assert(match:submit(1,"Shuffle",{}))
local ids = match:items(match:get(1,"ids"))
table.sort(ids)
assert(table.concat(ids,",")=="1,1,2,2")
assert(match:save()==match:replay():save())
local undo = match:restore(origin)
assert(undo:submit(1,"Switch",{}) and undo:submit(1,"Rotate",{}))
local survivors = undo:replay(1)
assert(survivors:get(1,"n")==5 and survivors:get(2,"n")==12)
assert(undo:get(2,"n")==6)

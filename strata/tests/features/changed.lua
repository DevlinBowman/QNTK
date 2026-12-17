-- Confirm that the field change index follows the committed journal, including
-- restored batches, and returns only live candidates in first-change order.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.strata")
local first,second,third,last=a.ref(1),a.ref(2),a.ref(3),a.ref(4)
local since=a.arg("since")
local s=S.open(arg[1],{
    entities={{id=1},{id=2},{id=3},{id=4}},
    fields={{"n","int",0},{"items","list",0}},
    definitions={
        D.query("Changed","since:event","list",a.changed("n",since)),
        D.query("Members","since:event","list",a.changed("items",since)),
        D.query("Union","since:event","list",a.union(a.changed("n",since),a.list(first,second,first))),
        D.command("Fail","",{a.set(first,"n",1),a.guard(false,"rejected")}),
        D.command("Start","",{
            a.set(first,"n",0),a.set(first,"items",a.list(second,last)),
            a.set(third,"n",1),a.set(second,"n",2),a.set(third,"n",0),
        }),
        D.command("Batch","",{
            a.batch({a.set(last,"n",4),a.set(second,"n",3)}),
            a.set(first,"items",a.list(second,last)),a.retire(third),
        }),
    },
})
local function check(name,from,expected)
    s:clear_lookups()
    local result=table.concat(s:query_items(1,name,{from}),",")
    assert(result==expected,name.." got "..result)
end
assert(not s:submit(1,"Fail",{}))
check("Changed",0,"")
assert(s:submit(1,"Start",{}))
check("Changed",0,"3,2")
check("Union",0,"3,2,1")
local start=s:events("Start")[1]
assert(s:submit(1,"Batch",{}))
for _=1,2 do
    check("Changed",0,"2,4")
    check("Changed",start,"2,4") -- Batch writes share a boundary and use canonical address order.
    check("Members",0,"1")
    check("Members",start,"")
    s=s:restore(s:save())
end
assert(s:save()==s:replay():save())

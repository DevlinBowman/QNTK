-- Independent copies keep original inputs and control. A later caller can resolve without acquiring the work.
local a = require("lua.author")
local S = require("lua.strata")
local x,y = a.ref(1),a.ref(2)
local function action(name, body)
    table.insert(body,a.finish())
    return {kind="command",name=name,body=body}
end
local s = S.open(arg[1],{
    fields={{"recipient","ref",1}},
    entities={{id=1},{id=2,recipient=2}},
    definitions={
        {kind="procedure",name="Deliver",params="target:ref",body={
            a.set(a.controller(),"recipient",a.arg("target")),a.finish(),
        }},
        action("Cast",{a.queue(x,"Deliver",y)}),
        action("Clone",{a.copy(),a.retarget("Deliver","target",x),a.handoff(y)}),
        action("Pass",{a.resolve()}),action("Negate",{a.cancel()}),
        {kind="query",name="Depth",result="int",body={a.finish(a.queued())}},
    },
})
assert(s:submit(1,"Cast",{}) and s:submit(1,"Clone",{}))
s=s:restore(s:save())
assert(s:query(1,"Depth",{})==2)
assert(s:submit(1,"Pass",{}) and s:get(2,"recipient")==1)
assert(s:submit(2,"Pass",{}) and s:get(1,"recipient")==2)
assert(s:query(1,"Depth",{})==0)
assert(s:submit(1,"Cast",{}) and s:submit(2,"Negate",{}))
assert(not s:submit(1,"Pass",{}))

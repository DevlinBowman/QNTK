-- Preserve handles from the common prefix and reject accidental rebinding in divergent transcripts.
local a = require("lua.author")
local D = require("lua.standard.definition")
local spec = {
    entities={{id=1}},fields={{"count","int",0}},definitions={
        D.command("Create","",{},"ref",a.create()),
        D.command("Mark","unit:ref",{a.set(a.arg("unit"),"count",1)}),
        D.command("Group","",{},"list",a.entities()),
        D.command("Count","group:list",{},"int",a.count(a.arg("group"))),
        D.command("Ask","",{},"int",a.prompt("answer",a.actor(),1,2)),
    },
}
local s = require("lua.strata").open(arg[1],spec)
local unit = assert(s:submit(1,"Create",{}))
local group = assert(s:submit(1,"Group",{}))
assert(s:submit(1,"Create",{}))
assert(s:submit(unit,"Mark",{unit}))
assert(s:submit(1,"Count",{group})==2)
assert(s:replay(3):get(unit,"count")==1)
assert(not pcall(s.replay,s,1) and not pcall(s.replay,s,2))
assert(s:submit(1,"Ask",{}))
assert(s:answer(1,s:pending(1),1))
assert(not pcall(s.replay,s,3))
assert(s:replay():save()==s:save())

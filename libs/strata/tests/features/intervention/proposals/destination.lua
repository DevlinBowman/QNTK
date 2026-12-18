-- Change the next successful destination, preserve it on rollback and record distinct visited Spots until the boundary.
local S = require("lua.strata")
local D = require("lua.standard.definition")
local a = require("lua.author")
local hero = a.ref(1)
local to = a.arg("to")
local trail = a.get(hero,"visited")
local armed = a.get(hero,"armed")
local spec = {
    entities={{id=1},{id=2},{id=3},{id=4}},
    fields={{"armed","bool",false},{"visited","list",0},{"spot","ref",2},{"occupied","bool",false}},
    definitions={
        D.command("Redirect","",{a.set(hero,"armed",true)}),
        D.command("Move","to:ref allowed:bool",{
            a.guard(a.arg("allowed"),"blocked"),
            a.set(hero,"spot",to),
        }),
        D.command("Settle","",{
            a.each(trail,"location",{
                a.when(a.negate(a.get(a.var("location"),"occupied")),{
                    a.set(a.var("location"),"occupied",true),
                    a.emit("Spawned",a.var("location")),
                }),
            }),
            a.set(hero,"visited",a.empty()),
        }),
        D.fact("Spawned","spot:ref"),
        D.query("Spawns","","int",a.event_count("Spawned")),
    },
    rules={
        D.rule("before","RedirectNext","Move",{a.when(armed,{a.amend("to",a.ref(4))})}),
        D.rule("after","Consume","Move",{a.set(hero,"armed",false)}),
        D.rule("after","Remember","Move",{
            a.when(a.negate(a.contains(trail,to)),{a.set(hero,"visited",a.append(trail,to))}),
        }),
    },
}
local s=S.open(arg[1],spec)
assert(s:submit(1,"Redirect",{}))
assert(not s:submit(1,"Move",{3,false}))
assert(s:submit(1,"Move",{3,true}) and s:get(1,"spot")==4)
assert(s:submit(1,"Move",{3,true}) and s:get(1,"spot")==3)
assert(s:submit(1,"Move",{4,true}))
assert(table.concat(s:items(s:get(1,"visited")),",")=="4,3")
assert(s:submit(1,"Settle",{}) and s:query(1,"Spawns",{})==2)
assert(#s:items(s:get(1,"visited"))==0)

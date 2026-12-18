-- Earn work before departure. Resolve after a save using the historical source without reviving its authority.
local a = require("lua.author")
local D = require("lua.standard.definition")
local S = require("lua.strata")
local source, subject = a.arg("source"),a.arg("subject")
local spec = {
    entities={{id=1},{id=2}},fields={{"power","int",0}},definitions={
        D.fact("Leaving","source:id"),
        D.fact("Gone","source:id"),
        D.command("Conjure","",{
            a.let("token",a.create()),a.set(a.var("token"),"power",13),
        },"ref",a.var("token")),
        D.command("Sacrifice","subject:ref",{
            a.emit("Leaving",a.id(subject)),
            a.set(subject,"power",0),a.retire(subject),a.emit("Gone",a.id(subject)),
        }),
        D.procedure("Inheritance","source:id moment:event",{
            a.guard(a.negate(a.exists(source)),"expected departure"),
            a.set(a.controller(),"power",a.at(a.arg("moment"),source,"power")),
        }),
        D.command("Claim","",{a.resolve()}),
        D.command("ReviveWithoutAuthority","",{a.discard(a.recover(a.last("Gone","source")))}),
    },
    rules={D.rule("after","Earn","Leaving",{
        a.queue(a.actor(),"Inheritance",source,a.history("Leaving")),
    })},
}
local s=S.open(arg[1],spec)
local token=assert(s:submit(1,"Conjure",{}))
assert(s:submit(1,"Sacrifice",{token}))
assert(not s:submit(1,"ReviveWithoutAuthority",{}))
s=s:restore(s:save())
assert(s:submit(2,"Claim",{}))
assert(s:get(1,"power")==13 and s:get(2,"power")==0)
assert(s:submit(1,"Conjure",{})~=token)
assert(s:replay():save()==s:save())

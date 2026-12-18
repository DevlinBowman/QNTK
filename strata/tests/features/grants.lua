-- Exercise independent conditional modifiers, exact use accounting, source movement and expiry across forks.
local a = require("lua.author")
local D = require("lua.standard.definition")
local W = require("lua.standard.watch")
local spatial = require("lua.standard.space.coordinates")
local S = require("lua.strata")
local x,y = a.ref(1),a.ref(2)
local target = a.arg("subject")
local source = a.get(a.var("boost"),"source")
local stats = {
    fields={{"x","int",0},{"y","int",0},{"earned","int",0}},
    definitions={
        D.command("Register","kind:int uses:int",{
            a.discard(a.invoke("Bind",a.arg("kind"),x,y,a.arg("uses"),4,2)),
        }),
        D.command("Close","",{a.invoke("Expire",4)}),
        D.command("Move","x:int",{a.set(x,"x",a.arg("x"))}),
        D.query("Aura","subject:ref","int",a.count(a.filter(W.match(1,target,"grant"),"boost",
            a.lt(spatial.distance(source,target),2)))),
        D.fact("Hit","subject:ref"),
        D.command("Attack","legal:bool",{a.emit("Hit",y),a.guard(a.arg("legal"),"rollback")}),
    },
    rules={W.listen("Earn","Hit",2,target,function(owner)
        return {a.set(owner,"earned",a.add(a.get(owner,"earned"),1))}
    end)},
}
local spec = D.compose({entities={{id=1},{id=2,x=1}}},W.library(1),stats)
local s = S.open(arg[1],spec)
assert(s:submit(1,"Register",{1,1}))
assert(s:query(1,"Aura",{2})==1)
local fork = s:fork()
assert(fork:submit(1,"Move",{5}))
assert(fork:query(1,"Aura",{2})==0 and s:query(1,"Aura",{2})==1)
assert(s:submit(1,"Register",{2,1}))
local prior = s:save()
assert(not s:submit(1,"Attack",{false}) and s:save()==prior)
assert(s:submit(1,"Attack",{true}) and s:submit(1,"Attack",{true}))
assert(s:get(1,"earned")==1)
assert(s:submit(1,"Close",{}) and s:query(1,"Aura",{2})==0)

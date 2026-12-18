-- Hosts should be able to follow a fact across retirement and restore using only
-- the game's names and stable events, even when no rule reads the field.
local a=require("lua.author")
local S=require("lua.strata")
local D=require("lua.standard.definition")
local one,two=a.ref(1),a.ref(2)
local book={
    entities={{id=1},{id=2}},fields={{"points","int",0}},
    history={mode="replay",retain={Taken="match"},
        periods={round={begins="Open",ends="Close"}},limits={Brief="round"}},
    definitions={
        D.fact("Open",""),D.fact("Close",""),D.fact("Brief",""),
        D.fact("Taken","player:ref amount:int hand:list"),
        D.procedure("Gather","",{},"list",a.list(one,two)),
        D.command("Start","",{a.emit("Open"),a.emit("Brief")}),
        D.command("Play","n:int",{
            a.set(one,"points",a.arg("n")),
            a.emit("Taken",a.actor(),a.arg("n"),a.invoke("Gather")),
        }),
        D.command("End","",{a.emit("Close")}),
    },
}
local s=S.open(arg[1],book)
local none,total=s:latest("Taken")
assert(none==nil and total==0)
assert(s:submit(1,"Start",{}) and s:submit(1,"Play",{4}))
local first=s:latest("Taken")
assert(first.inputs.hand[2]==2 and first.inputs.player==1)
first.inputs.hand[2]=1
assert(s:submit(1,"End",{}) and s:submit(1,"Play",{9}))
local snapshot=s:save()
local function check(branch)
    local hit,count=branch:latest("Taken")
    assert(count==2 and hit.inputs.amount==9)
    local past,n=branch:latest("Taken",first.event)
    assert(n==1 and past.inputs.amount==4 and past.inputs.hand[2]==2)
    assert(branch:occurrence(past.parent,"Play").inputs.n==4)
    local gathered=branch:latest("Gather",first.event)
    gathered.result[1]=2
    assert(branch:occurrence(gathered.event).result[1]==1)
    assert(branch:latest("Play").result==nil)
    assert(not branch:field_retention("points").deltas)
    assert(not pcall(branch.at,branch,past.event,1,"missing"))
    assert(branch:at(past.event,1,"points")==4)
    assert(branch:field_retention("points").deltas)
    assert(branch:save()==snapshot)
end
check(s:fork())
check(s)
check(s:restore(snapshot))
check(s:replay())
book.history.collections="all"
local legacy=S.open(arg[1],book)
assert(legacy:submit(1,"Play",{3}))
local prior=legacy:save()
local loaded=s:restore(prior)
assert(loaded:save()==prior and loaded:replay():save()==prior)
assert(not pcall(legacy.restore,legacy,snapshot))
book.seed=37
book.history.collections=nil
local other=S.open(arg[1],book)
assert(not pcall(other.restore,other,prior))

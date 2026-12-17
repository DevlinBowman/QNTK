-- Compare live and event-time predicates on the same indexed attack history.
-- A target changing sides must affect only checks that ask for its current team.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local Filter=S.Selection.filter
local Unit=S.Symbols.define("Concept","Unit")
local roster=S.Symbols.define("Query","Units",{result=Unit})
local attack=S.Symbols.define("Fact","Attack",{subject="unit",identity="id"})
local last=S.History.previous("BeginTurn","EndTurn")
local function enemies(unit,origin)
    return a.negate(a.eq(a.get(unit,"team"),a.get(origin,"team")))
end
local function enemiesAt(row,unit,origin)
    return a.negate(a.eq(row:at(unit,"team"),row:at(origin,"team")))
end
local now=Filter("Enemies",roster,{where=enemies})
local current=Filter("EnemiesWhoAttacked",now,{record={event=attack,during=last}})
local former=Filter("HostileAttacks",roster,{record={event=attack,during=last,where=enemiesAt}})
local unit=a.arg("unit")
local graph=S.Symbols.catalog()
graph:declare(current)
graph:declare(former)
local book=graph:compile({
    fields={{"team","int",1}},entities={{id=1},{id=2,team=2},{id=3},{id=4,team=2}},
    definitions={
        D.query(roster,"","list",a.list(a.ref(2),a.ref(3),a.ref(4))),
        D.fact(attack,"unit:id"),D.fact("BeginTurn",""),D.fact("EndTurn",""),
        D.command("Join","",{},"ref",a.create()),
        D.query("FirstOnly","","bool",a.any(a.list(a.ref(1),a.ref(2)),"probe",
            a.eq(a.div(1,a.sub(2,a.get(a.var("probe"),"team"))),1))),
        D.command("Begin","",{a.emit("BeginTurn")}),
        D.command("End","",{a.emit("EndTurn")}),
        D.command("Hit","unit:ref",{a.emit(attack,a.id(unit))}),
        D.command("Switch","unit:ref",{a.set(unit,"team",a.sub(3,a.get(unit,"team")))}),
    },
})
local s=require("lua.strata").open(arg[1],book)
C.equal("recorded historical predicate",s:record("Symbol",former.id).contract.record.where,true)
C.equal("reusable historical predicate",former.record.where,enemiesAt)
local function verify(filter,expected)
    local before=s:save()
    C.list(filter.name,s:query_items(1,filter.items.name,{1,1}),expected)
    for id=1,4 do
        local found=false
        for _,item in ipairs(expected) do if id==item then found=true end end
        C.equal("individual eligibility",s:query(1,filter.matches.name,{1,1,id}),found and 1 or 0)
    end
    C.unchanged(filter.name,s,before)
end
C.equal("skip invalid second candidate",s:query(1,"FirstOnly",{}),1)
verify(former,{})
assert(s:submit(1,"Begin",{}))
assert(s:submit(1,"Hit",{2}) and s:submit(1,"Hit",{3}))
assert(s:submit(1,"Switch",{2}) and s:submit(1,"Switch",{3}))
assert(s:submit(1,"Hit",{2}))
verify(current,{})
assert(s:submit(1,"End",{}))
assert(s:submit(1,"Begin",{}) and s:submit(1,"Hit",{4}))
s=C.recover(s)
local joined=assert(s:submit(1,"Join",{}))
C.list("no team before arrival",s:query_items(joined,former.items.name,{joined,joined}),{})
C.equal("absent observer",s:query(joined,former.matches.name,{joined,joined,2}),0)
verify(current,{3})
verify(former,{2})
assert(s:submit(1,"End",{}))
verify(current,{4})
verify(former,{4})

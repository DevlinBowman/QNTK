-- Exercise native membership invariants from raw rulebook writes, even without the higher-level actions.
local S=require("lua.strata")
local a=require("lua.author")
local D=require("lua.standard.definition")
local field=require("lua.standard.membership.field")
local x,y,z=a.ref(1),a.ref(2),a.ref(3)
local function move()
    return a.batch({a.set(y,"bag",a.empty()),a.set(x,"bag",a.list(z))})
end
local function game()
    return {entities={{id=1},{id=2},{id=3}},fields={
        field("bag",{exclusive="Location",capacity=1}),field("hand",{exclusive="Location"}),
        field("links",{}),{"plain","list",0},
    },definitions={
        D.query("Owners","","list",a.owners("bag",z)),
        D.query("Claimed","","bool",a.assigned("hand",z)),
        D.command("Setup","",{a.set(y,"bag",a.list(z)),a.set(x,"plain",a.list(z,z))}),
        D.command("Move","",{move()}),
        D.command("Conflict","",{move(),a.set(x,"hand",a.list(z))}),
        D.command("Duplicate","",{a.set(x,"links",a.list(y,y))}),
        D.command("Full","",{a.set(y,"bag",a.list(x,z))}),
        D.command("Dead","",{a.set(y,"bag",a.empty()),a.retire(z),a.set(y,"bag",a.get(x,"plain"))}),
        D.command("Lose","subject:ref",{a.retire(a.arg("subject"))}),
        D.procedure("Decline","",{move(),a.deny("refused")}),
        D.command("Catch","",{a.guard(a.negate(a.attempt("Decline")),"unexpected success")}),
        D.command("Clear","",{a.set(x,"bag",a.empty()),a.retire(z)}),
    }}
end
local function check(s,owner)
    s:clear_lookups()
    assert(table.concat(s:query_items(1,"Owners",{}))==tostring(owner))
    assert(s:query(1,"Claimed",{})==1)
end
local s=S.open(arg[1],game())
assert(s:submit(1,"Setup",{}))
local saved=s:save()
assert(s:probe(1,{{command="Move"}})[1].ok)
check(s,2)
for _,name in ipairs({"Conflict","Full","Duplicate","Dead"}) do
    assert(not s:submit(1,name,{}) and saved==s:save())
    check(s,2)
end
for _,id in ipairs({2,3}) do assert(not s:submit(1,"Lose",{id}) and saved==s:save()) end
assert(s:submit(1,"Catch",{}))
check(s,2)
assert(s:submit(1,"Move",{}))
check(s,1)
check(s:restore(s:save()),1)
check(s:replay(),1)
check(s:fork(),1)
assert(s:submit(1,"Clear",{}))
local bad=game()
bad.fields[1].membership=nil
assert(not pcall(S.open,arg[1],bad))
local changed=game()
changed.fields[1].membership.capacity=2
local other=S.open(arg[1],changed)
assert(not pcall(other.restore,other,saved))

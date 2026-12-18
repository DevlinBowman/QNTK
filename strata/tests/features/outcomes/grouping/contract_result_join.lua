-- Exercise the two-action design challenge using public outcomes only.
-- Compare participation by continuing entity with participation by one visit.
local a=require("lua.author")
local S=require("lua.standard")
local C=require("lua.standard.content")
local D=require("lua.standard.definition")
local check=require("tests.contracts.check")
local stage=S.Presence.define("Stage",{})
local function award(id,n)
    local unit=a.ref(id)
    return a.emit("Points",unit,stage.current(unit),n)
end

local function performance(name,steps)
    return D.export(D.scope(D.procedure(name,"",steps),"action"))
end

local function rules()
    local unit,total=a.arg("unit"),a.arg("total")
    return S.compose({
        fields={{"controller","ref",1},{"score","int",0}},
        entities={{id=1},{id=2},{id=3},{id=4},{id=5},{id=6},{id=7}},
        definitions={
            D.context(D.fact("Points","unit:ref visit:event n:int"),{
                unit={role="subject"},visit={role="visit"},n={role="quantity"},
            }),
            D.export(D.query("Present","unit:ref","bool",stage.present(unit))),
            performance("Solo",{award(3,2),award(3,4),award(4,5),award(5,7),award(6,1)}),
            performance("Finale",{
                stage.despawn(a.ref(4)),a.set(a.ref(4),"controller",a.ref(2)),stage.spawn(a.ref(4)),
                award(4,3),award(3,1),award(7,8),award(5,2),stage.despawn(a.ref(5)),
            }),
            D.fact("Offered","unit:ref total:int"),
            D.export(D.procedure("Accept","unit:ref total:int",{
                a.emit("Offered",unit,total),
                a.when(a.eq(a.prompt("take",a.get(unit,"controller"),0,1),1),{a.set(unit,"score",total)}),
            })),
            D.command("Play","",{
                stage.spawn(a.ref(3)),stage.spawn(a.ref(4)),stage.spawn(a.ref(5)),
                stage.spawn(a.ref(6)),stage.spawn(a.ref(7)),a.invoke("Both"),
            }),
        },
    },stage)
end

-- The two rules differ only in the identity used for grouping.
local function program(key)
    local solo=C.capture("solo",a.invoke("Solo"))
    local finale=C.capture("finale",a.invoke("Finale"))
    local function by(row) return row:role(key) end
    local both=solo:outcomes("Points"):join(finale:outcomes("Points"),{by=by})
    local choices=both:each("pair",function(left,right)
        local unit=left.first:role("subject")
        local total=a.add(left:sum(),right:sum())
        return {a.when(a.invoke("Present",unit),{a.invoke("Accept",unit,total)})}
    end)
    return D.ability("Both","",{solo:run(),finale:run(),choices})
end

local function run(key)
    local game=C.install(rules(),program(key))
    local s=require("lua.strata").open(arg[1],game)
    assert(s:submit(1,"Play",{}))
    s=check.recover(s)
    local q=assert(s:pending(1))
    assert(not s:pending(2))
    local before=s:save()
    assert(not s:answer(2,q,1))
    check.unchanged("wrong controller",s,before)
    assert(s:answer(1,q,1))
    check.equal("sum repeated entries",s:get(3,"score"),7)
    if key=="subject" then
        s=check.recover(s)
        assert(not s:pending(1) and s:answer(2,s:pending(2),1))
    end
    check.equal("new visit under new control",s:get(4,"score"),key=="subject" and 8 or 0)
    check.equal("eligible only",#s:events("Offered"),key=="subject" and 2 or 1)
    check.equal("no repeated first action",#s:events("Solo"),1)
    check.equal("no repeated second action",#s:events("Finale"),1)
    assert(not s:pending(1) and not s:pending(2))
    check.recover(s)
end
run("subject")
run("visit")

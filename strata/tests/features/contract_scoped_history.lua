-- A restricted author measures actual results for one invocation. Earlier
-- hits, nested actions and a later cast must not enter that measurement.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("lua.standard.content")
local engine=require("lua.strata")
local check=require("tests.contracts.check")
local unit,n=a.arg("unit"),a.arg("amount")
local function health(who) return a.get(who,"hp") end
local function action(name,params,body)
    return D.export(D.scope(D.procedure(name,params,body),"action"))
end

-- The rulebook defines prevention and a health floor once. The ability
-- can only see the public subject, applied amount and current health.
local function rules()
    local applied=a.var("actual")
    local deal=D.procedure("Deal","unit:ref amount:int",{
        a.let("actual",a.min(health(unit),a.max(0,a.sub(n,a.get(unit,"ward"))))),
        a.set(unit,"hp",a.sub(health(unit),applied)),
        a.emit("Hit",unit,n,applied),
    })
    return {
        fields={{"hp","int",12},{"ward","int",0}},
        entities={{id=1,hp=0},{id=2,ward=2},{id=3,hp=4},{id=4}},
        definitions={
            D.context(D.fact("Hit","who:ref requested:int applied:int"),{
                who={role="subject"},applied={role="quantity"},
            }),
            deal,D.export(D.query("Health","unit:ref","int",health(unit))),
            action("Other","",{a.invoke("Deal",a.ref(4),1)}),
            action("Pulse","left:ref right:ref amount:int",{
                a.invoke("Deal",a.arg("left"),n),a.invoke("Other"),a.invoke("Deal",a.arg("right"),n),
            }),
            action("Gain","unit:ref amount:int",{a.set(unit,"hp",a.add(health(unit),n))}),
            D.command("Earlier","",{a.invoke("Deal",a.ref(2),3)}),
            D.command("Cast","amount:int",{a.invoke("Drain",a.actor(),a.ref(2),a.ref(3),n)}),
        },
    }
end

local function drain(capped)
    local left,right=a.arg("left"),a.arg("right")
    local pulse=a.invoke("Pulse",left,right,n)
    local total=a.var("total")
    return D.ability("Drain","caster:ref left:ref right:ref amount:int",{
        a.let("limit",a.invoke("Health",right)),
        a.let("total",C.measure(pulse,"Hit")),
        a.invoke("Gain",a.arg("caster"),capped and a.min(a.var("limit"),total) or total),
    })
end

local function exercise(capped,amount,gain,hp2,hp3)
    local s=engine.open(arg[1],C.install(rules(),drain(capped)))
    assert(s:submit(1,"Earlier",{}))
    local before=s:save()
    assert(s:probe(1,{{command="Cast",args={amount}}})[1].ok)
    check.unchanged("inspecting a cast",s,before)
    assert(s:submit(1,"Cast",{amount}))
    check.equal("applied gain",s:get(1,"hp"),gain)
    check.equal("shielded recipient",s:get(2,"hp"),hp2)
    check.equal("limited recipient",s:get(3,"hp"),hp3)
    check.equal("nested action still happened",s:get(4,"hp"),11)
    check.equal("all hits retained",#s:events("Hit"),4)
    s=check.recover(s)
    assert(s:submit(1,"Cast",{1}))
    check.equal("fresh measurement",s:get(1,"hp"),gain+math.min(hp3,1))
    check.recover(s)
end
exercise(false,5,7,8,0)
exercise(true,5,4,8,0)
exercise(false,1,1,11,3)

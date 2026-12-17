-- A worker leaving during treatment invalidates its former station's staffing.
-- Only membership at the wave boundary matters, even if reassigned on the way out.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard")
local engine=require("lua.strata")
local C=require("tests.contracts.check")
local defs=S.Definitions()
local home=defs:field("home","ref",1)
local armed=defs:field("armed","bool",false)
local root,worker=a.ref(1),a.ref(5)
local staff=defs:query("Staff","station:ref","list",a.lookup(home,a.arg("station")))
local function vacant(station) return a.eq(a.count(staff(station)),0) end
local function missing(station) return a.negate(a.has_value(home,station)) end

-- A new assignment in wave one can itself disappear in wave two.
local function dispatch(station)
    return {
        a.when(a.eq(station,root),{
            a.invoke("Leave",worker),
            a.let("replacement",a.create()),a.set(a.var("replacement"),home,a.ref(3)),
        }),
        a.when(a.eq(station,a.ref(2)),{
            a.each(staff(a.ref(3)),"member",{a.invoke("Leave",a.var("member"))}),
        }),
    }
end

local function build(needs,limit)
    local function due(station)
        return a.and_then(a.get(station,armed),a.either(a.eq(station,root),needs(station)))
    end
    local function fix(station)
        return {a.set(station,armed,false),unpack(dispatch(station))}
    end
    local repair=S.Settlement.define("Repair",{
        scope=root,limit=limit or 3,consequence={when=due,treatments={
            {name="Review",where=function() return true end,apply=fix},
        }},
    })
    local batch=repair.batch{
        subjects=a.list(root),commit={a.set(worker,home,a.ref(4))},
        apply=function() return {a.set(root,armed,false)} end,
        cleanup=function() return {a.invoke("Leave",worker)} end,
    }
    return D.compose({entities={
        {id=1,armed=true},{id=2,armed=true},{id=3,armed=true},{id=4,armed=true},{id=5,home=2},
    },definitions={
        D.procedure("Leave","member:ref",{a.retire(a.arg("member"))}),
        D.command("Dispatch","",{repair.settle(a.list(root))}),
        D.command("Batch","",{batch}),
        D.query("Remaining","","list",repair.due(a.entities())),
        D.query("Prior","since:event member:id","ref",a.at(a.arg("since"),a.arg("member"),home)),
    }},repair,defs:library())
end

local function verify(s,command,needs)
    local read=s:record("Settlement","Repair").reads[2]
    C.list("membership field",read.fields,{"Field.home"})
    C.equal("inferred operation",read.operation,needs==vacant and "lookup" or "has_value")
    C.list("query origin",read.queries,needs==vacant and {"Query.Staff"} or {})
    local release,event=C.only(s,"Repair.settled")
    local waves=S.Settlement.inspect(s,"Repair",event).waves
    C.equal("departure recheck",#waves,command=="Dispatch" and 3 or 2)
    C.list("initial review",waves[1][1].subjects,{1})
    C.list("former owner",waves[2][1].subjects,{2})
    if command=="Dispatch" then
        C.list("second departure",waves[3][1].subjects,{3})
        C.equal("intermediate assignment",s:query(1,"Prior",{waves[1][1].event,6}),3)
        C.list("unrelated vacancy",s:query_items(1,"Remaining",{}),{4})
    else
        C.list("transient and unrelated vacancies",s:query_items(1,"Remaining",{}),{3,4})
    end
    C.list("departed worker",s:query_items(1,"Staff",{2}),{})
    C.equal("original owner",s:query(1,"Prior",{release.since,5}),2)
end

local function retained(game)
    game.history={mode="replay",collections="published",retain={
        ["Repair.settled"]="match",["Repair.treated"]="match",
    }}
    return game
end

for _,needs in ipairs({vacant,missing}) do
    for _,command in ipairs({"Dispatch","Batch"}) do
        local game=build(needs)
        if needs==missing then retained(game) end
        local s=engine.open(arg[1],game)
        C.command(s,1,command,{})
        verify(s,command,needs)
        verify(C.recover(s),command,needs)
    end
end
local short=engine.open(arg[1],build(vacant,1))
C.fault(short,1,"Dispatch",{},"stabilization budget exhausted")

-- The world exceeds the collection limit. Only the few changed identities
-- should be materialized, even with full inspection enabled.
local large=build(missing)
for i=6,65537 do large.entities[i]={id=i} end
local s=engine.open(arg[1],large)
assert(s:submit(1,"Dispatch",{}))
local _,event=C.only(s,"Repair.settled")
local waves=S.Settlement.inspect(C.recover(s),"Repair",event).waves
C.equal("large population",#waves,3)
C.list("last affected station",waves[3][1].subjects,{3})

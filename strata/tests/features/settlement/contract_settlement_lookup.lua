-- Reassignment changes eligibility at both ends of a reference index.
-- A second consumer asks the same question through an existence query.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard")
local engine=require("lua.strata")
local C=require("tests.contracts.check")
local defs=S.Definitions()
local home=defs:field("home","ref",1)
local armed=defs:field("armed","bool",false)
local requiresStaff=defs:field("requiresStaff","bool",false)
local root,worker=a.ref(1),a.ref(5)
local staff=defs:query("Staff","station:ref","list",a.lookup(home,a.arg("station")))
local function byCount(station) return a.lt(0,a.count(staff(station))) end
local function byPresence(station) return a.has_value(home,station) end

local function build(occupied,limit)
    local function mismatch(station)
        local wrong=a.negate(a.eq(occupied(station),a.get(station,requiresStaff)))
        -- The same field has two directions. Reading this station's home
        -- must not hide the incoming links discovered by the count.
        local active=a.both(a.get(station,armed),a.eq(a.get(station,home),root))
        return a.and_then(active,wrong)
    end
    local function fix(station)
        return {a.set(station,armed,false),a.when(a.eq(station,root),{
            a.set(worker,home,a.ref(4)),a.set(worker,home,a.ref(3)),
            a.let("newWorker",a.create()),a.set(a.var("newWorker"),home,a.ref(3)),
        })}
    end
    local repair=S.Settlement.define("Repair",{
        scope=root,limit=limit or 2,consequence={when=mismatch,treatments={
            {name="Review",where=function() return true end,apply=fix},
        }},
    })
    local batch=repair.batch{
        subjects=a.list(root),commit={a.set(worker,home,a.ref(3))},
        apply=function() return {a.set(root,armed,false)} end,
    }
    return D.compose({entities={
        {id=1,armed=true},{id=2,armed=true,requiresStaff=true},{id=3,armed=true},
        {id=4,armed=true,requiresStaff=true},{id=5,home=2},{id=6,armed=true,requiresStaff=true},
    },definitions={
        D.command("Dispatch","",{repair.settle(a.list(root))}),
        D.command("Batch","",{batch}),
        D.query("Remaining","","list",repair.due(a.entities())),
    }},repair,defs:library())
end

local function check(occupied,command,mode)
    local game=build(occupied)
    if mode=="replay" then
        game.history={mode=mode,retain={["Repair.settled"]="match",["Repair.treated"]="match"}}
    end
    local s=engine.open(arg[1],game)
    C.command(s,1,command,{})
    s=C.recover(s)
    local rule=s:record("Settlement","Repair")
    C.list("one index per field",rule.watch,{"armed","home","requiresStaff"})
    C.equal("direct read",rule.reads[2].operation,"get")
    C.list("direct field",rule.reads[2].fields,{"Field.home"})
    local read=rule.reads[3]
    C.list("indexed field",read.fields,{"Field.home"})
    C.equal("operation",read.operation,occupied==byCount and "lookup" or "has_value")
    C.list("actual caller",read.queries,occupied==byCount and {"Query.Staff"} or {})
    local receipt=s:events("Repair.settled")[1]
    local waves=S.Settlement.inspect(s,"Repair",receipt).waves
    C.equal("recheck wave",#waves,2)
    C.list("original subject",waves[1][1].subjects,{1})
    C.list("old and new owner",waves[2][1].subjects,{2,3})
    C.list("transient and unrelated stations",s:query_items(1,"Remaining",{}),{4,6})
end
for _,occupied in ipairs({byCount,byPresence}) do
    check(occupied,"Dispatch","inspection")
    check(occupied,"Batch","replay")
end
local short=engine.open(arg[1],build(byCount,1))
C.fault(short,1,"Dispatch",{},"stabilization budget exhausted")

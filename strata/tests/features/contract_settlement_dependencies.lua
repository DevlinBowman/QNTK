-- A failing relay disconnects its consumers, which can themselves supply
-- other relays. An unrelated disconnected island must stay outside the wave.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local engine=require("lua.strata")
local C=require("tests.contracts.check")
local defs=S.Definitions()
local connected=defs:field("connected","bool",true)
local provider=defs:field("provider","ref",1)
local offline=defs:field("offline","bool",false)
local root=a.ref(1)
local function disconnect(unit)
    return {a.set(unit,connected,false),a.set(unit,offline,true)}
end

local function run(test,limit)
    return S.Settlement.define("Disconnect",{
        scope=root,limit=limit,consequence={when=test,treatments={
            {name="Isolate",where=function() return true end,apply=disconnect},
        }},
    })
end

local function book(settle,extra)
    return D.compose({entities={
        {id=1,offline=true,connected=false},{id=2},{id=3,provider=2},
        {id=4,provider=2},{id=5,provider=4},{id=6},
    },definitions={
        D.query("Remaining","","list",settle.due(a.entities())),
        D.command("Trip","",{settle.settle(a.list(a.ref(2)))}),
        D.command("Group","",{settle.batch{
            subjects=a.list(a.ref(2)),commit={a.set(a.ref(2),offline,true)},
            apply=function(pool) return {a.each(pool,"unit",disconnect(a.var("unit")))} end,
        }}),
    }},settle,defs:library(),extra or {})
end

local function expect(game,command)
    local s=engine.open(arg[1],game)
    C.command(s,1,command,{})
    local receipt=s:events("Disconnect.settled")[1]
    local report=S.Settlement.inspect(s,"Disconnect",receipt)
    C.equal("waves",#report.waves,3)
    for i,expected in ipairs({{2},{3,4},{5}}) do
        C.list("disconnected",report.waves[i][1].subjects,expected)
    end
    C.equal("unrelated island",s:get(6,"connected"),1)
    s=C.recover(s)
    C.list("remaining",s:query_items(1,"Remaining",{}),{6})
    local record=s:record("Settlement","Disconnect")
    C.list("inferred fields",record.watch,{"connected","provider","offline"})
    C.list("remote read",record.reads[3].fields,{"Field.provider","Field.offline"})
    return record
end

local function due(unit)
    return a.and_then(a.get(unit,connected),a.get(a.get(unit,provider),offline))
end
expect(book(run(due,3)),"Trip")
expect(book(run(due,3)),"Group")

-- The same query handle can be supplied in different completed books.
-- Its arguments are deliberately out of order and a helper returns a ref.
local define=S.Symbols.define
local eligible=define("Query","Eligible")
local source=define("Query","Source")
local unavailable=define("Query","Unavailable")
local shared=run(eligible,3)
local function helpers(field)
    local unit=a.arg("unit")
    return {definitions={
        D.query(eligible,"unit:ref","bool",a.and_then(a.get(unit,connected),unavailable(1,source(unit)))),
        D.query(source,"unit:ref","ref",a.get(unit,provider)),
        D.query(unavailable,"index:int owner:ref","bool",a.get(a.arg("owner"),field)),
    }}
end
local normal=book(shared,helpers(offline))
local alternate=book(shared,helpers(connected))
local record=expect(normal,"Trip")
C.list("provider query",record.reads[2].queries,{"Query.Eligible","Query.Source"})
C.list("query path",record.reads[3].queries,{"Query.Eligible","Query.Unavailable"})
local other=engine.open(arg[1],alternate)
C.list("independent definitions",other:record("Settlement","Disconnect").watch,{"connected","provider"})
C.command(other,1,"Trip",{})
C.equal("alternate predicate",#other:events("Disconnect.settled"),0)

local short=engine.open(arg[1],book(run(due,2)))
C.fault(short,1,"Trip",{},"stabilization budget exhausted")
local function sharedSwitch(unit) return a.both(a.get(unit,connected),a.get(root,offline)) end
C.rejects("supply affected",run,sharedSwitch,3)

-- In the same wave a provider fails, one branch moves to a healthy
-- source and another is linked to an already offline source.
local function reroute()
    local function indirect(unit)
        local relay=a.get(unit,provider)
        return a.and_then(a.get(unit,connected),a.get(a.get(relay,provider),offline))
    end
    local settle=run(indirect,2)
    local batch=settle.batch{
        subjects=a.list(a.ref(2)),commit={a.set(a.ref(2),offline,true)},
        apply=function(pool)
            return {a.each(pool,"item",disconnect(a.var("item"))),
                a.set(a.ref(6),provider,a.ref(9)),a.set(a.ref(8),provider,root)}
        end,
    }
    local setup={entities={
        {id=1,offline=true,connected=false},{id=2},{id=3,provider=5},{id=4,provider=6},
        {id=5,provider=2,connected=false},{id=6,provider=2,connected=false},
        {id=7,provider=8},{id=8,provider=9,connected=false},{id=9,connected=false},
    },definitions={D.command("Reroute","",{batch})}}
    local s=engine.open(arg[1],D.compose(setup,defs:library(),settle))
    C.command(s,1,"Reroute",{})
    s=C.recover(s)
    local receipt=s:events("Disconnect.settled")[1]
    local waves=S.Settlement.inspect(s,"Disconnect",receipt).waves
    C.equal("rewired waves",#waves,2)
    C.list("relinked before remote change",waves[2][1].subjects,{7,3})
    C.equal("moved to healthy provider",s:get(4,"connected"),1)
end
reroute()

-- Building a tentative alternative must not subscribe the final condition
-- to a field it does not read.
local final=S.Condition.define("Final",{where=function(read)
    read(provider)
    return read(connected)
end})
C.list("only retained reads",final.test.watch,{"connected"})

-- A query returning a provider can arrive in a later composition.
local indirect=run(function(unit)
    return a.and_then(a.get(unit,connected),a.get(source(unit),offline))
end,3)
expect(book(indirect,helpers(offline)),"Trip")

-- A game can still specify the affected population of a shared switch.
-- The automatic local path and the explicit path overlap on relay 2.
local manual=S.Settlement.define("Disconnect",{
    scope=root,limit=2,watch={connected},consequence={when=sharedSwitch,treatments={
        {name="Isolate",where=function() return true end,apply=disconnect},
    }},affected=function() return a.list(a.ref(2),a.ref(3)) end,
})
local explicit=engine.open(arg[1],book(manual))
C.command(explicit,1,"Trip",{})
C.list("deduplicated local field",explicit:record("Settlement","Disconnect").watch,{"connected"})
C.list("explicit population",explicit:query_items(1,"Remaining",{}),{4,5,6})
C.recover(explicit)
C.rejects("supply affected",run,function() return a.has_value(provider,root) end,3)

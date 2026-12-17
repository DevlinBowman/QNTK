-- A provider can retire without writing to its consumers. Follow the
-- predicates installed by the caller, including a query from a later book.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local engine=require("lua.strata")
local C=require("tests.contracts.check")
local defs=S.Definitions()
local active=defs:field("active","bool",false)
local provider=defs:field("provider","ref",1)
local identity=defs:field("identity","id",1)
local relay=defs:field("relay","ref",1)
local root=a.ref(1)
local source=defs:query("Provider","unit:ref","ref",a.get(a.arg("unit"),provider))
local exists=defs:query("Available","subject:id","bool",a.exists(a.arg("subject")))

local function build(test,limit)
    local function due(unit)
        return a.and_then(a.get(unit,active),a.either(a.eq(unit,root),a.negate(test(unit))))
    end
    local function disconnect(unit)
        return {a.set(unit,active,false),a.when(a.eq(unit,root),{a.retire(a.ref(2))})}
    end
    local repair=S.Settlement.define("Repair",{scope=root,limit=limit or 2,
        consequence={when=due,treatments={
            {name="Disconnect",where=function() return true end,apply=disconnect},
        }},
    })
    return D.compose({entities={
        {id=1,active=true},{id=2},{id=3,active=true,provider=2,identity=2,relay=5},
        {id=4,active=true,provider=7,identity=7,relay=8},{id=5,provider=2},
        {id=6,active=true,provider=2,identity=2,relay=5},{id=7},{id=8,provider=7},
    },definitions={
        D.command("Go","",{a.retire(a.ref(7)),repair.settle(a.list(root))}),
        D.query("Remaining","","list",repair.due(a.entities())),
    }},repair,defs:library())
end

local function verify(s,op,path)
    local _,event=C.only(s,"Repair.settled")
    local waves=S.Settlement.inspect(s,"Repair",event).waves
    C.equal("retirement wave",#waves,2)
    C.list("consumers",waves[2][1].subjects,{3,6})
    C.equal("unrelated",s:get(4,"active"),1)
    C.list("already disconnected before the wave",s:query_items(1,"Remaining",{}),{4})
    local reads=s:record("Settlement","Repair").reads
    C.equal("lifetime operation",reads[#reads].operation,op)
    C.list("lifetime path",reads[#reads].fields,path)
end

local function check(test,op,path)
    local game=build(test)
    game.history={mode="replay",collections="published",retain={
        ["Repair.settled"]="match",["Repair.treated"]="match",
    }}
    local s=engine.open(arg[1],game)
    C.command(s,1,"Go",{})
    verify(s,op,path)
    verify(C.recover(s),op,path)
end
local function alive(unit) return a.live(a.get(unit,provider)) end
check(alive,"live",{"Field.provider"})
check(function(unit) return a.live(source(a.get(unit,relay))) end,"live",{"Field.relay","Field.provider"})
check(function(unit) return exists(a.get(unit,identity)) end,"exists",{"Field.identity"})
check(function(unit) return exists(a.id(source(unit))) end,"exists",{"Field.provider"})
C.fault(engine.open(arg[1],build(alive,1)),1,"Go",{},"stabilization budget exhausted")
C.rejects("supply affected",build,function() return a.live(a.ref(2)) end)

-- More live entities than fit a native list. A world scan would fail.
local large=build(alive)
for i=9,65539 do large.entities[i]={id=i} end
local s=engine.open(arg[1],large)
C.command(s,1,"Go",{})
local _,event=C.only(s,"Repair.settled")
local waves=S.Settlement.inspect(s,"Repair",event).waves
C.list("indexed consumers",waves[2][1].subjects,{3,6})

-- A new member enters every reference index at its field default.
-- Only its final assignments can affect existing owners at the next wave.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard")
local engine=require("lua.strata")
local C=require("tests.contracts.check")
local defs=S.Definitions()
local home=defs:field("home","ref",2)
local team=defs:field("team","ref",3)
local armed=defs:field("armed","bool",false)
local root=a.ref(1)
local staff=defs:query("Staff","station:ref","list",a.lookup(home,a.arg("station")))
local function due(station)
    local occupied=a.either(a.lt(0,a.count(staff(station))),a.has_value(team,station))
    return a.and_then(a.get(station,armed),occupied)
end

local function build(mode)
    local hire={a.let("member",a.create())}
    if mode=="divert" then hire[2]=a.set(a.var("member"),home,a.ref(4)) end
    if mode=="withdraw" then hire[2]=a.retire(a.var("member")) end
    local function review(station)
        return {a.set(station,armed,false),a.when(a.eq(station,root),hire)}
    end
    local repair=S.Settlement.define("Repair",{
        scope=root,limit=2,consequence={when=due,treatments={
            {name="Review",where=function() return true end,apply=review},
        }},
    })
    -- Leave unrelated eligible stations outside the caller's initial scope.
    return D.compose({entities={
        {id=1,armed=true,home=1,team=1},
        {id=2,armed=true,home=mode=="default" and 1 or 2,team=1},
        {id=3,armed=true,home=1,team=mode=="withdraw" and 3 or 1},
        {id=4,armed=true,home=mode=="divert" and 1 or 4,team=1},
    },definitions={
        D.command("Hire","",{repair.settle(a.list(root))}),
        D.query("Remaining","","list",repair.due(a.entities())),
        D.query("HomeWrites","since:event","list",a.changed(home,a.arg("since"))),
        D.query("TeamWrites","since:event","list",a.changed(team,a.arg("since"))),
    }},repair,defs:library())
end

local function verify(s,mode,owners,remaining)
    local reads=s:record("Settlement","Repair").reads
    C.list("indirect membership",reads[2].fields,{"Field.home"})
    C.list("nested query",reads[2].queries,{"Query.Staff"})
    C.list("direct membership",reads[3].fields,{"Field.team"})
    C.equal("presence check",reads[3].operation,"has_value")
    local release,event=C.only(s,"Repair.settled")
    local waves=S.Settlement.inspect(s,"Repair",event).waves
    C.list("initial station",waves[1][1].subjects,{1})
    C.list("home writes",s:query_items(1,"HomeWrites",{release.since}),mode=="divert" and {5} or {})
    C.list("team writes",s:query_items(1,"TeamWrites",{release.since}),{})
    C.equal(mode.." wave count",#waves,#owners>0 and 2 or 1)
    if #owners>0 then
        C.list("final owners",waves[2][1].subjects,owners)
        C.equal("current home",s:get(5,"home"),owners[1])
        C.equal("current team",s:get(5,"team"),owners[2])
    end
    C.list("unrelated stations",s:query_items(1,"Remaining",{}),remaining)
end

local function check(mode,owners,remaining)
    local book=build(mode)
    if mode~="default" then
        book.history={mode="replay",collections="published",retain={
            ["Repair.settled"]="match",["Repair.treated"]="match",
        }}
    end
    local s=engine.open(arg[1],book)
    C.command(s,1,"Hire",{})
    verify(s,mode,owners,remaining)
    verify(C.recover(s),mode,owners,remaining)
end
check("default",{2,3},{4})
check("divert",{4,3},{2})
check("withdraw",{},{2,3,4})

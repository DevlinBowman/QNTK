-- Check one history reduction against independently tracked balances
-- across page splits, rollback, sibling forks and save restoration.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local C=require("tests.contracts.check")
local engine=require("lua.strata")
local function sum(name)
    return S.History.query(name,"owner:ref",{event="Paid",reduce="sum",by="who",
        match=a.arg("owner"),value=function(row) return row:field("n") end})
end
local function book(history)
    return {entities={{id=1},{id=2}},history=history,definitions={
        D.fact("Paid","who:ref n:int"),D.fact("Start",""),D.fact("End",""),
        D.command("Pay","owner:ref n:int reject:bool",{
            a.emit("Paid",a.arg("owner"),a.arg("n")),a.guard(a.negate(a.arg("reject")),"late failure"),
        }),
        sum("Sum"),sum("Again"),
        S.History.query("Count","",{event="Paid",reduce="count"}),
    }}
end
local function open(policy) return engine.open(arg[1],book(policy)) end
local function invalid(reason,policy)
    local ok,errors=engine.check(arg[1],book(policy))
    C.equal(reason,ok,false)
    assert(errors[1].message:find(reason,1,true),errors[1].message)
end
invalid("unknown history setting",{mode="inspection",bad=true})
invalid("expected a history mode",{})
invalid("unknown history mode",{mode="bogus"})
invalid("expected match roots",{mode="inspection",roots={}})
invalid("expected a history name",{mode=4})
invalid("duplicate match root",{mode="replay",roots={"Pay","Pay"}})
invalid("invalid match root",{mode="replay",roots={"Paid"}})
invalid("invalid history period",{mode="replay",periods={t={begins="Start",ends="Start"}}})
invalid("period boundary must be a fact",{mode="replay",periods={t={begins="Start",ends="Pay"}}})
invalid("unknown history period",{mode="replay",retain={Paid="unknown"}})
invalid("unknown history period",{mode="replay",limits={Paid="unknown"}})
local function verify(s,count,first,second)
    local before=s:save()
    C.equal("event count",s:query(1,"Count",{}),count)
    for _,name in ipairs({"Sum","Again"}) do
        C.equal("first total",s:query(1,name,{1}),first)
        C.equal("second total",s:query(1,name,{2}),second)
    end
    C.unchanged("read only reduction",s,before)
end
for _,mode in ipairs({"inspection","replay","gameplay"}) do
    local s=open({mode=mode,roots={{name="Pay"},"Sum","Again","Count"},retain={Paid="match"},
        periods={turn={begins="Start",ends="End"}}})
    local report=s:retention()
    C.equal("included root",report.Sum.reachable,true)
    C.equal("host retention",report.Paid.transient,false)
    verify(s,0,0,0)
    for i=1,65 do assert(s:submit(1,"Pay",{1,1,0})) end
    local fork=s:fork()
    assert(s:shared_rows()>0)
    local before=fork:save()
    local ok,why=fork:submit(1,"Pay",{2,9,1})
    assert(not ok and why=="late failure",why)
    C.unchanged("late failure",fork,before)
    verify(fork,65,65,0)
    assert(fork:submit(1,"Pay",{2,-3,0}))
    verify(fork,66,65,-3)
    verify(fork:restore(fork:save()),66,65,-3)
    verify(s,65,65,0)
    if mode~="gameplay" then C.recover(fork) end
end

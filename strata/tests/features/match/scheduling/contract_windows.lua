-- Only visits from the last closed interval qualify. Contrast a choice from
-- a supplied snapshot with an inline requirement that rechecks live eligibility.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local mark=S.Symbols.define("Fact","Mark",{subject="station",identity="id"})
local period=S.History.previous("Open","Close")
local eligible=S.History.occurred({event=mark,during=period},a.var("station"))
local ready=a.get(a.var("station"),"enabled")
local stations=a.list(a.ref(2),a.ref(3),a.ref(4))
local pool=a.filter(stations,"station",a.both(ready,eligible))
local graph=S.Symbols.catalog()
local scope=graph:scope(S.Symbols.define("Action","Snapshot"))
local pick=scope:lower(S.Selection.pick("recipient",pool),"recipient")
local required=S.Selection.requireOne("recipient",{
    chooser=a.actor(),items=pool,emptyReason="no visits",invalidReason="station closed",
})
local game=graph:compile({
    entities={{id=1},{id=2},{id=3},{id=4}},fields={{"enabled","bool",true}},
    definitions={
        D.fact(mark,"station:id"),D.fact("Open",""),D.fact("Close",""),
        D.command("Begin","",{a.emit("Open")}),
        D.command("Finish","",{a.emit("Close")}),
        D.command("Visit","station:ref",{a.emit(mark,a.id(a.arg("station")))}),
        D.interrupt("Disable","station:ref",{a.set(a.arg("station"),"enabled",false)}),
        D.command("Snapshot","",{},"ref",pick),
        D.command("Live","",required,"ref",a.var("recipient")),
        D.query("LastMark","through:event","event",a.history_through(mark,a.arg("through"))),
        D.query("Visits","id:id since:event through:event","event_list",
            a.events_by(mark,"station",a.arg("id"),a.arg("since"),a.arg("through"))),
        D.query("Eligible","","list",pool),
    },
},{chooser=a.actor()})
local s=require("lua.strata").open(arg[1],game)
local function check(expected)
    local before=s:save()
    C.list("closed window",s:query_items(1,"Eligible",{}),expected)
    C.unchanged("history projection",s,before)
end
local records={}
local function visit(id)
    assert(s:submit(1,"Visit",{id}))
    records[#records+1]={id=id,event=s:events("Mark")[#records+1]}
end
local function windows()
    local before=s:save()
    local cuts={0}
    for pos=1,s:size() do cuts[#cuts+1]=s:event(pos) end
    local last=0
    for j,through in ipairs(cuts) do
        for _,row in ipairs(records) do
            if row.event==through then last=through end
        end
        C.equal("inclusive cutoff",s:query(1,"LastMark",{through}),last)
        for i=1,j do
            for id=1,4 do
                local expected={}
                for _,row in ipairs(records) do
                    local at=s:position(row.event)+1
                    if row.id==id and i<at and at<=j then expected[#expected+1]=row.event end
                end
                C.list("indexed interval",s:query_items(1,"Visits",{id,cuts[i],through}),expected)
            end
        end
    end
    C.equal("reversed interval",pcall(s.query_items,s,1,"Visits",{1,cuts[#cuts],0}),false)
    C.unchanged("indexed inspection",s,before)
end
check({})
C.equal("no history",s:query(1,"LastMark",{0}),0)
C.command(s,1,"Live",{},"no visits")
visit(4)
assert(s:submit(1,"Begin",{}))
visit(3)
visit(2)
visit(3)
check({})
assert(s:submit(1,"Finish",{}))
visit(4)
check({2,3})
assert(s:submit(1,"Begin",{}))
visit(4)
s=C.recover(s)
check({2,3})

for _,name in ipairs({"Snapshot","Live"}) do
    local branch=s:fork()
    assert(branch:submit(1,name,{}))
    C.list("window offer",branch:pending(1).choices,{2,3})
    assert(branch:submit(1,"Disable",{3}))
    branch=C.recover(branch)
    local q=branch:pending(1)
    local before=branch:save()
    local result,why=branch:answer(1,q,3)
    if name=="Live" then
        C.equal("rechecked subject",result,nil)
        C.equal("closed station",why,"station closed")
        C.unchanged("retry eligibility",branch,before)
        C.equal("retained choice",branch:answer(1,q,2),2)
    else
        C.equal("supplied pool",result,3)
    end
    C.recover(branch)
end
assert(s:submit(1,"Finish",{}))
check({4})
assert(s:submit(1,"Begin",{}) and s:submit(1,"Finish",{}))
check({})
s=C.recover(s)
windows()

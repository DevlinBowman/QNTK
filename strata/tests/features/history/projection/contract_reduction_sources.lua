-- Compare the optimized keyed sum with a constant per-event
-- calculation. An ordinary event reader keeps its input past the period.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local H=S.History
local engine=require("lua.strata")
local function by(key)
    return H.query("By","",{event="Hit",by=key,match=a.ref(1),reduce="sum",
        value=function(row) return row("amount") end})
end
C.rejects("invalid history operand",by,4)
local sum=by(S.Symbols.define("Field","who",{type="ref"}))
local total=H.query("Units","",{event="Hit",reduce="sum",value=function() return 1 end})
local dynamic=H.query("Period","",{event="Hit",by="who",match=a.invoke("Who"),
    during=H.current("Start"),reduce="count"})
local game={
    history={mode="replay",periods={turn={begins="Start",ends="End"}},retain={Hit="turn"}},
    entities={{id=1}},definitions={
        D.fact("Start",""),D.fact("End",""),D.fact("Hit","who:ref amount:int"),
        D.query("Cursor","","bool",a.earlier(a.opening(),a.cursor())),
        D.query("Who","","ref",a.ref(1)),dynamic,
        D.command("Add","",{a.emit("Start"),a.emit("Hit",a.ref(1),7)}),
        D.command("Close","",{a.emit("End")}),
        D.query("Last","","int",a.last("Hit","amount")),
        D.query("Probe","","int",3),
        D.command("Call","",{a.discard(a.dispatch("Inspect",1))}),
        {kind="query",name="Direct",params="parent:event",result="int",body={
            a.let("n",0),
            a.results("Probe","row",a.arg("parent"),a.cursor(),{
                a.assign("n",a.add(a.var("n"),a.event_result("Probe",a.var("row")))),
            }),
            a.finish(a.var("n")),
        }},
        H.query("Calls","",{event="Probe",reduce="count"}),sum,total,
    },
    routes={D.route("Inspect",1,"Probe")},
    rules={D.rule("before","Check","Close",{a.guard(true,"never")})},
}
local s=engine.open(arg[1],game)
local before=s:save()
C.equal("retained query opening",s:retention().Cursor.transient,false)
C.equal("active cursor",s:query(1,"Cursor",{}),1)
C.unchanged("cursor preview",s,before)
C.equal("preview result",s:query(1,"Probe",{}),3)
C.equal("preview not counted",s:query(1,"Calls",{}),0)
assert(s:submit(1,"Call",{}))
C.equal("committed call",s:query(1,"Calls",{}),1)
C.equal("routed direct result",s:query(1,"Direct",{s:events("Call")[1]}),3)
C.equal("before opening",s:query(1,"Period",{}),0)
assert(s:submit(1,"Add",{}))
C.equal("after opening",s:query(1,"Period",{}),1)
assert(s:submit(1,"Close",{}))
C.equal("literal reduction",s:query(1,"Units",{}),1)
C.equal("typed key",s:query(1,"By",{}),7)
C.equal("retained",s:query(1,"Last",{}),7)
C.recover(s)

-- Check the frozen plan, late failures, escaped identities and period summaries against the full journal.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local H=require("lua.standard.history")
local a=require("lua.author")
local current,previous=H.current("Opened"),H.previous("Opened","Closed")
local function total(name,when)
    return H.query(name,"who:ref",{event="Hit",reduce="sum",by="who",match=a.arg("who"),during=when,
        value=function(hit) return hit:field("amount") end})
end
local function book(mode)
    local game={history={mode=mode},entities={{id=1},{id=2}},fields={{"mark","event",0}},definitions={
        D.fact("Opened",""),D.fact("Closed",""),D.fact("Hit","who:ref amount:int"),
        D.fact("Visit","who:ref"),
        D.command("Begin","",{a.emit("Opened")}),
        D.command("Enter","",{a.set(a.actor(),"mark",a.publish("Visit",a.actor()))}),
        D.command("Close","",{a.emit("Closed")}),
        D.command("Pause","",{a.emit("Closed"),a.let("answer",a.prompt("wait",a.actor(),1,2))}),
        D.command("Add","amount:int",{a.emit("Hit",a.actor(),a.arg("amount"))}),
        D.query("Occurred","who:ref","bool",H.occurred({event="Hit",by="who",during=current},a.arg("who"))),
        D.query("Before","other:event","bool",a.earlier(a.get(a.actor(),"mark"),a.arg("other"))),
        total("Current",current),total("Previous",previous),total("Total"),
        H.query("Count","",{event="Hit",reduce="count",during=previous}),
    }}
    if mode~="inspection" then
        game.history.periods={round={begins="Opened",ends="Closed"}}
        game.history.limits={Visit="round"}
    end
    return D.compose(game)
end
local full,compact=S.open(arg[1],book("inspection")),S.open(arg[1],book("replay"))
local plan=compact:retention()
assert(plan.Hit.transient and plan.Hit.reason:find("sum by who") and plan.Hit.reason:find("Previous"))
assert(plan.Visit.lifetime=="round")
local function compare()
    for _,key in ipairs({"Current","Previous","Total","Occurred","Count"}) do
        for who=1,2 do
            local args=key=="Count" and {} or {who}
            assert(full:query(1,key,args)==compact:query(1,key,args),key)
        end
    end
end
local function play(name,actor,amount)
    for _,s in ipairs({full,compact}) do assert(s:submit(actor or 1,name,{amount})) end
    compare()
end
play("Add",1,5)
play("Begin")
play("Enter")
local mark=compact:get(1,"mark")
play("Add",1,17)
play("Add",2,3)
play("Pause")
assert(#compact:events("Visit")==1)
compact=compact:restore(compact:save())
for _,s in ipairs({full,compact}) do assert(s:answer(1,s:pending(1),2)) end
assert(#compact:events("Visit")==0 and compact:get(1,"mark")==mark)
assert(compact:entry(compact:position(mark)).kind=="identity")
assert(not pcall(compact.inputsAt,compact,mark))
assert(compact:query(1,"Before",{compact:event()})==1)
assert(not pcall(compact.events,compact,"Hit"))
play("Begin")
play("Add",2,-8)
play("Close")
assert(compact:replay():save()==compact:save())
assert(not pcall(full.restore,full,compact:save()))
local conflict=book("replay")
table.insert(conflict.definitions,D.query("AllVisits","","int",a.event_count("Visit")))
local ok,errors=S.check(arg[1],conflict)
assert(not ok and errors[1].code=="history.lifetime_conflict" and errors[1].message:find("AllVisits"))

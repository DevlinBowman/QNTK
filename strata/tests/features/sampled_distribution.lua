-- A lottery assigns a sampled list to stations. Each award changes the
-- eligible roster, but the remaining assignments still use the original plan.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local engine=require("lua.strata")
local tickets=a.lookup("available",true)
local stations=a.lookup("open",true)
local draw=S.Selection.define("Lottery",{mode="sample",count=4,items=tickets})
local award=S.Distribution.define("Awards",{
    params="jobs:list stations:list quota:int",
    recipients=a.arg("stations"),items=a.arg("jobs"),perRecipient=a.arg("quota"),
    apply=function(station,job)
        return {
            a.set(job,"awarded",station),a.set(job,"available",false),
            a.set(station,"open",false),
        }
    end,
})
local x=a.ref(1)
local game=S.compose({
    seed=23,entities={{id=1,open=true},{id=2,open=true},{id=3,available=true},
        {id=4,available=true},{id=5,available=true},{id=6,available=true},{id=7,available=true}},
    fields={{"open","bool",false},{"available","bool",false},{"awarded","ref",1}},
    definitions={
        D.command("Run","",{award.distribute(draw.select(),stations,2)}),
        D.command("BadRoster","",{award.distribute(draw.select(),a.list(x,x),2)}),
        D.command("Repeated","",{award.distribute(a.list(a.ref(3),a.ref(3)),stations,1)}),
        D.command("Empty","",{award.distribute(tickets,a.empty(),1)}),
        D.command("Negative","",{award.distribute(tickets,stations,-1)}),
        D.command("Zero","",{award.distribute(tickets,stations,0)}),
        D.query("Ready","","bool",award.allowed(tickets,stations,2)),
    },
},draw,award)
local s=engine.open(arg[1],game)
local before=s:save()
assert(s:query(1,"Ready",{})==1)
for _,name in ipairs({"BadRoster","Repeated","Empty","Negative"}) do
    assert(not s:submit(1,name,{}) and s:save()==before)
end
assert(s:submit(1,"Zero",{}) and #s:events(award.assigned)==0)
assert(s:submit(1,"Run",{}) and #s:events(award.assigned)==4)
assert(s:query(1,"Ready",{})==0 and #s:events(draw.selected)==1)
local event=s:events(draw.selected)[1]
local row=s:inputs(s:entry(s:position(event)))
local jobs=s:items(row.selected)
assert(#jobs==4)
for i,job in ipairs(jobs) do
    assert(s:get(job,"awarded")==((i-1)%2+1) and s:get(job,"available")==0)
end
assert(s:save()==s:replay():save())

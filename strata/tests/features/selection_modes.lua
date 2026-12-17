-- A dispatcher orders disclosed jobs, selects a group or samples without
-- exposing the next job or advancing the live random stream during a probe.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local engine=require("lua.strata")
local jobs=a.lookup("ready",true)
local owner=a.ref(1)
local function keep(items) return a.set(owner,"chosen",items) end
local order=S.Selection.define("Schedule",{
    mode="order",chooser=owner,items=a.take(jobs,3),count=3,
    reveal=function(items) return {a.emit("Shown",items)} end,
})
local selectJobs=S.Selection.define("Jobs",{
    chooser=owner,items=a.take(jobs,3),count=2,order="source",
})
local sample=S.Selection.define("Sample",{
    mode="sample",params="n:int",count=a.arg("n"),items=a.append(jobs,a.ref(2)),
})
local one=S.Selection.define("InspectedJob",{mode="sample",items=jobs})
local stable=S.Selection.define("Stable",{mode="sample",items=jobs,count=4,order="source"})
local game=S.compose({
    entities={{id=1},{id=2,ready=true},{id=3,ready=true},{id=4,ready=true},{id=5,ready=true}},
    fields={{"ready","bool",false},{"chosen","list",0}},seed=73,
    definitions={
        D.fact("Shown","jobs:list"),
        D.command("Order","",{a.invoke("Arrange")}),
        D.ability("Arrange","",{a.invoke("CommitOrder")}),
        D.export(D.procedure("CommitOrder","",{keep(order.select())})),
        D.command("Pick","",{keep(selectJobs.select())}),
        D.interrupt("Withdraw","",{a.set(a.ref(4),"ready",false)}),
        D.command("Draw","n:int",{keep(sample.select(a.arg("n")))}),
        D.command("All","",{keep(stable.select())}),
        D.command("Inspect","",{},"ref",one.select()),
        D.command("Abort","",{keep(sample.select(2)),a.guard(false,"abort")}),
        D.command("Review","",{keep(sample.select(2)),a.let("review",a.prompt("ok",owner,1,2))}),
    },
},order,selectJobs,sample,one,stable)
local base=engine.open(arg[1],game)
local function ids(s) return table.concat(s:items(s:get(1,"chosen")),",") end
local s=base:fork()
assert(s:submit(1,"Order",{}) and not s:pending(2))
assert(#s:events("Shown")==1 and table.concat(s:pending(1).choices,",")=="2,3,4")
local changed=s:fork()
assert(changed:submit(1,"Withdraw",{}))
assert(changed:answer(1,changed:pending(1),2))
assert(not changed:pending(1) and #changed:events(order.selected)==0 and ids(changed)=="")
assert(s:answer(1,s:pending(1),4) and #s:events(order.selected)==0)
s=s:restore(s:save())
assert(s:answer(1,s:pending(1),2) and ids(s)=="4,2,3")
assert(#s:events(order.selected)==1 and s:save()==s:replay():save())

local live=base:fork()
assert(live:submit(1,"Pick",{}) and live:submit(1,"Withdraw",{}))
assert(not live:answer(1,live:pending(1),5) and #live:events(selectJobs.selected)==0)
assert(live:answer(1,live:pending(1),3))
assert(table.concat(live:pending(1).choices,",")=="2,5")
assert(live:answer(1,live:pending(1),2) and ids(live)=="2,3")

local function bounds(session)
    local limits={}
    for position=1,session:size() do
        local row=session:entry(position)
        if row.kind=="sample" then
            assert(row.args[1]==1)
            limits[#limits+1]=row.args[2]
        end
    end
    return table.concat(limits,",")
end

local rng=base:fork()
local before=rng:save()
local meta=rng:record("Selection","Sample")
assert(meta.mode=="sample" and not meta.prompt and meta.result=="list")
assert(#rng:query_items(1,meta.candidates,{2})==4)
assert(rng:probe(1,{{command="Draw",args={2}}})[1].ok)
assert(not rng:submit(1,"Abort",{}) and not rng:submit(1,"Draw",{5}))
assert(not rng:submit(1,"Draw",{-1}) and rng:save()==before)
assert(rng:submit(1,"Draw",{0}) and ids(rng)=="")
assert(rng:submit(1,"All",{}) and ids(rng)=="2,3,4,5")
assert(bounds(rng)=="")
assert(rng:submit(1,"Draw",{2}) and not rng:pending(1))
assert(bounds(rng)=="4,3")
local full=base:fork()
assert(full:submit(1,"Draw",{4}) and bounds(full)=="4,3,2")
local draw=rng:items(rng:get(1,"chosen"))
assert(#draw==2 and draw[1]~=draw[2] and #rng:query_items(1,meta.candidates,{2})==4)
local pause=base:fork()
assert(pause:submit(1,"Review",{}) and ids(pause)==ids(rng))
pause=pause:restore(pause:save())
assert(pause:answer(1,pause:pending(1),1) and ids(pause)==ids(rng))
assert(pause:submit(1,"Inspect",{})==rng:submit(1,"Inspect",{}))
assert(pause:save()==pause:replay():save() and rng:save()==rng:replay():save())

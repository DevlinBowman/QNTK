-- Distinguish a question from a validated selection when the authority,
-- candidate set or occurrence changes while a resolution is suspended.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard")
local engine=require("lua.strata")
local selection=S.Selection.define("Recipient",{
    prompt="recipient",params="owner:ref",chooser=a.arg("owner"),
    items=a.lookup("ready",true),public=true,
})
local recipients=S.Selection.define("Recipients",{
    params="minimum:int maximum:int",chooser=a.controller(),public=true,
    minimum=a.arg("minimum"),maximum=a.arg("maximum"),items=a.lookup("ready",true),
})
local book=S.compose({
    entities={{id=1},{id=2},{id=3,ready=true},{id=4,ready=true}},
    fields={{"ready","bool",false},{"paid","bool",false}},
    definitions={
        D.command("Start","",{},"event",a.enqueue(a.actor(),"Gift")),
        D.command("Resolve","",{a.resolve()}),
        D.command("Group","low:int high:int",{},"event",a.enqueue(a.actor(),"GroupGift",a.arg("low"),a.arg("high"))),
        D.procedure("GroupGift","low:int high:int",S.Timing.resolve{
            effect="GiveGroup",apply={a.invoke("GiveGroup",a.arg("low"),a.arg("high"))},
            failed={a.emit("Missed")},invalid={},
        }),
        D.ability("GiveGroup","low:int high:int",{
            a.each(a.invoke("Recipients",a.arg("low"),a.arg("high")),"unit",{a.invoke("Pay",a.var("unit"))}),
        }),
        D.procedure("Gift","",S.Timing.resolve{
            effect="Give",apply={a.invoke("Give")},failed={a.emit("Missed")},invalid={},
        }),
        D.fact("Missed",""),
        D.ability("Give","",{
            a.let("recipient",a.invoke("Recipient",a.controller())),
            a.invoke("Pay",a.var("recipient")),
        }),
        D.export(D.procedure("Pay","unit:ref",{a.set(a.arg("unit"),"paid",true)})),
        D.interrupt("Delegate","",{a.transfer(a.ref(2))}),
        D.interrupt("Disable","unit:ref",{a.set(a.arg("unit"),"ready",false)}),
        D.interrupt("Remove","unit:ref",{a.retire(a.arg("unit"))}),
    },
},selection,recipients)
local base=engine.open(arg[1],book)
local meta=base:record("Selection","Recipient")
local function run(change)
    local s=base:fork()
    local work=assert(s:submit(1,"Start",{}))
    local before=s:save()
    assert(table.concat(s:query_items(1,meta.candidates,{1}),",")=="3,4" and s:save()==before)
    assert(s:submit(2,"Resolve",{}))
    assert(s:pending(1).name==meta.prompt and not s:pending(2))
    assert(s:submit(1,"Delegate",{}))
    if change then assert(s:submit(2,change,{3})) end
    s=s:restore(s:save())
    local offer=assert(s:pending(2))
    assert(not s:answer(1,offer,3) and not s:answer(2,offer,1))
    assert(#s:events(meta.receipt)==0 and s:answer(2,offer,3))
    local got=s:events(meta.receipt)
    assert(s:query(1,meta.latest,{work})==(got[1] or 0))
    if change then
        assert(#got==0 and #s:events("Missed")==1 and s:get(4,"paid")==0)
    else
        local row=s:entry(s:position(got[1]))
        assert(#got==1 and s:work_of(got[1])==work and s:get(3,"paid")==1)
        assert(row.args[1]==work and row.args[2]==1 and row.args[3]==3)
    end
    assert(s:save()==s:replay():save())
end
run()
run("Disable")
run("Remove")

local function group(low,high)
    local s=base:fork()
    local work=assert(s:submit(1,"Group",{low,high}))
    assert(s:submit(2,"Resolve",{}))
    return s,work
end
local function unavailable(s,work)
    assert(s:work_state(work).status=="failed" and not s:pending(1))
    assert(#s:events("Recipients.selected")==0 and #s:events("Missed")==1)
    assert(s:get(4,"paid")==0 and s:save()==s:replay():save())
end
unavailable(group(3,4))
unavailable(group(2,1))
unavailable(group(-1,1))
local s,work=group(1,5)
local count=assert(s:pending(1))
assert(count.name=="Recipients.count" and count.min==1 and count.max==2)
local short=s:fork()
assert(short:submit(2,"Remove",{3}))
assert(short:answer(1,short:pending(1),2))
unavailable(short,work)
assert(s:answer(1,count,2) and s:answer(1,s:pending(1),3))
assert(#s:events("Recipients.selected")==0 and s:get(3,"paid")==0)
s=s:restore(s:save())
local last=assert(s:pending(1))
assert(#last.choices==1 and last.choices[1]==4 and not s:answer(1,last,3))
for _,change in ipairs({"Disable","Remove"}) do
    local invalid=s:fork()
    assert(invalid:submit(2,change,{3}))
    invalid=invalid:restore(invalid:save())
    assert(invalid:answer(1,invalid:pending(1),4))
    unavailable(invalid,work)
end
assert(s:answer(1,last,4) and s:get(3,"paid")==1 and s:get(4,"paid")==1)
assert(#s:events("Recipients.selected")==1 and s:save()==s:replay():save())
local exact=group(2,2)
assert(exact:pending(1).name=="Recipients")

-- Follow an Action handle from ordinary execution through measured and
-- captured results. The same spelling cannot substitute a different owner.
local a=require("lua.author")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local C=require("lua.standard.content")
local S=require("lua.standard.symbols")
local engine=require("lua.strata")
local sent=S.define("Fact","Sent")
local send=S.define("Action","Send",{public=true})
local units=a.arg("units")
local operation=R.action(send,{
    params="units:int",requires={{"quantity",a.lt(0,units)}},
    apply={a.emit(sent,units)},result="int",value=a.add(units,1),
})
local book=D.compose({
    entities={{id=1}},fields={{"total","int",0}},
    definitions={
        D.context(D.fact(sent,"units:int"),{units={role="quantity"}}),
        D.export(D.procedure("Record","units:int",{a.set(a.actor(),"total",units)})),
        D.command("Start","",{a.invoke("Report")}),
    },
},operation)

local function report(action,event)
    local once=C.capture("shipment",a.invoke(action,4))
    local receipts=once:outcomes(event)
    local counted=C.measure(a.invoke(action,2),event)
    return D.ability("Report","",{
        once:run(),a.let("sum",a.add(once:result(),counted)),
        receipts:each("entry",function(row)
            return {a.invoke("Record",a.add(a.var("sum"),row:role("quantity")))}
        end),
    })
end

local function run(action,event)
    local program=report(action,event)
    local game=C.install(book,program)
    local s=engine.open(arg[1],S.catalog():compile(game))
    assert(s:submit(1,"Start",{}) and s:get(1,"total")==11)
    local rows=s:events("Sent")
    assert(#rows==2)
    for _,eventId in ipairs(rows) do
        local trace=S.explain(s,eventId)
        assert(trace.calls[1].symbol==sent.id and trace.calls[2].symbol==send.id)
    end
    assert(s:save()==s:replay():save())
    assert(program.body[1].inputs[1].inputs[1].name==action)
end

run("Send","Sent")
run(send,"Sent")
run(send,sent)
assert(not pcall(C.install,book,report(S.define("Action","Send"),sent)))
assert(not pcall(C.install,book,report(send,S.define("Fact","Sent"))))

-- Probe reference stability, pending work and the commit boundary using ordinary public declarations.
local a=require("lua.author")
local D=require("lua.standard.definition")
local first,second=a.ref(1),a.ref(2)

local function reference(open,report)
    local s=open({entities={{id=1}},fields={{"credited","int",0}},definitions={
        D.command("Earlier","",{}),
        D.fact("Paid","amount:int"),
        D.command("Pair","",{a.emit("Paid",11),a.emit("Paid",29)}),
        D.command("Credit","payment:event",{
            a.set(first,"credited",a.event_arg("Paid",a.arg("payment"),"amount")),
        }),
        D.command("Undo","",{a.retract("Earlier",a.history("Earlier"))}),
    }})
    assert(s:submit(1,"Earlier",{}))
    local start=s:size()
    assert(s:submit(1,"Pair",{}))
    local position
    for i=start+1,s:size() do
        if s:entry(i).kind=="fact" then position=i break end
    end
    assert(s:submit(1,"Credit",{s:event(assert(position))}))
    local before=s:get(1,"credited")
    assert(before==11)
    local ok=s:submit(1,"Undo",{})
    report("I1","takeback accepted",ok~=nil,"credit before/after",before,s:get(1,"credited"),
        "exact replay",s:save()==s:replay():save())
end

local function pause(open,report)
    local s=open({entities={{id=1,energy=1},{id=2,eligible=true}},
        fields={{"energy","int",0},{"eligible","bool",false}},definitions={
            D.command("Use","",{
                a.set(first,"energy",0),
                a.let("pick",a.choose("target",first,a.list(second))),
                a.guard(a.get(a.var("pick"),"eligible"),"ineligible"),
            }),
            D.interrupt("Disable","",{a.set(second,"eligible",false)}),
        }})
    assert(s:submit(1,"Use",{}))
    assert(s:fork():answer(1,s:pending(1),2))
    assert(s:submit(2,"Disable",{}))
    s=s:restore(s:save())
    local offer=assert(s:pending(1))
    local before=s:save()
    local accepted,why=s:answer(1,offer,offer.choices[1])
    report("I2","offers",#offer.choices,"answer",accepted or why,"energy",s:get(1,"energy"),
        "same paused state",before==s:save())
end

local function queue(open,report)
    local s=open({entities={{id=1},{id=2}},definitions={
        D.procedure("Use","target:ref",{a.discard(a.live(a.arg("target")))}),
        D.command("Queue","",{a.queue(first,"Use",second)}),
        D.command("Depart","",{a.retire(second)}),
        D.command("Resolve","",{a.resolve()}),
        D.query("Depth","","int",a.queued()),
    }})
    assert(s:submit(1,"Queue",{}))
    assert(s:fork():submit(1,"Resolve",{}))
    local retired=s:submit(1,"Depart",{})
    local resolved,why=s:submit(1,"Resolve",{})
    report("I3","retired",retired~=nil,"resolve",resolved or why,"remaining",s:query(1,"Depth",{}))
end

local function visibility(open,report)
    local bind=require("lua.viewer")
    local surface={fields={{key="facedown",entity=2,field="facedown"}},
        candidates=function() return {{command="Challenge"}} end}
    local function routes(value)
        local s=open({entities={{id=1},{id=2,facedown=value}},fields={{"facedown","bool",false}},
            expose={facedown="self"},definitions={
                D.command("Challenge","",{a.guard(a.get(second,"facedown"),"ineligible")}),
            }})
        local snapshot=bind(s,1,surface)({version=1,kind="view"})
        assert(snapshot.view.facedown==nil and s:size()==0)
        return #snapshot.routes
    end
    report("I4","hidden flag absent in both views, routes off/on",routes(false),routes(true))
end

return function(open,report)
    reference(open,report)
    pause(open,report)
    queue(open,report)
    visibility(open,report)
end

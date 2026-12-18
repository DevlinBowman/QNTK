-- A private relay can earn public consequences through inline observers.
-- Compare author discovery, execution and retained evidence at both boundaries.
local a=require("lua.author")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local C=require("lua.standard.content")
local check=require("tests.contracts.check")
local function public(name)
    return D.context(D.fact(name,"n:int"),{n={role="quantity"}})
end
local book=D.compose({
    entities={{id=1}},fields={{"total","int",0}},
    definitions={
        D.fact("Private",""),public("Score"),public("Outside"),
        D.procedure("Relay","",{a.emit("Private")}),
        D.scope(D.procedure("Separate","",{a.emit("Score",64),a.emit("Outside",8)}),"action"),
        D.export(D.procedure("Record","n:int",{a.set(a.actor(),"total",a.arg("n"))})),
        D.command("Run","",{a.invoke("Cast")}),
    },
    rules={
        D.rule("after","Reaction","Private",{a.emit("Score",2),a.invoke("Separate")}),
        D.rule("after","Bonus","Relay",{a.emit("Score",2)}),
        D.rule("after","Follow","Relay",{a.invoke("Separate")}),
        D.rule("after","Later","Send",{a.emit("Score",16),a.emit("Outside",8)}),
    },
},R.action("Send",{requires={},apply={a.invoke("Relay")}}))
local once=C.capture("receipt",a.invoke("Send"))
local cast=D.ability("Cast","",{
    once:run(),
    a.let("count",once:outcomes("Score"):count()),
    a.invoke("Record",a.add(a.mul(10,a.var("count")),C.measure(a.invoke("Send"),"Score"))),
})
for _,row in ipairs(C.describe(book,{occurrences=true})) do
    if row.name=="Send" then check.list("possible within boundary",row.produces,{"Score"}) end
end
check.rejects("no public consequence",C.install,book,D.ability("Rejected","",{
    a.discard(C.measure(a.invoke("Send"),"Outside")),
}))
-- Compaction can retire a private cause while keeping its observer's public
-- evidence. Traversal can cross its identity without recovering its payload.
local compact=require("lua.strata").open(arg[1],{
    history={mode="replay",periods={turn={begins="Start",ends="Stop"}},
        retain={Receipt="match"},limits={Signal="turn"}},
    entities={{id=1}},definitions={
        D.fact("Start",""),D.fact("Stop",""),D.fact("Signal",""),D.fact("Receipt",""),
        D.command("Go","",{a.emit("Start"),a.emit("Signal"),a.emit("Stop")}),
    },rules={D.rule("after","Notice","Signal",{a.emit("Receipt")})},
})
check.command(compact,1,"Go",{})
local recovered=check.recover(compact)
local trace=recovered:explain(recovered:latest("Receipt").event)
check.equal("missing payload",trace.expired,true)
check.equal("causal opening",trace.operation.name,"Go")
check.rejects("event payload expired",recovered.occurrence,recovered,recovered:occurrence(trace.occurrence.parent).parent)

local installed=C.install(book,cast)
for _,mode in ipairs({"inspection","replay"}) do
    installed.history={mode=mode}
    local s=require("lua.strata").open(arg[1],installed)
    check.command(s,1,"Run",{})
    check.equal("captured count and measured quantity",s:get(1,"total"),24)
    local function verify(branch)
        check.equal("including nested and late",#branch:events("Score"),10)
        local calls=branch:events("Send")
        check.equal("two calls",#calls,2)
        for _,finish in ipairs(calls) do
            local rows=branch:outcomes(finish,"Score")
            check.equal("two observations",#rows,2)
            check.list("first per amount",branch:outcomes(finish,"Score","n"),{rows[1]})
            for _,event in ipairs(rows) do
                local trace=branch:explain(event)
                check.equal("same completion",trace.completion.event,finish)
                check.equal("earned",trace.occurrence.inputs.n,2)
            end
        end
    end
    verify(s)
    verify(check.recover(s))
end

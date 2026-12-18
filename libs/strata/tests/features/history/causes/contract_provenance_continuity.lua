-- A retired fact can leave a retained failure, while retracting an input
-- removes its admission entirely. Neither case may fabricate an invocation.
local a=require("lua.author")
local D=require("lua.standard.definition")
local E=require("lua.strata")
local C=require("tests.contracts.check")
local function expiredFailure()
    local s=E.open(arg[1],{entities={{id=1}},
        history={mode="replay",periods={turn={begins="Start",ends="Stop"}},limits={Signal="turn"}},
        definitions={
            D.fact("Start",""),D.fact("Stop",""),D.fact("Signal","n:int"),
            D.export(D.procedure("Send","",{a.emit("Signal",9)})),
            D.ability("Cast","",{a.invoke("Send")}),
            D.command("Run","",{a.emit("Start"),a.invoke("Cast"),a.emit("Stop")}),
        },
        rules={D.rule("after","Check","Signal",{a.require_available(false,"late failure")})},
    })
    C.command(s,1,"Run",{})
    local restored=C.recover(s)
    for i=1,restored:size() do
        if restored:entry(i).kind=="unavailable" then
            local trace=restored:explain(restored:event(i))
            C.equal("failure retained",trace.failure.reason,"late failure")
            C.equal("expired trigger",trace.expired,true)
            C.equal("failed invocation",trace.operation.name,"Send")
            return
        end
    end
    error("missing retained failure")
end
expiredFailure()

local function retract()
    local one=a.ref(1)
    local scope=require("lua.standard").Takeback.scope("Local",{
        commands={"Go"},changes={{subject=one,fields={"n"}}},
    })
    local game=D.compose({entities={{id=1}},fields={{"n","int",0}},definitions={
        D.command("Go","",{a.invoke("Set")}),
        D.proposal("Set","",{},{a.set(one,"n",2)}),
        D.command("Undo","",{scope:undo("Go")}),
    }},scope)
    local s=E.open(arg[1],game)
    C.command(s,1,"Go",{})
    local admission=s:explain(s:latest("Set").event).admission.event
    C.command(s,1,"Undo",{})
    local branch=C.recover(s)
    C.equal("restored state",branch:get(1,"n"),0)
    C.rejects("stale event handle",branch.occurrence,branch,admission)
    local undo=branch:explain(branch:event())
    C.equal("audit",undo.occurrence.kind,"retract")
    C.equal("no invented opening",undo.operation,nil)
    C.equal("original command",branch:occurrence(undo.occurrence.reference).name,"Go")
end
retract()

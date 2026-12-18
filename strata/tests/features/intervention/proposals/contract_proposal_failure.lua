-- A checked proposal can be intercepted, fail later, or be rolled back
-- by its enclosing attempt. Never turn a missing finish into permission.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local E=require("lua.strata")
local one=a.ref(1)
local n=a.arg("n")
local function build(mode)
    local action=D.proposal("Pay","n:int",{a.require_available(a.lt(0,n),"empty")},{
        a.emit("Debit",n),a.set(one,"balance",a.sub(a.get(one,"balance"),n)),
        a.require_available(a.lt(n,6),"late"),
    })
    local stop=a.when(a.eq(n,5),{a.emit("Stopped",n),a.veto(a.id(a.ref(2)),"shield")})
    local intercepted=D.asAction(D.intercept(action,stop),true)
    local tentative=D.proposal("Try","n:int",{},{
        a.when(a.lt(0,n),{a.emit("Debit",99),a.set(one,"balance",0),a.deny("declined")}),
    })
    return E.open(arg[1],{
        history={mode=mode,retain={Stopped="match",Debit="match"}},
        entities={{id=1},{id=2}},fields={{"balance","int",10}},
        definitions={intercepted,tentative,D.fact("Debit","n:int"),D.fact("Stopped","n:int"),
            D.command("Submit","n:int",{a.invoke("Pay",n)}),
            D.ability("Handle","n:int",{a.invoke("Pay",n)}),
            D.command("Settle","n:int",{a.invoke("Handle",n)}),
            D.command("Attempt","n:int",{},"bool",a.attempt("Try",n)),
        },
        rules={D.rule("before","Reduce","Pay",{a.amend("n",a.sub(n,1))})},
    })
end

local function last(s,kind)
    for i=s:size(),1,-1 do
        local row=s:entry(i)
        if row.kind==kind then return s:explain(s:event(i)) end
    end
    error("missing "..kind)
end

local function stopped(s)
    local t=s:explain(s:latest("Stopped").event)
    C.equal("requested",t.operation.inputs.n,6)
    C.equal("admitted",t.admission.inputs.n,5)
    C.equal("veto",t.failure.reason,"shield")
    C.equal("source",t.failure.source,2)
    C.equal("initiator",t.failure.actor,1)
    C.equal("no completion",t.completion,nil)
    C.equal("intervention evidence",t.effects[1].event,t.event)
    C.equal("balance",s:get(1,"balance"),10)
    C.equal("no performance",#s:events("Pay"),0)
end

local function run(mode)
    local s=build(mode)
    local before=s:save()
    local probe=s:probe(1,{{command="Submit",args={6}}})[1]
    C.equal("preview source",probe.source,2)
    C.unchanged("probe",s,before)
    local ok,_,signal=s:submit(1,"Submit",{6})
    assert(not ok and signal.committed and signal.source==probe.source)
    stopped(s)
    stopped(C.recover(s))
    C.command(s,1,"Settle",{1})
    local refused=last(C.recover(s),"unavailable")
    C.equal("failed check",refused.failure.reason,"empty")
    C.equal("no admission",refused.admission,nil)
    C.equal("no changes",#refused.effects,0)
    C.command(s,1,"Settle",{7})
    local partial=last(C.recover(s),"unavailable")
    C.equal("failed later",partial.failure.reason,"late")
    C.equal("permitted amount",partial.admission.inputs.n,6)
    C.equal("partial debit",partial.effects[2].after,4)
    C.equal("no return",partial.completion,nil)
    C.equal("attempt denied",s:submit(1,"Attempt",{3}),0)
    local denied=last(C.recover(s),"denied")
    C.equal("attempt",denied.attempt.inputs.n,3)
    C.equal("denial reason",denied.occurrence.reason,"declined")
    C.equal("no false completion",denied.completion,nil)
    C.equal("no rolled-back admission",denied.admission,nil)
    C.equal("same failure",s:explain(denied.attempt.event).failure.event,denied.event)
    C.equal("rolled back",#s:events("Debit"),1)
    C.equal("balance",s:get(1,"balance"),4)
    C.equal("no-op accepted",s:submit(1,"Attempt",{0}),1)
    local success=last(C.recover(s),"attempt")
    C.equal("attempt identity",success.occurrence.event,success.event)
    C.equal("real completion",success.completion.name,"Try")
    C.equal("no changes",#success.effects,0)
    C.equal("real permission",success.admission.inputs.n,0)
end
-- An admission point must belong to the procedure itself. A branch,
-- caller, rule, duplicate or partially evaluated expression cannot claim it.
local function malformed()
    local marker={op="admitted"}
    local name="expected one proposal boundary at procedure level"
    local function reject(def,rule)
        C.rejects(name,E.open,arg[1],{entities={{id=1}},definitions={def},rules={rule}})
    end
    reject(D.command("Caller","",{marker}))
    reject(D.procedure("Duplicate","",{marker,marker}))
    reject(D.procedure("Conditional","",{a.when(true,{marker})}))
    reject(D.procedure("Operand","",{{op="int",value=1},marker,a.discard(1)}))
    reject(D.procedure("After","",{}),D.rule("after","Forged","After",{marker}))
end

-- A choice inside a check can pause before admission. An unrelated
-- interrupt can complete during that pause without committing this proposal.
local function pending()
    local ask=a.may("offer",a.prompt("value",one,1,2),{})
    local defs={
        D.proposal("Propose","",{ask},{a.emit("Report",1)}),
        D.command("Go","",{a.invoke("Propose")}),
        D.interrupt("Side","",{a.emit("Report",2)}),
        D.fact("Report","n:int"),
    }
    local s=E.open(arg[1],{entities={{id=1}},definitions=defs})
    C.command(s,1,"Go",{})
    local question=s:pending(1)
    C.command(s,1,"Side",{})
    s=C.recover(s)
    local before=s:save()
    assert(not s:answer(1,question,2))
    C.unchanged("stale answer",s,before)
    local current=s:pending(1)
    C.equal("stable question",current.event,question.event)
    local waiting=s:explain(question.event)
    assert(not waiting.admission and not waiting.completion and #waiting.effects==0)
    for _,decline in ipairs({false,true}) do
        local branch=s:fork()
        if decline then assert(branch:decline(1,current)) else assert(branch:answer(1,current,2)) end
        local done=C.recover(branch)
        local answer=last(done,decline and "decline" or "answer")
        C.equal("same question",answer.occurrence.parent,question.event)
        C.equal("chosen",answer.occurrence.forced,false)
        if not decline then C.equal("answer",answer.occurrence.value,2) end
        C.equal("admission after choice",answer.admission.revision,answer.occurrence.revision)
        C.equal("own effects",#answer.effects,1)
        C.equal("own fact",answer.effects[1].inputs.n,1)
    end
end
local function after_rule()
    local s=E.open(arg[1],{entities={{id=1}},definitions={
        D.export(D.procedure("Done","",{},"int",42)),
        D.ability("React","",{a.discard(a.invoke("Done"))}),
        D.command("Run","",{a.invoke("React")}),
    },rules={D.rule("after","Check","Done",{a.require_available(false,"late failure")})}})
    C.command(s,1,"Run",{})
    local restored=C.recover(s)
    local issue=last(restored,"unavailable")
    C.equal("body finished",issue.completion.result,42)
    C.equal("after rule failed",issue.failure.reason,"late failure")
    local ability=restored:explain(issue.failure.reference)
    C.equal("unwound",ability.operation.name,"React")
    C.equal("no ability return",ability.completion,nil)
    C.equal("same failure",ability.failure.event,issue.event)
    local caller=restored:explain(restored:latest("Run").event)
    C.equal("caller continued",caller.completion.name,"Run")
    C.equal("failure confined",caller.failure,nil)
end
after_rule()
malformed()
pending()
run("inspection")
run("replay")

-- One request is amended, admitted, paused, applied and observed. The same
-- handles must describe those stages after a competing input and recovery.
local a=require("lua.author")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local S=require("lua.standard.symbols")
local C=require("tests.contracts.check")
local credit=S.define("Action","Credit")
local earned=S.define("Fact","Earned")
local amount=a.arg("amount")
local one,two=a.ref(1),a.ref(2)
local action=R.action(credit,{
    params="amount:int cards:list",requires={{"positive",a.lt(0,amount)}},
    apply={
        a.discard(a.prompt("continue",one,1,2)),a.invoke("Other"),
        a.set(one,"hand",a.arg("cards")),a.set(one,"Earned",a.sub(amount,1)),
        a.emit(earned,a.sub(amount,2)),a.emit(earned,1),
    },result="int",value=a.add(amount,10),
})
local function open(mode)
    local game=D.compose({
        history={mode=mode,retain={Earned="match"}},entities={{id=1},{id=2}},
        fields={{"Earned","int",0},{"hand","list",0}},
        definitions={
            D.fact(earned,"amount:int"),
            D.scope(D.procedure("Other","",{a.emit(earned,32)}),"action"),
            D.interrupt("Interrupt","",{a.emit(earned,64)}),
            D.command("Pay","amount:int",{a.discard(a.invoke(credit,amount,a.list(one)))}),
            D.query("Facts","receipt:event","event_list",a.outcomes(earned,a.arg("receipt"))),
        },
        rules={
            D.rule("before","Cap",credit,{a.amend("amount",a.min(amount,5)),a.amend("cards",a.list(two))}),
            D.rule("after","Later",credit,{a.emit(earned,128)}),
        },
    },action)
    return require("lua.strata").open(arg[1],S.catalog():compile(game))
end

local function check_scope(s,admission)
    local done=s:latest(credit)
    local all=s:events(earned)
    C.equal("all actors and stages",#all,5)
    local facts=s:outcomes(done.event,earned)
    C.list("just this action",facts,{all[3],all[4]})
    C.list("rule and host",s:query(1,"Facts",{done.event}),facts)
    C.list("distinct",s:outcomes(done.event,earned,"amount"),facts)
    C.rejects("expected a completed action",s.outcomes,s,done.parent,earned)
    C.rejects("expected an action scope",s.outcomes,s,s:latest("Pay").event,earned)
    local trace=S.explain(s,facts[1],earned)
    C.equal("original",trace.operation.inputs.amount,6)
    C.equal("permitted",trace.admission.inputs.amount,5)
    C.equal("same admission",trace.admission.event,admission)
    C.equal("performed",trace.completion.inputs.amount,5)
    C.equal("return",trace.completion.result,15)
    C.equal("amended argument",trace.amendments[1].parameter,"amount")
    C.list("before",trace.amendments[2].before,{1})
    C.list("after",trace.amendments[2].after,{2})
    C.equal("effects in local order",#trace.effects,4)
    local hand,write=trace.effects[1],trace.effects[2]
    C.list("committed cards",hand.after,{2})
    C.equal("subject",write.subject,1)
    C.equal("delta",write.after-write.before,4)
    C.equal("actual state",s:at(write.event,1,"Earned"),4)
    C.equal("recorded amount",trace.effects[3].inputs.amount,3)
    C.equal("same fact",trace.effects[3].event,facts[1])
    hand.after[1],trace.admission.inputs.cards[1]=1,1
    C.list("independent",s:explain(done.event).admission.inputs.cards,{2})
    C.rejects("unexpected input source",s.occurrence,s,write.event,earned)
    C.rejects("expected operation inputs",s.inputsAt,s,write.event)
    C.rejects("invalid event argument",s.events,s,earned,nil,nil,false,3)
    C.rejects("invalid event argument",s.events,s,earned,nil,nil,"amount\0x",3)
    C.rejects("expected a distinct argument",s.outcomes,s,done.event,earned,"")
    C.rejects("expected a distinct argument",s.outcomes,s,done.event,earned,false)
    C.rejects("expected a distinct argument",s.outcomes,s,done.event,earned,"amount\0x")
    local wrong=S.define("Fact","Earned")
    C.rejects("foreign declaration",s.events,s,wrong)
    C.rejects("foreign declaration",s.latest,s,wrong)
    C.rejects("foreign declaration",s.inputsAt,s,facts[1],wrong)
    C.rejects("foreign declaration",s.explain,s,facts[1],wrong)
    C.rejects("foreign declaration",s.outcomes,s,done.event,wrong)
    C.rejects("foreign declaration",s.recent,s,{earned,S.define("Action","Credit")},2)
end

local function run(mode)
    local s=open(mode)
    local before=s:save()
    assert(not s:submit(1,"Pay",{0}))
    C.unchanged("blocked proposal",s,before)
    assert(s:submit(1,"Pay",{6}))
    local ask=s:pending(1)
    local trace=s:explain(ask.event)
    assert(trace.admission and not trace.completion and not trace.failure)
    C.equal("no speculative changes",#trace.effects,0)
    assert(s:submit(2,"Interrupt",{}))
    local resumed=C.recover(s)
    C.equal("interrupt isolated",#resumed:explain(ask.event).effects,0)
    assert(resumed:answer(1,resumed:pending(1),2))
    for _,copy in ipairs({resumed,resumed:fork(),C.recover(resumed),resumed:replay()}) do
        local saved=copy:save()
        check_scope(copy,trace.admission.event)
        C.unchanged("inspection",copy,saved)
    end
end
run("inspection")
run("replay")

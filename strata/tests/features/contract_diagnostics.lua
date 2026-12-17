-- Drive the native evidence ring through the Lua boundary. A probe, a
-- different session or a rejected continuation must never rewrite prior evidence.
local S=require("lua.strata")
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local function reports(n,tail)
    local body={}
    for i=1,n do body[i]=a.report_choice(a.ref(2),10,i,"skip") end
    body[n+1]=tail
    return body
end
local game={entities={{id=1},{id=2}},definitions={
    D.command("Overflow","",reports(1,a.discard(a.add(2147483647,1)))),
    D.query("Both","n:int","bool",a.both(a.test(false,"first","n"),a.test(false,"second","n"))),
    D.command("Full","",reports(8)),
    D.command("Wrap","",reports(9)),
    D.command("Refuse","",reports(9,a.guard(false,"late refusal"))),
    D.command("Resume","",{
        a.let("agreement",a.prompt("agree",a.ref(2),0,1)),
        unpack(reports(9,a.guard(a.eq(a.var("agreement"),1),"declined"))),
    }),
}}
local function check(session,n,name,outcome,actor,revision,request)
    local attempt=session:diagnostic().attempt
    for offset=0,7 do
        local d=assert(session:diagnostic(offset))
        C.equal("ordered evidence",d.eligible,n-offset)
        C.equal("bounded outcome",d.outcome,outcome)
        C.equal("single attempt",d.attempt,attempt)
        C.equal("responsible actor",d.actor,actor)
        C.equal("selection chooser",d.chooser,2)
        C.equal("selection operation",d.operation,name)
        C.equal("evidence revision",d.revision,revision)
        C.equal("evidence request",d.request,request or 0)
    end
    C.equal("discard oldest",session:diagnostic(8),nil)
end

local s=S.open(arg[1],game)
C.fault(s,1,"Overflow",{},"integer overflow")
C.equal("prior policy",s:diagnostic(1).policy,"skip")
local feedback=s:probe(1,{{query="Both",args={4}}})[1]
C.equal("first rejection",feedback.reason,"first")
C.equal("rejected input",feedback.requested,4)
assert(s:submit(1,"Full",{}))
check(s,8,"Full","committed",1,0)
assert(s:submit(1,"Wrap",{}))
local before=s:save()
local other=C.recover(s)
C.equal("transient reports",other:diagnostic(),nil)
local results=s:probe(1,{{command="Full"},{command="Refuse"}})
C.equal("probe evidence",results[1].diagnostic.outcome,"probe")
C.equal("probe newest",results[1].diagnostic.eligible,8)
C.equal("probe refusal",results[2].diagnostic.code,"rule.refused")
C.unchanged("probe isolation",s,before)
check(s,9,"Wrap","committed",1,1)
assert(not other:submit(1,"Refuse",{}))
C.unchanged("failure isolation",other,before)
C.equal("failure evidence",other:diagnostic().code,"rule.refused")
C.equal("rolled back recovery",other:diagnostic(1).outcome,"rolled_back")
C.equal("refusal displaces one",other:diagnostic(7).eligible,3)
check(s,9,"Wrap","committed",1,1)
assert(s:submit(1,"Resume",{}))
C.equal("input resets evidence",s:diagnostic(),nil)
s=C.recover(s)
local q=s:pending(2)
local saved,revision=s:save(),s:revision()
assert(not s:answer(2,q,0))
C.unchanged("failed continuation",s,saved)
C.equal("continuation refusal",s:diagnostic().request,q.id)
C.equal("refused answer",s:diagnostic(1).outcome,"rolled_back")
assert(s:answer(2,q,1))
check(s,9,"Resume","committed",2,revision,q.id)
C.recover(s)

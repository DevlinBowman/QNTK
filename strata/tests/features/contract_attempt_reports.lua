-- A caught denial must not attribute a provisional choice to a later
-- entity reusing its ID, even if the attempt overwrote the whole report ring.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local engine=require("lua.strata")
local one=a.ref(1)
local function reports(chooser,policy,n)
    local steps={}
    for i=1,n do steps[i]=a.report_choice(chooser,10,i,policy) end
    return steps
end

local function decide(name,operation,n)
    local body=reports(one,"outer",n)
    body[#body+1]=a.queue(one,"Job",42)
    if operation then body[#body+1]=a.discard(a.attempt(operation)) end
    body[#body+1]=a.set(one,"draw",a.sample(1,1000000))
    return D.command(name,"",body,"ref",a.create())
end

local book={entities={{id=1}},fields={{"draw","int",0}},definitions={
    D.procedure("Job","value:int",{}),
    D.procedure("Reports","who:ref",reports(a.arg("who"),"inner",9)),
    D.procedure("Declined","",{
        a.let("temp",a.create()),a.discard(a.sample(1,1000000)),
        a.cancel(),a.queue(a.var("temp"),"Job",99),
        a.discard(a.attempt("Reports",a.var("temp"))),a.deny("declined"),
    }),
    D.procedure("Accepted","",{
        a.report_choice(one,2,1,"kept"),a.discard(a.attempt("Declined")),
    }),
    D.procedure("Refused","",{a.report_choice(one,2,1,"failed"),a.guard(false,"reject")}),
    decide("Quiet","Declined",0),decide("Wrapped","Declined",9),
    decide("Nested","Accepted",1),decide("Control",nil,9),decide("Reject","Refused",1),
    D.query("Count","","int",a.queued()),D.query("Value","","int",a.pending("Job","value")),
}}

local function run(command,policy)
    local s=engine.open(arg[1],book)
    local preview=s:probe(1,{{command=command}})[1]
    C.equal("preview",preview.ok,true)
    C.equal("preview policy",preview.diagnostic and preview.diagnostic.policy,policy)
    C.equal("next identity",s:submit(1,command,{}),2)
    local report=s:diagnostic()
    C.equal("committed policy",report and report.policy,policy)
    if report then
        C.equal("caller choice",report.chooser,1)
        C.equal("outcome",report.outcome,"committed")
    end
    C.equal("queue size",s:query(1,"Count",{}),1)
    C.equal("original work",s:query(1,"Value",{}),42)
    C.recover(s)
    return s
end

local quiet=run("Quiet",nil)
local control=run("Control","outer")
local wrapped=run("Wrapped","outer")
for i=0,7 do
    C.equal("caller report order",wrapped:diagnostic(i).eligible,9-i)
    C.equal("caller report origin",wrapped:diagnostic(i).operation,"Wrapped")
end
local nested=run("Nested","kept")
C.equal("successful attempt",nested:diagnostic().operation,"Accepted")
C.equal("caller preserved",nested:diagnostic(1).policy,"outer")
for _,s in ipairs({quiet,wrapped,nested}) do
    C.equal("next random draw",s:get(1,"draw"),control:get(1,"draw"))
end
local rejected=engine.open(arg[1],book)
C.command(rejected,1,"Reject",{},"reject")
C.equal("uncaught failure",rejected:diagnostic().code,"rule.refused")
C.equal("rolled back choice",rejected:diagnostic(1).outcome,"rolled_back")
C.equal("failed policy",rejected:diagnostic(1).policy,"failed")

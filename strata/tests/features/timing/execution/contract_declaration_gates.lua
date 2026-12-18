-- Missing source, incomplete slots and extra resolution conditions overlap.
-- Inspection and resolution must agree on the first failing condition.
local a=require("lua.author")
local S=require("lua.standard")
local T,Dcl=S.Timing,S.Declaration
local C=require("tests.contracts.check")
local D=require("lua.standard.definition")
local one=a.ref(1)
local profile=T.define{activation=T.Requested,execution=T.Queued,interruption=T.Open,allowance={true}}
local plan=S.Targets.define{targets={S.Targets.bind("recipient",S.Symbols.define("Selector","Eligible",{
    query="Pool",result=S.Symbols.define("Concept","Member"),
}))}}
local function gates()
    return {source=a.get(one,"active"),requires={a.get(one,"permitted")}}
end
local resolve,preview=T.resolver("Send","targets:list",{
    plan=plan,admission=gates,apply={a.emit("Sent")},cleanup={a.emit("Closed")},
})
local function invalid(reason,fn,...)
    local ok,why=pcall(fn,...)
    assert(not ok and why:find(reason,1,true),why)
end
for _,key in ipairs({"targets","complete"}) do
    invalid("target plan owns",T.resolver,"Error","targets:list",{
        plan=plan,admission=function() return {[key]=false} end,apply={}})
end
for _,key in ipairs({"work","activation","earning","committed","cancelled","withdrawn","represented"}) do
    local reason=({work=true,activation=true,earning=true})[key] and "fresh requested work" or "use declaration callbacks"
    invalid(reason,Dcl.commit,{source=one,profile=profile,work={[key]=true}})
end
invalid("unknown commitment term",Dcl.commit,{profile=profile,typo=true})
local cost=S.Payment.Resource{operation="Spend",subject=one,amount=1,balance=a.get(one,"funds")}
local bill=S.Payment.All{payer=one,source=one,terms={cost}}
local function work() return {controller=one,proc="Send",plan=plan} end
local request=Dcl.define("Request",{timing="Open",profiles={Open=profile},timingArgs={},
    source=one,work=work(),cancelled=function() return {a.emit("Aborted")} end})
local pay=Dcl.commit{profile=profile,source=one,work=work(),payment=bill,paymentWhen=a.arg("pay")}
local game=S.compose({
    fields={{"active","bool",true},{"permitted","bool",true},{"funds","int",1},{"member","bool",false}},
    entities={{id=1},{id=2,member=true}},definitions={
        resolve,preview,D.fact("Sent",""),D.fact("Closed",""),D.fact("Aborted",""),
        D.procedure("Spend","who:ref n:int",{a.set(one,"funds",a.sub(a.get(one,"funds"),a.arg("n")))}),
        D.command("Conditional","pay:bool",pay),
        D.query("Pool","","list",a.lookup("member",true)),
        D.command("Disable","",{a.set(a.ref(2),"member",false)}),
        D.command("Configure","active:bool permitted:bool",{
            a.set(one,"active",a.arg("active")),a.set(one,"permitted",a.arg("permitted")),
        }),
        D.command("Run","",{a.resolve()}),
    },
},T.library{Open=profile},Dcl.library(),S.Payment.library({"Spend"}),request)
local s=require("lua.strata").open(arg[1],game)
local function pending(game)
    local id=C.only(game,"Declaration.pushed").work
    local info=T.inspectAdmission(game,1,preview.name,id)
    return id,info
end
local empty=s:fork()
C.command(empty,1,"Disable",{})
C.command(empty,1,"Request.play",{})
C.only(empty,"Aborted")
local cancelled=pending(empty)
C.equal("empty pool",Dcl.inspect(empty,1,"work",cancelled).status,"cancelled")
local function check(x,y)
    local branch=s:fork()
    assert(branch:submit(1,"Conditional",{x}))
    local id,info=pending(branch)
    C.equal("waiting",info.state,"awaiting_input")
    C.equal("no inspector",T.inspectAdmission(branch,1,nil,id).state,"unknown")
    C.equal("conditional debit",branch:get(1,"funds"),1-x)
    C.equal("payment link",Dcl.inspect(branch,1,"work",id).payment~=nil,x==1)
    assert(branch:answer(1,branch:pending(1),2))
    C.command(branch,1,"Configure",{x,y})
    branch=C.recover(branch)
    local _,current=pending(branch)
    local ok=x==1 and y==1
    C.equal("resolution status",current.state,ok and "pending" or "blocked")
    local cause
    if x==0 then cause="source_missing" elseif y==0 then cause="targets_invalid" end
    C.equal("resolution gate",current.cause,cause)
    C.command(branch,1,"Run",{})
    C.equal("disposition",branch:work_state(id).status,ok and "resolved" or "invalidated")
    C.equal("effect count",#branch:events("Sent"),ok and 1 or 0)
    C.only(C.recover(branch),"Closed")
end
for x=0,1 do for y=0,1 do check(x,y) end end

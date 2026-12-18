-- Only unscoped grants and those attached to this exact occurrence
-- participate. A copied job gets its own scope and consumption history.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard")
local C=require("tests.contracts.check")
local one=a.ref(1)
local function spec()
    return {kind=8,target=one,amount=5,remaining="capacity",workField="scope"}
end
local function reject(field,value,why)
    local row=spec()
    row[field]=value
    local ok,reason=pcall(S.Prevention.define,"Invalid",row)
    assert(not ok and reason:find(why,1,true),reason)
end
for _,field in ipairs({"kind","target","amount","remaining"}) do reject(field,nil,"incomplete prevention") end
reject("chargeOnZero",1,"invalid charge policy")
local grant,work=a.var("grant"),a.arg("work")
local game=S.compose({
    entities={{id=1},{id=2}},fields={{"capacity","int",0},{"scope","event",0}},
    definitions={
        D.command("Grant","work:event n:int",{
            a.let("grant",a.invoke("Bind",8,a.actor(),one,0,0,0)),
            a.set(grant,"capacity",a.arg("n")),a.set(grant,"scope",work),
        },"ref",grant),
        D.command("Post","",{},"event",a.enqueue(one,"Hit")),
        D.command("Copy","work:event",{},"event",a.copy_at(work)),
        D.command("Run","work:event",{a.resolve_at(work)}),
        D.procedure("Hit","",{a.emit("Result",a.invoke("Reduce"))}),
        D.fact("Result","value:int"),
    },
},S.Bindings.library(1),S.Prevention.define("Reduce",spec()))
local s=require("lua.strata").open(arg[1],game)
local original=assert(s:submit(1,"Post",{}))
local copy=assert(s:submit(1,"Copy",{original}))
local meta=s:record("Prevention","Reduce")
C.equal("unprotected",s:query(1,meta.previewAt,{original}),5)
local exact=assert(s:submit(2,"Grant",{original,4}))
local shared=assert(s:submit(1,"Grant",{0,2}))
local function projections(game,first,second)
    local before=game:save()
    C.equal("unscoped reduction",game:query(1,meta.preview,{}),second)
    C.equal("specific reduction",game:query(1,meta.previewAt,{original}),first)
    C.equal("copy reduction",game:query(1,meta.previewAt,{copy}),second)
    C.unchanged("unspent preview",game,before)
end
projections(s,0,3)
local function run(game,id,expected,bindings)
    local since=game:event()
    C.command(game,1,"Run",{id})
    local result=C.only(game,"Result",since)
    C.equal("unprevented",result.value,expected)
    local events=game:events(meta.receipt,since)
    C.equal("receipt count",#events,#bindings)
    local left=5
    for i,event in ipairs(events) do
        local receipt=game:inputsAt(event,meta.receipt)
        C.equal("physical grant",receipt.binding,bindings[i])
        C.equal("originating work",game:work_of(receipt.request),id)
        C.equal("before use",receipt.before,left)
        left=left-receipt.used
        C.equal("after use",receipt.after,left)
    end
    C.equal("conserved",left,expected)
    local ok,why=pcall(game.query,game,1,meta.previewAt,{id})
    assert(not ok and why:find("inactive prevention scope",1,true),why)
    return C.recover(game)
end
local branch=run(s:fork(),original,0,{exact,shared})
C.equal("remaining shared",branch:get(shared,"capacity"),1)
run(branch,copy,4,{shared})
s=run(s,copy,3,{shared})
C.equal("private capacity retained",s:get(exact,"capacity"),4)
run(s,original,1,{exact})

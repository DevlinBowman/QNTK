-- Exercise the host protocol with malformed retries, overlapping scalar
-- previews and private offers. Only accepted messages may advance play.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local bind=require("lua.viewer")
local one,two=a.ref(1),a.ref(2)
local base=require("lua.strata").open(arg[1],{entities={{id=1},{id=2}},
    fields={{"amount","int",-1}},expose={amount="*"},definitions={
        D.command("Ask","",{a.may("n",a.prompt("amount",one,0,33),{a.set(one,"amount",a.var("n"))})}),
        D.command("Seat","",{a.emit("Chosen",a.offer("seat",one,a.list(two,one)))}),
        D.fact("Chosen","seat:id"),
        D.procedure("Job","",{}),
        D.command("Queue","",{},"event",a.enqueue(one,"Job")),
        D.query("Pending","","event_list",a.work_items()),
        D.query("Recent","","event",a.last("Queue")),
        D.command("JobChoice","",{
            a.emit("Accepted",a.offer_event("job",one,a.work_items(),a.last("Queue"))),
        }),
        D.fact("Accepted","work:event"),
    }})
local read={version=1,kind="view"}
local function reject(endpoint,message,reason)
    local result,why=endpoint(message)
    C.equal("rejected message",result,nil)
    C.equal("public refusal",why,reason)
end

local function malformed(endpoint,revision,id)
    reject(endpoint,false,"unsupported version")
    reject(endpoint,{version=2},"unsupported version")
    reject(endpoint,{version=1,kind="other"},"unsupported request")
    local function bad(input,why)
        input.version,input.revision=1,revision
        input.kind=input.kind or "preview"
        reject(endpoint,input,why)
    end
    bad({},"choose one input")
    bad({route="r",answer=id},"choose one input")
    bad({decline=false,answer=id},"invalid decline")
    bad({decline=true},"invalid decline")
    bad({decline=true,answer=id,value=0},"invalid decline")
    bad({decline=true,answer=id,route="r"},"invalid decline")
    bad({route=1},"invalid route")
    bad({route="r",value=0},"invalid route")
    bad({answer=0},"invalid answer")
    bad({answer=id,value={}},"invalid value")
    bad({answer=id,kind="submit"},"missing receipt id")
    bad({answer=id,kind="submit",id=""},"missing receipt id")
    for _,value in ipairs({-1,34,0.5,"1",math.huge,0/0}) do bad({answer=id,value=value},"unavailable") end
end

local function numeric(decline)
    local s=base:fork()
    local count=0
    local endpoint=bind(s,1,{disclosure="legal",fields={},candidates=function() return {} end,
        preview={{key="amount",entity=1,field="amount"},{key="visit",project=function()
            count=count+1
            return count
        end}}})
    assert(s:submit(1,"Ask",{}))
    local id=endpoint(read).request.id
    local before=s:save()
    malformed(endpoint,1,id)
    local input={version=1,kind="preview",answer=id,revision=1}
    for n=0,32 do
        input.value=n
        C.equal("independent forecast",endpoint(input).view.amount,n)
    end
    C.equal("retained preview",endpoint(input).view.visit,33)
    input.value=0
    C.equal("evicted preview",endpoint(input).view.visit,34)
    input.value,input.decline=nil,true
    C.equal("declined preview",endpoint(input).view.amount,-1)
    C.unchanged("all previews",s,before)
    input.kind,input.id="submit","decision"
    if not decline then input.decline,input.value=nil,0 end
    local receipt=assert(endpoint(input))
    receipt.revision=-1
    C.equal("retry receipt",endpoint(input).revision,2)
    C.equal("zero versus decline",s:get(1,"amount"),decline and -1 or 0)
    input.revision=2
    reject(endpoint,input,"conflicting retry")
    input.revision,input.id=1,"other"
    reject(endpoint,input,"stale view")
    C.recover(s)
end

local function choices(jobs)
    local s=base:fork()
    local newest
    if jobs then
        assert(s:submit(1,"Queue",{}))
        newest=assert(s:submit(1,"Queue",{}))
    end
    assert(s:submit(1,jobs and "JobChoice" or "Seat",{}))
    local surface={disclosure="legal",fields=jobs and {{key="all",scalar="Pending"},{key="last",scalar="Recent"}} or {},
        candidates=function() return {} end,requestWork=true,requestContext=function() return nil end,
        describe=function(id) return {owner=id} end,requestReferences={{key="owner"}}}
    local endpoint=bind(s,1,surface)
    local snapshot=endpoint(read)
    local q=snapshot.request
    C.equal("private chooser",bind(s,2,surface)(read).request,nil)
    local token=q.choices[1]
    if jobs then
        C.equal("work projection",snapshot.view.last,q.work)
        C.list("work offers",snapshot.view.all,q.choices)
        C.equal("offered work",token,q.work)
    else
        C.equal("published detail",q.details[token].owner,token)
    end
    local msg={version=1,kind="submit",id="answer",revision=s:revision(),answer=q.id,decline=true}
    reject(endpoint,msg,"unavailable")
    msg.decline,msg.value=nil,newest or 2
    reject(endpoint,msg,"unavailable")
    msg.value=token
    assert(endpoint(msg))
    msg.answer="another"
    reject(endpoint,msg,"conflicting retry")
    s=C.recover(s)
    if jobs then C.equal("work answer",C.only(s,"Accepted").work,newest)
    else C.equal("seat answer",C.only(s,"Chosen").seat,2) end
end

local function offeredAnswer()
    local s=base:fork()
    assert(s:submit(1,"Seat",{}))
    local endpoint=bind(s,1,{fields={},disclosure="offered",candidates=function() return {} end,
        describe=function() return nil end,requestReferences={{key="owner"}}})
    local q=endpoint(read).request
    C.equal("private offer",q.preview,false)
    C.equal("no detail",next(q.details),nil)
    local message={version=1,revision=1,kind="preview",answer=q.id,value=q.choices[1]}
    reject(endpoint,message,"preview unavailable")
    message.kind,message.id="submit","seat"
    assert(endpoint(message))
    C.equal("authorized answer",C.only(s,"Chosen").seat,2)
end

-- Inject an adapter exception before native entry. A failed attempt must
-- neither publish internal error text nor consume the retry identifier.
local function failedAnswer()
    local s=base:fork()
    assert(s:submit(1,"Ask",{}))
    local before=s:save()
    local function broken() error("private adapter failure") end
    local proxy=setmetatable({answer=broken,fork=function() return {answer=broken} end},{__index=s})
    local endpoint=bind(proxy,1,{fields={},disclosure="legal",candidates=function() return {} end})
    local message={version=1,revision=1,kind="preview",answer=endpoint(read).request.id,value=7}
    reject(endpoint,message,"unavailable")
    message.kind,message.id="submit","retry"
    reject(endpoint,message,"unavailable")
    C.unchanged("adapter failure",s,before)
    proxy.answer=nil
    assert(endpoint(message))
    C.equal("retry once",s:get(1,"amount"),7)
end

offeredAnswer()
failedAnswer()
numeric(false)
numeric(true)
choices(false)
choices(true)

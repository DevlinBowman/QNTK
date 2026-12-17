-- A full pass authorizes a bounded drain without a child window.
-- Observe the advertised holder during every suspension and after the last job.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local one,two,root=a.ref(1),a.ref(2),a.ref(3)
local function open(order,limit)
    local policy={order=order,mode="all",limit=limit,controllerAt="removal",publishOnRemoval=true}
    local cycle=S.Priority.define("Table",{scope=root,first=1,participants=a.list(one,two),
        resolution=policy,afterDrain=function() return two end,drained={a.emit("Closed")}})
    local spec=S.compose({entities={{id=1},{id=2},{id=3}},definitions={
        D.command("Offer","n:int",{a.guard(a.invoke("Table.canDeclare"),"closed"),
            a.queue(a.actor(),"Job",a.arg("n")),a.invoke("Table.respond")}),
        D.procedure("Job","n:int",{
            a.emit("Started",a.arg("n"),a.get(root,"Table.holder")),
            a.discard(a.prompt("ack",a.controller(),0,1)),
        }),
        D.fact("Started","n:int holder:ref"),D.fact("Closed",""),
    }},cycle)
    local s=require("lua.strata").open(arg[1],spec)
    for n=1,4 do C.command(s,2-n%2,"Offer",{n}) end
    C.command(s,1,"Table.pass",{})
    assert(s:submit(2,"Table.pass",{}))
    return C.recover(s)
end
local function check(order,limit)
    local s=open(order,limit)
    local seq=order=="oldest" and {1,2,3,4} or {4,3,2,1}
    for i,n in ipairs(seq) do
        local events=s:events("Started")
        local current=s:inputsAt(events[i],"Started")
        C.equal("drain order",current.n,n)
        local nextSeat=seq[i+1] and 1+seq[i+1]%2 or 2
        C.equal("early authority",current.holder,nextSeat)
        C.equal("visible holder",s:get(3,"Table.holder"),nextSeat)
        local actor=2-n%2
        local q=s:pending(actor)
        C.equal("private suspension",s:pending(3-actor),nil)
        local before=s:save()
        local ok,why=s:answer(actor,q,1)
        if i==limit and limit<4 then
            C.equal("bounded drain",ok,nil)
            C.equal("limit diagnosis",why,"stabilization budget exhausted")
            C.unchanged("failed drain answer",s,before)
            C.recover(s)
            return
        end
        assert(ok,why)
        s=C.recover(s)
    end
    C.only(s,"Closed")
    C.equal("final holder",s:get(3,"Table.holder"),2)
end
for _,order in ipairs({"oldest","newest"}) do
    check(order,4)
    check(order,2)
end

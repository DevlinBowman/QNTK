-- Preserve typed collections carried by amended arguments, completed
-- calls, retargeted jobs and suspended choices under both retention policies.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local one,two=a.ref(1),a.ref(2)
local work=a.arg("work")
local function book(mode)
    return {history={mode=mode,collections="published",retain={Before="match",Numbers="match"}},entities={{id=1},{id=2}},
        fields={{"saved","list",0},{"points","int",0}},definitions={
            D.procedure("Build","items:list",{},"list",a.append(a.arg("items"),two)),
            D.command("Queue","",{
                a.discard(a.sample(1,9)),a.discard(a.list(two,two)),
                a.let("output",a.invoke("Build",a.list(one))),
            },"event",a.enqueue(one,"Job",a.var("output"))),
            D.procedure("Job","items:list",{a.set(one,"saved",a.arg("items"))}),
            D.command("Rollback","",{a.set(two,"points",17),a.guard(false,"late failure")}),
            D.command("Scalars","",{
                a.discard(a.list(one,one)),a.emit("Before"),a.set(two,"points",3),a.set(one,"points",-7),
                a.emit("Numbers",-1,2147483647),
            }),
            D.fact("Before",""),D.fact("Numbers","low:int high:int"),
            D.command("Edit","work:event",{
                a.retarget_at(work,"Job","items",a.list(two,one)),
                a.handoff_at(work,two),
            }),
            D.command("Run","",{a.resolve()}),
            D.command("Pick","",{a.may("chosen",a.offer("item",one,a.list(one,two)),{})}),
            D.interrupt("Switch","",{a.transfer(two)}),
        },rules={D.rule("before","Change","Build",{a.amend("items",a.list(two))})},
    }
end
local ok,issues=require("lua.strata").check(arg[1],book("inspection"))
C.equal("inspection retains all",ok,false)
assert(issues[1].message:find("inspection preserves",1,true))
for _,mode in ipairs({"replay","gameplay"}) do
    local s=require("lua.strata").open(arg[1],book(mode))
    local function recover(session)
        if mode=="replay" then return C.recover(session) end
        local saved=session:save()
        local restored=session:restore(saved)
        C.unchanged("gameplay restore",restored,saved)
        return restored
    end
    C.command(s,1,"Rollback",{},"late failure")
    C.equal("rollback unindexed",s:get(2,"points"),0)
    C.command(s,1,"Scalars",{})
    local before=s:position(s:events("Before")[1])
    C.equal("unindexed earlier value",s:get(1,"points",before),0)
    C.equal("other subject",s:get(2,"points",before),0)
    local job=assert(s:submit(1,"Queue",{}))
    local result=s:work(job).args[1]
    C.list("amended result",s:items(result),{2,2})
    C.command(s,1,"Edit",{job})
    s=recover(s)
    C.list("prior result",s:items(result),{2,2})
    C.list("replacement",s:items(s:work(job).args[1]),{2,1})
    C.command(s,2,"Run",{})
    C.list("resolution",s:items(s:get(1,"saved")),{2,1})
    assert(s:submit(1,"Pick",{}))
    assert(s:submit(2,"Switch",{}))
    s=recover(s)
    for _,decline in ipairs({true,false}) do
        local branch=s:fork()
        local q=branch:pending(2)
        C.list("moved choice",q.choices,{1,2})
        if decline then assert(branch:decline(2,q))
        else assert(branch:answer(2,q,1)) end
        C.equal("no scratch suffix",branch:storage().pending,0)
        recover(branch)
    end
end

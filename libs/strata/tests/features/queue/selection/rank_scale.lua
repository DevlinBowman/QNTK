-- Exercise heterogeneous policies at a depth where interpreted scans exhausted the instruction limit.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local a=require("lua.author")
local function book(tie,swap)
    local names,batch={},{}
    local definitions={
        D.command("Load","n:int",{a.times(a.arg("n"),batch)}),
        D.command("Drain","",{a.times(a.queued(),{a.invoke("Settle")})}),
        D.command("Reject","",{a.invoke("Settle"),a.guard(false,"refused")}),
        D.command("Next","",{a.invoke("Settle")}),
        D.query("At","n:int","event",a.work_at(a.arg("n"))),
        D.query("Size","","int",a.queued()),
    }
    for i=1,16 do
        names[i]="Job"..i
        batch[i]=i==1 and a.queue(a.actor(),names[i],7) or a.queue(a.actor(),names[i])
        definitions[#definitions+1]=D.procedure(names[i],i==1 and "x:int" or "",{})
    end
    local tiers={names}
    if swap then tiers[2]={table.remove(names)} end
    return D.compose({entities={{id=1}},definitions=definitions},R.resolution("Settle",{tiers=tiers,tie=tie}))
end
for _,tie in ipairs({"oldest","newest"}) do
    local s=S.open(arg[1],book(tie))
    local n=16*94
    assert(s:submit(1,"Load",{n/16}))
    local saved=s:save()
    local target=s:query(1,"At",{tie=="newest" and 1 or n})
    assert(s:query(1,"Settle.next",{})==target and s:save()==saved)
    local ok,why=s:submit(1,"Reject",{})
    assert(not ok and why=="refused" and saved==s:save())
    assert(s:query(1,"Settle.next",{})==target)
    local branch=s:fork()
    assert(branch:submit(1,"Drain",{}))
    assert(branch:query(1,"Size",{})==0 and branch:save()==branch:replay():save())
    assert(s:save()==saved)
    local other=S.open(arg[1],book(tie,true))
    assert(not pcall(other.restore,other,saved))
    s=s:restore(saved)
    assert(s:submit(1,"Next",{}) and s:query(1,"Size",{})==n-1)
    assert(s:query(1,"Settle.next",{})~=target and s:replay():save()==s:save())
end

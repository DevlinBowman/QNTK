-- Reassign a stop on a buried delivery without changing its siblings. The
-- current dispatcher owns the edit and every proposed route needs approval.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local a=require("lua.author")
local Retarget=require("lua.standard").Selection.Retarget
local work,from,to=a.arg("work"),a.arg("from"),a.arg("to")
local params="work:event from:ref to:ref"
local function delivery(_,stops,read,controller)
    local first,second=a.nth(stops,1),a.nth(stops,2)
    local zone=a.get(controller,"zone")
    local available=a.both(a.eq(a.get(first,"zone"),zone),a.eq(a.get(second,"zone"),zone))
    return a.both(available,a.lt(read("weight"),a.get(second,"capacity")))
end

local swaps=Retarget.define("Reassign",{
    search="AssignedOnly",
    key=function() return 1 end,distinct=true,
    authorized=function(_,item) return a.eq(a.actor(),a.owner_at(item)) end,
    entries={{key=1,proc="Deliver",field="stops",valid=delivery}},
})
local stops=a.arg("stops")
local T=require("lua.standard").Timing
local dispatch,preview=T.resolver("Deliver","weight:int stops:list",{
    admission=function(read,controller)
        local selected=read("stops")
        return {
            targets=selected,complete=a.eq(a.count(selected),2),
            requires={delivery(nil,selected,read,controller)},
            check=function(stop) return a.lt(read("weight"),a.get(stop,"capacity")) end,
        }
    end,
    apply={a.set(a.nth(stops,2),"delivered",a.arg("weight"))},
    invalid={a.emit("Undeliverable",stops)},
    cleanup={a.emit("Closed")},
})
local change=a.invoke("Reassign",work,from,to)
local book=D.compose({
    fields={{"zone","int",1},{"capacity","int",5},{"delivered","int",0}},
    entities={{id=1},{id=2},{id=3},{id=4},{id=5},{id=6,capacity=1},{id=7,zone=2}},
    definitions={
        D.fact("Undeliverable","stops:list"),D.fact("Closed",""),
        dispatch,preview,
        D.command("Rezone","depot:ref zone:int",{a.set(a.arg("depot"),"zone",a.arg("zone"))}),
        D.command("CloseStop","stop:ref",{a.retire(a.arg("stop"))}),
        D.command("Send","",{},"event",a.enqueue(a.actor(),"Deliver",3,a.list(a.ref(3),a.ref(4)))),
        D.command("Duplicate","work:event",{},"event",a.copy_at(work)),
        D.command("Transfer","work:event",{a.handoff_at(work,a.ref(2))}),
        D.command("Change",params,{change}),
        D.command("Abort",params,{change,a.guard(false,"rollback")}),
        D.command("Settle","work:event",{a.resolve_at(work)}),
    },
},swaps)
local s=S.open(arg[1],book)
local original=assert(s:submit(1,"Send",{}))
local buried=assert(s:submit(1,"Duplicate",{original}))
local top=assert(s:submit(1,"Duplicate",{original}))
assert(s:submit(1,"Transfer",{buried}))
local function admission(id,expected)
    local before=s:save()
    local report=T.inspectAdmission(s,1,preview.name,id)
    local states={ready="pending",invalid="blocked",unavailable="unknown"}
    assert(report.state==states[expected])
    if expected=="invalid" then assert(report.cause=="targets_invalid") end
    assert(s:query(1,preview.name,{id})==T.admission[expected] and before==s:save())
end
admission(buried,"ready")
assert(s:submit(1,"Rezone",{2,2}))
admission(buried,"invalid")
admission(original,"ready")
assert(s:submit(1,"Rezone",{2,1}))
admission(buried,"ready")
local function reject(actor,args,reason)
    local before=s:save()
    local decision=s:probe(actor,{{query="Reassign.allowed",args=args}})[1]
    assert(not decision.ok and decision.reason==reason,tostring(decision.reason))
    local ok,why=s:submit(actor,"Change",args)
    assert(not ok and why==reason and before==s:save())
end
-- Discovery is independent of edit authority. An entry with both stops
-- already assigned never enters the candidate list.
local candidates=s:query_items(1,"AssignedOnly",{4,5})
assert(#candidates==3 and candidates[1]==top and candidates[2]==buried)
assert(#s:query_items(1,"AssignedOnly",{4,3})==0)
reject(1,{buried,4,5},"unauthorized retarget")
reject(2,{buried,4,6},"illegal replacement target")
reject(2,{buried,3,7},"illegal replacement target")
reject(2,{buried,4,3},"duplicate target")
reject(2,{buried,5,4},"missing target")
local before=s:save()
assert(not s:submit(2,"Abort",{buried,4,5}) and before==s:save())
assert(#Retarget.changes(s,2,"Reassign",buried)==0)
assert(s:query(2,"Reassign.allowed",{buried,4,5})==1 and s:save()==before)
assert(s:submit(2,"Change",{buried,4,5}))
s=s:restore(s:save())
local function check(item,depth,last)
    local stops=s:query_items(1,"Reassign.current",{item})
    assert(s:work(item).depth==depth and stops[1]==3 and stops[2]==last)
end
local remaining=s:query_items(1,"AssignedOnly",{4,5})
assert(#remaining==2 and remaining[1]==top and remaining[2]==original)
check(original,3,4)
check(buried,2,5)
check(top,1,4)
assert(s:submit(2,"Settle",{buried}) and s:get(5,"delivered")==3)
admission(buried,"unavailable")
reject(2,{buried,5,4},"expected pending work")
local rows=Retarget.changes(s,1,"Reassign",buried)
assert(#rows==1 and rows[1].controller==2 and rows[1].before[2]==4 and rows[1].after[2]==5)
assert(#s:query_items(1,"Reassign.current",{buried})==0 and s:save()==s:replay():save())

-- A pending list preserves its original identities across retirement. Neither
-- the normal requirements nor a retarget validator may read a closed stop.
assert(s:submit(1,"CloseStop",{3}))
s=s:restore(s:save())
admission(original,"invalid")
admission(top,"invalid")
local stale=s:fork()
assert(stale:submit(1,"Settle",{top}))
assert(stale:work_state(top).status=="invalidated" and stale:get(4,"delivered")==0)
assert(#stale:events("Undeliverable")==1 and #stale:events("Closed")==2)
local failure=stale:entry(stale:position(stale:events("Undeliverable")[1]))
assert(stale:items(failure.args[1])[1]==3)
assert(stale:work_state(original).status=="pending" and stale:save()==stale:replay():save())
reject(1,{original,4,5},"illegal replacement target")

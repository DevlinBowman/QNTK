-- Two independent controllers order a shared signal. Every answer must be
-- collected before any delivery, while maintained benefits follow live state.
local a=require("lua.author")
local S=require("lua.standard")
local T=S.Timing
local D=require("lua.standard.definition")
local R=require("lua.standard.timing.reactions.dispatch")
local C=require("tests.contracts.check")
local M=require("lua.standard.modifiers")
local subjects=a.list(a.ref(1),a.ref(2))
local function members(x) return a.lookup("source",a.some_ref(x)) end
local function active(x) return a.get(x,"active") end
local function applies(m) return a.eq(a.get(m,"key"),1) end
local profile=T.define{activation=T.State,execution=T.Maintained,lifetime=T.WhileApplicable}
local spec={sources=subjects,members=members,
    applies=function(m,x) return a.both(active(x),applies(m)) end,active=a.get(a.ref(1),"enabled")}
local grant=M.define("Grant",{base=0,target=a.actor(),layers={{
    bindings=function() return a.invoke("Members") end,
    operation="add",value=function(item) return a.get(item,"rate") end,
    claim=function(item) return a.eq(a.get(item,"rate"),2) end,
}}})
local scoped=M.define("Scoped",{params="who:ref",target=a.arg("who"),base=0,layers={{
    bindings=function() return a.invoke("Members") end,
    operation="add",
    where=function(item,_,target) return a.eq(a.get(item,"source"),a.some_ref(target)) end,
    value=function(item,_,target) return a.add(a.get(item,"rate"),a.get(target,"rate")) end,
    claim=function(item,_,_,_,target) return a.eq(a.get(item,"rate"),a.add(a.get(target,"rate"),1)) end,
}}})
local listener=R.on{
    name="Batch",event="Trigger",subjects=subjects,family="Jobs",order="controller",
    members=members,active=active,controller=function(x) return x end,
    key=function(m) return a.get(m,"key") end,
    arguments=function(m,x,event) return {m,x,event} end,
    before={a.emit("Began")},after={a.emit("Ended")},
}
local queue=S.Prefabs.queue("Queue")
local payload="item:ref source:ref cause:event"
local book=D.compose({
    entities={{id=1},{id=2},{id=3,source=1,key=1},{id=4,source=2,key=1,rate=2},
        {id=5,source=1,key=1,rate=2},{id=6,source=2,key=1},{id=7,source=2}},
    fields={{"active","bool",true},{"source","optional_ref",0},{"key","int",0},
        {"uses","int",1},{"rate","int",1},{"enabled","bool",true}},
    definitions={
        T.sources("Sources",profile,spec),T.members("Members",profile,spec),
        D.fact("Trigger",""),D.fact("Began",""),D.fact("Ended",""),
        D.fact("Received",payload.." owner:ref"),
        D.command("Fire","",{a.emit("Trigger")}),
        D.command("Stop","",{a.set(a.actor(),"active",false)}),
        D.command("Mute","",{a.set(a.ref(1),"enabled",false)}),
        D.command("Finish","",{queue.drain()}),
        D.procedure("Deliver",payload,{
            a.emit("Received",a.arg("item"),a.arg("source"),a.arg("cause"),a.controller()),
        }),
    },rules={listener},routes={D.route("Jobs",1,"Deliver")},
},queue,grant,scoped)
local s=require("lua.strata").open(arg[1],book)
local function standing(sources,items,total,claims)
    local before=s:save()
    C.list("active sources",s:query_items(1,"Sources",{}),sources)
    C.list("active members",s:query_items(1,"Members",{}),items)
    C.equal("unexplained price",grant.inspect(s,1,{}),total)
    local value,contributors,actual=grant.inspect(s,1,{},true)
    C.equal("explained price",value,total)
    C.list("contributors",contributors,items)
    C.list("claims",actual,claims)
    C.unchanged("live inspection",s,before)
end
local function answer(actor,options,pick)
    s=C.recover(s)
    C.equal("atomic publication",#S.Pending.items(s,1,queue),0)
    C.equal("unclosed group",#s:events("Ended"),0)
    C.equal("private order",s:pending(3-actor),nil)
    local q=assert(s:pending(actor))
    C.list("eligible routes",q.choices,options)
    local before=s:save()
    assert(not s:answer(actor,q,7))
    C.unchanged("unregistered selection",s,before)
    assert(s:answer(actor,q,pick))
end
local function checkScoped(target,items,claims)
    local before=s:save()
    local amount,contributors,actual=scoped.inspect(s,1,{target},true)
    C.equal("scoped amount",amount,#items==0 and 0 or 5)
    C.list("scoped contribution",contributors,items)
    C.list("scoped claim",actual,claims)
    C.unchanged("scoped lookup",s,before)
end
standing({1,2},{3,5,4,6},6,{5,4})
checkScoped(1,{3,5},{5})
checkScoped(2,{4,6},{4})
assert(s:submit(1,"Fire",{}))
answer(1,{3,5},5)
answer(2,{4,6},4)
local _,trigger=C.only(s,"Trigger")
C.only(s,"Began")
C.only(s,"Ended")
C.equal("queued together",#S.Pending.items(s,1,queue),4)
assert(s:submit(1,"Stop",{}))
checkScoped(1,{},{})
standing({2},{4,6},3,{4})
assert(s:submit(1,"Mute",{}))
standing({},{},0,{})
assert(s:submit(2,"Stop",{}))
assert(s:submit(1,"Fire",{}))
C.only(s,"Began")
C.only(s,"Ended")
assert(s:submit(1,"Finish",{}))
s=C.recover(s)
local rows=s:events("Received")
C.equal("earned deliveries",#rows,4)
for i,id in ipairs({5,3,4,6}) do
    local row=s:inputsAt(rows[i])
    C.equal("chosen order",row.item,id)
    C.equal("source",row.source,i<=2 and 1 or 2)
    C.equal("captured controller",row.owner,row.source)
    C.equal("trigger identity",row.cause,trigger)
end

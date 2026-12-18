-- Close one depot's expiring reservations after its operator confirms.
-- A renewal during the pause belongs to the next window, even after restore.
local a=require("lua.author")
local D=require("lua.standard.definition")
local Time=require("lua.standard").Time
local S=require("lua.strata")
local depot,kind=a.arg("depot"),a.arg("kind")
local key="depot:ref kind:int"
local expiry=Time.expiration("Reservations",{
    event="Closing",settled="Closed",params=key,since="reservedAt",
    candidates=a.lookup_pair("location",depot,"category",kind),
    apply=function(pool)
        return {a.each(pool,"reservation",{a.retire(a.var("reservation"))})}
    end,
})

local function register(define,name)
    local item=a.var("item")
    return define(name,key,{
        a.let("item",a.create()),a.set(item,"location",depot),a.set(item,"category",kind),
        a.set(item,"reservedAt",a.anchor()),
    },"ref",item)
end

local book=D.compose({
    entities={{id=1},{id=2}},
    fields={{"location","ref",1},{"category","int",0},{"reservedAt","event",0}},
    definitions={
        register(D.command,"Reserve"),register(D.interrupt,"Renew"),
        D.fact("Closing",key),D.fact("Closed","boundary:event"),
        D.command("Close",key,{
            a.let("opening",a.publish("Closing",depot,kind)),
            a.let("confirmed",a.prompt("confirm",depot,0,1)),
            a.emit("Closed",a.var("opening")),
            a.guard(a.eq(a.var("confirmed"),1),"cancelled"),
        }),
    },
},expiry)

local s=S.open(arg[1],book)
local meta=s:record("Expiration","Reservations")
assert(meta.params==key and meta.signal=="Closing" and meta.settled=="Closed")
local first=assert(s:submit(1,"Reserve",{2,1}))
local second=assert(s:submit(1,"Reserve",{2,2}))
local other=assert(s:submit(1,"Reserve",{1,1}))
assert(s:submit(1,"Close",{2,1}))
local fresh=assert(s:submit(1,"Renew",{2,1}))
local saved=s:save()
s=s:restore(saved)
local request=s:pending(2)
assert(request and not s:pending(1) and not s:answer(1,request,1))
local ok,reason=s:answer(2,request,0)
assert(not ok and reason=="cancelled" and s:save()==saved)
assert(#s:events(meta.expired)==0 and #s:query_items(1,meta.pending,{2,1})==2)
assert(s:answer(2,request,1))
local args=s:entry(s:position(s:events(meta.expired)[1])).args
assert(args[1]==s:events(meta.signal)[1])
assert(#s:items(args[2])==1 and s:items(args[2])[1]==first)
local left=s:query_items(1,meta.pending,{2,1})
assert(#left==1 and left[1]==fresh)
assert(s:query_items(1,meta.pending,{2,2})[1]==second)
assert(s:query_items(1,meta.pending,{1,1})[1]==other)
assert(s:save()==s:replay():save())
